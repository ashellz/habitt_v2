import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/providers/timer_provider.dart';
import 'package:habitt/util/habit_progress.dart';
import 'package:habitt/util/hold_complete_tip.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/default/checkmark.dart';
import 'package:habitt/widgets/default/confetti_burst.dart';
import 'package:habitt/widgets/dialogs/log_progress_dialog.dart';
import 'package:habitt/widgets/dialogs/timer_dialog.dart';
import 'package:habitt/widgets/goal_check_in/lighter_day_badge.dart';
import 'package:provider/provider.dart';

class NewHabitProgress extends StatefulWidget {
  const NewHabitProgress({
    super.key,
    required this.habit,
    this.color,
    this.extraTapArea = true,
    this.secondaryCheckmarks = false,
    this.isDemo = false,
    this.onDemoChanged,
  });

  final Habit habit;
  final Color? color;
  final bool extraTapArea;
  final bool secondaryCheckmarks;
  final bool isDemo;

  /// Makes a demo habit respond like a real one: taps change [habit] in
  /// memory and report it here. A demo without it ignores taps.
  final VoidCallback? onDemoChanged;

  @override
  State<NewHabitProgress> createState() => _NewHabitProgressState();
}

class _NewHabitProgressState extends State<NewHabitProgress> {
  double getProgressValue({int? liveDurationSeconds}) => habitProgressValue(
    widget.habit,
    liveDurationSeconds: liveDurationSeconds,
  );

  double _scale = 1.0;

  final _checkmarkKey = GlobalKey();
  late bool _lastCompleted;
  // set when the user taps/holds to complete, so completions from elsewhere
  // (Health sync, notification actions) don't pop confetti
  bool _confettiArmed = false;

  @override
  void initState() {
    super.initState();
    _lastCompleted = widget.habit.completed;
  }

  void _burstConfetti() {
    final box = _checkmarkKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return;
    final cp = context.read<ColorProvider>();
    ConfettiBurst.show(
      context,
      origin: box.localToGlobal(box.size.center(Offset.zero)),
      colors: [
        widget.color ?? cp.main,
        cp.orange300,
        cp.mid,
        const Color(0xFF4FC3F7),
        const Color(0xFFF06292),
      ],
    );
  }

