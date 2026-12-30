import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/services/goal_suggestions.dart';
import 'package:provider/provider.dart';

/// What was logged on the days behind a goal suggestion, against the goal now
/// (dashed) and the suggested one (solid). Answering moves one line onto the
/// other until a single solid one is left: applying raises or lowers the
/// current goal to the suggested one, which gets an [appliedLabel]; keeping
/// brings the suggested line back to the current goal. The days are coloured
/// against the goal as it moves, and Undo plays it backwards. A light tap
/// starts the change and a firmer one lands where the lines meet, Undo gets a
/// selection click.
class GoalDaysChart extends StatefulWidget {
  const GoalDaysChart({
    super.key,
    required this.values,
    required this.current,
    required this.suggested,
    required this.currentText,
    required this.suggestedText,
    required this.appliedLabel,
    required this.changeColor,
    required this.status,
    required this.semanticLabel,
  });

  /// Oldest first.
  final List<int> values;
  final int current;
  final int suggested;
  final String currentText;
  final String suggestedText;
  final String appliedLabel;

  /// Fixed colours, not the theme accent: green up, orange down.
  final Color changeColor;
  final GoalCardStatus status;
  final String semanticLabel;

  static const Duration duration = Duration(milliseconds: 550);

  /// The part of [duration] the line takes to reach the other one; the rest is
  /// the pop where they merge.
  static const double travel = .72;
  static const double height = 104;

  /// Room for the values at the end of the lines.
  static const double labelWidth = 66;

  @override
  State<GoalDaysChart> createState() => _GoalDaysChartState();
}

class _GoalDaysChartState extends State<GoalDaysChart> {
  Timer? _popHaptic;

  /// Which way the last answer went, so Undo can play that one backwards.
  late bool _kept = widget.status == GoalCardStatus.skipped;

