import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/recap_card.dart';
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
    final recap = insights.latestRecap;
    final tag =
        !insights.hasPlus
            ? loc.insightsPlus
            : insights.hasNews
            ? loc.insightsNew
            : null;

    final Widget card;
    if (recap != null) {
      card = RecapCard(
        recap: recap,
        tag: tag,
        onTap: () => openInsights(context),
      );
    } else {
      final today = insights.history.today;
      final date = InsightText(
        context,
        insights,
      ).day(RecapPeriod.month(today.year, today.month).to);
      card = LoudCard(
        onTap: () => openInsights(context),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Expanded(
              child: Text(
                insights.recaps.lastMonthUnused
                    ? loc.insightsNextRecap(date)
                    : loc.insightsFirstRecap(date),
                style: const TextStyle(
                  fontSize: 22,
                  height: 1.25,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (tag != null) LoudTag(tag, locked: !insights.hasPlus),
          ],
        ),
      );
    }
    return Padding(padding: const EdgeInsets.only(bottom: 20), child: card);
  }
}
