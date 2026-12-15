import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/app/kitchenflow_app.dart';
import 'package:kitchenflow/app/router/app_router.dart';
import 'package:kitchenflow/features/workspace/workspace_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_fixture.dart';

void main() {
  testWidgets('removed demo and unknown routes recover safely', (tester) async {
    await tester.pumpWidget(authFixtureApp());
    await settleStartup(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(KitchenFlowApp)),
    );
    final router = container.read(appRouterProvider);

    for (final path in ['/demo', '/workspace', '/unknown']) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(find.text('Page unavailable'), findsOneWidget, reason: path);
      expect(find.byType(WorkspaceScreen), findsNothing, reason: path);
      await tester.tap(find.text('Go to sign in'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    }
  });

  testWidgets('signed-out users cannot open the staff workspace directly', (
    tester,
  ) async {
    await tester.pumpWidget(authFixtureApp());
    await settleStartup(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(KitchenFlowApp)),
    );
    final router = container.read(appRouterProvider);

    router.go('/staff');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/login');
    expect(find.byType(WorkspaceScreen), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('platform back from registration returns to sign-in', (
    tester,
  ) async {
    await tester.pumpWidget(authFixtureApp());
    await settleStartup(tester);

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Create account'), findsOneWidget);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);

    expect(await tester.binding.handlePopRoute(), isFalse);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });
}
