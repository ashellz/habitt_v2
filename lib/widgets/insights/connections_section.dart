import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/insight_locked.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

/// A habit's connections on its details page, or why there are none. Takes no
/// room while Insights is off or can't be used here.
class ConnectionsSection extends StatelessWidget {
  const ConnectionsSection({super.key, required this.habitId});

  final int habitId;

  @override
  Widget build(BuildContext context) {
    final insights = context.watch<InsightsProvider?>();
    if (insights == null || !insights.visible) return const SizedBox.shrink();
    final status = insights.statusFor(habitId);
    // deleted
    if (status == null) return const SizedBox.shrink();

    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final habit = InsightText(context, insights).habit(habitId);
    final report = insights.connections;
    final found =
        report
            .forHabit(habitId)
            .take(InsightsProvider.maxShownConnections)
            .toList();
    final locked = status == ConnectionStatus.found && !insights.hasPlus;

    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: InsightSection(
        title: loc.insightsConnections,
        trailing: locked ? const PlusTag() : const _InsightsLink(),
        children: switch (status) {
          ConnectionStatus.found when locked => [
            InsightBox(
              child: Column(
                spacing: 14,
                children: [
                  InsightRow(
                    leading: InsightCircle.icon(
                      'heatmap',
                      color: cp.mainTint,
                      iconColor: cp.main,
                    ),
                    title: loc.insightsFoundCount(found.length),
                    text: loc.insightsFoundHabitText(habit),
                  ),
                  const UnlockButton(secondary: true),
                ],
              ),
            ),
          ],
          ConnectionStatus.found => [
            for (final c in found) ConnectionCard(connection: c),
          ],
          ConnectionStatus.anyDay => [
            InsightNote(
              icon: 'heatmap',
              title: loc.insightsFlexTitle,
              text: loc.insightsFlexText(habit),
            ),
          ],
          ConnectionStatus.tooFewDays => [
            ConnectionWaitNote(
              title: loc.insightsWaitTitle,
              text: loc.insightsWaitText(
                habit,
                ConnectionAnalyzer.minSharedDays,
              ),
              days: insights.sharedDays(habitId),
            ),
          ],
          ConnectionStatus.nothingFound => [
            InsightNote(
              icon: 'heatmap',
              title: loc.insightsNoneTitle,
              text: loc.insightsNoneHabitText(habit),
            ),
          ],
        },
      ),
    );
  }
}

class _InsightsLink extends StatelessWidget {
  const _InsightsLink();

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => openInsights(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            AppLocalizations.of(context)!.insightsTitle,
            style: TextStyle(
              color: insightGrey(context.watch<ColorProvider>()),
              fontSize: 14,
            ),
          ),
        ),
      ),
    ),
  );
}