  @override
  void didUpdateWidget(GoalDaysChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status == widget.status) return;
    _popHaptic?.cancel();
    if (widget.status == GoalCardStatus.open) {
      HapticFeedback.selectionClick();
    } else {
      _kept = widget.status == GoalCardStatus.skipped;
      HapticFeedback.lightImpact();
      _popHaptic = Timer(
        GoalDaysChart.duration * GoalDaysChart.travel,
        HapticFeedback.mediumImpact,
      );
    }
  }

  @override
  void dispose() {
    _popHaptic?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    const height = GoalDaysChart.height;
    const labelHeight = 20.0;
    final high = math.max(widget.current, widget.suggested);
    // one huge day must not flatten all the others
    final top = math.max(
      high * 1.15,
      math.min(widget.values.fold(0, math.max), high * 1.6),
    );
    double y(int goal) => height * (1 - goal / top);

    final newLine = y(widget.suggested), oldLine = y(widget.current);
    final lower = widget.suggested < widget.current;
    // the two values never touch, however close the goals are
    final newTop = (newLine - labelHeight / 2).clamp(
      lower ? labelHeight : 0.0,
      height - labelHeight * (lower ? 2 : 1),
    );
    final oldTop =
        lower
            ? math.max(0.0, math.min(oldLine - labelHeight / 2, newTop - 20))
            : math.min(
              height - labelHeight,
              math.max(oldLine - labelHeight / 2, newTop + 20),
            );
    final grey = cp.isDark ? cp.lightGreyText : cp.greyText;

    Widget value(String text, Color color) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          color: color,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
    );

    return Semantics(
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: widget.status == GoalCardStatus.open ? 0 : 1),
          duration:
              MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : GoalDaysChart.duration,
          builder: (context, t, _) {
            final keep = _kept;
            final p = Curves.easeInOutCubic.transform(
              (t / GoalDaysChart.travel).clamp(0.0, 1.0),
            );
            // where the lines meet
            final merge = ((t - GoalDaysChart.travel) /
                    (1 - GoalDaysChart.travel))
                .clamp(0.0, 1.0);
            final pulse = math.sin(math.pi * merge);
            // one value slides to the other, which stays
            final fromTop = keep ? newTop : oldTop;
            final toTop = keep ? oldTop : newTop;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  right: GoalDaysChart.labelWidth,
                  child: CustomPaint(
                    painter: _DaysPainter(
                      values: widget.values,
                      current: widget.current,
                      suggested: widget.suggested,
                      top: top.toDouble(),
                      keep: keep,
                      t: t,
                      p: p,
                      merge: merge,
                      pulse: pulse,
                      met: cp.main,
                      partly: cp.mid,
                      none: cp.disabled,
                      oldLine: grey,
                      newLine: cp.text,
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  width: GoalDaysChart.labelWidth - 8,
                  top: fromTop + (toTop - fromTop) * p,
                  height: labelHeight,
                  child: Opacity(
                    opacity: 1 - ((p - .55) / .45).clamp(0.0, 1.0),
                    child: value(
                      keep ? widget.suggestedText : widget.currentText,
                      keep ? cp.text : grey,
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  width: GoalDaysChart.labelWidth - 8,
                  top: toTop,
                  height: labelHeight,
                  child: Transform.scale(
                    alignment: Alignment.centerLeft,
                    scale: 1 + 0.14 * pulse,
                    child: value(
                      keep ? widget.currentText : widget.suggestedText,
                      keep ? Color.lerp(grey, cp.text, merge)! : cp.text,
                    ),
                  ),
                ),
                if (!keep && merge > 0)
                  Positioned(
                    right: 0,
                    width: GoalDaysChart.labelWidth - 8,
                    // under the value, above it where there is no room
                    top:
                        newTop + labelHeight * 2 <= height
                            ? newTop + labelHeight
                            : newTop - labelHeight,
                    height: labelHeight,
                    child: Opacity(
                      opacity: merge,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: ShapeDecoration(
                            color: widget.changeColor.withValues(alpha: .32),
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            widget.appliedLabel,
                            style: TextStyle(
                              color: cp.text,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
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

class _DaysPainter extends CustomPainter {
  _DaysPainter({
    required this.values,
    required this.current,
    required this.suggested,
    required this.top,
    required this.keep,
    required this.t,
    required this.p,
    required this.merge,
    required this.pulse,
    required this.met,
    required this.partly,
    required this.none,
    required this.oldLine,
    required this.newLine,
  });

  final List<int> values;
  final int current;
  final int suggested;
  final double top;

  /// Whether the suggested line comes back to the current goal, instead of the
  /// current one going to the suggested.
  final bool keep;
  final double t;

  /// How far the moving line is, and how far into the merge.
  final double p;
  final double merge;
  final double pulse;
  final Color met;
  final Color partly;
  final Color none;
  final Color oldLine;
  final Color newLine;

  static const double _gap = 4;
  static const double _dashPeriod = 8;

  /// The part of the way a day takes to change colour once the line reaches it.
  static const double _blend = .2;

  Color _barColor(int value) {
    if (value <= 0) return none;
    Color against(int goal) => value >= goal ? met : partly;
    // keeping leaves the goal, and so the days, as they are
    if (keep || current == suggested) return against(current);
    final crossed = ((value - current) / (suggested - current)).clamp(0.0, 1.0);
    final local = ((p * (1 + _blend) - crossed) / _blend).clamp(0.0, 1.0);
    return Color.lerp(against(current), against(suggested), local)!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final width = (size.width - _gap * (values.length - 1)) / values.length;

    for (final (i, value) in values.indexed) {
      final h =
          value <= 0
              ? 4.0
              : (value / top * size.height).clamp(4.0, size.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * (width + _gap), size.height - h, width, h),
          Radius.circular(math.min(5, h / 2)),
        ),
        Paint()..color = _barColor(value),
      );
    }

    double y(double goal) => size.height * (1 - goal / top);
    // [solid] goes from the dashed grey line (0) to the solid one (1)
    void line(double goal, double solid, [double extra = 0]) {
      final paint =
          Paint()
            ..color = Color.lerp(oldLine, newLine, solid)!
            ..strokeWidth = 1.5 + .5 * solid + extra;
      final at = y(goal);
      if (solid >= 1) {
        canvas.drawLine(Offset(0, at), Offset(size.width, at), paint);
        return;
      }
      // the gaps close as it turns solid
      final dash = _dashPeriod / 2 * (1 + solid);
      for (var x = 0.0; x < size.width; x += _dashPeriod) {
        canvas.drawLine(
          Offset(x, at),
          Offset(math.min(x + dash, size.width), at),
          paint,
        );
      }
    }

    final from = (keep ? suggested : current).toDouble();
    final to = (keep ? current : suggested).toDouble();
    // the line that stays
    line(to, keep ? merge : 1, 2 * pulse);
    // the one on its way, gone once the two are one
    if (t < 1) line(from + (to - from) * p, keep ? 1 : p);
  }

  @override
  bool shouldRepaint(_DaysPainter old) =>
      old.t != t ||
      old.keep != keep ||
      old.values != values ||
      old.current != current ||
      old.suggested != suggested ||
      old.met != met ||
      old.partly != partly ||
      old.none != none ||
      old.oldLine != oldLine ||
      old.newLine != newLine;
}
