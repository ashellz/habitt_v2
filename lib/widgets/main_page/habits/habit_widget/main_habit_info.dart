import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/health_metric_type.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/language_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/providers/timer_provider.dart';
import 'package:habitt/util/format_minutes_of_day.dart';
import 'package:habitt/util/goal_value_format.dart';
import 'package:habitt/util/habit_progress.dart';
import 'package:habitt/widgets/default/selectable_weekdays.dart';
import 'package:habitt/widgets/habit_widget/habit_tag.dart';
import 'package:habitt/widgets/habit_widget/next_scheduled_tag.dart';
import 'package:provider/provider.dart';

class MainHabitInfo extends StatelessWidget {
  const MainHabitInfo({
    super.key,
    required this.habit,
    required this.cp,
    required this.habitsPage,
  });

  final Habit habit;
  final ColorProvider cp;
  final bool habitsPage;

  @override
  Widget build(BuildContext context) {
    final bool isAmount = habit.tracksAmount;
    final bool isDuration = habit.tracksDuration;
    final bool isTimeOfDay = habit.tracksTimeOfDay;
    // sleep is an amount goal in minutes, so it reads as a duration (clock
    // icon, "8h") rather than a count
    final bool isSleep = habit.healthMetric == HealthMetricType.sleep;
    // follow the running timer live, same as NewHabitProgress.
    final liveDurationSeconds = context.select<TimerProvider, int?>(
      (t) => t.liveProgressFor(habit.id),
    );
    String getText() => habitProgressText(
      habit,
      loc: AppLocalizations.of(context)!,
      customSingulars: context.read<StateProvider>().customSingulars,
      formatTime: (minutes) => formatMinutesOfDay(context, minutes),
      liveDurationSeconds: liveDurationSeconds,
    );

    final loc = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          spacing: 8,
          children: [
            Flexible(
              child: Text(
                habit.resolvedName(
                  context.watch<LanguageProvider>().locale?.languageCode ??
                      Localizations.localeOf(context).languageCode,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: cp.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (!habitsPage &&
                habit.isOptionalOn(
                  context.select<HabitProvider, DateTime?>(
                        (hp) => hp.selectedDate,
                      ) ??
                      DateTime.now(),
                ))
              _optionalTag(loc),
          ],
        ),

        if (habitsPage) _habitsPageTags(context, loc),
        if (isAmount || isDuration || isTimeOfDay)
          Padding(
            padding: const EdgeInsets.only(top: 10.0),
            child: Row(
              spacing: 8,
              children: [
                isAmount && !isSleep
                    ? Icon(Icons.repeat, size: 14, color: cp.lightGreyText)
                    : SvgPicture.asset(
                      "assets/images/new-svg/clock.svg",
                      width: 14,
                      height: 14,
                    ),
                Text(
                  getText(),
                  style: TextStyle(color: cp.lightGreyText, fontSize: 13),
                ),
                // a lighter goal today: say what the usual one is
                if (habit.hasDayGoal && !habitsPage)
                  Flexible(
                    child: Text(
                      loc.lighterDayUsualGoalNote(
                        formatGoalValue(
                          habit,
                          habit.tracksDuration ? habit.duration : habit.amount,
                          loc,
                          customSingulars:
                              context.read<StateProvider>().customSingulars,
                        ),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: cp.main, fontSize: 13),
                    ),
                  ),
              ],
            ),
          )
        else if (habit.description != "")
          Text(
            habit.description,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: cp.lightGreyText, fontSize: 13),
          ),
      ],
    );
  }

  // ─── Tags ─────────────────────────────────────────────

  // Habits page only: paused wins over everything, otherwise optional and the
  // next scheduled day (for habits not scheduled today) sit side by side.
  Widget _habitsPageTags(BuildContext context, AppLocalizations loc) {
    if (habit.isDeleted == true) return const SizedBox.shrink();

    final List<Widget> tags;
    if (habit.isPaused == true) {
      tags = [_pausedTag(loc)];
    } else {
      final habitProvider = context.watch<HabitProvider>();
      // A custom "show again if missed" habit stays on today's list until
      // it is done, so once completed it shows when it comes up next.
      final settledToday =
          habit.scheduleType == ScheduleType.custom &&
          habit.showIfMissed &&
          habit.completed;
      final nextDate =
          habitProvider.appearsOnDay(habit, DateTime.now()) && !settledToday
              ? null
              : habitProvider.nextScheduledDate(habit);
      tags = [
        if (habit.optional || habit.optionalDays.isNotEmpty) _optionalTag(loc),
        if (nextDate != null) NextScheduledTag(date: nextDate, cp: cp),
      ];
    }
    if (tags.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 4.0),
      child: Wrap(spacing: 4, runSpacing: 4, children: tags),
    );
  }

  // the habits page isn't about one day, so it names the optional ones
  Widget _optionalTag(AppLocalizations loc) {
    final days = habitsPage && !habit.optional ? habit.optionalDays : const [];
    return HabitTag(
      label:
          days.isEmpty
              ? loc.optional
              : '${loc.optional}: ${[for (final d in days) weekdayLabel(loc, d)].join(', ')}',
      color: cp.isDark ? cp.greyText : cp.lightGreyText,
      backgroundColor: habit.completed && !habitsPage ? cp.bg : cp.habitBg,
    );
  }

  Widget _pausedTag(AppLocalizations loc) {
    return HabitTag(
      label: loc.pausedTag,
      color: ColorProvider.current,
      backgroundColor: cp.currentTint,
    );
  }
}
