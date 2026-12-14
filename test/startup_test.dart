import 'dart:async';

import 'package:dio/dio.dart' show ResponseBody;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/app/kitchenflow_app.dart';
import 'package:kitchenflow/app/router/app_router.dart';
import 'package:kitchenflow/app/startup_mark.dart';
import 'package:kitchenflow/app/startup_transition.dart';
import 'package:kitchenflow/core/session/session_state.dart';
import 'package:kitchenflow/core/session/session_store.dart';
import 'package:kitchenflow/design/kitchenflow_pulse.dart';
import 'package:kitchenflow/design/prototype_theme.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_fixture.dart';
import 'core/auth_flow_test.dart' show identity;
import 'core/fake_session_store.dart';
import 'core/fake_transport.dart';

void main() {
  final mark = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is StartupMark,
  );

  Iterable<double> welcomeOpacities(WidgetTester tester) => tester
      .widgetList<Opacity>(
        find.ancestor(
          of: find.text('WELCOME TO'),
          matching: find.byType(Opacity),
        ),
      )
      .map((opacity) => opacity.opacity);

  testWidgets(
    'fast startup follows the handoff, entrance, hold, and exit timeline',
    (tester) async {
      final firstFrame = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(
          home: StartupTransition(
            verifying: false,
            message: 'Verifying your session…',
            firstFramePresented: firstFrame.future,
            child: const Scaffold(body: Text('Destination')),
          ),
        ),
      );
      final initialCenter = tester.getCenter(mark);
      await tester.pump(const Duration(milliseconds: 400));
      expect(mark, findsOneWidget);
      expect(find.text('WELCOME TO'), findsOneWidget);
      expect(welcomeOpacities(tester), contains(0));
      expect(find.byType(KitchenFlowPulse), findsNothing);
      firstFrame.complete();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getCenter(mark), initialCenter);
      expect(welcomeOpacities(tester), contains(0));
      await tester.pump(const Duration(milliseconds: 225));
      expect(welcomeOpacities(tester), contains(inExclusiveRange(0, 1)));
      await tester.pump(const Duration(milliseconds: 225));
      expect(welcomeOpacities(tester), everyElement(1));
      await tester.pump(const Duration(milliseconds: 1249));
      expect(welcomeOpacities(tester), everyElement(1));
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
      expect(welcomeOpacities(tester), everyElement(1));
      await tester.pump(const Duration(milliseconds: 249));
      expect(mark, findsOneWidget);
      expect(welcomeOpacities(tester), contains(inExclusiveRange(0, 1)));
      await tester.pump(const Duration(milliseconds: 17));
      expect(mark, findsNothing);
      expect(find.text('Destination'), findsOneWidget);
    },
  );

  testWidgets(
    'slow startup retains the fully visible welcome and Pulse until verification settles',
    (tester) async {
      var verifying = true;
      late StateSetter setState;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, update) {
              setState = update;
              return StartupTransition(
                verifying: verifying,
                message: 'Verifying your session…',
                child: const Scaffold(body: Text('Verified destination')),
              );
            },
          ),
        ),
      );
      final initialCenter = tester.getCenter(mark);
      expect(find.byType(KitchenFlowPulse), findsOneWidget);
      final message = tester.element(find.text('Verifying your session…'));
      final style = DefaultTextStyle.of(message).style;
      expect(style.fontSize, Theme.of(message).textTheme.bodyMedium?.fontSize);
      expect(style.decoration, isNot(TextDecoration.underline));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 2100));
      expect(tester.getCenter(mark), initialCenter);
      expect(welcomeOpacities(tester), everyElement(1));
      expect(find.byType(KitchenFlowPulse), findsOneWidget);
      setState(() => verifying = false);
      await tester.pump();
      expect(tester.getCenter(mark), initialCenter);
      expect(find.byType(KitchenFlowPulse), findsNothing);
      expect(welcomeOpacities(tester), everyElement(1));
      await tester.pumpAndSettle();
      expect(mark, findsNothing);
      expect(find.text('Verified destination'), findsOneWidget);
    },
  );

  testWidgets('startup automatically settles on sign in without a Back entry', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(authFixtureApp());
    expect(find.text('Smart Orders. Smooth Kitchens.'), findsOneWidget);
    expect(find.text('WELCOME TO'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text && widget.textSpan?.toPlainText() == 'KitchenFlow',
      ),
      findsOneWidget,
    );
    expect(find.text('Get Started'), findsNothing);
    expect(find.text('About this prototype'), findsNothing);
    await settleStartup(tester);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(KitchenFlowApp)),
    );
    final router = container.read(appRouterProvider);
    expect(router.routeInformationProvider.value.uri.path, '/login');
    expect(router.canPop(), isFalse);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(find.text('Smart Orders. Smooth Kitchens.'), findsNothing);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(mark, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'startup releases a restored session to its verified role workspace',
    (tester) async {
      final verification = Completer<ResponseBody>();
      final transport = FakeTransport((_) => verification.future);
      final store = TestStore()
        ..saved = SessionCredential(
          token: 'e' * 64,
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        );
      await tester.pumpWidget(
        authFixtureApp(store: store, transport: transport),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(KitchenFlowPulse), findsOneWidget);
      expect(find.text('Kitchen preview'), findsNothing);
      expect(transport.requests.single.uri.path, '/api/v1/me');

      verification.complete(success(identity(StaffRole.chef)));
      await settleStartup(tester);
      expect(mark, findsNothing);
      expect(find.byType(KitchenFlowPulse), findsNothing);
      expect(find.text('Kitchen preview'), findsOneWidget);
      expect(find.text('Chef demo'), findsNothing);
    },
  );

  testWidgets(
    'late verification failure reveals recovery without another hold',
    (tester) async {
      final verification = Completer<ResponseBody>();
      final transport = FakeTransport((_) => verification.future);
      final store = TestStore()
        ..saved = SessionCredential(
          token: 'd' * 64,
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        );
      await tester.pumpWidget(
        authFixtureApp(store: store, transport: transport),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 2100));
      expect(find.byType(KitchenFlowPulse), findsOneWidget);
      expect(welcomeOpacities(tester), everyElement(1));

      verification.complete(backendError(500, 'SERVER_ERROR'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(mark, findsNothing);
      expect(find.text('Could not verify your session'), findsOneWidget);
      expect(transport.requests, hasLength(1));
    },
  );

  testWidgets(
    'initial dark theme honors the system appearance and can switch',
    (tester) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(dispatcher.clearPlatformBrightnessTestValue);

      await tester.pumpWidget(authFixtureApp());
      final startup = tester.element(
        find.text('Smart Orders. Smooth Kitchens.'),
      );
      expect(
        Theme.of(startup).colorScheme.surface,
        BrandColors.dark.background,
      );
      await settleStartup(tester);

      await tester.tap(find.byTooltip('Switch to light theme'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Switch to dark theme'), findsOneWidget);
    },
  );

  testWidgets(
    'reduced motion presents a shorter static welcome without a fade',
    (tester) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);

      await tester.pumpWidget(authFixtureApp());
      expect(mark, findsOneWidget);
      expect(welcomeOpacities(tester), everyElement(1));
      await tester.pump(const Duration(milliseconds: 749));
      expect(mark, findsOneWidget);
      expect(welcomeOpacities(tester), everyElement(1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text('Smart Orders. Smooth Kitchens.'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    },
  );
}
