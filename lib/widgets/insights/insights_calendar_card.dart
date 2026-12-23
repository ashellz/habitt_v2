import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

/// The way into Insights on the Calendar page, with a tag while something is
/// new. Takes no room while Insights is off or can't be used here.
class InsightsCalendarCard extends StatelessWidget {
  const InsightsCalendarCard({super.key});

  @override
  Widget build(BuildContext context) {
    final insights = context.watch<InsightsProvider?>();
    if (insights == null || !insights.visible) return const SizedBox.shrink();

    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, insights);
    final recap = insights.latestRecap;
    final today = insights.history.today;
    final best = insights.hasPlus ? recap?.habitOfPeriod : null;

    final String title;
    String? line;
    if (recap == null) {
      final date = text.day(RecapPeriod.month(today.year, today.month).to);
      title =
          insights.recaps.lastMonthUnused
              ? loc.insightsNextRecap(date)
              : loc.insightsFirstRecap(date);
    } else {
      title = capitalized(loc.insightsRecapTitle(text.period(recap.period)));
      line = switch (best) {
        null => loc.insightsHabitsCompleted(recap.completed),
        final b when recap.period.isYear => loc.insightsIsHabitOfYear(
          text.habit(b.habitId),
        ),
        final b => loc.insightsIsHabitOfMonth(text.habit(b.habitId)),
      };
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: LoudCard(
        icon: 'heatmap',
        iconSize: 150,
        padding: const EdgeInsets.all(18),
        onTap: () => openInsights(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 26,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    loc.insightsTitle,
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
                if (!insights.hasPlus)
                  LoudTag(loc.insightsPlus, locked: true)
                else if (insights.hasNews)
                  LoudTag(loc.insightsNew),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 22,
                    height: 1.25,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (line != null)
                  Text(line, style: const TextStyle(fontSize: 14)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
