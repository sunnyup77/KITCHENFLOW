import 'package:material_ui/material_ui.dart';

import 'prototype_theme.dart';

class SegmentOption<T> {
  const SegmentOption({
    required this.value,
    required this.label,
    required this.icon,
  });

  final T value;
  final String label;
  final Widget icon;
}

class SlidingSegmentedControl<T> extends StatelessWidget {
  const SlidingSegmentedControl({
    super.key,
    required this.first,
    required this.second,
    required this.value,
    required this.onChanged,
    this.hasError = false,
  });

  final SegmentOption<T> first;
  final SegmentOption<T> second;
  final T? value;
  final ValueChanged<T> onChanged;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final brand = BrandColors.of(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final trackRadius = BorderRadius.circular(LayoutTokens.fieldRadius);
    final indicatorRadius = BorderRadius.circular(LayoutTokens.fieldRadius - 4);

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: trackRadius,
        side: BorderSide(color: hasError ? colors.error : brand.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: value == null ? 0 : 1,
                  duration: duration,
                  child: AnimatedAlign(
                    alignment: value == second.value
                        ? AlignmentDirectional.centerEnd
                        : AlignmentDirectional.centerStart,
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    child: FractionallySizedBox(
                      widthFactor: 0.5,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.12),
                          borderRadius: indicatorRadius,
                          border: Border.all(
                            color: colors.primary.withValues(alpha: 0.48),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final option in [first, second])
                    Expanded(
                      child: _SegmentButton<T>(
                        option: option,
                        selected: option.value == value,
                        borderRadius: indicatorRadius,
                        onPressed: () => onChanged(option.value),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentButton<T> extends StatelessWidget {
  const _SegmentButton({
    required this.option,
    required this.selected,
    required this.borderRadius,
    required this.onPressed,
  });

  final SegmentOption<T> option;
  final bool selected;
  final BorderRadius borderRadius;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;

    return Semantics(
      label: option.label,
      checked: selected,
      inMutuallyExclusiveGroup: true,
      onTap: onPressed,
      child: InkWell(
        excludeFromSemantics: true,
        borderRadius: borderRadius,
        onTap: onPressed,
        child: ExcludeSemantics(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: LayoutTokens.touchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    IconTheme.merge(
                      data: IconThemeData(size: 19, color: foreground),
                      child: option.icon,
                    ),
                    Text(
                      option.label,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: foreground,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
