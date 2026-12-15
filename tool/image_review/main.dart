import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kitchenflow/app/theme_mode_provider.dart';
import 'package:kitchenflow/core/images/food_image_source.dart';
import 'package:kitchenflow/design/food_image.dart';
import 'package:kitchenflow/design/prototype_components.dart';
import 'package:kitchenflow/design/prototype_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/images/image_fixtures.dart';

void main() => runApp(const ProviderScope(child: _ReviewApp()));

const _loaded = AssetFoodImage('assets/review/loaded.png');
const _pending = AssetFoodImage('assets/review/pending.png');
const _retry = AssetFoodImage('assets/review/retry.png');
const _broken = AssetFoodImage('assets/review/broken.png');
const _cover = MenuItemImages(menuItemId: 1, cover: _loaded);

class _ReviewApp extends ConsumerStatefulWidget {
  const _ReviewApp();

  @override
  ConsumerState<_ReviewApp> createState() => _ReviewAppState();
}

class _ReviewAppState extends ConsumerState<_ReviewApp> {
  final _bundle = _ReviewBundle();

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'KitchenFlow Image Review',
    theme: buildPrototypeTheme(Brightness.light),
    darkTheme: buildPrototypeTheme(Brightness.dark),
    themeMode: ref.watch(themeModeProvider),
    home: DefaultAssetBundle(
      bundle: _bundle,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Food image review'),
          actions: [
            PrototypeThemeToggle(
              onPressed: ref.read(themeModeProvider.notifier).toggle,
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: LayoutBuilder(
                builder: (_, viewport) => CustomScrollView(
                  slivers: [
                    const SliverToBoxAdapter(child: _Heading('Menu grid')),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: LayoutTokens.medium,
                      ),
                      sliver: SliverGrid.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: viewport.maxWidth >= 700 ? 4 : 2,
                          mainAxisSpacing: LayoutTokens.small,
                          crossAxisSpacing: LayoutTokens.small,
                          childAspectRatio: 1.1,
                        ),
                        itemCount: 4,
                        itemBuilder: (_, index) => switch (index) {
                          0 => const _GridCard('No image'),
                          1 => const _GridCard(
                            'Loading skeleton',
                            source: _pending,
                          ),
                          2 => const _GridCard('Loaded', source: _loaded),
                          _ => const _GridCard('Retry preview', source: _retry),
                        },
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Center(
                        child: TextButton(
                          onPressed: _bundle.finishLoading,
                          child: const Text('Finish loading preview'),
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(child: _Heading('Menu list')),
                    SliverList.builder(
                      itemCount: 2,
                      itemBuilder: (_, index) => index == 0
                          ? _SampleRow(
                              'Sample bowl',
                              _cover.thumbnailOrCover,
                              width: 88,
                              height: 64,
                            )
                          : const _SampleRow(
                              'Broken image',
                              _broken,
                              width: 88,
                              height: 64,
                            ),
                    ),
                    const SliverToBoxAdapter(child: _Heading('Cart thumbnail')),
                    SliverToBoxAdapter(
                      child: _SampleRow(
                        'Sample bowl · 1 item',
                        _cover.thumbnailOrCover,
                        width: 56,
                        height: 56,
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: LayoutTokens.large),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      LayoutTokens.medium,
      LayoutTokens.medium,
      LayoutTokens.medium,
      LayoutTokens.tight,
    ),
    child: Semantics(
      header: true,
      child: Text(label, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}

class _GridCard extends StatelessWidget {
  const _GridCard(this.label, {this.source = const NoFoodImage()});

  final String label;
  final FoodImageSource source;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    return Material(
      color: brand.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LayoutTokens.fieldRadius),
        side: BorderSide(color: brand.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(LayoutTokens.tight),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: FoodImage(source: source)),
            const SizedBox(height: LayoutTokens.tight),
            Text(label, style: Theme.of(context).textTheme.titleSmall),
          ],
        ),
      ),
    );
  }
}

class _SampleRow extends StatelessWidget {
  const _SampleRow(
    this.label,
    this.source, {
    required this.width,
    required this.height,
  });

  final String label;
  final FoodImageSource source;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: LayoutTokens.medium,
      vertical: 4,
    ),
    child: ListTile(
      tileColor: BrandColors.of(context).card,
      contentPadding: const EdgeInsets.all(LayoutTokens.tight),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LayoutTokens.fieldRadius),
      ),
      title: Row(
        children: [
          FoodImage(source: source, width: width, height: height),
          const SizedBox(width: LayoutTokens.medium),
          Expanded(child: Text(label)),
        ],
      ),
    ),
  );
}

class _ReviewBundle extends CachingAssetBundle {
  final _hold = Completer<ByteData>();
  var _failedOnce = false;

  void finishLoading() {
    if (!_hold.isCompleted) _hold.complete(ByteData.sublistView(bowlPng));
  }

  @override
  Future<ByteData> load(String key) async {
    if (key == _pending.path) return _hold.future;
    if (key == _retry.path && !_failedOnce) {
      _failedOnce = true;
      return ByteData(8);
    }
    if (key == _broken.path) return ByteData(8);
    if (key == _loaded.path || key == _retry.path) {
      return ByteData.sublistView(bowlPng);
    }
    return rootBundle.load(key);
  }
}
