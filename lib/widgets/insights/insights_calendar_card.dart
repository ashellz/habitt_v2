import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/tap_card.dart';
import 'package:provider/provider.dart';

/// Calendar's way into Insights, tagged "New" while a recap is unopened or a
/// connection unseen. The recap itself is inside Insights (and on Home while
/// new). Takes no room while Insights is off or can't be used here.
class InsightsCalendarCard extends StatelessWidget {
  const InsightsCalendarCard({super.key});

  @override
  Widget build(BuildContext context) {
    final insights = context.watch<InsightsProvider?>();
    if (insights == null || !insights.visible) return const SizedBox.shrink();

    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: MergeSemantics(
        child: TapCard(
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
                  if (insights.hasNews) const NewTag(),
                  CardChevron(color: cp.text),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
