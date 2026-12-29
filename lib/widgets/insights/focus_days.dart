import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/widgets/insights/insight_tones.dart';
import 'package:provider/provider.dart';

/// The 14 days of a focus, 7 in a row, with a legend of what occurs in them.
class FocusDays extends StatelessWidget {
  const FocusDays(this.days, {super.key});

  final List<FocusDay> days;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final tones = InsightTones.of(context);

    Color? fill(FocusDay day) => switch (day) {
      FocusDay.done => cp.main,
      FocusDay.partly => cp.mid,
      FocusDay.missed => tones.fill,
      // not planned, or still to come
      FocusDay.off || FocusDay.ahead => null,
    };
    Widget square(FocusDay day) => Container(
      height: 28,
      decoration: BoxDecoration(
        color: fill(day),
        border:
            fill(day) == null
                ? Border.all(
                  color:
                      InsightSurface.of(context) == null
                          ? cp.border
                          : tones.fill,
                  width: 2,
                )
                : null,
        borderRadius: BorderRadius.circular(8),
      ),
    );
    final legend = {
      FocusDay.done: loc.focusDayDone,
      FocusDay.partly: loc.focusDayPartly,
      FocusDay.missed: loc.focusDayMissed,
    };

    // the numbers next to it say the same to screen readers
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          for (var row = 0; row < days.length; row += 7)
            Row(
              spacing: 6,
              children: [
                for (final day in days.skip(row).take(7))
                  Expanded(child: square(day)),
              ],
            ),
          if (legend.keys.any(days.contains))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  for (final MapEntry(key: day, value: label) in legend.entries)
                    if (days.contains(day))
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 7,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: fill(day),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          Text(
                            label,
                            style: TextStyle(color: tones.text, fontSize: 13),
                          ),
                        ],
                      ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
