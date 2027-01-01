import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/insights/count_up.dart';
import 'package:habitt/widgets/insights/habit_tint_card.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/insight_tones.dart';
import 'package:habitt/widgets/insights/year_recap/scene_completed.dart';
import 'package:provider/provider.dart';

/// "Habits you completed in 2026" and the number, as large as it deserves.
class YearTotal extends StatelessWidget {
  const YearTotal({super.key, required this.recap});

  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final average = perDayText(loc, text, recap);

    return MergeSemantics(
      child: InsightCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              loc.recapStoryCompleted('${recap.period.year}'),
              style: TextStyle(
                color: insightGrey(cp),
                fontSize: 16,
                height: 1.35,
              ),
            ),
            CountUp(
              value: recap.completed,
              builder:
                  (_, value) => Text(
                    text.number(value),
                    semanticsLabel: text.number(recap.completed),
                    style: TextStyle(
                      color: cp.text,
                      fontSize: 56,
                      height: 1.15,
                      letterSpacing: -1.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
            ),
            if (average != null) InsightCaption(average),
          ],
        ),
      ),
    );
  }
}

/// The habit of the year, flat: the year's card above it is the loud one.
class YearHabitCard extends StatelessWidget {
  const YearHabitCard({super.key, required this.recap});

  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final best = recap.habitOfPeriod!;
    final old = recap.habitOfPeriodBefore;
    final improved =
        old != null && old.done < best.done && old.percent < best.percent;

    return HabitTintCard(
      emoji: text.emoji(best.habitId),
      child: Builder(
        builder: (context) {
          final grey = TextStyle(
            color: InsightTones.of(context).text,
            fontSize: 14,
            height: 1.35,
          );
          return MergeSemantics(
            child: Row(
              spacing: 16,
              children: [
                InsightCircle.emoji(text.emoji(best.habitId), size: 72),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(loc.insightsHabitOfYear, style: grey),
                      Text(
                        text.habit(best.habitId),
                        style: TextStyle(
                          color: cp.text,
                          fontSize: 22,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        loc.insightsOfWhatPlanned(best.percent),
                        style: grey,
                      ),
                      if (improved)
                        Text(
                          loc.insightsUpFrom(
                            old.percent,
                            text.period(recap.period.previous),
                          ),
                          style: grey,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The habits completed most often, with a bar each.
class YearTopHabits extends StatelessWidget {
  const YearTopHabits({super.key, required this.top});

  final List<HabitPeriodStats> top;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());

    Widget row(int i, HabitPeriodStats h) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          spacing: 14,
          children: [
            InsightCircle.emoji(text.emoji(h.habitId)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Text(
                          text.habit(h.habitId),
                          style: TextStyle(
                            color: cp.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      InsightCaption(loc.insightsTimes(h.completions)),
                    ],
                  ),
                  InsightBar(
                    value: h.completions / top.first.completions,
                    color: i == 0 ? cp.main : insightFaded(cp),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return InsightSection(
      title: loc.recapStoryMost,
      gap: 12,
      children: [
        InsightCard(
          fill: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Column(
            children: [
              for (final (i, h) in top.indexed) ...[
                if (i > 0) const InsightDivider(),
                row(i, h),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
