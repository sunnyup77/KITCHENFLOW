import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'prototype_theme.dart';

class CartQuantityControl extends StatelessWidget {
  const CartQuantityControl({
    super.key,
    required this.quantity,
    required this.itemName,
    required this.onChanged,
    this.enabled = true,
  });

  final int quantity;
  final String itemName;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = BrandColors.of(context);
    final numberStyle = theme.textTheme.labelLarge!;
    final measurement = TextPainter(
      text: TextSpan(text: '99', style: numberStyle),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
    )..layout();
    final width =
        120 +
        math.max(0.0, MediaQuery.textScalerOf(context).scale(14) - 14) * 2;
    final height = math.max(48.0, measurement.height + 16);
    measurement.dispose();
    return SizedBox(
      width: width,
      height: height,
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOutCubic,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.center,
          children: [
            for (final child in previous)
              ExcludeSemantics(child: IgnorePointer(child: child)),
            ?current,
          ],
        ),
        child: quantity == 0
            ? SizedBox.expand(
                key: const ValueKey('add'),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    backgroundColor: brand.card,
                    side: BorderSide(color: brand.accent),
                  ),
                  onPressed: enabled ? () => onChanged(1) : null,
                  child: Tooltip(
                    message: 'Add $itemName',
                    child: Semantics(
                      label: 'Add $itemName',
                      excludeSemantics: true,
                      child: const Text('+ ADD'),
                    ),
                  ),
                ),
              )
            : DecoratedBox(
                key: const ValueKey('quantity'),
                decoration: BoxDecoration(
                  color: brand.artworkPanel,
                  border: Border.all(color: brand.border),
                  borderRadius: BorderRadius.circular(LayoutTokens.fieldRadius),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 48,
                      height: height,
                      child: IconButton(
                        tooltip: 'Decrease $itemName quantity',
                        onPressed: enabled
                            ? () => onChanged(quantity - 1)
                            : null,
                        icon: const Icon(Icons.remove, size: 20),
                      ),
                    ),
                    Expanded(
                      child: Semantics(
                        label: '$itemName quantity',
                        value: '$quantity',
                        liveRegion: true,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$quantity',
                            textAlign: TextAlign.center,
                            style: numberStyle,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      height: height,
                      child: IconButton(
                        tooltip: 'Add $itemName',
                        onPressed: enabled && quantity < 99
                            ? () => onChanged(quantity + 1)
                            : null,
                        icon: const Icon(Icons.add, size: 20),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
