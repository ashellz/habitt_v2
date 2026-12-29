import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/widgets/default/multiple_option_selector.dart';
import 'package:habitt/widgets/default/new_default_switch.dart';
import 'package:habitt/widgets/default/selectable_weekdays.dart';
import 'package:provider/provider.dart';

/// Habit sheet card for when the habit is optional: never, on some of its
/// weekdays or always. A plain switch when its schedule has no fixed weekdays
/// to pick from.
class SelectHabitOptional extends StatelessWidget {
  const SelectHabitOptional({super.key});

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final sp = context.watch<StateProvider>();
    final loc = AppLocalizations.of(context)!;
    final planned = sp.plannedWeekdays;
    final hasWeekdays = planned.isNotEmpty;
    final mode = sp.optionalMode;

    final String hint;
    if (!hasWeekdays) {
      hint = sp.isOptional ? loc.optionalHint : loc.optionalNeverHint;
    } else {
      hint = switch (mode) {
        OptionalMode.never => loc.optionalNeverHint,
        OptionalMode.some when !sp.optionalDays.any(planned.contains) =>
          loc.optionalPickDays,
        _ => loc.optionalHint,
      };
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cp.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ─── Title / switch ───────────────────────────────
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: Text(
                  loc.optional,
                  style: TextStyle(
                    color: cp.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (!hasWeekdays)
                NewDefaultSwitch(
                  value: sp.isOptional,
                  onChanged: (value) => sp.isOptional = value,
                ),
            ],
          ),
          SizedBox(height: hasWeekdays ? 16 : 8),

          // ─── Never / some / every ─────────────────────────
          if (hasWeekdays) ...[
            MultipleOptionSelector<OptionalMode>(
              labels: [loc.never, loc.optionalSome, loc.optionalEvery],
              values: OptionalMode.values,
              selectedValue: mode,
              allowDeselect: false,
              onSelect: (value) {
                if (value != null) sp.optionalMode = value;
              },
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child:
                  mode == OptionalMode.some
                      ? Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: _days(loc, sp, planned),
                      )
                      : const SizedBox(width: double.infinity),
            ),
            const SizedBox(height: 8),
          ],

          // ─── Hint ─────────────────────────────────────────
          Text(
            hint,
            style: TextStyle(
              color: cp.isDark ? cp.greyText : cp.lightGreyText,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _days(AppLocalizations loc, StateProvider sp, List<int> planned) {
    final byLabel = {for (var d = 1; d <= 7; d++) weekdayLabel(loc, d): d};
    return SelectableWeekdays(
      selectedDays: {
        for (final d in sp.optionalDays)
          if (planned.contains(d)) weekdayLabel(loc, d),
      },
      disabledDays: {
        for (final e in byLabel.entries)
          if (!planned.contains(e.value)) e.key,
      },
      onDaySelected: (label) => sp.toggleOptionalDay(byLabel[label]!),
    );
  }
}
