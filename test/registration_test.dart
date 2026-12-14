import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/session/session_state.dart';
import 'package:kitchenflow/design/sliding_segmented_control.dart';
import 'package:kitchenflow/features/auth/registration_validation.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_fixture.dart';

void main() {
  final submit = find.widgetWithText(FilledButton, 'Create account');
  final control = find.byType(SlidingSegmentedControl<StaffRole>);

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(authFixtureApp());
    await settleStartup(tester);
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
  }

  bool enabled(WidgetTester tester) =>
      tester.widget<FilledButton>(submit).onPressed != null;

  Future<void> touch(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  test(
    'registration uses trimmed UTF-8 byte lengths for names and invites',
    () {
      for (final validate in [
        RegistrationValidation.name,
        RegistrationValidation.invitation,
      ]) {
        expect(validate('   '), isNotNull);
        expect(validate(' é '), isNull);
        expect(validate(' ${'é' * 50} '), isNull);
        expect(validate('${'é' * 50}a'), isNotNull);
      }
    },
  );

  test('password checks exact UTF-8 length and prohibits NUL', () {
    expect(RegistrationValidation.password('é' * 3), isNotNull);
    expect(RegistrationValidation.password('é' * 4), isNull);
    expect(RegistrationValidation.password('é' * 36), isNull);
    expect(RegistrationValidation.password('${'é' * 36}a'), isNotNull);
    expect(RegistrationValidation.password('abcd\u0000efgh'), isNotNull);
    expect(RegistrationValidation.password(' ' * 8), isNull);
    expect(
      RegistrationValidation.confirmation(' abcdefgh', 'abcdefgh'),
      isNotNull,
    );
  });

  test('mobile accepts exactly ten ASCII digits with a 6–9 prefix', () {
    for (final digit in ['6', '7', '8', '9']) {
      expect(RegistrationValidation.mobile('${digit}000000000'), isNull);
    }
    for (final mobile in [
      '5000000000',
      '600000000',
      '60000000000',
      '６000000000',
    ]) {
      expect(RegistrationValidation.mobile(mobile), isNotNull);
    }
  });

  testWidgets('initial form and role changes leave untouched fields neutral', (
    tester,
  ) async {
    await open(tester);
    final fields = find.byType(TextFormField);
    final errors = find.byWidgetPredicate(
      (widget) => widget is InputDecorator && widget.decoration.error != null,
    );

    expect(fields, findsNWidgets(5));
    expect(
      tester.widget<SlidingSegmentedControl<StaffRole>>(control).value,
      isNull,
    );
    expect(enabled(tester), isFalse);
    expect(errors, findsNothing);
    await touch(tester, find.text('Chef'));
    await touch(tester, find.text('Order Taker'));
    expect(
      tester.widget<SlidingSegmentedControl<StaffRole>>(control).value,
      StaffRole.orderTaker,
    );
    expect(errors, findsNothing);
    expect(enabled(tester), isFalse);
  });

  testWidgets('submit reacts to validity and only edited fields show errors', (
    tester,
  ) async {
    await open(tester);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Demo Staff');
    await tester.enterText(fields.at(1), '6000000000');
    await tester.enterText(fields.at(2), 'password');
    await tester.enterText(fields.at(3), 'password');
    await tester.enterText(fields.at(4), 'fictional-invite');
    await tester.pumpAndSettle();
    expect(enabled(tester), isFalse);
    await touch(tester, find.text('Order Taker'));
    expect(enabled(tester), isTrue);

    await tester.enterText(fields.at(1), '5000000000');
    await tester.pumpAndSettle();
    expect(enabled(tester), isFalse);
    expect(
      find.text('Enter 10 digits starting with 6, 7, 8 or 9.'),
      findsNothing,
    );
    await touch(tester, fields.at(2));
    expect(
      find.text('Enter 10 digits starting with 6, 7, 8 or 9.'),
      findsOneWidget,
    );
    expect(find.text('The passwords must match.'), findsNothing);

    await tester.enterText(fields.at(1), '7000000000');
    await tester.pumpAndSettle();
    expect(enabled(tester), isTrue);
    expect(
      find.text('Enter 10 digits starting with 6, 7, 8 or 9.'),
      findsNothing,
    );
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(
      find.text('Service access is unavailable in this build.'),
      findsOneWidget,
    );
    expect(find.text('Order Taker demo'), findsNothing);
  });

  testWidgets('registration scrolls with a keyboard on a small viewport', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    await open(tester, size: const Size(320, 620));
    final fields = find.byType(TextFormField);

    await tester.ensureVisible(fields.at(4));
    await tester.showKeyboard(fields.at(4));
    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();

    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.getRect(submit).bottom, lessThanOrEqualTo(380));
    expect(enabled(tester), isFalse);
    expect(tester.takeException(), isNull);
  });
}
