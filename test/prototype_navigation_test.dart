import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/app/kitchenflow_app.dart';
import 'package:kitchenflow/app/prototype_session.dart';
import 'package:kitchenflow/app/router/app_router.dart';
import 'package:kitchenflow/app/theme_mode_provider.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('theme and demo role remain independent', () {
    final container = ProviderContainer.test();
    final session = container.read(prototypeSessionProvider.notifier);
    final theme = container.read(themeModeProvider.notifier);

    theme.toggle();
    session.enter(PrototypeRole.chef);
    expect(container.read(themeModeProvider), ThemeMode.dark);
    theme.toggle();
    expect(container.read(prototypeSessionProvider), PrototypeRole.chef);
    theme.toggle();
    session.signOut();
    expect(container.read(prototypeSessionProvider), isNull);
    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  testWidgets('direct workspace access and unknown routes recover safely', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: KitchenFlowApp()));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(KitchenFlowApp)),
    );
    final router = container.read(appRouterProvider);

    router.go('/workspace');
    await tester.pumpAndSettle();
    expect(find.text('Demo session ended'), findsOneWidget);
    await tester.tap(find.text('Go to sign in'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);

    router.go('/unknown');
    await tester.pumpAndSettle();
    expect(find.text('Page unavailable'), findsOneWidget);
    await tester.tap(find.text('Go to welcome'));
    await tester.pumpAndSettle();
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('platform back restores the previous preview screen', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: KitchenFlowApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Create demo account'), findsOneWidget);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Explore demo'), findsOneWidget);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Get Started'), findsOneWidget);
  });
}
