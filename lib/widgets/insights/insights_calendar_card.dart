import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/pages/insights/recap_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/raised_card.dart';
import 'package:habitt/widgets/insights/recap_card.dart';
import 'package:provider/provider.dart';

/// Calendar's way to the latest recap and into Insights, each with a "New" tag
/// while unseen. Without a recap one card says when the first comes and opens
/// Insights. Takes no room while Insights is off or can't be used here.
class InsightsCalendarCard extends StatelessWidget {
  const InsightsCalendarCard({super.key});

  @override
  Widget build(BuildContext context) {
    final insights = context.watch<InsightsProvider?>();
    if (insights == null || !insights.visible) return const SizedBox.shrink();

    final loc = AppLocalizations.of(context)!;
    final recap = insights.latestRecap;

    final List<Widget> cards;
    if (recap != null) {
      cards = [
        RecapCard(
          recap: recap,
          tag: insights.hasNewRecap ? loc.insightsNew : null,
          onTap: () => openRecap(context, recap.period),
        ),
        _InsightsRow(isNew: insights.hasNewConnections),
      ];
    } else {
      final today = insights.history.today;
      final date = InsightText(
        context,
        insights,
      ).day(RecapPeriod.month(today.year, today.month).to);
      cards = [
        LoudCard(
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
              const RaisedArrow(color: Colors.white, iconColor: kRecapInk),
            ],
          ),
        ),
      ];
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(spacing: 12, children: cards),
    );
  }
}

/// Into Insights, under the recap.
class _InsightsRow extends StatelessWidget {
  const _InsightsRow({required this.isNew});

  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return MergeSemantics(
      child: RaisedCard(
        edge: LinearGradient(colors: [cp.disabled, cp.disabled]),
        onTap: () => openInsights(context),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cp.habitBg,
            borderRadius: BorderRadius.circular(24),
          ),
          child: InsightRow(
            leading: InsightCircle.icon('stats', color: cp.bg),
            title: loc.insightsTitle,
            text: loc.insightsHubText,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                if (isNew) const NewTag(),
                RaisedArrow(color: cp.text, iconColor: cp.bg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
