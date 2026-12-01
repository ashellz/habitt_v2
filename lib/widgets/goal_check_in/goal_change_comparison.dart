import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/default/accent_svg.dart';
import 'package:provider/provider.dart';

/// "Current → Suggested" on a weekly check-in card. When the change is
/// applied the current value and the arrow fade out to the left, the new value
/// glides to the middle with a small pop, its label turns into "Raised" /
/// "Lowered" and the panel takes a faint tint of [changeColor]. Undo plays it
/// backwards. A light tap starts the change and a firmer one lands with the
/// pop; Undo gets a selection click.
class GoalChangeComparison extends StatefulWidget {
  const GoalChangeComparison({
    super.key,
    required this.currentLabel,
    required this.currentValue,
    required this.suggestedLabel,
    required this.appliedLabel,
    required this.newValue,
    required this.changeColor,
    required this.applied,
  });

  final String currentLabel;
  final String currentValue;
  final String suggestedLabel;
  final String appliedLabel;
  final String newValue;

  /// Green for a raise, red for a lower. Fixed, not the theme accent.
  final Color changeColor;
  final bool applied;

  static const double _arrowSize = 32;
  static const Duration duration = Duration(milliseconds: 550);

  @override
  State<GoalChangeComparison> createState() => _GoalChangeComparisonState();
}

class _GoalChangeComparisonState extends State<GoalChangeComparison> {
  Timer? _popHaptic;

  @override
  void didUpdateWidget(GoalChangeComparison oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.applied == widget.applied) return;
    _popHaptic?.cancel();
    if (widget.applied) {
      HapticFeedback.lightImpact();
      // the pop peaks halfway through the glide
      _popHaptic = Timer(
        GoalChangeComparison.duration ~/ 2,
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
    final currentLabel = widget.currentLabel;
    final currentValue = widget.currentValue;
    final suggestedLabel = widget.suggestedLabel;
    final appliedLabel = widget.appliedLabel;
    final newValue = widget.newValue;
    final changeColor = widget.changeColor;
    final applied = widget.applied;
    const arrowSize = GoalChangeComparison._arrowSize;
    final cp = context.watch<ColorProvider>();
    final base = cp.isDark ? cp.bg : cp.field;

    return TweenAnimationBuilder<double>(
      tween: Tween(end: applied ? 1 : 0),
      duration: GoalChangeComparison.duration,
      curve: Curves.easeInOutCubic,
      builder: (context, t, _) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              changeColor.withValues(alpha: 0.12 * t),
              base,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final column = (width - arrowSize) / 2;
              // the new value's column: from the right half to the middle
              final left = _lerp(column + arrowSize, (width - column) / 2, t);
              // the old value is gone before the new one reaches it
              final out = (t / 0.45).clamp(0.0, 1.0);

              return Stack(
                children: [
                  // ─── Current + arrow (fade out to the left) ─────────
                  Row(
                    children: [
                      Expanded(
                        child: Opacity(
                          opacity: 1 - out,
                          child: Transform.translate(
                            offset: Offset(-24 * out, 0),
                            child: _column(
                              Text(
                                currentLabel,
                                style: _labelStyle(
                                  cp.isDark ? cp.lightGreyText : cp.greyText,
                                ),
                              ),
                              currentValue,
                              cp.text,
                            ),
                          ),
                        ),
                      ),
                      Opacity(
                        opacity: 1 - out,
                        child: Transform.scale(
                          scale: 1 - 0.4 * out,
                          child: Container(
                            width: arrowSize,
                            height: arrowSize,
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: cp.isDark ? cp.field : cp.bg,
                              shape: BoxShape.circle,
                            ),
                            child: const AccentSvg(
                              'assets/images/new-svg/arrow.svg',
                            ),
                          ),
                        ),
                      ),
                      // keeps the row's width; the new value is drawn above
                      const Expanded(child: SizedBox.shrink()),
                    ],
                  ),

                  // ─── New value (glides to the middle) ───────────────
                  Positioned(
                    left: left,
                    width: column,
                    top: 0,
                    bottom: 0,
                    child: Transform.scale(
                      // a small pop on the way
                      scale: 1 + 0.12 * math.sin(math.pi * t),
                      child: _column(
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          // the new label rises in, the old one just fades
                          transitionBuilder: (child, animation) {
                            final incoming =
                                child.key == ValueKey<bool>(applied);
                            return FadeTransition(
                              opacity: animation,
                              child:
                                  incoming
                                      ? SlideTransition(
                                        position: Tween(
                                          begin: const Offset(0, 0.6),
                                          end: Offset.zero,
                                        ).animate(animation),
                                        child: child,
                                      )
                                      : child,
                            );
                          },
                          child: Text(
                            applied ? appliedLabel : suggestedLabel,
                            key: ValueKey(applied),
                            style: _labelStyle(changeColor),
                          ),
                        ),
                        newValue,
                        changeColor,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  static TextStyle _labelStyle(Color color) =>
      TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w500);

  static Widget _column(Widget label, String value, Color valueColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        label,
        Text(
          value,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: valueColor,
            fontSize: 22,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
