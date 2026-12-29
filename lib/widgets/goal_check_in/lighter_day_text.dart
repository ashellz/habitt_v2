import 'package:flutter/widgets.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/services/lighter_day_policy.dart';
import 'package:habitt/util/goal_value_format.dart';
import 'package:provider/provider.dart';

/// What the evening offer says, on its sheet and in the habit's details.
({String title, String desc}) lighterDayText(
  BuildContext context,
  LighterDayOffer offer,
) {
  final loc = AppLocalizations.of(context)!;
  final singulars = context.read<StateProvider>().customSingulars;
  String fmt(int v) =>
      formatGoalValue(offer.habit, v, loc, customSingulars: singulars);
  final name = offer.habit.resolvedName(
    Localizations.localeOf(context).languageCode,
  );
  final isSave = offer.kind == LighterDayKind.saveStreak;

  final String title;
  final String desc;
  if (offer.streakAtRisk != null) {
    title =
        isSave
            ? loc.saveStreakTitle(offer.streakAtRisk!)
            : loc.lighterDayStreakTitle(offer.streakAtRisk!);
    desc =
        isSave
            ? loc.saveStreakDesc
            : loc.lighterDayStreakDesc(fmt(offer.values.first));
  } else if (offer.progress > 0) {
    title = loc.lighterDayTitle(fmt(offer.usualGoal));
    desc = loc.lighterDayDescPartial(fmt(offer.progress), fmt(offer.usualGoal));
  } else {
    title = loc.lighterDayTitleZero;
    desc =
        offer.missedYesterday
            ? loc.lighterDayDescZeroMissed(name)
            : loc.lighterDayDescZero;
  }
  return (title: title, desc: desc);
}
