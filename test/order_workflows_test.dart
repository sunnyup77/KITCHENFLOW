import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:kitchenflow/core/errors/app_failure.dart';
import 'package:kitchenflow/core/network/api_client.dart';
import 'package:kitchenflow/core/network/api_client_provider.dart';
import 'package:kitchenflow/core/network/foodsetu_endpoint.dart';
import 'package:kitchenflow/core/session/connectivity_state.dart';
import 'package:kitchenflow/core/session/network_link_provider.dart';
import 'package:kitchenflow/core/session/session_controller.dart';
import 'package:kitchenflow/core/session/session_state.dart';
import 'package:kitchenflow/core/session/session_store.dart';
import 'package:kitchenflow/features/orders/order_cart.dart';
import 'package:kitchenflow/features/orders/new_order_screen.dart';
import 'package:kitchenflow/features/orders/order_repository.dart';
import 'package:kitchenflow/features/orders/order_sync.dart';
import 'package:kitchenflow/features/orders/order_notifications.dart';
import 'package:kitchenflow/features/orders/orders_screen.dart';
import 'package:kitchenflow/design/swipe_confirm.dart';
import 'package:kitchenflow/design/cart_quantity_control.dart';
import 'package:kitchenflow/features/menu/menu_layout.dart';
import 'package:material_ui/material_ui.dart';

import 'core/fake_session_store.dart';
import 'core/fake_transport.dart';

const _time = '2030-01-02T10:30:00Z';
const _line = (
  id: 23,
  name: 'Fixture dish',
  price: 1800,
  quantity: 2,
  notes: 'Less spicy',
);

Map<String, Object> _order({
  int id = 46,
  int? owner = 7,
  String status = 'NEW',
  int revision = 1,
  String uuid = '66a1a8ea-1858-491c-9e9c-bf8bee57aae9',
}) => {
  'id': id,
  'status': status,
  'notes': 'Table: 4\nNo onion',
  'revision': revision,
  'created_at': _time,
  'updated_at': _time,
  'status_note': '',
  if (owner != null) ...{
    'created_by': owner,
    'client_order_id': uuid,
    'total_paise': 3600,
  },
  'items': [
    {
      'menu_item_id': _line.id,
      'name': _line.name,
      'quantity': _line.quantity,
      'notes': _line.notes,
      if (owner != null) 'price_paise': _line.price,
    },
  ],
};

class _DraftStore implements OrderDraftStore {
  final rows = <int, String>{};
  @override
  Future<String?> read(int staff) async => rows[staff];
  @override
  Future<void> write(int staff, String value) async => rows[staff] = value;
  @override
  Future<void> remove(int staff) async => rows.remove(staff);
}

ProviderContainer _fixture(
  FakeTransport transport,
  _DraftStore store, {
  Stream<bool> foreground = const Stream.empty(),
  NetworkLink link = NetworkLink.available,
}) => ProviderContainer.test(
  overrides: [
    orderDraftStoreProvider.overrideWithValue(store),
    sessionStoreProvider.overrideWithValue(TestStore()),
    networkLinkProvider.overrideWith((ref) => Stream.value(link)),
    orderForegroundProvider.overrideWith((ref) => foreground),
    apiClientProvider.overrideWith((ref) {
      final session = ref.read(productionSessionProvider.notifier);
      final api = ApiClient.withTestAdapter(
        config: ref.read(apiConfigProvider),
        adapter: transport,
        authorize: session.authorize,
        authorizeMenu: session.authorizeOrderTaker,
        allowedOperations: const {
          FoodSetuOperation.listMenu,
          FoodSetuOperation.listOrders,
          FoodSetuOperation.orderDetails,
          FoodSetuOperation.updateOrderStatus,
          FoodSetuOperation.createOrder,
        },
        reportFailure: (_, _) {},
      );
      ref.onDispose(api.close);
      return api;
    }),
  ],
);

