import 'package:material_ui/material_ui.dart';

import 'prototype_theme.dart';

/// Paints opaque child shapes as a single themed loading skeleton.
class SkeletonShimmer extends StatelessWidget {
  const SkeletonShimmer({
    super.key,
    this.child = const SizedBox.expand(child: ColoredBox(color: Colors.white)),
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      return ColorFiltered(
        colorFilter: ColorFilter.mode(brand.artworkPanel, BlendMode.srcIn),
        child: child,
      );
    }
    return _ShimmerMotion(
      base: brand.artworkPanel,
      highlight: Color.alphaBlend(
        brand.ink.withValues(alpha: 0.10),
        brand.artworkPanel,
      ),
      child: child,
    );
  }
}

class _ShimmerMotion extends StatefulWidget {
  const _ShimmerMotion({
    required this.base,
    required this.highlight,
    required this.child,
  });

  final Color base;
  final Color highlight;
  final Widget child;

  @override
  State<_ShimmerMotion> createState() => _ShimmerMotionState();
}

class _ShimmerMotionState extends State<_ShimmerMotion>
    with SingleTickerProviderStateMixin {
  late final _position = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _position,
      child: widget.child,
      builder: (_, child) {
        final position = -2 + _position.value * 4;
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment(position - 1, 0),
            end: Alignment(position + 1, 0),
            colors: [widget.base, widget.highlight, widget.base],
          ).createShader(rect),
          child: child,
        );
      },
    ),
  );
}
