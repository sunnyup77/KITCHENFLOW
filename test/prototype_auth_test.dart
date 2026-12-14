import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/app/kitchenflow_app.dart';
import 'package:kitchenflow/app/prototype_session.dart';
import 'package:kitchenflow/design/sliding_segmented_control.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> openSignIn(WidgetTester tester, Size size) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ProviderScope(child: KitchenFlowApp()));
    await tester.pumpAndSettle();
    await press(tester, find.text('Get Started'));
  }

  testWidgets('demo role entry, mobile destinations, and logout', (
    tester,
  ) async {
    await openSignIn(tester, const Size(390, 844));
    await press(tester, find.text('Explore demo'));
    await press(tester, find.text('Enter as Order Taker'));

    expect(find.text('Order Taker demo'), findsOneWidget);
    expect(find.text('Home preview'), findsOneWidget);
    await press(tester, find.text('Orders'));
    expect(find.text('Orders preview'), findsOneWidget);
    await press(tester, find.text('Menu'));
    expect(find.text('Menu preview'), findsOneWidget);
    await press(tester, find.text('Profile'));
    expect(find.text('Demo session'), findsOneWidget);
    await press(tester, find.widgetWithText(OutlinedButton, 'Log out'));

    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(
      Navigator.of(tester.element(find.text('Explore demo'))).canPop(),
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chef navigation uses a rail on tablets and can toggle theme', (
    tester,
  ) async {
    await openSignIn(tester, const Size(820, 1080));
    await press(tester, find.byTooltip('Switch to dark theme'));
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    await press(tester, find.text('Explore demo'));
    await press(tester, find.text('Enter as Chef'));
    expect(find.text('Chef demo'), findsOneWidget);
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

  testWidgets('simulated sign-in validates and reveals a fictional password', (
    tester,
  ) async {
    await openSignIn(tester, const Size(390, 844));
    final signIn = find.widgetWithText(FilledButton, 'Sign in');
    await press(tester, signIn);
    expect(find.text('Enter a 10-digit demo mobile number.'), findsOneWidget);
    expect(
      find.text('Use at least 8 characters for the demo password.'),
      findsOneWidget,
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '0000000000');
    await tester.enterText(fields.at(1), 'sample-demo-password');
    final password = find.descendant(
      of: fields.at(1),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(password).obscureText, isTrue);
    await press(tester, find.byTooltip('Show password'));
    expect(tester.widget<EditableText>(password).obscureText, isFalse);
    await press(tester, signIn);
    expect(find.text('Home preview'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
  });

  testWidgets('demo registration validates confirmation, invite, and role', (
    tester,
  ) async {
    await openSignIn(tester, const Size(390, 844));
    await press(tester, find.text('Create account'));
    final roleControl = find.byType(SlidingSegmentedControl<PrototypeRole>);
    expect(
      tester.widget<SlidingSegmentedControl<PrototypeRole>>(roleControl).value,
      isNull,
    );
    expect(find.text('Order Taker'), findsOneWidget);
    expect(find.text('Chef'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Fictional Tester');
    await tester.enterText(fields.at(1), '0000000000');
    await tester.enterText(fields.at(2), 'sample-demo-password');
    await tester.enterText(fields.at(3), 'different-demo-password');

    final createAccount = find.widgetWithText(
      FilledButton,
      'Create demo account',
    );
    await press(tester, createAccount);
    expect(find.text('The passwords must match.'), findsOneWidget);
    expect(find.text('Choose a demo role.'), findsOneWidget);
    expect(find.text('Enter a fictional invite code.'), findsOneWidget);

    await tester.ensureVisible(fields.at(3));
    await tester.enterText(fields.at(3), 'sample-demo-password');
    await press(tester, find.text('Order Taker'));
    expect(find.text('Choose a demo role.'), findsNothing);
    await press(tester, find.text('Chef'));
    expect(
      tester.widget<SlidingSegmentedControl<PrototypeRole>>(roleControl).value,
      PrototypeRole.chef,
    );
    await tester.ensureVisible(fields.at(4));
    await tester.enterText(fields.at(4), 'fictional-invite');
    await press(tester, createAccount);

    expect(find.text('Chef demo'), findsOneWidget);
    expect(find.text('Kitchen preview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'registration roles slide between equal touch targets in the dark theme',
    (tester) async {
      await openSignIn(tester, const Size(320, 680));
      await press(tester, find.byTooltip('Switch to dark theme'));
      await press(tester, find.text('Create account'));

      final control = find.byType(SlidingSegmentedControl<PrototypeRole>);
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