Future<void> _signIn(ProviderContainer container, int id, StaffRole role) {
  final session = container.read(productionSessionProvider.notifier);
  return session.acceptVerified(
    verificationGeneration: session.beginVerification(),
    accountId: id,
    role: role,
    credential: SessionCredential(
      token: 'f' * 64,
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    ),
  );
}

Matcher _failure(FailureKind kind) =>
    isA<AppFailure>().having((error) => error.kind, 'kind', kind);

void main() {
  testWidgets(
    'Order Taker chips preserve Orders and History navigation and filter selection',
    (tester) async {
      final foreground = StreamController<bool>();
      final transport = FakeTransport(
        (request) => success({
          'orders': [_order(), _order(id: 47, status: 'READY')],
          'page': 1,
          'has_more': false,
        }),
      );
      final container = _fixture(
        transport,
        _DraftStore(),
        foreground: foreground.stream,
      );
      await _signIn(container, 7, StaffRole.orderTaker);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(body: OrdersScreen(role: StaffRole.orderTaker)),
          ),
        ),
      );
      foreground.add(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.byType(DropdownButtonFormField<OrderFilter>), findsNothing);
      final ready = find.widgetWithText(ChoiceChip, 'Ready');
      await tester.ensureVisible(ready);
      await tester.pumpAndSettle();
      final reads = transport.requests.length;
      await tester.tap(ready);
      await tester.pump();
      expect(tester.widget<ChoiceChip>(ready).selected, isTrue);
      expect(transport.requests.length, reads);
      await tester.tap(find.text('History'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.byType(ChoiceChip), findsNothing);
      await tester.tap(find.text('Orders').last);
      await tester.pump();
      expect(tester.widget<ChoiceChip>(ready).selected, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      unawaited(foreground.close());
    },
  );

  for (final layout in MenuLayout.values) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'compact $layout cart control in $brightness preserves notes, limits and local-only updates',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(320, 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final store = _DraftStore();
          final transport = FakeTransport(
            (_) => success([
              for (var id = 23; id < 35; id++)
                {
                  'id': id,
                  'name': id == 23 ? _line.name : 'Fixture dish $id',
                  'price_paise': 1800,
                  'active': 1,
                  'created_at': _time,
                },
            ]),
          );
          final container = _fixture(transport, store);
          await _signIn(container, 7, StaffRole.orderTaker);
          unawaited(container.read(menuLayoutProvider.notifier).select(layout));
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: ThemeData(brightness: brightness),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    disableAnimations: true,
                    padding: const EdgeInsets.only(bottom: 24),
                  ),
                  child: child!,
                ),
                home: NewOrderScreen(onOrderPlaced: () {}),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('View cart'), findsNothing);
          final add = find.byTooltip('Add ${_line.name}');
          await tester.tap(add);
          await tester.pumpAndSettle();
          expect(find.text('1 selected'), findsOneWidget);
          final draft = container.read(orderCartProvider).requireValue;
          await container
              .read(orderCartProvider.notifier)
              .save(
                draft.withLines([
                  (
                    id: 23,
                    name: _line.name,
                    price: 1800,
                    quantity: 98,
                    notes: 'No onion',
                  ),
                ]),
              );
          await tester.pumpAndSettle();
          await tester.tap(add);
          await tester.pumpAndSettle();
          final control = find.ancestor(
            of: add,
            matching: find.byType(CartQuantityControl),
          );
          expect(tester.getSize(control).width, lessThanOrEqualTo(120));
          expect(find.text('99 selected'), findsOneWidget);
          expect(
            container.read(orderCartProvider).requireValue.lines.single.notes,
            'No onion',
          );
          expect(
            tester
                .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.add))
                .onPressed,
            isNull,
          );
          await container
              .read(orderCartProvider.notifier)
              .save(
                draft.withLines([
                  (
                    id: 23,
                    name: _line.name,
                    price: 1800,
                    quantity: 1,
                    notes: 'No onion',
                  ),
                ]),
              );
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Decrease ${_line.name} quantity'));
          await tester.pumpAndSettle();
          expect(find.text('View cart'), findsNothing);
          expect(find.text('+ ADD'), findsWidgets);
          await tester.tap(find.byTooltip('Add ${_line.name}'));
          await tester.pumpAndSettle();
          final scrollable = find
              .descendant(
                of: find.byType(
                  layout == MenuLayout.grid ? GridView : ListView,
                ),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(
            find.text('Fixture dish 34'),
            220,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          expect(
            tester.getBottomRight(find.text('Fixture dish 34')).dy,
            lessThan(tester.getTopLeft(find.text('View cart')).dy),
          );
          expect(transport.requests, hasLength(1));
          expect(transport.requests.single.method, 'GET');
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          container.dispose();
        },
      );
    }
  }

  for (final brightness in Brightness.values) {
    testWidgets(
      'Chef ready action stays below independently scrolling items in $brightness',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 800);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var status = 'PREPARING';
        var revision = 2;
        final foreground = StreamController<bool>();
        final transport = FakeTransport((request) {
          if (request.method == 'PATCH') {
            status = 'READY';
            revision++;
          }
          final row = _order(owner: null, status: status, revision: revision);
          row['notes'] = 'Table: 4\n${'Kitchen instructions. ' * 60}';
          return request.uri.path.endsWith('/orders')
              ? success({
                  'orders': [row],
                  'page': 1,
                  'has_more': false,
                })
              : success(row);
        });
        final container = _fixture(
          transport,
          _DraftStore(),
          foreground: foreground.stream,
        );
        await _signIn(container, 14, StaffRole.chef);
        final lifecycle = container.listen(orderForegroundProvider, (_, _) {});
        foreground.add(true);
        await container.read(orderForegroundProvider.future);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: ThemeData(brightness: brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.5),
                  padding: const EdgeInsets.only(bottom: 24),
                ),
                child: child!,
              ),
              home: OrderDetailScreen(
                initial: RestaurantOrder.decode(
                  _order(owner: null, status: status, revision: revision),
                  StaffRole.chef,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        await tester.tap(find.byTooltip('Refresh order'));
        await tester.pump(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 20));
        final ready = find.widgetWithText(SwipeConfirm, 'Swipe to mark ready');
        final position = tester.getTopLeft(ready);
        expect(position.dy, greaterThan(400));
        await tester.drag(find.byType(ListView).first, const Offset(0, -180));
        await tester.pump();
        expect(tester.getTopLeft(ready), position);
        expect(tester.getBottomRight(ready).dy, lessThanOrEqualTo(776));
        final handle = find.descendant(
          of: ready,
          matching: find.byKey(const ValueKey('swipe-handle')),
        );
        await tester.drag(handle, const Offset(300, 0));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('Swipe to mark ready'), findsNothing);
        final write = transport.requests.indexWhere(
          (request) => request.method == 'PATCH',
        );
        expect(jsonDecode(transport.requestBodies[write]!), {
          'status': 'READY',
          'revision': 2,
        });
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        lifecycle.close();
        container.dispose();
        unawaited(foreground.close());
      },
    );
  }

  testWidgets(
    'Chef rejection requires a full swipe and valid reason before its single write',
    (tester) async {
      final foreground = StreamController<bool>();
      var status = 'NEW';
      var revision = 1;
      final transport = FakeTransport((request) {
        if (request.method == 'PATCH') {
          status = 'REJECTED';
          revision++;
        }
        final row = _order(owner: null, status: status, revision: revision);
        if (request.uri.path.endsWith('/orders')) {
          return success({
            'orders': status == 'NEW' ? [row] : [],
            'page': 1,
            'has_more': false,
          });
        }
        return success(row);
      });
      final container = _fixture(
        transport,
        _DraftStore(),
        foreground: foreground.stream,
      );
      await _signIn(container, 14, StaffRole.chef);
      final lifecycle = container.listen(orderForegroundProvider, (_, _) {});
      foreground.add(true);
      await container.read(orderForegroundProvider.future);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: OrderDetailScreen(
              initial: RestaurantOrder.decode(
                _order(owner: null),
                StaffRole.chef,
              ),
            ),
          ),
        ),
      );
      foreground.add(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      final reject = find.widgetWithText(SwipeConfirm, 'Swipe to reject order');
      await tester.tap(find.byTooltip('Refresh order'));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.scrollUntilVisible(
        reject,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      final handle = find.descendant(
        of: reject,
        matching: find.byKey(const ValueKey('swipe-handle')),
      );
      await tester.drag(handle, const Offset(45, 0));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Reason'), findsNothing);
      expect(
        transport.requests.where((request) => request.method == 'PATCH'),
        isEmpty,
      );
      final resetPosition = tester.getTopLeft(handle);
      for (final close in ['X', 'Go back', 'Android Back']) {
        await tester.drag(handle, const Offset(700, 0));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(find.text('Item unavailable'));
        await tester.pump();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          'Item unavailable',
        );
        expect(
          transport.requests.where((request) => request.method == 'PATCH'),
          isEmpty,
        );
        if (close == 'X') {
          await tester.tap(find.byTooltip('Close rejection dialog'));
        } else if (close == 'Go back') {
          await tester.tap(find.text('Go back'));
        } else {
          await tester.binding.handlePopRoute();
        }
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('Reason'), findsNothing);
        expect(tester.getTopLeft(handle), resetPosition);
      }
      await tester.drag(handle, const Offset(700, 0));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Reason'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirm'))
            .onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextField), 'Kitchen is closing');
      await tester.pump();
      await tester.tap(find.text('Confirm'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));
      final writes = transport.requests
          .where((request) => request.method == 'PATCH')
          .toList();
      expect(writes, hasLength(1));
      final index = transport.requests.indexOf(writes.single);
      expect(jsonDecode(transport.requestBodies[index]!), {
        'status': 'REJECTED',
        'revision': 1,
        'note': 'Kitchen is closing',
      });
      expect(find.text('Swipe to reject order'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      lifecycle.close();
      container.dispose();
      unawaited(foreground.close());
    },
  );

  testWidgets(
    'Chef chips keep selection and search across synchronization without new requests',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 850);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final foreground = StreamController<bool>();
      final transport = FakeTransport(
        (request) => success({
          'orders': [
            _order(owner: null),
            _order(owner: null, id: 47, status: 'READY'),
          ],
          'page': 1,
          'has_more': false,
        }),
      );
      final container = _fixture(
        transport,
        _DraftStore(),
        foreground: foreground.stream,
      );
      await _signIn(container, 14, StaffRole.chef);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(body: OrdersScreen(role: StaffRole.chef)),
          ),
        ),
      );
      foreground.add(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.byType(DropdownButtonFormField<OrderFilter>), findsNothing);
      final ready = find.widgetWithText(ChoiceChip, 'Ready');
      await tester.ensureVisible(ready);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(ready);
      await tester.pump();
      final before = transport.requests.length;
      expect(tester.widget<ChoiceChip>(ready).selected, isTrue);
      expect(find.text('Order #46 · Table: 4'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      expect(tester.widget<ChoiceChip>(ready).selected, isTrue);
      expect(transport.requests.length, before + 1);
      expect(
        tester.getTopLeft(find.byType(TextField)).dy,
        lessThan(tester.getTopLeft(ready).dy),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      unawaited(foreground.close());
    },
  );

  testWidgets(
    'notifications stay actionable across child navigation and honor muted preferences',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      var status = 'NEW';
      var revision = 1;
      final foreground = StreamController<bool>();
      final transport = FakeTransport(
        (request) => success({
          'orders': [_order(status: status, revision: revision)],
          'page': 1,
          'has_more': false,
        }),
      );
      final container = _fixture(
        transport,
        _DraftStore(),
        foreground: foreground.stream,
      );
      await _signIn(container, 7, StaffRole.orderTaker);
      final preferenceSub = container.listen(
        orderSoundPreferenceProvider,
        (_, _) {},
      );
      await container.read(orderSoundPreferenceProvider.future);
      await container
          .read(orderSoundPreferenceProvider.notifier)
          .setEnabled(false);
      RestaurantOrder? opened;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: OrderNotificationLayer(
              onOpen: (order) => opened = order,
              child: const Scaffold(body: Text('Menu')),
            ),
          ),
        ),
      );
      foreground.add(true);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text('View order'), findsNothing);
      status = 'READY';
      revision++;
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.textContaining('Order ready'), findsOneWidget);
      expect(find.textContaining('Table: 4'), findsOneWidget);
      await tester.tap(find.text('View order'));
      await tester.pump();
      expect(opened?.id, 46);
      expect(find.text('View order'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('View order'), findsNothing);
      expect(
        transport.requests.every((request) => request.method == 'GET'),
        isTrue,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      preferenceSub.close();
      container.dispose();
      unawaited(foreground.close());
    },
  );

  testWidgets(
    'central feed deduplicates transitions across refresh, subscribers and resume',
    (tester) async {
      var status = 'NEW';
      var revision = 1;
      var detailFails = false;
      final transport = FakeTransport((request) {
        final row = _order(status: status, revision: revision);
        row['status_note'] = status == 'REJECTED' ? 'Kitchen unavailable' : '';
        if (request.uri.path.endsWith('/46')) {
          return detailFails ? backendError(500, 'SERVER_ERROR') : success(row);
        }
        return success({
          'orders': {'REJECTED', 'CANCELLED', 'COMPLETED'}.contains(status)
              ? []
              : [row],
          'page': 1,
          'has_more': false,
        });
      });
      final foreground = StreamController<bool>();
      final container = _fixture(
        transport,
        _DraftStore(),
        foreground: foreground.stream,
      );
      await _signIn(container, 7, StaffRole.orderTaker);
      final events = <OrderNotice>[];
      final subscription = container.listen(orderSyncStateProvider, (_, value) {
        events.addAll(value.asData?.value.notices ?? []);
      });
      foreground.add(true);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 1));
      final sync = container.read(orderSyncProvider)!;
      expect(events, isEmpty);
      final firstReads = transport.requests.length;
      final other = container.listen(orderSyncStateProvider, (_, _) {});
      await tester.pump();
      expect(transport.requests.length, firstReads);

      status = 'PREPARING';
      revision++;
      await tester.pump(const Duration(seconds: 3));
      expect(events.map((event) => event.kind), [OrderNoticeKind.preparing]);
      expect(orderAlertTone(events, enabled: true), isNull);
      status = 'READY';
      revision++;
      sync.refresh();
      await tester.pump(const Duration(milliseconds: 1));
      expect(events.last.kind, OrderNoticeKind.ready);
      expect(
        orderAlertTone([events.last], enabled: true),
        OrderAlertTone.ready,
      );
      final count = events.length;
      sync.refresh();
      await tester.pump(const Duration(milliseconds: 1));
      foreground.add(false);
      await tester.pump();
      foreground.add(true);
      await tester.pump(const Duration(milliseconds: 1));
      expect(events.length, count);

      status = 'REJECTED';
      revision++;
      detailFails = true;
      sync.refresh();
      await tester.pump(const Duration(milliseconds: 1));
      expect(events.length, count);
      detailFails = false;
      await tester.pump(const Duration(seconds: 6));
      expect(events.last.kind, OrderNoticeKind.rejected);
      expect(events.last.order.statusNote, 'Kitchen unavailable');
      expect(sync.snapshot.active, isEmpty);
      expect(sync.snapshot.ordersById[46]?.status, OrderStatus.rejected);
      subscription.close();
      other.close();
      container.dispose();
      unawaited(foreground.close());
    },
  );

  testWidgets(
    'Chef initial and historical orders stay silent and new arrivals alert once',
    (tester) async {
      var addNew = false;
      var cancelled = false;
      final transport = FakeTransport((request) {
        final first = _order(
          owner: null,
          status: cancelled ? 'CANCELLED' : 'NEW',
          revision: cancelled ? 2 : 1,
        );
        if (request.uri.path.endsWith('/46')) return success(first);
        return success({
          'orders': [
            if (!cancelled) first,
            if (addNew) _order(id: 47, owner: null),
            if (addNew)
              {
                ..._order(id: 1, owner: null),
                'created_at': '2029-01-01T00:00:00Z',
              },
          ],
          'page': 1,
          'has_more': false,
        });
      });
      final foreground = StreamController<bool>();
      final container = _fixture(
        transport,
        _DraftStore(),
        foreground: foreground.stream,
      );
      await _signIn(container, 14, StaffRole.chef);
      final events = <OrderNotice>[];
      final sub = container.listen(orderSyncStateProvider, (_, value) {
        events.addAll(value.asData?.value.notices ?? []);
      });
      foreground.add(true);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(events, isEmpty);
      addNew = true;
      await tester.pump(const Duration(seconds: 3));
      expect(events.single.order.id, 47);
      expect(orderAlertTone(events, enabled: true), OrderAlertTone.newOrder);
      expect(orderAlertTone(events, enabled: false), isNull);
      cancelled = true;
      await tester.pump(const Duration(seconds: 3));
      expect(events.last.kind, OrderNoticeKind.cancelled);
      await tester.pump(const Duration(seconds: 3));
      expect(events, hasLength(2));
      sub.close();
      container.dispose();
      unawaited(foreground.close());
    },
  );

  test('sound preferences persist per account and role', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final container = _fixture(
      FakeTransport((_) => success(null)),
      _DraftStore(),
    );
    await _signIn(container, 7, StaffRole.orderTaker);
    final sub = container.listen(orderSoundPreferenceProvider, (_, _) {});
    expect(await container.read(orderSoundPreferenceProvider.future), isTrue);
    expect(
      await container
          .read(orderSoundPreferenceProvider.notifier)
          .setEnabled(false),
      isTrue,
    );
    await _signIn(container, 8, StaffRole.orderTaker);
    expect(await container.read(orderSoundPreferenceProvider.future), isTrue);
    await _signIn(container, 7, StaffRole.chef);
    expect(await container.read(orderSoundPreferenceProvider.future), isTrue);
    await _signIn(container, 7, StaffRole.orderTaker);
    expect(await container.read(orderSoundPreferenceProvider.future), isFalse);
    sub.close();
    container.dispose();
  });

  const cart = OrderCart(lines: [_line], reference: '4', notes: 'No onion');

  test('cart uses integer paise and validates combined UTF-8 notes', () {
    expect(cart.total, 3600);
    expect(cart.quantity, 2);
    expect(cart.overallNotes, 'Table: 4\nNo onion');
    expect(cart.validation, isNull);
    final oversized = OrderCart(
      lines: const [_line],
      reference: '4',
      notes: 'é' * 250,
    );
    expect(oversized.validation, contains('500 UTF-8'));
    final takeaway = const OrderCart(
      lines: [_line],
      service: OrderService.takeaway,
      reference: 'Counter',
    );
    expect(takeaway.overallNotes, 'Takeaway: Counter');
  });

  test('an uncertain create stores exact bytes, locks the draft and recovers after reopening', () async {
    final store = _DraftStore();
    final response = Completer<ResponseBody>();
    final attempted = Completer<void>();
    late FakeTransport transport;
    transport = FakeTransport((request) {
      if (request.path.endsWith('/menu')) {
        return success([
          {
            'id': _line.id,
            'name': _line.name,
            'price_paise': _line.price,
            'active': 1,
            'created_at': _time,
          },
        ]);
      }
      final body = jsonDecode(transport.requestBodies.last!) as Map;
      expect(
        jsonDecode(store.rows[7]!)['pending_payload'],
        transport.requestBodies.last,
      );
      if (!attempted.isCompleted) {
        attempted.complete();
        return response.future;
      }
      return success(
        _order(uuid: body['client_order_id'] as String),
        status: 200,
      );
    });
    final container = _fixture(transport, store);
    await _signIn(container, 7, StaffRole.orderTaker);
    final subscription = container.listen(orderCartProvider, (_, _) {});
    await container.read(orderCartProvider.future);
    final controller = container.read(orderCartProvider.notifier);
    await controller.save(cart);
    final first = controller.submit();
    final failure = expectLater(first, throwsA(_failure(FailureKind.server)));
    await attempted.future;
    await expectLater(
      controller.submit(),
      throwsA(_failure(FailureKind.cancelled)),
    );
    response.complete(backendError(500, 'SERVER_ERROR'));
    await failure;
    final original = transport.requestBodies.last;
    expect(container.read(orderCartProvider).requireValue.pendingId, isNotNull);
    await expectLater(
      controller.save(cart),
      throwsA(_failure(FailureKind.conflict)),
    );
    subscription.close();

    await _signIn(container, 8, StaffRole.orderTaker);
    final reopened = container.listen(orderCartProvider, (_, _) {});
    addTearDown(reopened.close);
    expect((await container.read(orderCartProvider.future)).lines, isEmpty);
    await _signIn(container, 7, StaffRole.orderTaker);
    expect(
      (await container.read(orderCartProvider.future)).pendingId,
      isNotNull,
    );
    expect((await container.read(orderCartProvider.notifier).submit()).id, 46);
    expect(transport.requestBodies.last, original);
    expect(
      transport.requests.where((request) => request.path.endsWith('/menu')),
      hasLength(1),
    );
    expect(store.rows, isEmpty);
  });

  test('order taker receives only own records and cannot request or change a foreign order', () async {
    final transport = FakeTransport((request) {
      expect(request.uri.queryParameters, {'status': 'ACTIVE', 'page': '2'});
      return success({
        'orders': [_order(), _order(id: 47, owner: 8)],
        'page': 2,
        'has_more': true,
      });
    });
    final container = _fixture(transport, _DraftStore());
    await _signIn(container, 7, StaffRole.orderTaker);
    final repository = container.read(orderRepositoryProvider)!;
    final page = await repository.list(OrderFilter.active, 2, CancelToken());
    expect(page.hasMore, isTrue);
    expect(page.orders.single.id, 46);
    final foreign = RestaurantOrder.decode(
      _order(owner: 8),
      StaffRole.orderTaker,
    );
    expect(
      () => repository.details(foreign, CancelToken()),
      throwsA(_failure(FailureKind.forbidden)),
    );
    expect(
      () => repository.change(
        foreign,
        OrderStatus.cancelled,
        'Reason',
        CancelToken(),
      ),
      throwsA(_failure(FailureKind.forbidden)),
    );
    expect(transport.requests, hasLength(1));
  });

  test(
    'chef has redacted data, documented actions and revision conflict handling',
    () async {
      final transport = FakeTransport((request) {
        if (request.method == 'PATCH') {
          return backendError(409, 'STALE_REVISION');
        }
        return success(_order(owner: null, status: 'READY', revision: 3));
      });
      final container = _fixture(transport, _DraftStore());
      await _signIn(container, 14, StaffRole.chef);
      final repository = container.read(orderRepositoryProvider)!;
      final order = RestaurantOrder.decode(_order(), StaffRole.chef);
      expect(order.creator, isNull);
      expect(order.clientId, isNull);
      expect(order.total, isNull);
      expect(order.lines.single.price, isNull);
      expect(order.actions(StaffRole.chef), [
        OrderStatus.preparing,
        OrderStatus.rejected,
      ]);
      expect(
        () =>
            repository.change(order, OrderStatus.rejected, ' ', CancelToken()),
        throwsA(_failure(FailureKind.validation)),
      );
      await expectLater(
        repository.change(order, OrderStatus.preparing, '', CancelToken()),
        throwsA(_failure(FailureKind.staleRevision)),
      );
      expect(jsonDecode(transport.requestBodies.first!), {
        'status': 'PREPARING',
        'revision': 1,
      });
      final actual = await repository.details(order, CancelToken());
      expect(actual.revision, 3);
      expect(actual.actions(StaffRole.chef), isEmpty);
    },
  );

  test('the feed issues no requests offline or while backgrounded', () async {
    for (final link in [NetworkLink.available, NetworkLink.unavailable]) {
      final foreground = StreamController<bool>();
      final transport = FakeTransport(
        (_) => success({'orders': [], 'page': 1, 'has_more': false}),
      );
      final container = _fixture(
        transport,
        _DraftStore(),
        foreground: foreground.stream,
        link: link,
      );
      await _signIn(container, 7, StaffRole.orderTaker);
      final subscription = container.listen(orderSyncStateProvider, (_, _) {});
      foreground.add(link == NetworkLink.unavailable);
      await Future<void>.delayed(Duration.zero);
      expect(transport.requests, isEmpty);
      subscription.close();
      await foreground.close();
    }
  });

  testWidgets(
    'polling waits for the in-flight response, backs off, and stops when paused',
    (tester) async {
      final foreground = StreamController<bool>();
      final first = Completer<ResponseBody>();
      var requests = 0;
      final transport = FakeTransport((_) {
        requests++;
        return requests == 1 ? first.future : backendError(500, 'SERVER_ERROR');
      });
      final container = _fixture(
        transport,
        _DraftStore(),
        foreground: foreground.stream,
      );
      await _signIn(container, 7, StaffRole.orderTaker);
      final sub = container.listen(orderSyncStateProvider, (_, _) {});
      foreground.add(true);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(requests, 1);
      await tester.pump(const Duration(seconds: 10));
      expect(requests, 1);
      first.complete(success({'orders': [], 'page': 1, 'has_more': false}));
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(seconds: 3));
      expect(requests, 2);
      await tester.pump(const Duration(seconds: 5));
      expect(requests, 2);
      await tester.pump(const Duration(seconds: 1));
      expect(requests, 3);
      foreground.add(false);
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      expect(requests, 3);
      sub.close();
      container.dispose();
      unawaited(foreground.close());
    },
  );

  testWidgets(
    'mobile order picker edits an active dish and saves service notes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(375, 780);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = _DraftStore();
      final transport = FakeTransport(
        (request) => success([
          {
            'id': _line.id,
            'name': _line.name,
            'price_paise': _line.price,
            'active': 1,
            'created_at': _time,
          },
          {
            'id': 24,
            'name': 'Unavailable fixture',
            'price_paise': 100,
            'active': 0,
            'created_at': _time,
          },
        ]),
      );
      final container = _fixture(transport, store);
      await _signIn(container, 7, StaffRole.orderTaker);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: NewOrderScreen(onOrderPlaced: () {})),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unavailable fixture'), findsNothing);
      await tester.tap(find.byTooltip('Add ${_line.name}'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      await tester.tap(find.byTooltip('Add ${_line.name}'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Decrease ${_line.name} quantity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View cart'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Table or takeaway and notes'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Table number'),
        '12',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Order notes'),
        'Window side',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final draft = OrderCart.decode(store.rows[7]!);
      expect(draft.overallNotes, 'Table: 12\nWindow side');
      expect(draft.quantity, 1);
      expect(
        transport.requests.map((request) => request.method),
        everyElement('GET'),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    },
  );
}
