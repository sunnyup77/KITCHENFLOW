import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/design/prototype_theme.dart';
import 'package:kitchenflow/design/swipe_confirm.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('taps, partial drags and cancelled gestures do not confirm', (
    tester,
  ) async {
    var confirms = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SwipeConfirm(
            label: 'Swipe to start preparing',
            color: BrandColors.light.success,
            onConfirmed: () async => confirms++,
            onAccessibleConfirm: () async {},
          ),
        ),
      ),
    );
    final handle = find.byKey(const ValueKey('swipe-handle'));
    final start = tester.getTopLeft(handle);
    await tester.tap(handle);
    await tester.drag(handle, const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(confirms, 0);
    expect(tester.getTopLeft(handle), start);
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await gesture.moveBy(const Offset(600, 0));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(confirms, 0);
    expect(tester.getTopLeft(handle), start);
  });

  testWidgets('a complete swipe fires once and locks until resolved', (
    tester,
  ) async {
    final pending = Completer<void>();
    var confirms = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SwipeConfirm(
            label: 'Swipe to start preparing',
            color: BrandColors.light.success,
            onConfirmed: () {
              confirms++;
              return pending.future;
            },
            onAccessibleConfirm: () async {},
          ),
        ),
      ),
    );
    final handle = find.byKey(const ValueKey('swipe-handle'));
    await tester.drag(handle, const Offset(760, 0));
    await tester.pump();
    expect(confirms, 1);
    await tester.drag(handle, const Offset(760, 0));
    expect(confirms, 1);
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Confirm without swiping'),
          )
          .onPressed,
      isNull,
    );
    pending.complete();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Confirm without swiping'),
          )
          .onPressed,
      isNotNull,
    );
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'swipe and accessible confirmation fit at 320px with enlarged text in $brightness',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var accessible = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildPrototypeTheme(brightness),
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
              child: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SwipeConfirm(
                    label: 'Swipe to reject order',
                    color: BrandColors.light.error,
                    onConfirmed: () async {},
                    onAccessibleConfirm: () async => accessible++,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Confirm without swiping'));
        await tester.pumpAndSettle();
        expect(accessible, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
