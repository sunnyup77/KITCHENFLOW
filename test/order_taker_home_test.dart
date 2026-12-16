import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/session/session_state.dart';
import 'package:kitchenflow/core/session/session_store.dart';
import 'package:kitchenflow/features/workspace/order_taker_home.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_fixture.dart';
import 'core/auth_flow_test.dart' show identity;
import 'core/fake_session_store.dart';
import 'core/fake_transport.dart';

void main() {
  final localDate = DateTime(2026, 12, 15, 10);

  Future<FakeTransport> openRestored(
    WidgetTester tester, {
    required String name,
    Size size = const Size(390, 844),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final store = TestStore()
      ..saved = SessionCredential(
        token: 'a' * 64,
        expiresAt: localDate.toUtc().add(const Duration(hours: 1)),
      );
    final transport = FakeTransport(
      (_) => success(identity(StaffRole.orderTaker, name: name)),
    );
    await tester.pumpWidget(
      authFixtureApp(
        store: store,
        transport: transport,
        clock: () => localDate,
      ),
    );
    await settleStartup(tester);
    return transport;
  }

  testWidgets('restored Order Taker gets a dashboard with unavailable values', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final transport = await openRestored(tester, name: '  माया\u00a0शर्मा  ');
    expect(find.text('Welcome, माया!'), findsOneWidget);
    expect(find.text('Tuesday, December 15, 2026'), findsOneWidget);
    expect(find.text('Order Taker'), findsOneWidget);
    expect(find.text('Kitchen'), findsNothing);
    expect(find.byTooltip('Log out'), findsNothing);

    expect(find.byType(WorkspaceMetricCard), findsNWidgets(4));
    expect(find.text('—'), findsNWidgets(4));
    expect(find.text('0'), findsNothing);
    expect(find.text('Total active orders'), findsOneWidget);
    expect(find.text('Order service unavailable'), findsOneWidget);
    final newOrder = find.widgetWithText(FilledButton, 'New Order');
    expect(tester.widget<FilledButton>(newOrder).onPressed, isNull);
    await tester.tap(newOrder);
    await tester.pumpAndSettle();
    expect(find.byType(OrderTakerHome), findsOneWidget);

    await tester.tap(find.byTooltip('Switch to dark theme'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(OrderTakerHome))).brightness,
      Brightness.dark,
    );
    expect(find.text('—'), findsNWidgets(4));
    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    expect(find.text('Orders preview'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome, माया!'), findsOneWidget);
    expect(transport.requests.single.uri.path, '/api/v1/me');
    expect(tester.takeException(), isNull);
  });

  testWidgets('no usable display name falls back to a generic welcome', (
    tester,
  ) async {
    await openRestored(tester, name: '  ');
    expect(find.text('Welcome!'), findsOneWidget);
    expect(find.text('Order Taker'), findsOneWidget);
  });

  testWidgets('only the first grapheme of the greeting is capitalized', (
    tester,
  ) async {
    await openRestored(tester, name: 'e\u0301LiSe Example');
    expect(find.text('Welcome, E\u0301LiSe!'), findsOneWidget);
    expect(find.text('Tuesday, December 15, 2026'), findsOneWidget);
  });

  testWidgets('long single-word Unicode name wraps on a compact screen', (
    tester,
  ) async {
    final name = List.filled(48, 'É').join();
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openRestored(tester, name: name, size: const Size(320, 680));
    final greeting = find.text('Welcome, $name!');
    expect(greeting, findsOneWidget);
    expect(tester.getSize(greeting).width, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop layout uses a navigation rail and four metric columns', (
    tester,
  ) async {
    await openRestored(tester, name: 'Maya', size: const Size(1280, 900));
    expect(find.text('Welcome, Maya!'), findsOneWidget);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    final metrics = find.byType(WorkspaceMetricCard);
    expect(
      tester.getTopLeft(metrics.first).dy,
      tester.getTopLeft(metrics.last).dy,
    );
    expect(
      tester.getTopLeft(metrics.first).dx,
      lessThan(tester.getTopLeft(metrics.last).dx),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('navigation respects reduced motion and the bottom inset', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.resetPadding);
    await openRestored(tester, name: 'Maya');
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpAndSettle();
    final navigation = find.byType(NavigationBar);
    expect(navigation, findsOneWidget);
    expect(
      tester.widget<NavigationBar>(navigation).animationDuration,
      Duration.zero,
    );
    final homeTab = find.descendant(
      of: navigation,
      matching: find.text('Home'),
    );
    expect(
      tester.getBottomRight(navigation).dy - tester.getBottomRight(homeTab).dy,
      greaterThanOrEqualTo(24),
    );
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(navigation).selectedIndex, 2);
    expect(find.text('Menu access awaits approval'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
