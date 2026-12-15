import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/images/food_image_source.dart';
import 'package:kitchenflow/design/food_image.dart';
import 'package:kitchenflow/design/skeleton_shimmer.dart';
import 'package:kitchenflow/design/prototype_theme.dart';
import 'package:material_ui/material_ui.dart';

import 'image_fixtures.dart';

void main() {
  Widget app(Widget child, {AssetBundle? bundle, bool dark = false}) =>
      ProviderScope(
        child: MaterialApp(
          theme: buildPrototypeTheme(Brightness.light),
          darkTheme: buildPrototypeTheme(Brightness.dark),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: Scaffold(
            body: Center(
              child: bundle == null
                  ? child
                  : DefaultAssetBundle(bundle: bundle, child: child),
            ),
          ),
        ),
      );

  final loaded = find.byWidgetPredicate(
    (widget) => widget is RawImage && widget.image != null,
    description: 'decoded image',
  );

  Future<void> waitFor(WidgetTester tester, Finder target) async {
    for (
      var attempt = 0;
      attempt < 10 && target.evaluate().isEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    }
    expect(target, findsOneWidget);
  }

  setUp(() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  });

  testWidgets('missing source uses themed artwork and decorative semantics', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      await tester.pumpWidget(
        app(const FoodImage(width: 96, height: 72), dark: dark),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.restaurant_outlined), findsOneWidget);
      expect(tester.getSize(find.byType(FoodImage)), const Size(96, 72));
      final surface = tester.widgetList<ColoredBox>(
        find.descendant(
          of: find.byType(FoodImage),
          matching: find.byType(ColoredBox),
        ),
      );
      expect(
        surface.single.color,
        (dark ? BrandColors.dark : BrandColors.light).artworkPanel,
      );
      expect(find.bySemanticsLabel('Image unavailable'), findsNothing);
    }
  });

  testWidgets('grid, list, and cart can use distinct stable footprints', (
    tester,
  ) async {
    const grid = ValueKey('grid');
    const list = ValueKey('list');
    const cart = ValueKey('cart');
    await tester.pumpWidget(
      app(
        const Column(
          children: [
            FoodImage(key: grid, width: 200, aspectRatio: 4 / 3),
            FoodImage(key: list, width: 88, height: 64, fit: BoxFit.contain),
            FoodImage(key: cart, width: 56, height: 56, cornerRadius: 8),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byKey(grid)), const Size(200, 150));
    expect(tester.getSize(find.byKey(list)), const Size(88, 64));
    expect(tester.getSize(find.byKey(cart)), const Size(56, 56));
  });

  testWidgets(
    'loading becomes a labeled decoded image without resizing the box',
    (tester) async {
      final pending = Completer<ByteData>();
      final bundle = _FixtureBundle((_) => pending.future);
      await tester.pumpWidget(
        app(
          const FoodImage(
            width: 80,
            height: 56,
            source: AssetFoodImage('assets/fixture.png'),
            semanticLabel: 'Illustrated bowl',
          ),
          bundle: bundle,
        ),
      );
      expect(find.byType(SkeletonShimmer), findsOneWidget);
      expect(find.byType(ShaderMask), findsOneWidget);
      expect(tester.getSize(find.byType(FoodImage)), const Size(80, 56));
      pending.complete(ByteData.sublistView(bowlPng));
      await waitFor(tester, loaded);
      expect(find.byType(SkeletonShimmer), findsNothing);
      expect(find.bySemanticsLabel('Illustrated bowl'), findsOneWidget);
      expect(tester.getSize(find.byType(FoodImage)), const Size(80, 56));
    },
  );

  testWidgets(
    'broken image can retry and the successful cache entry is reused',
    (tester) async {
      final bundle = _FixtureBundle(
        (load) async => load == 1 ? ByteData(8) : ByteData.sublistView(bowlPng),
      );
      const tile = FoodImage(
        width: 96,
        height: 72,
        source: AssetFoodImage('assets/retry.png'),
      );
      await tester.pumpWidget(app(tile, bundle: bundle));
      final retry = find.byTooltip('Retry image');
      await waitFor(tester, retry);
      expect(tester.getSize(find.byType(FoodImage)), const Size(96, 72));
      await tester.tap(retry);
      await tester.pump();
      await waitFor(tester, loaded);
      expect(bundle.loads, 2);
      await tester.pumpWidget(app(const SizedBox.shrink()));
      await tester.pumpWidget(app(tile, bundle: bundle));
      await waitFor(tester, loaded);
      expect(bundle.loads, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('late results do not reappear after the item source changes', (
    tester,
  ) async {
    final pending = Completer<ByteData>();
    final bundle = _FixtureBundle((_) => pending.future);
    await tester.pumpWidget(
      app(
        const FoodImage(
          width: 80,
          height: 56,
          source: AssetFoodImage('assets/stale.png'),
        ),
        bundle: bundle,
      ),
    );
    expect(find.byType(SkeletonShimmer), findsOneWidget);
    await tester.pumpWidget(
      app(const FoodImage(width: 80, height: 56), bundle: bundle),
    );
    pending.complete(ByteData.sublistView(bowlPng));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    expect(loaded, findsNothing);
    expect(find.byIcon(Icons.restaurant_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion uses a static image skeleton', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final pending = Completer<ByteData>();
    await tester.pumpWidget(
      app(
        const FoodImage(
          width: 80,
          height: 56,
          source: AssetFoodImage('assets/static.png'),
        ),
        bundle: _FixtureBundle((_) => pending.future),
      ),
    );
    expect(find.byType(SkeletonShimmer), findsOneWidget);
    expect(find.byType(ShaderMask), findsNothing);
    expect(tester.getSize(find.byType(FoodImage)), const Size(80, 56));
    pending.complete(ByteData.sublistView(bowlPng));
    await waitFor(tester, loaded);
  });

  testWidgets('production HTTPS image source stays blocked without retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        FoodImage(
          width: 80,
          height: 56,
          source: HttpsFoodImage.parse(
            'https://images.example.test/fixture.png',
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    expect(find.byTooltip('Retry image'), findsNothing);
    expect(find.byType(Image), findsNothing);
  });
}

class _FixtureBundle extends CachingAssetBundle {
  _FixtureBundle(this.respond);

  final Future<ByteData> Function(int load) respond;
  var loads = 0;

  @override
  Future<ByteData> load(String key) => respond(++loads);
}
