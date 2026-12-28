import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/util/date_key.dart';

/// How often a miss of one habit turned into a longer break.
class HabitBreaks {
  const HabitBreaks({required this.total, required this.long});

  /// Misses that have ended, or are already long.
  final int total;

  /// Those that lasted [BounceBackAnalyzer.longBreak] planned days or more.
  final int long;

  /// Whether a nudge right after the first miss could help.
  bool get comesBackLate =>
      total >= BounceBackAnalyzer.minBreaks &&
      long / total >= BounceBackAnalyzer.minLongShare - 1e-9;
}

/// Rules in docs/advanced_stats.md.
class BounceBackAnalyzer {
  const BounceBackAnalyzer._();

  static const int windowDays = 180;
  static const int minBreaks = 5;
  static const int longBreak = 3;
  static const double minLongShare = 0.40;

  /// The breaks of every fixed-day habit that had any, in planned days.
  static Map<int, HabitBreaks> analyze(InsightHistory history) {
    final from = addCalendarDays(history.today, -windowDays);
    final days = history.between(from, history.today);
    final used = <DateTime>{
      for (final d in days)
        if (d.logged) monthStart(d.date),
    };

    final unused = [for (final d in days) !used.contains(monthStart(d.date))];

    final breaks = <int, HabitBreaks>{};
    for (final entry in history.habits.entries) {
      final id = entry.key;
      final found = <int>[];
      var started = false; // a completion was seen, so a miss has a beginning
      var length = 0;
      final everPaused =
          entry.value.isPaused == true || entry.value.pausedRanges.isNotEmpty;
      for (var i = 0; i < days.length; i++) {
        final d = days[i];
        final r = d.records[id];
        // a pause or an unused month says nothing about coming back
        if (unused[i] || (everPaused && entry.value.pausedOnDay(d.date))) {
          started = false;
          length = 0;
          continue;
        }
        if (r == null) continue;
        if (r.schedule != InsightSchedule.fixed) {
          started = false;
          length = 0;
        } else if (r.completed) {
          if (started && length > 0) found.add(length);
          started = true;
          length = 0;
        } else if (r.planned && started) {
          length++;
        }
      }
      // still missing: long enough to know it is a long one
      if (started && length >= longBreak) found.add(length);
      if (found.isEmpty) continue;
      breaks[id] = HabitBreaks(
        total: found.length,
        long: found.where((l) => l >= longBreak).length,
      );
    }
    return breaks;
  }
}
