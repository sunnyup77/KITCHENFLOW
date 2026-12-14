import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/logging/app_diagnostics.dart';
import '../design/kitchenflow_pulse.dart';
import '../design/prototype_theme.dart';
import 'startup_mark.dart';

class StartupTransition extends StatefulWidget {
  const StartupTransition({
    super.key,
    required this.verifying,
    required this.message,
    required this.child,
    this.firstFramePresented,
  });

  final bool verifying;
  final String message;
  final Widget child;
  final Future<void>? firstFramePresented;

  @override
  State<StartupTransition> createState() => _StartupTransitionState();
}

class _StartupTransitionState extends State<StartupTransition>
    with TickerProviderStateMixin {
  static const _logoHandoff = Duration(milliseconds: 300);
  static const _entranceDuration = Duration(milliseconds: 450);
  static const _presentationDuration = Duration(seconds: 2);
  static const _staticDuration = Duration(milliseconds: 750);
  static const _handoffDuration = Duration(milliseconds: 250);

  late final _entrance = AnimationController(
    vsync: this,
    duration: _entranceDuration,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _exit = AnimationController(
    vsync: this,
    duration: _handoffDuration,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _motion = Listenable.merge([_entrance, _exit]);
  Timer? _entranceDelay;
  Timer? _presentationTimer;
  Stopwatch? _measurement;
  bool _presented = false;
  bool _presentationComplete = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _entrance.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _reportTiming('welcome_fully_visible');
        _updateHandoff();
      }
    });
    _exit.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _reportTiming('destination_visible');
        _measurement?.stop();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final firstFrame = widget.firstFramePresented;
      if (firstFrame != null) await firstFrame;
      if (!mounted) return;
      _presented = true;
      if (captureStartupTimings) {
        _measurement = Stopwatch()..start();
        _reportTiming('presentation_started');
      }
      // The route and session are prepared in parallel with this visual hold.
      _presentationTimer = Timer(
        _reduceMotion ? _staticDuration : _presentationDuration,
        () {
          _presentationComplete = true;
          _reportTiming('presentation_hold_complete');
          _updateHandoff();
        },
      );
      if (_reduceMotion) {
        _entrance.value = 1;
      } else {
        _entranceDelay = Timer(_logoHandoff, () {
          WidgetsBinding.instance.scheduleFrameCallback((_) {
            if (mounted && !_reduceMotion) _entrance.forward();
          });
        });
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_presented && _reduceMotion) _entrance.value = 1;
    _updateHandoff();
  }

  @override
  void didUpdateWidget(StartupTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.verifying != widget.verifying) _updateHandoff();
  }

  void _updateHandoff() {
    if (!_presentationComplete || !_entrance.isCompleted) return;
    if (_reduceMotion) {
      _exit.value = widget.verifying ? 0 : 1;
    } else if (widget.verifying && _exit.status != AnimationStatus.reverse) {
      _exit.reverse();
    } else if (!widget.verifying && !_exit.isAnimating && !_exit.isCompleted) {
      if (_exit.isDismissed) _reportTiming('destination_transition_started');
      _exit.forward();
    }
  }

  void _reportTiming(String event) {
    final measurement = _measurement;
    if (measurement != null && measurement.isRunning) {
      reportStartupTiming(event, measurement);
    }
  }

  @override
  void dispose() {
    _entranceDelay?.cancel();
    _presentationTimer?.cancel();
    _entrance.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _motion,
    child: widget.child,
    builder: (context, child) {
      final covered = !_exit.isCompleted || widget.verifying;
      return Stack(
        fit: StackFit.expand,
        children: [
          ExcludeFocus(
            excluding: covered,
            child: IgnorePointer(
              ignoring: covered,
              child: ExcludeSemantics(excluding: covered, child: child!),
            ),
          ),
          if (covered)
            Opacity(
              opacity: 1 - Curves.easeInOut.transform(_exit.value),
              child: IgnorePointer(
                child: _StartupSurface(
                  entrance: _reduceMotion
                      ? 1
                      : Curves.easeOutCubic.transform(_entrance.value),
                  message: widget.verifying ? widget.message : null,
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _StartupSurface extends StatelessWidget {
  const _StartupSurface({required this.entrance, required this.message});

  final double entrance;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Material(
        color: colors.surface,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final markSize = (constraints.maxHeight / 3)
                .clamp(0.0, StartupMark.size)
                .toDouble();
            return Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size.square(markSize),
                  painter: StartupMark(colors.onSurface),
                ),
                Positioned(
                  top:
                      constraints.maxHeight / 2 +
                      markSize / 2 +
                      LayoutTokens.small,
                  bottom: MediaQuery.paddingOf(context).bottom,
                  left: LayoutTokens.large,
                  right: LayoutTokens.large,
                  child: SingleChildScrollView(
                    child: Transform.translate(
                      offset: Offset(0, 6 * (1 - entrance)),
                      child: Opacity(
                        opacity: entrance,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'WELCOME TO',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelSmall?.copyWith(
                                letterSpacing: 2.4,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: LayoutTokens.tight),
                            Text.rich(
                              TextSpan(
                                text: 'Kitchen',
                                children: [
                                  TextSpan(
                                    text: 'Flow',
                                    style: TextStyle(color: colors.primary),
                                  ),
                                ],
                              ),
                              style: theme.textTheme.headlineMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: LayoutTokens.tight),
                            Text(
                              'Smart Orders. Smooth Kitchens.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            if (message case final message?) ...[
                              const SizedBox(height: LayoutTokens.large),
                              KitchenFlowPulse(message: message),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
