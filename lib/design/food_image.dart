import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/images/food_image_resolver.dart';
import '../core/images/food_image_source.dart';
import '../core/images/public_image_downloads.dart';
import 'prototype_theme.dart';
import 'skeleton_shimmer.dart';

class FoodImage extends ConsumerStatefulWidget {
  const FoodImage({
    super.key,
    this.source = const NoFoodImage(),
    this.width,
    this.height,
    this.aspectRatio = 4 / 3,
    this.cornerRadius = LayoutTokens.fieldRadius,
    this.fit = BoxFit.cover,
    this.semanticLabel,
    this.loading = false,
  }) : assert(aspectRatio > 0);

  final FoodImageSource source;
  final double? width;
  final double? height;
  final double aspectRatio;
  final double cornerRadius;
  final BoxFit fit;

  /// Leave unset when the adjacent item name already describes the image.
  final String? semanticLabel;
  final bool loading;

  @override
  ConsumerState<FoodImage> createState() => _FoodImageState();
}

class _FoodImageState extends ConsumerState<FoodImage> {
  var _attempt = 0;
  var _retrying = false;
  ImageProvider<Object>? _memoryKey;

  @override
  void dispose() {
    unawaited(_memoryKey?.evict());
    super.dispose();
  }

  Future<void> _retry(ImageProvider<Object> image) async {
    if (_retrying) return;
    _retrying = true;
    final source = widget.source;
    try {
      await image.evict();
      if (mounted && identical(widget.source, source)) {
        setState(() => _attempt++);
      }
    } finally {
      _retrying = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final contents = ClipRRect(
      borderRadius: BorderRadius.circular(widget.cornerRadius),
      child: LayoutBuilder(builder: _buildImage),
    );
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: widget.height == null
          ? AspectRatio(aspectRatio: widget.aspectRatio, child: contents)
          : contents,
    );
  }

  Widget _buildImage(BuildContext context, BoxConstraints constraints) {
    final source = widget.source;
    if (source is! MemoryFoodImage && _memoryKey != null) {
      unawaited(_memoryKey?.evict());
      _memoryKey = null;
    }
    if (widget.loading) {
      return ColoredBox(
        color: BrandColors.of(context).artworkPanel,
        child: const SkeletonShimmer(),
      );
    }
    if (source is NoFoodImage) {
      return _ImageSurface(
        icon: Icons.restaurant_outlined,
        label: widget.semanticLabel == null ? null : 'Image unavailable',
      );
    }
    final provider = resolveFoodImage(
      source,
      bundle: DefaultAssetBundle.of(context),
      downloads: source is HttpsFoodImage
          ? ref.watch(publicImageDownloadsProvider)
          : null,
    );
    if (provider == null) {
      return _ImageSurface(
        icon: Icons.broken_image_outlined,
        label: widget.semanticLabel == null ? null : 'Image unavailable',
      );
    }
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final cacheWidth = _pixels(constraints.maxWidth, pixelRatio);
    final cacheHeight = _pixels(constraints.maxHeight, pixelRatio);
    final resized = cacheWidth == null && cacheHeight == null
        ? provider
        : ResizeImage(
            provider,
            width: cacheWidth,
            height: cacheHeight,
            policy: ResizeImagePolicy.fit,
          );
    if (source is MemoryFoodImage && _memoryKey != resized) {
      unawaited(_memoryKey?.evict());
      _memoryKey = resized;
    }
    return Image(
      key: ValueKey((resized, _attempt)),
      image: resized,
      fit: widget.fit,
      semanticLabel: widget.semanticLabel,
      excludeFromSemantics: widget.semanticLabel == null,
      frameBuilder: (_, child, frame, synchronous) {
        if (frame != null || synchronous) return child;
        return Semantics(
          label: widget.semanticLabel == null ? null : 'Loading image',
          child: const SkeletonShimmer(),
        );
      },
      errorBuilder: (_, _, _) => _ImageSurface(
        icon: Icons.broken_image_outlined,
        label: widget.semanticLabel == null ? null : 'Image unavailable',
        retry:
            constraints.maxWidth >= LayoutTokens.touchTarget &&
                constraints.maxHeight >= LayoutTokens.touchTarget
            ? () => _retry(resized)
            : null,
      ),
    );
  }
}

int? _pixels(double extent, double ratio) =>
    extent.isFinite && extent > 0 ? (extent * ratio).ceil() : null;

class _ImageSurface extends StatelessWidget {
  const _ImageSurface({required this.icon, this.label, this.retry});

  final IconData icon;
  final String? label;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    return ColoredBox(
      color: brand.artworkPanel,
      child: Center(
        child: Semantics(
          label: label,
          child: retry == null
              ? ExcludeSemantics(child: Icon(icon, color: brand.mutedInk))
              : IconButton(
                  onPressed: retry,
                  tooltip: 'Retry image',
                  constraints: const BoxConstraints.tightFor(
                    width: LayoutTokens.touchTarget,
                    height: LayoutTokens.touchTarget,
                  ),
                  icon: Icon(Icons.refresh, color: brand.accent),
                ),
        ),
      ),
    );
  }
}
