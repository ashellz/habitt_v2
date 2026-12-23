import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/util/date_key.dart';

/// How quickly the user is back after missing a habit.
class BounceBack {
  const BounceBack({
    required this.next,
    required this.second,
    required this.later,
    this.slowestId,
    this.slowestAverage,
  });

  /// Misses that lasted 1, 2, and 3 or more planned days.
  final int next;
  final int second;
  final int later;
  final int? slowestId;

  /// Planned days until the slowest habit is done again.
  final double? slowestAverage;

  int get total => next + second + later;

  /// Whole percentages that add up to 100.
  List<int> get percents {
    final parts = [next, second, later];
    final exact = [for (final p in parts) p * 100 / total];
    final whole = [for (final e in exact) e.floor()];
    final order = [0, 1, 2]
      ..sort((a, b) => (exact[b] - whole[b]).compareTo(exact[a] - whole[a]));
    var rest = 100 - whole.reduce((a, b) => a + b);
    for (final i in order) {
      if (rest-- > 0) whole[i]++;
    }
    return whole;
  }
}

/// Rules in docs/advanced_stats.md.
class BounceBackAnalyzer {
  const BounceBackAnalyzer._();

  static const int windowDays = 180;
  static const int minMisses = 10;
  static const int minHabitMisses = 5;
  static const double minSlower = 1;
  static const int longMiss = 3;

  static BounceBack? analyze(InsightHistory history) {
    final from = addCalendarDays(history.today, -windowDays);
    final days = history.between(from, history.today);
    final used = <DateTime>{
      for (final d in days)
        if (d.logged) monthStart(d.date),
    };

    final unused = [for (final d in days) !used.contains(monthStart(d.date))];

    final lengths = <int, List<int>>{};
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
      if (started && length >= longMiss) found.add(length);
      if (found.isNotEmpty) lengths[id] = found;
    }

    final all = [for (final l in lengths.values) ...l];
    if (all.length < minMisses) return null;
    double average(List<int> l) => l.reduce((a, b) => a + b) / l.length;
    final overall = average(all);
    int? slowest;
    double? slowestAverage;
    lengths.forEach((id, l) {
      if (l.length < minHabitMisses) return;
      final a = average(l);
      if (a < overall + minSlower - 1e-9) return;
      if (slowestAverage == null || a > slowestAverage!) {
        slowest = id;
        slowestAverage = a;
      }
    });
    return BounceBack(
      next: all.where((l) => l == 1).length,
      second: all.where((l) => l == 2).length,
      later: all.where((l) => l >= longMiss).length,
      slowestId: slowest,
      slowestAverage: slowestAverage,
    );
  }
}
