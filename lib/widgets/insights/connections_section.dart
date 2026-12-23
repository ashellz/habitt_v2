import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/insight_locked.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/linked_habits.dart';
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
    final text = InsightText(context, insights);
    final habit = text.habit(habitId);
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
        trailing: locked ? const PlusTag() : const _SeeAll(),
        children: switch (status) {
          ConnectionStatus.found when locked => [
            InsightBox(
              child: Column(
                spacing: 14,
                children: [
                  InsightRow(
                    leading: LinkedHabits(
                      left: [text.emoji(habitId)],
                      right: insights.partnerTeaser(habitId),
                      color: cp.bg,
                      ringColor: cp.habitBg,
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
              habitId: habitId,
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

/// Opens Insights, where the other habits' connections are.
class _SeeAll extends StatelessWidget {
  const _SeeAll();

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => openInsights(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.fromLTRB(13, 4, 8, 4),
            decoration: ShapeDecoration(
              color: cp.field,
              shape: const StadiumBorder(),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Text(
                  AppLocalizations.of(context)!.insightsSeeAll,
                  style: TextStyle(
                    color: cp.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                RotatedBox(
                  quarterTurns: 2,
                  child: SvgPicture.asset(
                    insightIcon('back'),
                    width: 14,
                    height: 14,
                    colorFilter: ColorFilter.mode(cp.text, BlendMode.srcIn),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
