import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class KitchenFlowPulse extends StatefulWidget {
  const KitchenFlowPulse({
    super.key,
    required this.message,
    this.compact = false,
  });

  final String message;
  final bool compact;

  @override
  State<KitchenFlowPulse> createState() => _KitchenFlowPulseState();
}

class _KitchenFlowPulseState extends State<KitchenFlowPulse>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.stop();
    } else if (!_animation.isAnimating) {
      _animation.repeat();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final compact = widget.compact;
    final height = compact ? 15.0 : 28.0;
    final bars = AnimatedBuilder(
      animation: _animation,
      builder: (context, _) => SizedBox(
        height: height,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var index = 0; index < 5; index++)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 1 : 2),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: SizedBox(
                    width: compact ? 3 : 4,
                    height:
                        height *
                        (reducedMotion
                            ? 1 - (index - 2).abs() * 0.22
                            : 0.7 +
                                  0.3 *
                                      math.sin(
                                        2 *
                                            math.pi *
                                            (_animation.value - index * 0.14),
                                      )),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    final label = Text(widget.message, textAlign: TextAlign.center);
    return Semantics(
      liveRegion: true,
      label: widget.message,
      child: ExcludeSemantics(
        child: compact
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  bars,
                  const SizedBox(width: 8),
                  Flexible(child: label),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [bars, const SizedBox(height: 12), label],
              ),
      ),
    );
  }
}
