import 'package:material_ui/material_ui.dart';

import 'prototype_theme.dart';

class BrandPanel extends StatelessWidget {
  const BrandPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);

    return AspectRatio(
      aspectRatio: 1.05,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: brand.artworkPanel,
          border: Border.all(color: brand.border),
          borderRadius: BorderRadius.circular(LayoutTokens.panelRadius),
        ),
        child: Center(
          child: FractionallySizedBox(
            widthFactor: 0.79,
            child: AspectRatio(
              aspectRatio: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(LayoutTokens.cardRadius),
                child: const FittedBox(
                  child: SizedBox.square(
                    dimension: 560,
                    child: _ApprovedMark(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ApprovedMark extends StatelessWidget {
  const _ApprovedMark();

  @override
  Widget build(BuildContext context) {
    // Frame the mark from the approved 2048 × 1536 presentation artwork.
    return Stack(
      children: [
        Positioned(
          left: -744,
          top: -258,
          width: 2048,
          height: 1536,
          child: Image.asset(
            'assets/branding/logo-reference.png',
            fit: BoxFit.fill,
            excludeFromSemantics: true,
          ),
        ),
      ],
    );
  }
}
