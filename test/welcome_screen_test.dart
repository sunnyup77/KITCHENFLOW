import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/app/kitchenflow_app.dart';

void main() {
  testWidgets('welcome renders on a phone and the prototype dialog closes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const ProviderScope(child: KitchenFlowApp()));
    await tester.pumpAndSettle();

    expect(find.text('KitchenFlow'), findsOneWidget);
    expect(find.text('Smart Orders. Smooth Kitchens.'), findsOneWidget);

    final about = find.text('About this prototype');
    await tester.ensureVisible(about);
    await tester.tap(about);
    await tester.pumpAndSettle();

    expect(find.text('KitchenFlow prototype'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    expect(find.text('KitchenFlow prototype'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
