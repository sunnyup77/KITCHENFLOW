import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/app/kitchenflow_app.dart';
import 'package:kitchenflow/app/prototype_session.dart';
import 'package:kitchenflow/app/router/app_router.dart';
import 'package:kitchenflow/core/session/session_controller.dart';
import 'package:kitchenflow/core/session/session_state.dart';
import 'package:kitchenflow/core/session/session_store.dart';
import 'package:kitchenflow/design/kitchenflow_pulse.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_fixture.dart';
import 'core/auth_flow_test.dart' show identity, loginResponse;
import 'core/fake_session_store.dart';
import 'core/fake_transport.dart';

void main() {
  Future<void> press(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(KitchenFlowApp)));

  testWidgets(
    'server role opens the authenticated workspace and protects it after logout',
    (tester) async {
      final store = TestStore();
      final transport = FakeTransport(
        (request) => request.uri.path.endsWith('/login')
            ? loginResponse(StaffRole.chef, 'a')
            : success(null),
      );
      await tester.pumpWidget(
        authFixtureApp(store: store, transport: transport),
      );
      await settleStartup(tester);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '9000000000');
      await tester.enterText(fields.at(1), 'fixture password');
      await press(tester, find.widgetWithText(FilledButton, 'Sign in'));

      expect(find.text('Kitchen preview'), findsOneWidget);
      expect(find.text('Chef demo'), findsNothing);
      expect(find.text('Menu'), findsNothing);
      final providers = container(tester);
      expect(providers.read(prototypeSessionProvider), isNull);
      final router = providers.read(appRouterProvider);
      expect(router.routeInformationProvider.value.uri.path, '/staff');

      await press(tester, find.byTooltip('Log out'));
      expect(store.saved, isNull);
      router.go('/staff');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
      expect(find.text('Kitchen preview'), findsNothing);
    },
  );

  testWidgets(
    'registration shows inline Pulse and leads back to login on 201',
    (tester) async {
      final pending = Completer<ResponseBody>();
      final transport = FakeTransport((_) => pending.future);
      final store = TestStore();
      await tester.pumpWidget(
        authFixtureApp(store: store, transport: transport),
      );
      await settleStartup(tester);
      await press(tester, find.text('Create account'));
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Test Staff');
      await tester.enterText(fields.at(1), '9000000000');
      await tester.enterText(fields.at(2), 'fixture password');
      await tester.enterText(fields.at(3), 'fixture password');
      await tester.enterText(fields.at(4), 'fixture invitation');
      await tester.pumpAndSettle();
      await press(tester, find.text('Chef'));
      final submit = find.widgetWithText(FilledButton, 'Create account');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      final busy = find.ancestor(
        of: find.byType(KitchenFlowPulse),
        matching: find.byType(FilledButton),
      );
      expect(tester.widget<FilledButton>(busy).onPressed, isNull);
      expect(find.text('Creating your account…'), findsOneWidget);
      await tester.tap(busy);
      await tester.pump(const Duration(milliseconds: 100));
      expect(transport.requests, hasLength(1));
      pending.complete(success(identity(StaffRole.chef), status: 201));
      await tester.pumpAndSettle();
      expect(find.byType(KitchenFlowPulse), findsNothing);
      expect(
        find.text('Account created. Sign in to continue.'),
        findsOneWidget,
      );
      expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
      expect(store.saved, isNull);
      expect(
        container(tester).read(productionSessionProvider).isVerified,
        isFalse,
      );
    },
  );

  testWidgets('restoration Pulse yields to recovery and local sign-out', (
    tester,
  ) async {
    final store = TestStore()
      ..saved = SessionCredential(
        token: 'd' * 64,
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );
    final pending = Completer<ResponseBody>();
    final transport = FakeTransport((_) => pending.future);
    await tester.pumpWidget(authFixtureApp(store: store, transport: transport));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Verifying your session…'), findsOneWidget);
    expect(find.byType(KitchenFlowPulse), findsOneWidget);
    pending.complete(backendError(500, 'SERVER_ERROR'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.byType(KitchenFlowPulse), findsNothing);
    expect(find.text('WELCOME TO'), findsOneWidget);
    await settleStartup(tester);
    expect(find.byType(KitchenFlowPulse), findsNothing);
    expect(find.text('Could not verify your session'), findsOneWidget);
    expect(store.saved, isNotNull);
    await press(tester, find.text('Sign out on this device'));
    expect(
      find.text('Signed out on this device. Server revocation is unconfirmed.'),
      findsOneWidget,
    );
    expect(store.saved, isNull);
  });

  testWidgets(
    'Pulse has five moving bars and stops scheduling in reduced motion',
    (tester) async {
      Widget pulse({required bool reducedMotion}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reducedMotion),
          child: const Scaffold(
            body: KitchenFlowPulse(message: 'Signing you in…'),
          ),
        ),
      );
      final bars = find.descendant(
        of: find.byType(KitchenFlowPulse),
        matching: find.byType(DecoratedBox),
      );
      List<double> heights() => [
        for (var index = 0; index < 5; index++)
          tester.getSize(bars.at(index)).height,
      ];

      await tester.pumpWidget(pulse(reducedMotion: false));
      expect(bars, findsNWidgets(5));
      final started = heights();
      await tester.pump(const Duration(milliseconds: 210));
      expect(heights(), isNot(started));
      await tester.pumpWidget(pulse(reducedMotion: true));
      final still = heights();
      await tester.pumpAndSettle();
      expect(heights(), still);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
}