  void _trackCompletion() {
    final completed = widget.habit.completed;
    if (completed == _lastCompleted) return;
    _lastCompleted = completed;
    if (completed && _confettiArmed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _burstConfetti();
      });
    }
    _confettiArmed = false;
  }

  // ─── Demo ─────────────────────────────────────────────

  Future<void> _logDemoProgress() async {
    final habit = widget.habit;
    final wasCompleted = habit.completed;
    await showDialogSheet(
      context: context,
      builder:
          (_) => LogProgressDialog(
            progressType:
                habit.tracksAmount
                    ? ProgressType.amount
                    : ProgressType.duration,
            habit: habit,
            onDemoSave: (value) {
              habit.tracksAmount
                  ? habit.updateHabitAmountCompleted(value)
                  : habit.updateHabitDurationCompleted(value);
              widget.onDemoChanged!();
            },
          ),
    );
    if (mounted && !wasCompleted && habit.completed) _burstConfetti();
  }

  Future<void> _toggleDemo() async {
    _confettiArmed = !widget.habit.completed;
    await widget.habit.completeHabit();
    widget.onDemoChanged!();
  }

  @override
  Widget build(BuildContext context) {
    final habitProvider = context.watch<HabitProvider>();
    _trackCompletion();
    final stateProvider = context.read<StateProvider>();

    // rebuild progress every second
    final liveDurationSeconds = context.select<TimerProvider, int?>(
      (t) => t.liveProgressFor(widget.habit.id),
    );

    final progress = getProgressValue(liveDurationSeconds: liveDurationSeconds);
    final cp = context.watch<ColorProvider>();

    // the timer provider marks the habit completed itself once the target is
    // reached, so habit.completed is all this needs to look at
    final showPie = progress > 0 && progress < 1;
    // completed with a lighter goal for the day: a dashed check
    final lighterDay = widget.habit.completed && widget.habit.hasDayGoal;

    final inert = widget.isDemo && widget.onDemoChanged == null;

    return GestureDetector(
      onTap:
          inert
              ? null
              : () {
                setState(() {
                  _scale = 0.9;
                });
                Future.delayed(const Duration(milliseconds: 150), () {
                  setState(() {
                    _scale = 1.0;
                  });
                });

                if (widget.isDemo) {
                  widget.habit.hasTrackingType
                      ? _logDemoProgress()
                      : _toggleDemo();
                } else if (!widget.habit.hasTrackingType) {
                  _confettiArmed = !widget.habit.completed;
                  habitProvider.completeHabit(
                    widget.habit.id,
                    context,
                    stateProvider,
                  );
                } else {
                  final selected = habitProvider.selectedDate;
                  final now = DateTime.now();
                  final isToday =
                      selected == null ||
                      (selected.year == now.year &&
                          selected.month == now.month &&
                          selected.day == now.day);
                  final wasCompleted = widget.habit.completed;
                  showDialogSheet(
                    context: context,
                    builder: (context) {
                      if (widget.habit.tracksAmount) {
                        return LogProgressDialog(
                          progressType: ProgressType.amount,
                          habit: widget.habit,
                        );
                      } else if (widget.habit.tracksTimeOfDay) {
                        return LogProgressDialog(
                          progressType: ProgressType.timeOfDay,
                          habit: widget.habit,
                        );
                      } else if (isToday && widget.habit.supportsTimer) {
                        return TimerDialog(habit: widget.habit);
                      } else {
                        return LogProgressDialog(
                          progressType: ProgressType.duration,
                          habit: widget.habit,
                        );
                      }
                    },
                  ).then((_) {
                    if (!mounted) return;
                    // completed inside the dialog: pop once it's out of the way
                    if (!wasCompleted && widget.habit.completed) {
                      _burstConfetti();
                    }
                    if (mounted) HoldCompleteTip.showIfNeeded(context);
                  });
                }
              },
      onTapDown:
          inert
              ? null
              : (context) {
                HapticFeedback.selectionClick();
                setState(() {
                  _scale = 0.9;
                });
              },
      onTapCancel:
          inert
              ? null
              : () {
                setState(() {
                  _scale = 1.0;
                });
              },
      onTapUp:
          inert
              ? null
              : (context) {
                HapticFeedback.selectionClick();
                setState(() {
                  _scale = 1.0;
                });
              },
      onLongPress:
          inert
              ? null
              : () {
                if (widget.isDemo) {
                  _toggleDemo();
                  return;
                }
                _confettiArmed = !widget.habit.completed;
                habitProvider.completeHabit(
                  widget.habit.id,
                  context,
                  stateProvider,
                );
              },
      child: Container(
        color: Colors.transparent,
        width: 24 + (widget.extraTapArea ? 32 : 0),
        height: 42,
        child: Center(
          child: AnimatedScale(
            scale: _scale,
            duration: const Duration(milliseconds: 150),
            child: SizedBox(
              key: _checkmarkKey,
              width: 24,
              height: 24,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, animation) {
                  return ScaleTransition(scale: animation, child: child);
                },
                child: KeyedSubtree(
                  key: ValueKey('$showPie-$lighterDay'),
                  child:
                      showPie
                          ? TweenAnimationBuilder<double>(
                            key: const ValueKey('partial-progress'),
                            tween: Tween<double>(end: progress),
                            duration: const Duration(milliseconds: 1250),
                            curve: Curves.easeInOut,
                            builder: (context, animatedProgress, child) {
                              return _CircularProgressPie(
                                progress: animatedProgress,
                                color: widget.color ?? cp.main,
                              );
                            },
                          )
                          : lighterDay
                          ? LighterDayBadge(color: widget.color ?? cp.main)
                          : Checkmark(
                            value: widget.habit.completed,
                            secondaryCheckmarks: widget.secondaryCheckmarks,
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

class _CircularProgressPie extends StatelessWidget {
  const _CircularProgressPie({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      height: 24,
      child: CustomPaint(
        painter: _CircularProgressPiePainter(
          progress: progress.clamp(0.0, 1.0),
          color: color,
        ),
      ),
    );
  }
}

class _CircularProgressPiePainter extends CustomPainter {
  const _CircularProgressPiePainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final backgroundPaint =
        Paint()
          ..style = PaintingStyle.fill
          ..color = Colors.transparent;

    canvas.drawCircle(center, radius, backgroundPaint);

    final progressPaint =
        Paint()
          ..style = PaintingStyle.fill
          ..color = color;

    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress,
      true,
      progressPaint,
    );

    final borderPaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withValues(alpha: 0.2);

    canvas.drawCircle(center, radius - 1, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _CircularProgressPiePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
