import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_trends.dart';
import 'package:habitt/widgets/default/new_default_switch.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/goal_box.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

/// Habits that go well, or why nothing is compared yet.
class GoingWellSection extends StatelessWidget {
  const GoingWellSection({super.key});

  static bool shows(InsightsProvider insights) {
    final t = insights.trends;
    return t.goingWell.isNotEmpty || !t.comparable;
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final trends = insights.trends;

    return InsightSection(
      title: loc.trendsGoingWell,
      caption: trends.goingWell.isEmpty ? null : loc.trendsLastWeeks,
      children: [
        if (trends.goingWell.isNotEmpty)
          InsightCard(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
            child: _Rows(trends.goingWell),
          ),
        if (!trends.comparable)
          trends.tooNew
              ? InsightNote(
                icon: 'increase',
                title: loc.trendsWaitTitle,
                text: loc.trendsWaitText,
                progress: trends.daysSoFar,
                goal: TrendAnalyzer.neededDays,
              )
              : InsightNote(
                icon: 'calendar',
                title: loc.trendsFewTitle,
                text: loc.trendsFewText,
              )
        // the calm note at the top says it otherwise
        else if (trends.slipping.isEmpty && insights.focusSuggestion != null)
          InsightCaption(loc.trendsNothingSlips),
      ],
    );
  }
}

/// Habits done clearly less often than before, each with what can be done.
class SlippingSection extends StatelessWidget {
  const SlippingSection({super.key});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final trends = context.watch<InsightsProvider>().trends;

    return InsightSection(
      title: loc.trendsSlipping,
      caption: loc.trendsLastWeeks,
      children: [
        InsightCard(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
          child: _Rows(trends.slipping, nudges: true),
        ),
      ],
    );
  }
}

class _Rows extends StatelessWidget {
  const _Rows(this.trends, {this.nudges = false});

  final List<HabitTrend> trends;
  final bool nudges;

  @override
  Widget build(BuildContext context) {
    final insights = context.watch<InsightsProvider>();

    return Column(
      children: [
        for (final (i, t) in trends.indexed) ...[
          if (i > 0) const InsightDivider(),
          _TrendRow(trend: t),
          GoalBox(key: ValueKey(t.habitId), habitId: t.habitId),
          if (nudges && insights.nudgeOffered(t.habitId))
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: NudgeRow(habitId: t.habitId),
            ),
        ],
      ],
    );
  }
}

class _TrendRow extends StatelessWidget {
  const _TrendRow({required this.trend});

  final HabitTrend trend;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final before = trend.before;
    final up = before != null && trend.change >= TrendAnalyzer.minRise - 1e-9;
    final down =
        before != null && trend.change <= -TrendAnalyzer.minFall + 1e-9;

    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: InsightRow(
          leading: InsightCircle.emoji(text.emoji(trend.habitId)),
          title: text.habit(trend.habitId),
          text:
              up
                  ? loc.trendsUpFrom(percentOf(before))
                  : down
                  ? loc.trendsDownFrom(percentOf(before))
                  : loc.trendsOnDays(trend.done, trend.planned),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              if (up || down)
                SvgPicture.asset(
                  insightIcon(up ? 'increase' : 'decrease'),
                  width: 20,
                  height: 20,
                ),
              Text(
                '${percentOf(trend.rate)}%',
                style: TextStyle(
                  color: cp.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The switch for a habit's reminder after a miss. [named] where the habit
/// isn't above it.
class NudgeRow extends StatelessWidget {
  const NudgeRow({super.key, required this.habitId, this.named = false});

  final int habitId;
  final bool named;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final breaks = insights.breaks[habitId];

    return MergeSemantics(
      child: InsightRow(
        leading:
            named
                ? InsightCircle.emoji(text.emoji(habitId))
                : InsightCircle.icon('notifications'),
        title: named ? text.habit(habitId) : loc.missNudgeTitle,
        text:
            breaks == null || !breaks.comesBackLate
                ? null
                : loc.missNudgeBreaks(breaks.long, breaks.total),
        trailing: Semantics(
          toggled: insights.nudgeOn(habitId),
          child: NewDefaultSwitch(
            value: insights.nudgeOn(habitId),
            onChanged: (on) => insights.setNudge(habitId, on),
          ),
        ),
      ),
    );
  }
}

/// The same offer for habits that aren't listed as slipping.
class NudgeSection extends StatelessWidget {
  const NudgeSection({super.key, required this.habits});

  final List<int> habits;

  static List<int> habitsFor(InsightsProvider insights) {
    final slipping = {for (final t in insights.trends.slipping) t.habitId};
    return [
      for (final h in insights.history.habits.values)
        if (h.isPaused != true &&
            !slipping.contains(h.id) &&
            insights.nudgeOffered(h.id))
          h.id,
    ];
  }

  @override
  Widget build(BuildContext context) => InsightSection(
    title: AppLocalizations.of(context)!.missNudgeTitle,
    children: [
      InsightCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        child: Column(
          children: [
            for (final (i, id) in habits.indexed) ...[
              if (i > 0) const InsightDivider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: NudgeRow(habitId: id, named: true),
              ),
            ],
          ],
        ),
      ),
    ],
  );
}
