import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/session/session_state.dart';
import 'package:kitchenflow/design/sliding_segmented_control.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_fixture.dart';
import 'core/auth_flow_test.dart' show loginResponse;
import 'core/fake_session_store.dart';
import 'core/fake_transport.dart';

void main() {
  Future<void> openSignIn(
    WidgetTester tester,
    Size size, {
    StaffRole? serverRole,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      serverRole == null
          ? authFixtureApp()
          : authFixtureApp(
              store: TestStore(),
              transport: FakeTransport(
                (request) => request.uri.path.endsWith('/login')
                    ? loginResponse(serverRole, 'a')
                    : success(null),
              ),
            ),
    );
    await settleStartup(tester);
  }

  Future<void> signIn(WidgetTester tester) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '9000000000');
    await tester.enterText(fields.at(1), 'fixture password');
    await press(tester, find.widgetWithText(FilledButton, 'Sign in'));
  }

  testWidgets('authenticated Order Taker mobile destinations and logout', (
    tester,
  ) async {
    await openSignIn(
      tester,
      const Size(390, 844),
      serverRole: StaffRole.orderTaker,
    );
    await signIn(tester);

    expect(find.text('Order Taker'), findsOneWidget);
    expect(find.text('Welcome, Test!'), findsOneWidget);
    await press(tester, find.text('Orders'));
    expect(find.text('Orders preview'), findsOneWidget);
    await press(tester, find.text('Menu'));
    expect(find.text('Menu access awaits approval'), findsOneWidget);
    await press(tester, find.text('Profile'));
    expect(find.text('Test Staff'), findsNWidgets(2));
    expect(find.text('••••••0000'), findsOneWidget);
    await press(tester, find.widgetWithText(OutlinedButton, 'Log out'));
    await press(tester, find.widgetWithText(FilledButton, 'Log out'));

    final signInButton = find.widgetWithText(FilledButton, 'Sign in');
    expect(signInButton, findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(Navigator.of(tester.element(signInButton)).canPop(), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chef navigation uses a rail on tablets and can toggle theme', (
    tester,
  ) async {
    await openSignIn(tester, const Size(820, 1080), serverRole: StaffRole.chef);
    await press(tester, find.byTooltip('Switch to dark theme'));
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    await signIn(tester);
    expect(find.text('Chef'), findsOneWidget);
    expect(find.text('Kitchen preview'), findsOneWidget);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Menu'), findsNothing);

    await press(tester, find.text('History'));
    expect(find.text('History preview'), findsOneWidget);
    await press(tester, find.byTooltip('Switch to light theme'));
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );
    await press(tester, find.byTooltip('Log out'));
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sign-in validates and reveals a password', (tester) async {
    await openSignIn(tester, const Size(390, 844));
    expect(find.text('Explore demo'), findsNothing);
    final signIn = find.widgetWithText(FilledButton, 'Sign in');
    await press(tester, signIn);
    expect(
      find.text('Enter 10 digits starting with 6, 7, 8 or 9.'),
      findsOneWidget,
    );
    expect(find.text('Use 8–72 UTF-8 bytes for the password.'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '9000000000');
    await tester.enterText(fields.at(1), 'sample-demo-password');
    final password = find.descendant(
      of: fields.at(1),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(password).obscureText, isTrue);
    await press(tester, find.byTooltip('Show password'));
    expect(tester.widget<EditableText>(password).obscureText, isFalse);
    await press(tester, signIn);
    expect(
      find.text('Service access is unavailable in this build.'),
      findsOneWidget,
    );
    expect(find.text('Active orders'), findsNothing);
  });

  testWidgets('registration requires valid details and an explicit role', (
    tester,
  ) async {
    await openSignIn(tester, const Size(390, 844));
    await press(tester, find.text('Create account'));
    final roleControl = find.byType(SlidingSegmentedControl<StaffRole>);
    expect(
      tester.widget<SlidingSegmentedControl<StaffRole>>(roleControl).value,
      isNull,
    );
    expect(find.text('Order Taker'), findsOneWidget);
    expect(find.text('Chef'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Fictional Tester');
    await tester.enterText(fields.at(1), '6000000000');
    await tester.enterText(fields.at(2), 'sample-demo-password');
    await tester.enterText(fields.at(3), 'different-demo-password');

    final createAccount = find.widgetWithText(FilledButton, 'Create account');
    expect(tester.widget<FilledButton>(createAccount).onPressed, isNull);
    await press(tester, fields.at(4));
    expect(find.text('The passwords must match.'), findsOneWidget);
    expect(find.text('Enter your invitation code.'), findsNothing);

    await tester.ensureVisible(fields.at(3));
    await tester.enterText(fields.at(3), 'sample-demo-password');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(createAccount).onPressed, isNull);
    await press(tester, find.text('Order Taker'));
    expect(tester.widget<FilledButton>(createAccount).onPressed, isNull);
    await press(tester, find.text('Chef'));
    expect(
      tester.widget<SlidingSegmentedControl<StaffRole>>(roleControl).value,
      StaffRole.chef,
    );
    await tester.ensureVisible(fields.at(4));
    await tester.enterText(fields.at(4), 'fictional-invite');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(createAccount).onPressed, isNotNull);
    await press(tester, createAccount);

    expect(
      find.text('Service access is unavailable in this build.'),
      findsOneWidget,
    );
    expect(find.text('Kitchen preview'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'registration roles slide between equal touch targets in the dark theme',
    (tester) async {
      await openSignIn(tester, const Size(320, 680));
      await press(tester, find.byTooltip('Switch to dark theme'));
      await press(tester, find.text('Create account'));

      final control = find.byType(SlidingSegmentedControl<StaffRole>);
      await tester.ensureVisible(control);
      final buttons = find.descendant(
        of: control,
        matching: find.byType(InkWell),
      );
      expect(buttons, findsNWidgets(2));
      final first = tester.getRect(buttons.at(0));
      final second = tester.getRect(buttons.at(1));
      expect(first.top, second.top);
      expect(first.size, second.size);
      expect(first.height, greaterThanOrEqualTo(48));

      final indicator = find.descendant(
        of: control,
        matching: find.byType(FractionallySizedBox),
      );
      final opacity = find.descendant(
        of: control,
        matching: find.byType(AnimatedOpacity),
      );
      expect(tester.widget<AnimatedOpacity>(opacity).opacity, 0);
      await press(tester, buttons.at(0));
      final start = tester.getCenter(indicator).dx;
      await tester.tap(buttons.at(1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final moving = tester.getCenter(indicator).dx;
      await tester.pumpAndSettle();
      final end = tester.getCenter(indicator).dx;

      expect(start, closeTo(first.center.dx, 0.01));
      expect(moving, allOf(greaterThan(start), lessThan(end)));
      expect(end, closeTo(second.center.dx, 0.01));
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> press(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
