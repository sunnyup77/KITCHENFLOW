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
import 'package:kitchenflow/features/orders/chef_order_display.dart';
import 'package:kitchenflow/features/orders/table_selection_settings.dart';
import 'package:kitchenflow/design/prototype_theme.dart';
import 'package:kitchenflow/design/swipe_confirm.dart';
import 'package:kitchenflow/design/cart_quantity_control.dart';
import 'package:kitchenflow/features/menu/menu_layout.dart';
import 'package:kitchenflow/features/menu/menu_image_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'core/fake_session_store.dart';
import 'core/fake_transport.dart';
import 'core/fake_order_sound_player.dart';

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
  Future<void> Function()? beforeWrite;
  bool failWrite = false;
  @override
  Future<String?> read(int staff) async => rows[staff];
  @override
  Future<void> write(int staff, String value) async {
    await beforeWrite?.call();
    if (failWrite) throw StateError('Isolated draft write failure');
    rows[staff] = value;
  }

  @override
  Future<void> remove(int staff) async => rows.remove(staff);
}

ProviderContainer _fixture(
  FakeTransport transport,
  _DraftStore store, {
  Stream<bool> foreground = const Stream.empty(),
  NetworkLink link = NetworkLink.available,
  OrderSoundPlayer? sounds,
}) => ProviderContainer.test(
  overrides: [
    if (sounds != null) orderSoundPlayerProvider.overrideWithValue(sounds),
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
  test('Express service details preserve automatic references, chips and legacy draft compatibility', () {
    const original = OrderCart(lines: [_line]);
    expect(original.reference, isEmpty);
    var draft = original.withServiceDetails(service: OrderService.takeaway);
    final automatic = draft.reference;
    expect(automatic, matches(RegExp(r'^TA-[A-F0-9]{8}$')));
    draft = draft.withServiceDetails(reference: 'Counter collection');
    draft = OrderCart.decode(draft.encode())
        .withServiceDetails(service: OrderService.table);
    expect(draft.reference, isEmpty);
    draft = draft.withServiceDetails(reference: 'VIP-2');
    draft = draft.withServiceDetails(service: OrderService.takeaway);
    expect(draft.reference, 'Counter collection');
    expect(
      draft.withServiceDetails(restoreAutomatic: true).reference,
      automatic,
    );
    draft = draft.withServiceDetails(service: OrderService.table);
    expect(draft.reference, 'VIP-2');
    draft = draft
        .withServiceDetails(toggleInstruction: 'Less spicy')
        .withServiceDetails(toggleInstruction: 'No onion')
        .withServiceDetails(toggleInstruction: 'Extra spicy');
    expect(draft.quickInstructions, ['Extra spicy', 'No onion']);
    draft = draft.withServiceDetails(notes: 'No onion\nKeep sauce separate');
    expect(
      draft.overallNotes,
      'Table: VIP-2\nExtra spicy\nNo onion\nKeep sauce separate',
    );
    draft = OrderCart.decode(draft.encode());
    expect(draft.withLines([_line]).automaticTakeawayReference, automatic);
    expect(
      draft
          .withServiceDetails(toggleInstruction: 'No onion')
          .withServiceDetails(toggleInstruction: 'No onion')
          .overallNotes,
      draft.overallNotes,
    );
    final legacy = jsonDecode(original.encode()) as Map<String, dynamic>;
    for (final key in [
      'quick_instructions',
      'automatic_takeaway_reference',
      'saved_table_reference',
      'saved_takeaway_reference',
    ]) {
      legacy.remove(key);
    }
    expect(OrderCart.decode(jsonEncode(legacy)).notes, original.notes);
  });

  test('Express notes enforce the combined 500 UTF-8 bytes and freeze the exact retry payload', () {
    var draft = const OrderCart(
      lines: [_line],
      reference: '4',
    ).withServiceDetails(toggleInstruction: 'No garlic');
    final base = utf8.encode(draft.overallNotes).length + 1;
    draft = draft.withServiceDetails(
      notes: '${'é' * ((500 - base) ~/ 2)}${(500 - base).isOdd ? 'x' : ''}',
    );
    expect(utf8.encode(draft.overallNotes), hasLength(500));
    expect(draft.validation, isNull);
    expect(
      draft.withServiceDetails(notes: '${draft.notes}x').validation,
      contains('500'),
    );
    final pending = draft.withPending('66a1a8ea-1858-491c-9e9c-bf8bee57aae9');
    final retry = OrderCart.decode(pending.encode());
    expect(
      retry.withServiceDetails(
        service: OrderService.takeaway,
        notes: 'Changed',
      ),
      same(retry),
    );
    expect(retry.payload.keys.toSet(), {'client_order_id', 'items', 'notes'});
    expect(retry.pendingPayload, pending.pendingPayload);
    expect(retry.payload['notes'], draft.overallNotes);
    expect((retry.payload['items'] as List).single['notes'], _line.notes);
  });

  test('Inline edits serialize without overwriting other fields or crossing accounts', () async {
    final store = _DraftStore();
    final transport = FakeTransport(
      (_) => throw StateError('No service-edit request allowed'),
    );
    final container = _fixture(transport, store);
    await _signIn(container, 7, StaffRole.orderTaker);
    final sub = container.listen(orderCartProvider, (_, _) {});
    await container.read(orderCartProvider.future);
    final controller = container.read(orderCartProvider.notifier);
    await controller.save(const OrderCart(lines: [_line]));
    final gate = Completer<void>();
    store.beforeWrite = () => gate.future;
    final selection = controller.updateServiceDetails(
      service: OrderService.takeaway,
    );
    final notes = controller.updateServiceDetails(notes: 'Window side');
    final chip = controller.updateServiceDetails(
      toggleInstruction: 'Pack separately',
    );
    await Future<void>.delayed(Duration.zero);
    gate.complete();
    await Future.wait([selection, notes, chip]);
    final result = OrderCart.decode(store.rows[7]!);
    expect(result.reference, startsWith('TA-'));
    expect(result.notes, 'Window side');
    expect(result.quickInstructions, ['Pack separately']);
    expect(result.lines.single.notes, _line.notes);
    final pending = result.withPending('66a1a8ea-1858-491c-9e9c-bf8bee57aae9');
    store.rows[7] = pending.encode();
    container.invalidate(orderCartProvider);
    await container.read(orderCartProvider.future);
    await expectLater(
      container
          .read(orderCartProvider.notifier)
          .updateServiceDetails(reference: '9'),
      throwsA(_failure(FailureKind.conflict)),
    );
    expect(
      OrderCart.decode(store.rows[7]!).pendingPayload,
      pending.pendingPayload,
    );
    expect(transport.requests, isEmpty);
    sub.close();
  });

  test(
    'Quick-table count persists per account, defaults to 10 and enforces 1–100',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final transport = FakeTransport(
        (_) => throw StateError('No table preference API'),
      );
      var container = _fixture(transport, _DraftStore());
      await _signIn(container, 7, StaffRole.orderTaker);
      var sub = container.listen(tableSelectionCountProvider, (_, _) {});
      expect(await container.read(tableSelectionCountProvider.future), 10);
      expect(
        await container.read(tableSelectionCountProvider.notifier).save(0),
        isFalse,
      );
      expect(
        await container.read(tableSelectionCountProvider.notifier).save(101),
        isFalse,
      );
      expect(
        await container.read(tableSelectionCountProvider.notifier).save(100),
        isTrue,
      );
      sub.close();
      container.dispose();
      container = _fixture(transport, _DraftStore());
      await _signIn(container, 7, StaffRole.orderTaker);
      sub = container.listen(tableSelectionCountProvider, (_, _) {});
      expect(await container.read(tableSelectionCountProvider.future), 100);
      await _signIn(container, 8, StaffRole.orderTaker);
      expect(await container.read(tableSelectionCountProvider.future), 10);
      expect(
        await container.read(tableSelectionCountProvider.notifier).save(1),
        isTrue,
      );
      await _signIn(container, 7, StaffRole.orderTaker);
      expect(await container.read(tableSelectionCountProvider.future), 100);
      expect(transport.requests, isEmpty);
      sub.close();
    },
  );

  testWidgets('Table Selection setting validates and saves locally', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final transport = FakeTransport(
      (_) => throw StateError('No preference API calls'),
    );
    final container = _fixture(transport, _DraftStore());
    await _signIn(container, 7, StaffRole.orderTaker);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: TableSelectionSettings()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final field = find.widgetWithText(
      TextFormField,
      'Quick-select table count',
    );
    for (final invalid in ['0', '101']) {
      await tester.enterText(field, invalid);
      await tester.tap(find.text('Save table count'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a number from 1 to 100.'), findsOneWidget);
    }
    await tester.enterText(field, '25');
    await tester.tap(find.text('Save table count'));
    await tester.pumpAndSettle();
    expect(container.read(tableSelectionCountProvider).requireValue, 25);
    expect(transport.requests, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  testWidgets(
    'Queued edits survive rotation and a failed write blocks submission until retry',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = _DraftStore();
      final transport = FakeTransport(
        (_) => throw StateError('No checkout API calls'),
      );
      final container = _fixture(transport, store);
      await _signIn(container, 7, StaffRole.orderTaker);
      final sub = container.listen(orderCartProvider, (_, _) {});
      await container.read(orderCartProvider.future);
      await container
          .read(orderCartProvider.notifier)
          .save(const OrderCart(lines: [_line], reference: '4'));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: OrderCartScreen(onOrderPlaced: () {})),
        ),
      );
      await tester.pumpAndSettle();
      final additional = find.widgetWithText(
        TextField,
        'Additional instructions',
      );
      await tester.ensureVisible(additional);
      await tester.pumpAndSettle();
      final gate = Completer<void>();
      store.beforeWrite = () => gate.future;
      await tester.enterText(additional, 'Keep sauce separate');
      await tester.pump();
      final submit = find.widgetWithText(FilledButton, 'Submit order');
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      tester.view.physicalSize = const Size(960, 320);
      await tester.pump();
      gate.complete();
      store.beforeWrite = null;
      await tester.pumpAndSettle();
      expect(
        container.read(orderCartProvider).requireValue.notes,
        'Keep sauce separate',
      );
      await tester.scrollUntilVisible(
        submit,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      store.failWrite = true;
      await tester.ensureVisible(additional);
      await tester.pumpAndSettle();
      await tester.enterText(additional, 'Serve separately');
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      expect(
        container.read(orderCartProvider).requireValue.notes,
        'Keep sauce separate',
      );
      store.failWrite = false;
      final retry = find.text('Retry saving details');
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(
        container.read(orderCartProvider).requireValue.notes,
        'Serve separately',
      );
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
      expect(transport.requests, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      sub.close();
      container.dispose();
    },
  );

  testWidgets(
    'Unresolved checkout exposes only the immutable recovery details',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final pending = const OrderCart(
        lines: [_line],
        reference: '4',
        notes: 'No onion',
      ).withPending('66a1a8ea-1858-491c-9e9c-bf8bee57aae9');
      final store = _DraftStore()..rows[7] = pending.encode();
      final transport = FakeTransport(
        (_) =>
            throw StateError('No recovery request until explicit submission'),
      );
      final container = _fixture(transport, store);
      await _signIn(container, 7, StaffRole.orderTaker);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: OrderCartScreen(onOrderPlaced: () {})),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Saved service details'), findsOneWidget);
      expect(find.text('Table: 4\nNo onion'), findsOneWidget);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(
        find.widgetWithText(FilledButton, 'Recover order'),
        findsOneWidget,
      );
      expect(
        OrderCart.decode(store.rows[7]!).pendingPayload,
        pending.pendingPayload,
      );
      expect(transport.requests, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      'Express checkout is inline, persistent and keyboard-safe in $brightness',
      (tester) async {
        var textScale = 1.0;
        FlutterSecureStorage.setMockInitialValues({});
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        final store = _DraftStore();
        final transport = FakeTransport(
          (_) => throw StateError('No checkout edit API calls'),
        );
        final container = _fixture(transport, store);
        await _signIn(container, 7, StaffRole.orderTaker);
        final sub = container.listen(orderCartProvider, (_, _) {});
        await container.read(orderCartProvider.future);
        await container
            .read(orderCartProvider.notifier)
            .save(const OrderCart(lines: [_line]));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildPrototypeTheme(brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
              home: OrderCartScreen(onOrderPlaced: () {}),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final submit = find.widgetWithText(FilledButton, 'Submit order');
        expect(tester.widget<FilledButton>(submit).onPressed, isNull);
        expect(
          find.byType(DropdownButtonFormField<OrderService>),
          findsNothing,
        );
        await tester.tap(find.widgetWithText(OutlinedButton, '4'));
        await tester.pumpAndSettle();
        expect(container.read(orderCartProvider).requireValue.reference, '4');
        expect(tester.testTextInput.isVisible, isFalse);
        expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
        final countSub = container.listen(
          tableSelectionCountProvider,
          (_, _) {},
        );
        await container.read(tableSelectionCountProvider.notifier).save(100);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Show all 100 tables'));
        await tester.pumpAndSettle();
        final tableScroll = find.descendant(
          of: find.byKey(const ValueKey('expanded-tables')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.widgetWithText(OutlinedButton, '100'),
          150,
          scrollable: tableScroll,
        );
        await tester.tap(find.widgetWithText(OutlinedButton, '100'));
        await tester.pumpAndSettle();
        expect(container.read(orderCartProvider).requireValue.reference, '100');
        await tester.ensureVisible(
          find.widgetWithText(OutlinedButton, 'Takeaway'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(OutlinedButton, 'Takeaway'));
        await tester.pumpAndSettle();
        final generated = container
            .read(orderCartProvider)
            .requireValue
            .reference;
        expect(generated, startsWith('TA-'));
        final takeaway = find.widgetWithText(TextField, 'Takeaway reference');
        await tester.enterText(takeaway, 'Counter collection');
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Restore automatic reference'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Restore automatic reference'));
        await tester.pumpAndSettle();
        expect(
          container.read(orderCartProvider).requireValue.reference,
          generated,
        );
        for (final label in ['Less spicy', 'No onion', 'Extra spicy']) {
          final chip = find.widgetWithText(FilterChip, label);
          await tester.ensureVisible(chip);
          await tester.pumpAndSettle();
          await tester.tap(chip);
          await tester.pumpAndSettle();
        }
        expect(
          container.read(orderCartProvider).requireValue.quickInstructions,
          ['Extra spicy', 'No onion'],
        );
        final additional = find.widgetWithText(
          TextField,
          'Additional instructions',
        );
        await tester.ensureVisible(additional);
        await tester.pumpAndSettle();
        await tester.enterText(additional, 'Keep sauce separate');
        await tester.pumpAndSettle();
        tester.view.physicalSize = const Size(960, 480);
        tester.view.viewInsets = const FakeViewPadding(bottom: 180);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        textScale = 1.8;
        tester.view.physicalSize = const Size(320, 750);
        tester.view.viewInsets = const FakeViewPadding();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          container.read(orderCartProvider).requireValue.reference,
          generated,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        container.invalidate(orderCartProvider);
        final restored = await container.read(orderCartProvider.future);
        expect(restored.reference, generated);
        expect(restored.notes, 'Keep sauce separate');
        expect(restored.lines.single.notes, _line.notes);
        expect(transport.requests, isEmpty);
        countSub.close();
        sub.close();
        container.dispose();
      },
    );
  }

  for (final role in StaffRole.values) {
    testWidgets(
      'Real-response notification lane maps and deduplicates $role voice events',
      (tester) async {
        FlutterSecureStorage.setMockInitialValues({});
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final foreground = StreamController<bool>();
        final player = FakeOrderSoundPlayer();
        var changed = false;
        var terminal = false;
        final chef = role == StaffRole.chef;
        final transport = FakeTransport((request) {
          final first = _order(
            owner: chef ? null : 7,
            status: terminal && chef
                ? 'CANCELLED'
                : changed && !chef
                ? 'READY'
                : 'NEW',
            revision: !chef && changed || chef && terminal ? 2 : 1,
          );
          final second = _order(
            id: 47,
            owner: chef ? null : 7,
            status: terminal && !chef ? 'REJECTED' : 'NEW',
            revision: terminal ? 2 : 1,
          );
          if (terminal && !chef) second['status_note'] = 'Fixture unavailable';
          if (request.path.endsWith('/46')) return success(first);
          if (request.path.endsWith('/47')) return success(second);
          return success({
            'orders': [
              if (!(terminal && chef)) first,
              if (chef ? changed : !terminal) second,
            ],
            'page': 1,
            'has_more': false,
          });
        });
        final container = _fixture(
          transport,
          _DraftStore(),
          foreground: foreground.stream,
          sounds: player,
        );
        await _signIn(container, 7, role);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: OrderNotificationLayer(
                onOpen: (_) {},
                child: const Scaffold(body: Text('Operational screen')),
              ),
            ),
          ),
        );
        foreground.add(true);
        await tester.pump(const Duration(milliseconds: 30));
        await tester.pump(const Duration(milliseconds: 30));
        expect(player.played, isEmpty);
        final sync = container.read(orderSyncProvider)!;
        changed = true;
        sync.refresh();
        await tester.pump(const Duration(milliseconds: 30));
        await tester.pump(const Duration(milliseconds: 30));
        expect(player.played, [
          chef ? OrderAlertTone.newOrder : OrderAlertTone.ready,
        ]);
        terminal = true;
        sync.refresh();
        await tester.pump(const Duration(milliseconds: 30));
        await tester.pump(const Duration(milliseconds: 30));
        expect(player.played, [
          chef ? OrderAlertTone.newOrder : OrderAlertTone.ready,
          chef ? OrderAlertTone.cancelled : OrderAlertTone.rejected,
        ]);
        sync.refresh();
        await tester.pump(const Duration(milliseconds: 30));
        final count = transport.requests.length;
        tester.view.physicalSize = const Size(1000, 480);
        await tester.pump();
        expect(transport.requests.length, count);
        expect(player.played, hasLength(2));
        expect(transport.requests.every((r) => r.method == 'GET'), isTrue);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        container.dispose();
        unawaited(foreground.close());
      },
    );
  }

  for (final brightness in Brightness.values) {
    testWidgets(
      'Compact Chef dashboard wraps and uses singular labels in $brightness',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(480, 844);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var opened = 0;
        final row = _order(owner: null, status: 'READY');
        (row['items'] as List).single['quantity'] = 1;
        for (final largeText in [false, true]) {
          if (largeText) row['notes'] = 'Takeaway: A long collection reference that must wrap without truncation';
          await tester.pumpWidget(
            MaterialApp(
              theme: buildPrototypeTheme(brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(largeText ? 2 : 1)),
                child: child!,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: ChefOrderCard(
                      order: RestaurantOrder.decode(row, StaffRole.chef),
                      onTap: () => opened++,
                    ),
                  ),
                ),
              ),
            ),
          );
          expect(find.text('1 item'), findsOneWidget);
          expect(find.text('1 items'), findsNothing);
          expect(find.byIcon(Icons.chevron_right), findsOneWidget);
          if (!largeText) {
            expect(
              tester.getTopLeft(find.text('Ready')).dy,
              lessThan(tester.getBottomRight(find.text('Order #46')).dy),
            );
            expect(
              tester.getTopLeft(find.text('Ready')).dx,
              greaterThan(tester.getBottomRight(find.text('Order #46')).dx),
            );
            expect(
              tester.getTopLeft(find.text('1 item')).dy,
              lessThan(tester.getBottomRight(find.text('Just received')).dy),
            );
            expect(tester.getSize(find.byType(Card)).height, lessThan(170));
          } else {
            expect(find.text(row['notes'] as String), findsOneWidget);
          }
          await tester.tap(find.text('Order #46'));
          expect(tester.takeException(), isNull);
        }
        expect(opened, 2);
        row['notes'] = 'Table: 4';
        (row['items'] as List).single['quantity'] = 2;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ChefOrderCard(
                order: RestaurantOrder.decode(row, StaffRole.chef),
                onTap: () {},
              ),
            ),
          ),
        );
        expect(find.text('2 items'), findsOneWidget);
      },
    );

    testWidgets(
      'Compact Chef item rows align quantities and retain gallery access in $brightness',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final transport = FakeTransport(
          (request) =>
              throw StateError('No request expected for presentation changes'),
        );
        final container = _fixture(transport, _DraftStore());
        await _signIn(container, 14, StaffRole.chef);
        final controller = ScrollController();
        var galleryOpens = 0;
        final row = _order(owner: null);
        row['items'] = [
          {
            'menu_item_id': 23,
            'name': 'Short fixture dish',
            'quantity': 1,
            'notes': '',
          },
          {
            'menu_item_id': 24,
            'name': 'A very long fixture dish name that remains fully readable',
            'quantity': 99,
            'notes': 'Keep sauce separate. No onion.',
          },
        ];
        for (final setting in const [
          (size: Size(480, 844), scale: 1.0, horizontal: true),
          (size: Size(390, 844), scale: 1.0, horizontal: false),
          (size: Size(1000, 480), scale: 1.0, horizontal: true),
          (size: Size(1280, 800), scale: 1.6, horizontal: true),
          (size: Size(320, 800), scale: 2.0, horizontal: false),
        ]) {
          tester.view.physicalSize = setting.size;
          if (controller.hasClients) controller.jumpTo(0);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: buildPrototypeTheme(brightness),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(setting.scale)),
                  child: child!,
                ),
                home: Scaffold(
                  body: ChefOrderItems(
                    order: RestaurantOrder.decode(row, StaffRole.chef),
                    controller: controller,
                    onGallery: (_) => galleryOpens++,
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(
            find.byKey(
              ValueKey((
                setting.horizontal
                    ? 'chef-item-horizontal'
                    : 'chef-item-stacked',
                23,
              )),
            ),
            findsOneWidget,
          );
          expect(
            tester
                .widget<Text>(find.text('Short fixture dish'))
                .style!
                .fontSize,
            28,
          );
          expect(tester.widget<Text>(find.text('× 1')).style!.fontSize, 40);
          if (setting.scale == 1 && setting.horizontal) {
            final cards = find.byType(Card);
            final contentHeight = [
              tester.getSize(find.byType(MenuCover).first).height,
              tester.getSize(find.text('Short fixture dish')).height,
              tester.getSize(find.text('× 1')).height +
                  tester
                      .getSize(
                        find.byTooltip('View photos of Short fixture dish'),
                      )
                      .height,
            ].reduce((a, b) => a > b ? a : b);
            expect(
              tester.getSize(cards.first).height,
              closeTo(contentHeight + 24, 1),
            );
            expect(
              tester.getSize(cards.last).height,
              greaterThan(tester.getSize(cards.first).height),
            );
            expect(
              tester.getCenter(find.text('× 1')).dx,
              closeTo(tester.getCenter(find.text('× 99')).dx, .1),
            );
            expect(find.text('Item instructions'), findsOneWidget);
            expect(find.text('Keep sauce separate. No onion.'), findsOneWidget);
          }
          await tester.tap(find.byType(MenuCover).first);
          await tester.ensureVisible(
            find.byTooltip('View photos of Short fixture dish'),
          );
          await tester.pump();
          await tester.tap(find.byTooltip('View photos of Short fixture dish'));
          expect(tester.takeException(), isNull, reason: setting.toString());
        }
        expect(galleryOpens, 10);
        expect(transport.requests, isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
        controller.dispose();
        container.dispose();
      },
    );

    testWidgets('Chef display adapts without refetching in $brightness', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final row = _order(owner: null, status: 'PREPARING');
      const dish = 'Slow cooked vegetable dish with a very long kitchen name';
      const instructions =
          'No onion. Keep the sauce separate and prepare extra carefully.';
      row['notes'] = 'Takeaway: Counter 12\n$instructions';
      row['items'] = [
        for (var i = 0; i < 12; i++)
          {
            'menu_item_id': 23 + i,
            'name': '$dish $i',
            'quantity': 99,
            'notes': '$instructions Item $i',
          },
      ];
      final foreground = StreamController<bool>();
      final transport = FakeTransport(
        (request) => request.uri.path.endsWith('/orders')
            ? success({
                'orders': [row],
                'page': 1,
                'has_more': false,
              })
            : success(row),
      );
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
            theme: buildPrototypeTheme(brightness),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.6),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: OrderDetailScreen(
              initial: RestaurantOrder.decode(row, StaffRole.chef),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.tap(find.byTooltip('Refresh order'));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));
      final requests = transport.requests.length;
      expect(find.text('Takeaway: Counter 12'), findsOneWidget);
      expect(find.text(instructions), findsOneWidget);
      expect(find.textContaining('Takeaway: Counter 12\n'), findsNothing);
      final items = find.byKey(const PageStorageKey('chef-order-items'));
      final controller = tester.widget<ListView>(items).controller!;
      await tester.scrollUntilVisible(
        find.text('$dish 0'),
        180,
        scrollable: find.descendant(
          of: items,
          matching: find.byType(Scrollable),
        ),
      );
      expect(tester.widget<Text>(find.text('$dish 0')).style!.fontSize, 28);
      expect(tester.widget<Text>(find.text('× 99').first).style!.fontSize, 40);
      expect(
        tester.getSize(find.byType(MenuCover).first),
        const Size.square(88),
      );
      await tester.drag(items, const Offset(0, -350));
      await tester.pump(const Duration(milliseconds: 200));
      final offset = controller.offset;
      expect(offset, greaterThan(0));
      for (final size in const [
        Size(1000, 480),
        Size(1280, 800),
        Size(720, 1024),
        Size(640, 320),
        Size(320, 700),
      ]) {
        tester.view.physicalSize = size;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        final split = ChefDisplayLayout.split(
          size,
          const TextScaler.linear(1.6),
        );
        expect(
          find.byKey(const ValueKey('chef-split-details')),
          split ? findsOneWidget : findsNothing,
        );
        expect(tester.widget<ListView>(items).controller, same(controller));
        expect(controller.offset, closeTo(offset, .1));
        expect(transport.requests.length, requests);
        expect(find.text('Swipe to mark ready'), findsOneWidget);
        if (size == const Size(1280, 800)) {
          expect(
            tester.getSize(find.byType(MenuCover).first),
            const Size.square(104),
          );
        }
        expect(tester.takeException(), isNull, reason: '$size / $brightness');
      }
      expect(
        transport.requests.where((request) => request.method != 'GET'),
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      lifecycle.close();
      container.dispose();
      unawaited(foreground.close());
    });

    testWidgets('Chef dashboard uses readable adaptive cards in $brightness', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final foreground = StreamController<bool>();
      final transport = FakeTransport(
        (request) => success({
          'orders': [
            for (var i = 0; i < 6; i++) _order(owner: null, id: 46 + i),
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
      final lifecycle = container.listen(orderForegroundProvider, (_, _) {});
      foreground.add(true);
      await container.read(orderForegroundProvider.future);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildPrototypeTheme(brightness),
            home: const Scaffold(body: OrdersScreen(role: StaffRole.chef)),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(find.byType(ChefOrderCard), findsNWidgets(6));
      final first = find.byType(ChefOrderCard).at(0);
      final second = find.byType(ChefOrderCard).at(1);
      expect(
        tester.getTopLeft(second).dy,
        greaterThan(tester.getTopLeft(first).dy),
      );
      final requests = transport.requests.length;
      await tester.tap(find.widgetWithText(ChoiceChip, 'New'));
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pump();
      expect(tester.getTopLeft(second).dy, tester.getTopLeft(first).dy);
      expect(
        tester.getTopLeft(second).dx,
        greaterThan(tester.getTopLeft(first).dx),
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'New'))
            .selected,
        isTrue,
      );
      expect(transport.requests.length, requests);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      lifecycle.close();
      container.dispose();
      unawaited(foreground.close());
    });
  }

  testWidgets('Chef summary preserves legacy and repeated preparation notes', (
    tester,
  ) async {
    for (final notes in [
      'Keep sauce separate\nTable discussed with staff',
      'Table: 4\nTable: 4\nKeep sauce separate',
    ]) {
      final row = _order(owner: null)..['notes'] = notes;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChefOrderSummary(
              order: RestaurantOrder.decode(row, StaffRole.chef),
              timestamps: 'Placed just now',
            ),
          ),
        ),
      );
      expect(
        find.text(
          notes.startsWith('Table: ') ? 'Table: 4\nKeep sauce separate' : notes,
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'Chef pending action survives rotation without a second mutation',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final foreground = StreamController<bool>();
      final completion = Completer<ResponseBody>();
      final transport = FakeTransport((request) {
        if (request.method == 'PATCH') return completion.future;
        final row = _order(owner: null);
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
            home: OrderDetailScreen(
              initial: RestaurantOrder.decode(
                _order(owner: null),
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
      final prepare = find.widgetWithText(
        SwipeConfirm,
        'Swipe to start preparing',
      );
      final handle = find.descendant(
        of: prepare,
        matching: find.byKey(const ValueKey('swipe-handle')),
      );
      await tester.drag(handle, const Offset(400, 0));
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        transport.requests.where((r) => r.method == 'PATCH'),
        hasLength(1),
      );
      tester.view.physicalSize = const Size(1000, 480);
      await tester.pump();
      expect(find.text('Updating order'), findsOneWidget);
      expect(tester.widget<SwipeConfirm>(prepare).enabled, isFalse);
      final requestCount = transport.requests.length;
      await tester.drag(
        find.descendant(
          of: prepare,
          matching: find.byKey(const ValueKey('swipe-handle')),
        ),
        const Offset(400, 0),
      );
      await tester.pump();
      expect(transport.requests.length, requestCount);
      completion.complete(
        success(_order(owner: null, status: 'PREPARING', revision: 2)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.text('Swipe to mark ready'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      lifecycle.close();
      container.dispose();
      unawaited(foreground.close());
    },
  );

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
    FlutterSecureStorage.setMockInitialValues({});
    final sounds = FakeOrderSoundPlayer();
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
    final container = _fixture(transport, store, sounds: sounds);
    await _signIn(container, 7, StaffRole.orderTaker);
    final audio = container.listen(orderAudioProvider, (_, _) {});
    final preferences = container.listen(
      orderSoundPreferenceProvider,
      (_, _) {},
    );
    addTearDown(audio.close);
    addTearDown(preferences.close);
    await container.read(orderSoundPreferenceProvider.future);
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
    expect(sounds.played, isEmpty);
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
    await container.read(orderSoundPreferenceProvider.future);
    expect((await container.read(orderCartProvider.notifier).submit()).id, 46);
    await Future<void>.delayed(Duration.zero);
    expect(sounds.played, [OrderAlertTone.placed]);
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
      await tester.tap(find.widgetWithText(OutlinedButton, 'Other'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Custom table reference'),
        '12',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Additional instructions'),
        'Window side',
      );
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
