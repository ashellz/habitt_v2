import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/services/goal_check_in_store.dart';
import 'package:habitt/services/lighter_day_offers.dart';
import 'package:habitt/services/lighter_day_policy.dart';
import 'package:habitt/util/goal_check_in_flow.dart';
import 'package:habitt/widgets/default/answer_buttons.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/goal_check_in/lighter_day_text.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:provider/provider.dart';

/// The evening offer to lower today's goal, for who closed its sheet or never
/// saw it. Nothing before the evening or when the habit doesn't qualify. See
/// docs/goal_check_in.md.
class LighterDayCard extends StatelessWidget {
  const LighterDayCard({super.key, required this.habitId, this.now});

  final int habitId;

  /// For tests.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final hp = context.watch<HabitProvider>();
    final time = now ?? DateTime.now();
    if (!LighterDayOffers.isEvening(time)) return const SizedBox.shrink();
    final offer =
        LighterDayOffers.forToday(hp, now: time, only: habitId).firstOrNull;
    if (offer == null) return const SizedBox.shrink();

    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final (:title, :desc) = lighterDayText(context, offer);

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cp.isDark ? cp.field : cp.bg,
        border: Border.all(color: cp.border),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 12,
            children: [
              _icon(cp, offer),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: cp.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      desc,
                      style: TextStyle(color: cp.greyText, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          NewDefaultButton.secondary(
            height: AnswerButtons.height,
            label:
                offer.kind == LighterDayKind.saveStreak
                    ? loc.saveStreakLog
                    : loc.goalCheckInLower,
            onPressed: () async {
              // the main page doesn't bring the same sheet up again
              final store = await GoalCheckInStore.load();
              await store.markLighterShown(habitId);
              if (!context.mounted) return;
              // its sheet would only have the same button again
              if (offer.kind == LighterDayKind.saveStreak) {
                GoalCheckInFlow.openLogProgress(context, offer.habit);
                return;
              }
              await GoalCheckInFlow.showLighterDay(context, offer);
            },
          ),
        ],
      ),
    );
  }

  /// Ice for a streak at risk, as on the habit card. A moon when nothing was
  /// done yet, otherwise the arrow of a lower goal.
  Widget _icon(ColorProvider cp, LighterDayOffer offer) {
    final circle = cp.isDark ? cp.bg : cp.habitIconBg;
    if (offer.streakAtRisk != null) {
      return InsightCircle.icon(
        'ice-left',
        color: cp.rightBlueGradient,
        keepColors: true,
        iconSize: 32,
      );
    }
    if (offer.progress > 0) {
      return InsightCircle.icon(
        'decrease',
        color: circle,
        keepColors: true,
        iconSize: 24,
      );
    }
    return InsightCircle.icon('moon', color: circle, iconSize: 22);
  }
}
