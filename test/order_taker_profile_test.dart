import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/app/kitchenflow_app.dart';
import 'package:kitchenflow/app/router/app_router.dart';
import 'package:kitchenflow/core/session/session_controller.dart';
import 'package:kitchenflow/core/session/session_state.dart';
import 'package:kitchenflow/core/session/session_store.dart';
import 'package:kitchenflow/design/sliding_segmented_control.dart';
import 'package:kitchenflow/features/workspace/order_taker_profile.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_fixture.dart';
import 'core/auth_flow_test.dart' show identity;
import 'core/fake_session_store.dart';
import 'core/fake_transport.dart';

void main() {
  const fixtureMobile = '9000000042';
  final profile = find.byType(OrderTakerProfile);
  final signIn = find.widgetWithText(FilledButton, 'Sign in');
  final logout = find.widgetWithText(OutlinedButton, 'Log out');
  final confirmLogout = find.widgetWithText(FilledButton, 'Log out');
  final maskedNumber = find.text('••••••0042');

  Future<void> press(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<({TestStore store, FakeTransport transport})> openProfile(
    WidgetTester tester, {
    String name = 'Zoë de la Cruz',
    Size size = const Size(390, 844),
    FutureOr<ResponseBody> Function()? respondToLogout,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final store = TestStore()
      ..saved = SessionCredential(
        token: 'a' * 64,
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );
    final transport = FakeTransport(
      (request) => request.uri.path.endsWith('/me')
          ? success(
              identity(StaffRole.orderTaker, name: name, mobile: fixtureMobile),
            )
          : respondToLogout?.call() ?? success(null),
    );
    await tester.pumpWidget(authFixtureApp(store: store, transport: transport));
    await settleStartup(tester);
    await press(tester, find.text('Profile'));
    return (store: store, transport: transport);
  }

  ProviderContainer providers(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(KitchenFlowApp)));

  testWidgets('profile uses verified identity and masks mobile on each visit', (
    tester,
  ) async {
    final fixture = await openProfile(tester);
    expect(find.text('Zoë de la Cruz'), findsNWidgets(2));
    expect(find.text('ZC'), findsOneWidget);
    expect(find.text('Order Taker'), findsNWidgets(2));
    expect(find.text('Authenticated FoodSetu account'), findsOneWidget);
    expect(find.text(fixtureMobile), findsNothing);
    expect(maskedNumber, findsOneWidget);

    await press(tester, find.byTooltip('Show mobile number'));
    expect(find.text(fixtureMobile), findsOneWidget);
    expect(maskedNumber, findsNothing);
    await press(tester, find.byTooltip('Hide mobile number'));
    expect(maskedNumber, findsOneWidget);

    await press(tester, find.byTooltip('Show mobile number'));
    await press(tester, find.text('Home'));
    expect(find.text(fixtureMobile), findsNothing);
    await press(tester, find.text('Profile'));
    expect(find.text(fixtureMobile), findsNothing);
    expect(maskedNumber, findsOneWidget);
    expect(fixture.transport.requests.single.uri.path, '/api/v1/me');
  });

  testWidgets('initials preserve Unicode graphemes on a narrow layout', (
    tester,
  ) async {
    const name = 'e\u0301lodie 范例';
    await openProfile(tester, name: name, size: const Size(320, 680));
    expect(find.text('E\u0301范'), findsOneWidget);
    expect(find.text(name), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long single-word name wraps and produces one initial', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final name = List.filled(48, 'é').join();
    await openProfile(tester, name: name, size: const Size(320, 680));
    expect(find.text('É'), findsOneWidget);
    expect(find.text(name), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing display name has a safe account and avatar fallback', (
    tester,
  ) async {
    await openProfile(tester, name: '   ');
    expect(find.text('Your account'), findsOneWidget);
    expect(find.text('Unavailable'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CircleAvatar),
        matching: find.byIcon(Icons.person_outline),
      ),
      findsOneWidget,
    );
  });

  testWidgets('appearance follows the header and reports package metadata', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final messenger = tester.binding.defaultBinaryMessenger;
    const metadata = MethodChannel('kitchenflow/app_metadata');
    var lookups = 0;
    messenger.setMockMethodCallHandler(metadata, (call) async {
      expect(call.method, 'getVersion');
      lookups++;
      return '9.8.7';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(metadata, null));
    await openProfile(tester, size: const Size(1280, 900));
    final selector = find.byType(SlidingSegmentedControl<ThemeMode>);
    ThemeMode? selection() =>
        tester.widget<SlidingSegmentedControl<ThemeMode>>(selector).value;
    Brightness brightness() => Theme.of(tester.element(profile)).brightness;

    expect(find.text('Version 9.8.7'), findsOneWidget);
    expect(find.text('Smart Orders. Smooth Kitchens.'), findsOneWidget);
    expect(selection(), ThemeMode.light);
    await press(tester, find.text('Dark'));
    expect(brightness(), Brightness.dark);
    expect(selection(), ThemeMode.dark);
    await press(tester, find.byTooltip('Switch to light theme'));
    expect(brightness(), Brightness.light);
    expect(selection(), ThemeMode.light);
    expect(lookups, 1);
  });

  testWidgets('Cancel and system Back dismiss logout without a request', (
    tester,
  ) async {
    final fixture = await openProfile(tester);
    await press(tester, find.byTooltip('Show mobile number'));
    await press(tester, logout);
    expect(find.text('Log out of KitchenFlow?'), findsOneWidget);
    await press(tester, find.text('Cancel'));
    expect(profile, findsOneWidget);
    expect(maskedNumber, findsOneWidget);
    await press(tester, logout);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(profile, findsOneWidget);
    expect(fixture.transport.requests.single.uri.path, '/api/v1/me');
    expect(fixture.store.saved, isNotNull);
  });

  testWidgets('confirmed logout locks duplicate taps and protects the route', (
    tester,
  ) async {
    final pending = Completer<ResponseBody>();
    final fixture = await openProfile(
      tester,
      respondToLogout: () => pending.future,
    );
    await press(tester, logout);
    await tester.tap(confirmLogout);
    await tester.tap(confirmLogout, warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Signing you out…'), findsOneWidget);
    expect(fixture.transport.requests.map((request) => request.uri.path), [
      '/api/v1/me',
      '/api/v1/logout',
    ]);
    pending.complete(success(null));
    await tester.pumpAndSettle();
    expect(fixture.store.saved, isNull);
    expect(
      providers(tester).read(productionSessionProvider).mobileNumber,
      isNull,
    );
    expect(signIn, findsOneWidget);
    providers(tester).read(appRouterProvider).go('/staff');
    await tester.pumpAndSettle();
    expect(profile, findsNothing);
    expect(signIn, findsOneWidget);
  });

  testWidgets('logout HTTP 401 also clears credentials and Profile access', (
    tester,
  ) async {
    final fixture = await openProfile(
      tester,
      respondToLogout: () => backendError(401, 'UNAUTHENTICATED'),
    );
    await press(tester, logout);
    await press(tester, confirmLogout);
    expect(fixture.store.saved, isNull);
    expect(profile, findsNothing);
    expect(signIn, findsOneWidget);
    expect(fixture.transport.requests, hasLength(2));
  });

  testWidgets('logout timeout allows retry and explicit local cleanup', (
    tester,
  ) async {
    final fixture = await openProfile(
      tester,
      respondToLogout: () => throw DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.connectionTimeout,
      ),
    );
    await press(tester, logout);
    await press(tester, confirmLogout);
    expect(find.text('Could not confirm sign-out'), findsOneWidget);
    expect(fixture.store.saved, isNotNull);
    await press(tester, find.text('Try again'));
    expect(find.text('Could not confirm sign-out'), findsOneWidget);
    expect(fixture.transport.requests, hasLength(3));
    await press(tester, find.text('Sign out on this device'));
    expect(
      find.text('Signed out on this device. Server revocation is unconfirmed.'),
      findsOneWidget,
    );
    expect(signIn, findsOneWidget);
    expect(fixture.store.saved, isNull);
    expect(fixture.transport.requests, hasLength(3));
  });
}
