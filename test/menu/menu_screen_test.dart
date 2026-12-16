import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/network/foodsetu_endpoint.dart';
import 'package:kitchenflow/core/session/connectivity_state.dart';
import 'package:kitchenflow/design/food_image.dart';
import 'package:kitchenflow/design/skeleton_shimmer.dart';
import 'package:kitchenflow/features/menu/menu_controller.dart';
import 'package:kitchenflow/features/menu/menu_details_screen.dart';
import 'package:kitchenflow/features/menu/menu_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../auth_fixture.dart';
import '../core/fake_transport.dart';
import 'menu_fixture.dart';

void main() {
  Future<void> press(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Finder tab(String name) => find.descendant(
    of: find.byWidgetPredicate(
      (widget) => widget is NavigationBar || widget is NavigationRail,
    ),
    matching: find.text(name),
  );

  Finder editItem(int id) => find.descendant(
    of: find.byKey(ValueKey(id)),
    matching: find.widgetWithText(TextButton, 'Edit'),
  );

  Future<MenuFixtureServer> open(
    WidgetTester tester, {
    String mode = 'menu',
    Size size = const Size(390, 844),
    Set<FoodSetuOperation>? allowedOperations,
    List<Map<String, Object>>? rows,
    Stream<NetworkLink>? networkLinks,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final server = MenuFixtureServer(mode: mode, rows: rows);
    await tester.pumpWidget(
      menuFixtureApp(
        server.transport,
        allowedOperations: allowedOperations,
        networkLinks: networkLinks,
      ),
    );
    await settleStartup(tester);
    await tester.tap(tab('Menu'));
    if (mode == 'loading') {
      await tester.pump(const Duration(milliseconds: 200));
    } else {
      await tester.pumpAndSettle();
    }
    return server;
  }

  testWidgets('counts cover the full menu and search/filter stay local', (
    tester,
  ) async {
    final server = await open(tester);
    expect(find.byType(MenuScreen), findsOneWidget);
    expect(find.byType(SliverGrid), findsOneWidget);
    expect(find.byType(FoodImage), findsWidgets);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('Garden vegetable bowl'), findsOneWidget);
    await press(tester, find.widgetWithText(ChoiceChip, 'Inactive'));
    expect(find.text('4'), findsOneWidget);
    expect(find.text('Garden vegetable bowl'), findsNothing);
    expect(find.text('Ginger lime cooler'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'absent');
    await tester.pumpAndSettle();
    expect(find.text('No matching items'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    await press(tester, find.text('Clear search and filters'));
    expect(find.text('Garden vegetable bowl'), findsOneWidget);
    expect(server.transport.requests.map((request) => request.uri.path), [
      '/api/v1/me',
      '/api/v1/menu',
    ]);
  });

  testWidgets(
    'list selection is remembered across navigation and native preference restore',
    (tester) async {
      const channel = MethodChannel('kitchenflow/menu_preferences');
      final messenger = tester.binding.defaultBinaryMessenger;
      String? selected;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getLayout') return selected;
        selected = call.arguments as String;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await open(tester);
      await press(tester, find.byTooltip('List view'));
      expect(selected, 'list');
      expect(find.byType(SliverGrid), findsNothing);
      await press(tester, tab('Home'));
      await press(tester, tab('Menu'));
      expect(find.byType(SliverGrid), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester);
      expect(find.byType(SliverGrid), findsNothing);
      await press(tester, find.byTooltip('Grid view'));
      expect(selected, 'grid');
      expect(find.byType(SliverGrid), findsOneWidget);
    },
  );

  testWidgets('read-only builds show details and keep mutations disabled', (
    tester,
  ) async {
    final server = await open(
      tester,
      allowedOperations: {FoodSetuOperation.me, FoodSetuOperation.listMenu},
    );
    final add = find.widgetWithText(FilledButton, 'Add menu item');
    expect(tester.widget<FilledButton>(add).onPressed, isNull);
    await press(tester, find.text('Garden vegetable bowl'));
    expect(find.byType(MenuItemDetailsScreen), findsOneWidget);
    expect(find.text('Item ID 4'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    expect(server.transport.requests.map((request) => request.method), [
      'GET',
      'GET',
    ]);
  });

  testWidgets('grid image and list item open read-only details with Back', (
    tester,
  ) async {
    final server = await open(tester, size: const Size(390, 1050));
    final card = find.byKey(const ValueKey(4));
    final photo = find.descendant(of: card, matching: find.byType(FoodImage));
    await press(tester, photo);
    expect(find.byType(MenuItemDetailsScreen), findsOneWidget);
    expect(find.text('Item ID 4'), findsOneWidget);
    expect(find.text('₹145.00'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(
      find.text('This item can be selected for new orders.'),
      findsOneWidget,
    );
    expect(find.byType(TextFormField), findsNothing);
    expect(find.byType(SwitchListTile), findsNothing);
    await press(tester, find.byTooltip('Back'));
    expect(find.byType(MenuScreen), findsOneWidget);

    await press(tester, find.byTooltip('List view'));
    await press(tester, find.widgetWithText(ChoiceChip, 'Inactive'));
    await press(tester, find.text('Ginger lime cooler'));
    expect(find.text('Item ID 9'), findsOneWidget);
    expect(find.text('Inactive'), findsOneWidget);
    expect(
      find.text('This item cannot be selected for new orders.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Edit'), findsOneWidget);
    await press(tester, find.byTooltip('Back'));
    expect(find.text('Ginger lime cooler'), findsOneWidget);
    expect(find.text('Garden vegetable bowl'), findsNothing);
    expect(server.transport.requests.map((request) => request.method), [
      'GET',
      'GET',
    ]);
  });

  testWidgets('grid and list Edit targets open only the editor', (
    tester,
  ) async {
    final server = await open(tester, size: const Size(390, 1050));
    final edit = editItem(4);
    for (final layout in ['Grid view', 'List view']) {
      await press(tester, find.byTooltip(layout));
      final bounds = tester.getSize(edit);
      expect(bounds.height, greaterThanOrEqualTo(48));
      expect(bounds.width, greaterThanOrEqualTo(48));
      await press(tester, edit);
      expect(find.text('Edit menu item'), findsOneWidget);
      expect(find.byType(MenuItemDetailsScreen), findsNothing);
      await press(tester, find.text('Cancel'));
      expect(find.byType(MenuScreen), findsOneWidget);
    }
    expect(server.transport.requests.map((request) => request.method), [
      'GET',
      'GET',
    ]);
  });

  testWidgets(
    'details reconcile the edited ID even with duplicate names and prices',
    (tester) async {
      final server = await open(
        tester,
        size: const Size(390, 1050),
        rows: [
          menuRow(4, 'Shared name', 1250, 1),
          menuRow(7, 'Shared name', 1250, 1),
        ],
      );
      await press(
        tester,
        find.descendant(
          of: find.byKey(const ValueKey(7)),
          matching: find.text('Shared name'),
        ),
      );
      expect(find.text('Item ID 7'), findsOneWidget);
      await press(tester, find.widgetWithText(FilledButton, 'Edit'));
      await tester.enterText(find.byType(TextFormField).first, 'Updated by ID');
      await tester.enterText(find.byType(TextFormField).last, '15.50');
      await tester.pumpAndSettle();
      await press(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.byType(MenuItemDetailsScreen), findsOneWidget);
      expect(find.text('Item ID 7'), findsOneWidget);
      expect(find.text('Updated by ID'), findsOneWidget);
      expect(find.text('₹15.50'), findsOneWidget);
      await press(tester, find.byTooltip('Back'));
      expect(find.text('Updated by ID'), findsOneWidget);
      expect(find.text('Shared name'), findsOneWidget);
      expect(
        server.transport.requests.map(
          (request) => '${request.method} ${request.uri.path}',
        ),
        [
          'GET /api/v1/me',
          'GET /api/v1/menu',
          'PATCH /api/v1/menu/7',
          'GET /api/v1/menu',
        ],
      );
    },
  );

  testWidgets('details hide protected data offline and after session expiry', (
    tester,
  ) async {
    final links = StreamController<NetworkLink>();
    addTearDown(() => unawaited(links.close()));
    links.add(NetworkLink.available);
    final server = await open(tester, networkLinks: links.stream);
    await press(tester, find.text('Garden vegetable bowl'));

    links.add(NetworkLink.unavailable);
    await tester.pumpAndSettle();
    expect(find.text('You’re offline'), findsOneWidget);
    expect(find.text('Garden vegetable bowl'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    links.add(NetworkLink.available);
    await tester.pumpAndSettle();
    await press(tester, find.text('Try again'));
    expect(find.text('Item ID 4'), findsOneWidget);

    final response = server.holdNextRead();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MenuItemDetailsScreen)),
    );
    final refresh = container.read(menuControllerProvider.notifier).refresh();
    await tester.pump();
    response.complete(backendError(401, 'UNAUTHENTICATED'));
    await tester.pumpAndSettle();
    await refresh;
    expect(find.text('Sign in'), findsWidgets);
    expect(find.byType(MenuItemDetailsScreen), findsNothing);
    expect(find.text('Garden vegetable bowl'), findsNothing);
  });

  testWidgets('details handle a refresh failure and a missing ID', (
    tester,
  ) async {
    final server = await open(tester, size: const Size(390, 1050));
    await press(tester, find.text('Garden vegetable bowl'));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MenuItemDetailsScreen)),
    );
    final response = server.holdNextRead();
    final refresh = container.read(menuControllerProvider.notifier).refresh();
    await tester.pump();
    response.complete(backendError(500, 'SERVER_ERROR'));
    await tester.pumpAndSettle();
    await refresh;
    expect(find.text('Could not refresh menu'), findsOneWidget);
    expect(find.text('Item ID 4'), findsOneWidget);
    final edit = find.widgetWithText(FilledButton, 'Edit');
    expect(tester.widget<FilledButton>(edit).onPressed, isNull);
    final next = server.holdNextRead();
    await tester.ensureVisible(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try again'));
    next.complete(success(sampleMenu().skip(1).toList()));
    await tester.pumpAndSettle();
    expect(find.text('Menu item unavailable'), findsOneWidget);
    expect(find.text('Item ID 4'), findsNothing);
    expect(edit, findsNothing);
  });

  for (final (size, brightness) in [
    (const Size(320, 740), Brightness.light),
    (const Size(1280, 900), Brightness.dark),
  ]) {
    testWidgets(
      'details support long names in ${brightness.name} at ${size.width}px',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final name = List.filled(5, 'Seasonal special').join(' ');
        await open(tester, size: size, rows: [menuRow(9, name, 12500, 0)]);
        if (brightness == Brightness.dark) {
          await press(tester, find.byTooltip('Switch to dark theme'));
        }
        await tester.scrollUntilVisible(
          find.text(name),
          180,
          scrollable: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(name));
        await tester.pumpAndSettle();
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
        final details = find.byType(MenuItemDetailsScreen);
        expect(
          Theme.of(tester.element(find.text(name))).brightness,
          brightness,
        );
        expect(
          find.descendant(of: details, matching: find.text(name)),
          findsOneWidget,
        );
        expect(tester.widget<Text>(find.text(name)).maxLines, isNull);
        final edit = find.widgetWithText(FilledButton, 'Edit');
        await tester.ensureVisible(edit);
        expect(tester.getSize(edit).height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('disabled build and empty and failure states avoid fake counts', (
    tester,
  ) async {
    await open(tester, allowedOperations: {FoodSetuOperation.me});
    expect(find.text('Menu access awaits approval'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(3));
    await tester.pumpWidget(const SizedBox.shrink());
    await open(tester, mode: 'empty');
    expect(find.text('No menu items yet'), findsOneWidget);
    expect(find.text('0'), findsNWidgets(3));
    await tester.pumpWidget(const SizedBox.shrink());
    await open(tester, mode: 'error');
    expect(find.text('Menu unavailable'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(3));
  });

  testWidgets('initial skeleton is static for reduced motion', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final server = await open(tester, mode: 'loading');
    expect(find.byType(SkeletonShimmer), findsOneWidget);
    expect(find.byType(ShaderMask), findsNothing);
    expect(find.text('—'), findsNWidgets(3));
    server.finishLoading();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'add validates without rounding and sends a confirmed zero-priced item',
    (tester) async {
      final server = await open(tester);
      await press(tester, find.widgetWithText(FilledButton, 'Add menu item'));
      final forms = find.byType(TextFormField);
      final create = find.widgetWithText(FilledButton, 'Create');
      expect(tester.widget<FilledButton>(create).onPressed, isNull);
      await tester.enterText(forms.at(0), 'Test side');
      await tester.enterText(forms.at(1), '2.005');
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(create).onPressed, isNull);
      await tester.enterText(forms.at(1), '0');
      await tester.pumpAndSettle();
      final refresh = server.holdNextRead();
      await tester.tap(create);
      for (var frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('Menu unavailable'), findsNothing);
        expect(find.byType(SkeletonShimmer), findsNothing);
      }
      expect(find.bySemanticsLabel('Refreshing menu'), findsOneWidget);
      expect(find.text('Menu item added.'), findsOneWidget);
      expect(find.text('Add menu item'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      final requests = server.transport.requests;
      final postIndex = requests.indexWhere(
        (request) => request.method == 'POST',
      );
      expect(jsonDecode(server.transport.requestBodies[postIndex]!), {
        'name': 'Test side',
        'price_paise': 0,
      });
      expect(requests.last.method, 'GET');
      refresh.complete(
        success([...sampleMenu().take(3), menuRow(24, 'Test side', 0, 1)]),
      );
      await tester.pumpAndSettle();
      expect(find.text('4'), findsOneWidget);
      expect(find.text('5'), findsNothing);
    },
  );

  testWidgets('edit sends only availability after deactivation confirmation', (
    tester,
  ) async {
    final server = await open(tester);
    await press(tester, editItem(4));
    final save = find.widgetWithText(FilledButton, 'Save');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await press(tester, find.byType(SwitchListTile));
    await press(tester, save);
    expect(find.text('Deactivate this item?'), findsOneWidget);
    expect(
      server.transport.requests.where((request) => request.method == 'PATCH'),
      isEmpty,
    );
    await press(
      tester,
      find.descendant(
        of: find.byType(AlertDialog).last,
        matching: find.text('Cancel'),
      ),
    );
    expect(
      server.transport.requests.where((request) => request.method == 'PATCH'),
      isEmpty,
    );
    await press(tester, save);
    await press(tester, find.widgetWithText(FilledButton, 'Deactivate'));
    var patchIndex = server.transport.requests.lastIndexWhere(
      (request) => request.method == 'PATCH',
    );
    expect(jsonDecode(server.transport.requestBodies[patchIndex]!), {
      'active': 0,
    });
    expect(server.transport.requests.last.method, 'GET');
    expect(find.text('Inactive'), findsWidgets);
    await press(tester, editItem(4));
    final price = find.byType(TextFormField).last;
    await tester.enterText(price, '2.005');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(price, '145.00');
    await tester.pumpAndSettle();
    await press(tester, find.byType(SwitchListTile));
    await press(tester, save);
    expect(find.text('Activate this item?'), findsOneWidget);
    await press(tester, find.widgetWithText(FilledButton, 'Activate'));
    patchIndex = server.transport.requests.lastIndexWhere(
      (request) => request.method == 'PATCH',
    );
    expect(jsonDecode(server.transport.requestBodies[patchIndex]!), {
      'active': 1,
    });
  });

  testWidgets(
    'refresh retains verified rows, shows failure, and reconciles on retry',
    (tester) async {
      final server = await open(tester, size: const Size(390, 1050));
      final failedRead = server.holdNextRead();
      await tester.tap(find.byTooltip('Refresh menu'));
      await tester.pump();
      expect(find.text('Garden vegetable bowl'), findsOneWidget);
      expect(find.bySemanticsLabel('Refreshing menu'), findsOneWidget);
      failedRead.complete(backendError(500, 'SERVER_ERROR'));
      await tester.pumpAndSettle();
      expect(find.text('Could not refresh menu'), findsOneWidget);
      expect(find.text('Garden vegetable bowl'), findsOneWidget);
      final add = find.widgetWithText(FilledButton, 'Add menu item');
      expect(tester.widget<FilledButton>(add).onPressed, isNull);

      final retry = server.holdNextRead();
      await tester.tap(find.text('Try again'));
      await tester.pump();
      retry.complete(
        success([
          menuRow(1, 'One dish', 100, 1),
          menuRow(2, 'One dish', 100, 0),
          menuRow(3, 'One dish', 100, 1),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not refresh menu'), findsNothing);
      expect(find.text('Garden vegetable bowl'), findsNothing);
      expect(find.text('3'), findsOneWidget);
      await press(tester, find.byTooltip('List view'));
      expect(find.text('One dish'), findsNWidgets(3));
      await press(tester, find.widgetWithText(ChoiceChip, 'Inactive'));
      expect(find.text('One dish'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
    },
  );

  testWidgets('narrow menu remains usable with enlarged type', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, size: const Size(320, 700));
    expect(find.byType(MenuScreen), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -340));
    await tester.pumpAndSettle();
    await press(tester, find.byTooltip('List view'));
    expect(find.byType(SliverGrid), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
