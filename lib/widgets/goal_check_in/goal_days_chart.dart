import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:provider/provider.dart';

/// What was logged on the days behind a goal suggestion, against the goal now
/// (dashed) and the suggested one. When the change is applied the old goal
/// fades out to the left, the new one pops, gets an [appliedLabel] and the days
/// are coloured against it. Undo plays it backwards. A light tap starts the
/// change and a firmer one lands with the pop, Undo gets a selection click.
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
    required this.applied,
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
  final bool applied;
  final String semanticLabel;

  static const Duration duration = Duration(milliseconds: 550);
  static const double height = 104;

  /// Room for the values at the end of the lines.
  static const double labelWidth = 66;

  @override
  State<GoalDaysChart> createState() => _GoalDaysChartState();
}

class _GoalDaysChartState extends State<GoalDaysChart> {
  Timer? _popHaptic;

  @override
  void didUpdateWidget(GoalDaysChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.applied == widget.applied) return;
    _popHaptic?.cancel();
    if (widget.applied) {
      HapticFeedback.lightImpact();
      // the pop peaks halfway
      _popHaptic = Timer(
        GoalDaysChart.duration ~/ 2,
        HapticFeedback.mediumImpact,
      );
    } else {
      HapticFeedback.selectionClick();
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
          tween: Tween(end: widget.applied ? 1 : 0),
          duration:
              MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : GoalDaysChart.duration,
          curve: Curves.easeInOutCubic,
          builder: (context, t, _) {
            // the old goal is gone before the new one lands
            final out = (t / 0.45).clamp(0.0, 1.0);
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
                      t: t,
                      out: out,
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
                  top: oldTop,
                  height: labelHeight,
                  child: Opacity(
                    opacity: 1 - out,
                    child: Transform.translate(
                      offset: Offset(-24 * out, 0),
                      child: value(widget.currentText, grey),
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  width: GoalDaysChart.labelWidth - 8,
                  top: newTop,
                  height: labelHeight,
                  child: Transform.scale(
                    alignment: Alignment.centerLeft,
                    scale: 1 + 0.12 * math.sin(math.pi * t),
                    child: value(widget.suggestedText, cp.text),
                  ),
                ),
                if (t > 0)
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
                      opacity: t,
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
    required this.t,
    required this.out,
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
  final double t;
  final double out;
  final Color met;
  final Color partly;
  final Color none;
  final Color oldLine;
  final Color newLine;

  static const double _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final width = (size.width - _gap * (values.length - 1)) / values.length;
    Color color(int value, int goal) =>
        value <= 0
            ? none
            : value >= goal
            ? met
            : partly;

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
        Paint()
          ..color =
              Color.lerp(color(value, current), color(value, suggested), t)!,
      );
    }

    double y(int goal) => size.height * (1 - goal / top);
    if (out < 1) {
      final paint =
          Paint()
            ..color = oldLine.withValues(alpha: oldLine.a * (1 - out))
            ..strokeWidth = 1.5;
      final dx = -24 * out;
      for (var x = 0.0; x < size.width; x += 8) {
        canvas.drawLine(
          Offset(x + dx, y(current)),
          Offset(math.min(x + 4, size.width) + dx, y(current)),
          paint,
        );
      }
    }
    canvas.drawLine(
      Offset(0, y(suggested)),
      Offset(size.width, y(suggested)),
      Paint()
        ..color = newLine
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_DaysPainter old) =>
      old.t != t ||
      old.values != values ||
      old.current != current ||
      old.suggested != suggested ||
      old.met != met ||
      old.none != none ||
      old.newLine != newLine;
}
