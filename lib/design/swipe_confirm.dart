import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'prototype_theme.dart';

class SwipeConfirm extends StatefulWidget {
  const SwipeConfirm({
    super.key,
    required this.label,
    required this.color,
    required this.onConfirmed,
    required this.onAccessibleConfirm,
    this.enabled = true,
    this.showAlternative = true,
  });

  final String label;
  final Color color;
  final Future<void> Function() onConfirmed;
  final Future<void> Function() onAccessibleConfirm;
  final bool enabled;
  final bool showAlternative;

  @override
  State<SwipeConfirm> createState() => _SwipeConfirmState();
}

class _SwipeConfirmState extends State<SwipeConfirm> {
  double _progress = 0;
  bool _dragging = false;
  bool _busy = false;
  bool get _enabled => widget.enabled && !_busy;

  @override
  void didUpdateWidget(SwipeConfirm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _progress = 0;
      _dragging = false;
    }
  }

  Future<void> _confirm({bool accessible = false}) async {
    if (!_enabled) return;
    setState(() {
      _busy = true;
      _dragging = false;
    });
    try {
      await (accessible ? widget.onAccessibleConfirm() : widget.onConfirmed());
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = 0;
        });
      }
    }
  }

  void _reset() => setState(() {
    _progress = 0;
    _dragging = false;
  });

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    final direction = Directionality.of(context);
    final style = Theme.of(context).textTheme.titleMedium!
        .copyWith(fontSize: 17, fontWeight: FontWeight.w600);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final text = TextPainter(
              text: TextSpan(text: widget.label, style: style),
              textDirection: direction,
              textScaler: MediaQuery.textScalerOf(context),
            )..layout(maxWidth: math.max(1, constraints.maxWidth - 100));
            final height = math.max(76.0, text.height + 28);
            text.dispose();
            const handleWidth = 62.0;
            final travel = math.max(
              1.0,
              constraints.maxWidth - handleWidth - 12,
            );
            final duration =
                _dragging || MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220);
            return Semantics(
              label: widget.label,
              hint:
                  'Drag the arrow to the end, or use Confirm without swiping.',
              enabled: _enabled,
              onTap: _enabled ? () => _confirm(accessible: true) : null,
              child: AnimatedOpacity(
                opacity: _enabled ? 1 : 0.55,
                duration: duration,
                child: Container(
                  height: height,
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: 0.10),
                    border: Border.all(
                      color: widget.color.withValues(alpha: 0.6),
                    ),
                    borderRadius: BorderRadius.circular(
                      LayoutTokens.fieldRadius,
                    ),
                  ),
                  child: Stack(
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: 82,
                          end: 12,
                        ),
                        child: Center(
                          child: Text(
                            widget.label,
                            style: style,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      AnimatedPositionedDirectional(
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        start: 6 + travel * _progress,
                        top: 6,
                        bottom: 6,
                        width: handleWidth,
                        child: GestureDetector(
                          key: const ValueKey('swipe-handle'),
                          behavior: HitTestBehavior.opaque,
                          onHorizontalDragStart: !_enabled
                              ? null
                              : (_) => setState(() => _dragging = true),
                          onHorizontalDragUpdate: !_enabled
                              ? null
                              : (details) {
                                  final delta =
                                      details.delta.dx *
                                      (direction == TextDirection.rtl ? -1 : 1);
                                  setState(
                                    () =>
                                        _progress = (_progress + delta / travel)
                                            .clamp(0, 1),
                                  );
                                },
                          onHorizontalDragCancel: _reset,
                          onHorizontalDragEnd: !_enabled
                              ? null
                              : (_) {
                                  if (_progress >= 0.85) {
                                    _confirm();
                                  } else {
                                    _reset();
                                  }
                                },
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: widget.color,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              direction == TextDirection.rtl
                                  ? Icons.keyboard_double_arrow_left
                                  : Icons.keyboard_double_arrow_right,
                              color:
                                  ThemeData.estimateBrightnessForColor(
                                        widget.color,
                                      ) ==
                                      Brightness.dark
                                  ? Colors.white
                                  : brand.background,
                              size: 32,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        if (widget.showAlternative)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: _enabled ? () => _confirm(accessible: true) : null,
              child: const Text('Confirm without swiping'),
            ),
          ),
      ],
    );
  }
}
