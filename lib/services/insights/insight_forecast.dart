import 'dart:math' as math;

import 'package:habitt/models/habit.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/util/date_key.dart';

/// Likely completions this month, out of the month's planned days.
class MonthForecast {
  const MonthForecast({
    required this.habitId,
    required this.month,
    required this.low,
    required this.high,
    required this.planned,
    required this.done,
    required this.likely,
  });

  final int habitId;
  final DateTime month;
  final int low;
  final int high;
  final int planned;

  /// Already completed this month.
  final int done;

  /// The number to show, between [low] and [high].
  final int likely;
}

class MilestoneForecast {
  const MilestoneForecast({
    required this.habitId,
    required this.days,
    required this.date,
  });

  final int habitId;
  final int days;
  final DateTime date;
}

/// Rules in docs/advanced_stats.md.
class ForecastAnalyzer {
  const ForecastAnalyzer._();

  static const int windowDays = 56;
  static const int minPlanned = 28;
  static const int milestoneWithinDays = 31;
  static const double _tail = 0.10;
  static const List<int> _milestones = [7, 14, 30, 60, 100, 200];

  /// Whether the live schedule of a fixed-day habit includes [day].
  static bool isScheduled(Habit h, DateTime day) => switch (h.scheduleType) {
    ScheduleType.daily => true,
    ScheduleType.weekly => h.selectedDaysAWeek.contains(day.weekday),
    ScheduleType.monthly => h.selectedDaysAMonth.contains(day.day),
    ScheduleType.custom => h.customAppearance.contains(dateKey(day)),
  };

  static bool _eligible(Habit h) =>
      h.isPaused != true &&
      InsightHistory.scheduleOf(h) == InsightSchedule.fixed;

  /// Forecasts [preferredId] (the last habit of the month), else the habit
  /// with the most completions in the window that can be forecast.
  static MonthForecast? month(InsightHistory history, {int? preferredId}) {
    final window = history.between(
      addCalendarDays(history.today, -windowDays),
      history.today,
    );
    final done = <int, int>{}, planned = <int, int>{};
    for (final d in window) {
      d.records.forEach((id, r) {
        if (!r.plannedFixed) return;
        planned[id] = (planned[id] ?? 0) + 1;
        if (r.completed) done[id] = (done[id] ?? 0) + 1;
      });
    }
    final order = history.habits.keys.toList();
    final ids =
        order
            .where(
              (id) =>
                  _eligible(history.habits[id]!) &&
                  (planned[id] ?? 0) >= minPlanned,
            )
            .toList()
          ..sort((a, b) {
            if (a == preferredId || b == preferredId) {
              return a == b ? 0 : (a == preferredId ? -1 : 1);
            }
            final byDone = (done[b] ?? 0).compareTo(done[a] ?? 0);
            return byDone != 0
                ? byDone
                : order.indexOf(a).compareTo(order.indexOf(b));
          });
    if (ids.isEmpty) return null;
    final id = ids.first;

    final from = monthStart(history.today), to = monthStart(from, 1);
    var past = 0, pastDone = 0, left = 0;
    for (final d in history.between(from, history.today)) {
      final r = d.records[id];
      if (r == null || !r.plannedFixed) continue;
      past++;
      if (r.completed) pastDone++;
    }
    for (var d = history.today; d.isBefore(to); d = addCalendarDays(d, 1)) {
      if (isScheduled(history.habits[id]!, d)) left++;
    }
    if (left == 0) return null;

    final range = likelyRange(
      done: done[id] ?? 0,
      planned: planned[id]!,
      left: left,
    );
    final total = past + left;
    if (range.high - range.low > total / 2) return null;
    final expected =
        (left * ((done[id] ?? 0) + 1) / (planned[id]! + 2)).round();
    return MonthForecast(
      habitId: id,
      month: from,
      low: pastDone + range.low,
      high: pastDone + range.high,
      planned: total,
      done: pastDone,
      likely: pastDone + expected.clamp(range.low, range.high),
    );
  }

  /// The middle 80 % of a beta-binomial: how many of [left] planned days get
  /// done after [done] of [planned]. Wider when there is less to go on.
  static ({int low, int high}) likelyRange({
    required int done,
    required int planned,
    required int left,
  }) {
    final a = done + 1, b = planned - done + 1;
    // whole numbers, so the beta function is made of factorials
    double lnBeta(int x, int y) =>
        ConnectionAnalyzer.logFactorial(x - 1) +
        ConnectionAnalyzer.logFactorial(y - 1) -
        ConnectionAnalyzer.logFactorial(x + y - 1);
    double chance(int k) => math.exp(
      ConnectionAnalyzer.logFactorial(left) -
          ConnectionAnalyzer.logFactorial(k) -
          ConnectionAnalyzer.logFactorial(left - k) +
          lnBeta(k + a, left - k + b) -
          lnBeta(a, b),
    );
    var low = 0, high = left;
    var sum = 0.0;
    var lowSet = false;
    for (var k = 0; k <= left; k++) {
      sum += chance(k);
      if (!lowSet && sum > _tail) {
        low = k;
        lowSet = true;
      }
      if (sum >= 1 - _tail) {
        high = k;
        break;
      }
    }
    return (low: low, high: high);
  }

  static int nextMilestone(int streak) {
    for (final m in _milestones) {
      if (m > streak) return m;
    }
    return (streak ~/ 365 + 1) * 365;
  }

  /// The habit that can reach its next streak milestone soonest, if every
  /// planned day from today on is done.
  static MilestoneForecast? milestone(InsightHistory history) {
    MilestoneForecast? best;
    for (final entry in history.habits.entries) {
      if (!_eligible(entry.value)) continue;
      final streak = history.currentStreak(entry.key);
      if (streak < 1) continue;
      final target = nextMilestone(streak);
      var need = target - streak;
      if (need > milestoneWithinDays) continue;
      for (var i = 0; i < milestoneWithinDays; i++) {
        final day = addCalendarDays(history.today, i);
        if (!isScheduled(entry.value, day)) continue;
        if (--need > 0) continue;
        if (best == null || day.isBefore(best.date)) {
          best = MilestoneForecast(habitId: entry.key, days: target, date: day);
        }
        break;
      }
    }
    return best;
  }
}
