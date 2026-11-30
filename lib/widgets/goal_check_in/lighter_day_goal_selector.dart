import 'package:flutter/material.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:provider/provider.dart';

/// The today's-goal choices on the lighter-day sheet: a pill track with a
/// sliding indicator, like MultipleOptionSelector. The value that completes
/// today straight away ([completingValue], the progress already logged) looks
/// like a completed habit card: the accent tint and a check, and the
/// indicator turns accent when it is picked.
class LighterDayGoalSelector extends StatelessWidget {
  const LighterDayGoalSelector({
    super.key,
    required this.labels,
    required this.values,
    required this.selected,
    required this.onSelect,
    this.completingValue,
  }) : assert(labels.length == values.length);

  final List<String> labels;
  final List<int> values;
  final int? selected;
  final int? completingValue;
  final ValueChanged<int> onSelect;

  static const Duration _duration = Duration(milliseconds: 250);

  Alignment _alignmentOf(int index) =>
      values.length == 1
          ? Alignment.center
          : Alignment(-1 + 2 * index / (values.length - 1), 0);

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final selectedIndex = selected == null ? -1 : values.indexOf(selected!);
    final completingIndex =
        completingValue == null ? -1 : values.indexOf(completingValue!);
    final completingSelected =
        selectedIndex != -1 && selectedIndex == completingIndex;

    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: cp.field,
        borderRadius: BorderRadius.circular(100),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final optionWidth = constraints.maxWidth / values.length;
          return Stack(
            children: [
              // ─── Completed tint behind the completing value ─────
              if (completingIndex != -1)
                Align(
                  alignment: _alignmentOf(completingIndex),
                  child: Container(
                    width: optionWidth,
                    decoration: BoxDecoration(
                      color: cp.mainTint,
                      border: Border.all(color: cp.mainBorder),
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                ),

              // ─── Sliding indicator ──────────────────────────────
              if (selectedIndex != -1)
                AnimatedAlign(
                  duration: _duration,
                  curve: Curves.easeOutCubic,
                  alignment: _alignmentOf(selectedIndex),
                  child: AnimatedContainer(
                    duration: _duration,
                    curve: Curves.easeOutCubic,
                    width: optionWidth,
                    decoration: BoxDecoration(
                      color: completingSelected ? cp.main : cp.text,
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                ),

              // ─── Labels ─────────────────────────────────────────
              Positioned.fill(
                child: Row(
                  children: [
                    for (var i = 0; i < values.length; i++)
                      Expanded(
                        child: _option(
                          cp,
                          label: labels[i],
                          isSelected: i == selectedIndex,
                          completes: i == completingIndex,
                          onTap: () => onSelect(values[i]),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _option(
    ColorProvider cp, {
    required String label,
    required bool isSelected,
    required bool completes,
    required VoidCallback onTap,
  }) {
    final color =
        isSelected ? cp.bg : (completes ? cp.main : cp.lightGreyText);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.max,
        spacing: 4,
        children: [
          Flexible(
            child: AnimatedDefaultTextStyle(
              duration: _duration,
              curve: Curves.easeOutCubic,
              style: TextStyle(
                fontFamily: 'Satoshi',
                color: color,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
          if (completes)
            TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: color),
              duration: _duration,
              builder:
                  (context, c, _) => Icon(Icons.check_rounded, size: 16, color: c),
            ),
        ],
      ),
    );
  }
}
