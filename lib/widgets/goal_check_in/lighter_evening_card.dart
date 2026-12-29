import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/services/lighter_day_policy.dart';
import 'package:habitt/util/goal_value_format.dart';
import 'package:habitt/widgets/default/answer_buttons.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/goal_check_in/lighter_day_goal_selector.dart';
import 'package:habitt/widgets/habit_widget/habit_tag.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:provider/provider.dart';

/// One habit on the combined evening sheet: how far it is today, the lighter
/// goals to pick from (or "Log progress" when the week's lighter days are used
/// up), then what was done about it.
class LighterEveningCard extends StatelessWidget {
  const LighterEveningCard({
    super.key,
    required this.offer,
    required this.progress,
    required this.selected,
    required this.handled,
    required this.onSelect,
    required this.onApply,
    required this.onLogProgress,
    required this.onUndo,
  });

  final LighterDayOffer offer;

  /// Today's progress, also what was logged from the sheet.
  final int progress;

  /// The picked goal, also the one that was applied once [handled].
  final int? selected;

  /// The goal was lowered, or progress was logged.
  final bool handled;
  final ValueChanged<int> onSelect;
  final VoidCallback onApply;
  final VoidCallback onLogProgress;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final habit = offer.habit;
    final singulars = context.read<StateProvider>().customSingulars;
    String fmt(int v) =>
        formatGoalValue(habit, v, loc, customSingulars: singulars);
    final isSave = offer.kind == LighterDayKind.saveStreak;
    final streak = offer.streakAtRisk;
    final picked = selected;
    final countsNow = picked != null && picked <= progress;
    final lowered = handled && !isSave;
    final goal = lowered ? picked ?? offer.usualGoal : offer.usualGoal;
    // Home leaves the 0 out, here a goal alone would read as already done
    final progressText =
        progress >= goal
            ? fmt(progress)
            : '${offer.isDuration ? fmt(progress) : progress} / ${fmt(goal)}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        // no fill: the selector's track is the colour of a filled card in dark
        border: Border.all(color: cp.border),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          // ─── Header ───────────────────────────────────────────
          Row(
            spacing: 12,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: cp.habitIconBg,
                  shape: BoxShape.circle,
                ),
                child: Center(child: TextIcon(habit.iconPath, size: 22)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    // like the habit card on Home
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          habit.resolvedName(
                            Localizations.localeOf(context).languageCode,
                          ),
                          style: TextStyle(
                            color: cp.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (offer.optionalToday)
                          HabitTag(
                            label: loc.optional,
                            color: cp.isDark ? cp.greyText : cp.lightGreyText,
                            backgroundColor: cp.field,
                          ),
                      ],
                    ),
                    Row(
                      spacing: 8,
                      children: [
                        offer.isDuration
                            ? SvgPicture.asset(
                              'assets/images/new-svg/clock.svg',
                              width: 14,
                              height: 14,
                            )
                            : Icon(
                              Icons.repeat,
                              size: 14,
                              color: cp.lightGreyText,
                            ),
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            children: [
                              Text(
                                progressText,
                                style: TextStyle(
                                  color: cp.lightGreyText,
                                  fontSize: 13,
                                ),
                              ),
                              // a lighter goal today: say what the usual one is
                              if (lowered)
                                Text(
                                  loc.lighterDayUsualGoalNote(
                                    fmt(offer.usualGoal),
                                  ),
                                  style: TextStyle(
                                    color: cp.main,
                                    fontSize: 13,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (streak != null && !handled)
                      Text(
                        isSave
                            ? loc.saveStreakTitle(streak)
                            : loc.lighterDayStreakTitle(streak),
                        style: TextStyle(
                          color: cp.text,
                          fontSize: 14,
                          height: 1.35,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),

          // ─── Values ───────────────────────────────────────────
          if (!isSave && !handled)
            LighterDayGoalSelector(
              labels: [for (final v in offer.values) fmt(v)],
              values: offer.values,
              selected: picked,
              completingValue:
                  offer.progress > 0 && offer.values.contains(offer.progress)
                      ? offer.progress
                      : null,
              onSelect: onSelect,
            ),

          // ─── Action ───────────────────────────────────────────
          if (handled)
            _action(
              cp,
              text:
                  isSave
                      ? loc.lighterEveningLogged
                      : loc.lighterEveningGoalNow(
                        fmt(picked ?? offer.usualGoal),
                      ),
              button: isSave ? null : loc.goalCheckInUndo,
              onPressed: onUndo,
            )
          else
            _action(
              cp,
              text: loc.lighterDaysLeft(offer.daysLeft),
              button:
                  isSave
                      ? loc.saveStreakLog
                      : (countsNow ? loc.lighterDayCountIt : loc.apply),
              enabled: isSave || picked != null,
              onPressed: isSave ? onLogProgress : onApply,
            ),
        ],
      ),
    );
  }

  /// What there is to know on the left, the card's one button on the right.
  Widget _action(
    ColorProvider cp, {
    required String text,
    required String? button,
    required VoidCallback onPressed,
    bool enabled = true,
  }) => LayoutBuilder(
    builder:
        (context, constraints) => Row(
          spacing: 12,
          children: [
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: cp.greyText, fontSize: 14),
              ),
            ),
            if (button != null)
              ConstrainedBox(
                // large text: the label shortens before the row overflows
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.65,
                ),
                child: NewDefaultButton.secondarySmall(
                  width: null,
                  height: AnswerButtons.height,
                  enabled: enabled,
                  label: button,
                  onPressed: onPressed,
                ),
              ),
          ],
        ),
  );
}
