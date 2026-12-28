import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/util/date_key.dart';

/// One habit in the last 4 weeks, against the 4 before.
class HabitTrend {
  const HabitTrend({
    required this.habitId,
    required this.done,
    required this.planned,
    this.before,
  });

  final int habitId;
  final int done;
  final int planned;

  /// Rate of the 4 weeks before, null when there is too little of them.
  final double? before;

  double get rate => done / planned;
  double get change => before == null ? 0 : rate - before!;
}

class TrendReport {
  const TrendReport({
    required this.goingWell,
    required this.slipping,
    required this.comparable,
    required this.daysSoFar,
  });

  /// Largest rise first, then the highest rate.
  final List<HabitTrend> goingWell;

  /// Largest fall first.
  final List<HabitTrend> slipping;

  /// Both periods were used enough to say that something slips.
  final bool comparable;

  /// Days since the first one stored, up to [TrendAnalyzer.neededDays].
  final int daysSoFar;

  bool get tooNew => daysSoFar < TrendAnalyzer.neededDays;
}

/// A weekday on which a habit clearly fails more often.
class WeekdayPattern {
  const WeekdayPattern({
    required this.habitId,
    required this.weekday,
    required this.rate,
    required this.otherRate,
    required this.rates,
    required this.since,
    required this.daysLeft,
  });

  final int habitId;

  /// 1 is Monday, as in [DateTime.weekday].
  final int weekday;
  final double rate;

  /// All other days together.
  final double otherRate;

  /// Monday first, null for a day it wasn't planned on.
  final List<double?> rates;

  /// First day that was counted.
  final DateTime since;

  /// The weekdays left when this one is taken off, null when its schedule has
  /// no weekdays to take one from.
  final List<int>? daysLeft;
}

/// What goes well, what slips and which weekday fails. Rules and simulations in
/// docs/advanced_stats.md.
class TrendAnalyzer {
  const TrendAnalyzer._();

  static const int periodDays = 28;
  static const int neededDays = periodDays * 2;
  static const int minLoggedDays = 10;
  static const int minPlanned = 8;
  static const double minFall = 0.30;
  static const double minRise = 0.30;
  static const double goodRate = 0.85;
  static const int maxShown = 3;

  static const int weekdayWindow = 180;
  static const double minWeekdayGap = 0.25;
  static const double chance = 0.01;
  static const double _eps = 1e-9;

  /// The Monday of [today]'s week: results stay the same until the next one.
  static DateTime weekStart(DateTime today) =>
      addCalendarDays(today, 1 - today.weekday);

  static ({int done, int planned}) count(int id, Iterable<InsightDay> days) {
    var done = 0, planned = 0;
    for (final d in days) {
      final r = d.records[id];
      if (r == null || !r.plannedFixed) continue;
      planned++;
      if (r.completed) done++;
    }
    return (done: done, planned: planned);
  }

  /// Looks at the 8 weeks before [end], a Monday.
  static TrendReport analyze(InsightHistory history, DateTime end) {
    final middle = addCalendarDays(end, -periodDays);
    final from = addCalendarDays(end, -neededDays);
    final halfway = addCalendarDays(end, -periodDays ~/ 2);
    final start = history.start;
    final comparable =
        history.loggedDays(middle, end) >= minLoggedDays &&
        history.loggedDays(from, middle) >= minLoggedDays;

    final well = <HabitTrend>[], slipping = <HabitTrend>[];
    final daysSoFar =
        start == null
            ? 0
            : calendarDaysBetween(start, history.today).clamp(0, neededDays);
    if (history.loggedDays(middle, end) < minLoggedDays) {
      return TrendReport(
        goingWell: well,
        slipping: slipping,
        comparable: false,
        daysSoFar: daysSoFar,
      );
    }

    final now = history.usedDays(middle, end);
    final before = history.usedDays(from, middle);
    for (final habit in history.habits.values) {
      if (habit.isPaused == true) continue;
      final n = count(habit.id, now);
      if (n.planned < minPlanned) continue;
      final b = count(habit.id, before);
      final compared = comparable && b.planned >= minPlanned;
      final trend = HabitTrend(
        habitId: habit.id,
        done: n.done,
        planned: n.planned,
        before: compared ? b.done / b.planned : null,
      );
      bool lower(Iterable<InsightDay> half) {
        final h = count(habit.id, half);
        return h.planned > 0 && h.done / h.planned < trend.before!;
      }

      if (compared &&
          trend.change <= -minFall + _eps &&
          lower(now.where((d) => d.date.isBefore(halfway))) &&
          lower(now.where((d) => !d.date.isBefore(halfway)))) {
        slipping.add(trend);
      } else if (trend.rate >= goodRate - _eps ||
          trend.change >= minRise - _eps) {
        well.add(trend);
      }
    }

    // List.sort isn't stable, so ties keep the app's habit order explicitly
    final order = history.habits.keys.toList();
    int inOrder(HabitTrend a, HabitTrend b) =>
        order.indexOf(a.habitId).compareTo(order.indexOf(b.habitId));
    double rise(HabitTrend t) => t.change >= minRise - _eps ? t.change : 0;
    well.sort((a, b) {
      final byRise = rise(b).compareTo(rise(a));
      if (byRise != 0) return byRise;
      final byRate = b.rate.compareTo(a.rate);
      return byRate != 0 ? byRate : inOrder(a, b);
    });
    slipping.sort((a, b) {
      final byFall = a.change.compareTo(b.change);
      return byFall != 0 ? byFall : inOrder(a, b);
    });
    return TrendReport(
      goingWell: well.take(maxShown).toList(),
      slipping: slipping.take(maxShown).toList(),
      comparable: comparable,
      daysSoFar: daysSoFar,
    );
  }

  /// The weekday that stands out most in the [weekdayWindow] days before [end],
  /// the first day of a month. Days taken off since then don't count.
  static WeekdayPattern? weekday(InsightHistory history, DateTime end) {
    final days = history.usedDays(addCalendarDays(end, -weekdayWindow), end);
    final compared = <int, List<({int day, bool done, DateTime date})>>{};
    for (final habit in history.habits.values) {
      if (habit.isPaused == true) continue;
      final own = [
        for (final d in days)
          if (d.records[habit.id] case final r? when r.plannedFixed)
            (day: d.date.weekday, done: r.completed, date: d.date),
      ];
      if (own.isNotEmpty) compared[habit.id] = own;
    }

    WeekdayPattern? best;
    compared.forEach((id, own) {
      final habit = history.habits[id]!;
      for (var weekday = 1; weekday <= 7; weekday++) {
        final onDays =
            habit.scheduleType == ScheduleType.weekly
                ? habit.selectedDaysAWeek
                : const [1, 2, 3, 4, 5, 6, 7];
        if (!onDays.contains(weekday)) continue;

        PairCounts split(Iterable<({int day, bool done, DateTime date})> part) {
          var done = 0, total = 0, otherDone = 0, otherTotal = 0;
          for (final d in part) {
            if (d.day == weekday) {
              total++;
              if (d.done) done++;
            } else {
              otherTotal++;
              if (d.done) otherDone++;
            }
          }
          return PairCounts(done, total, otherDone, otherTotal);
        }

        final c = split(own);
        if (c.withTotal < minPlanned || c.withoutTotal < minPlanned) continue;
        if (c.gap! > -minWeekdayGap + _eps) continue;
        final middle = own.length ~/ 2;
        final halves = [split(own.take(middle)), split(own.skip(middle))];
        if (halves.any((h) => (h.gap ?? 0) >= 0)) continue;
        if (ConnectionAnalyzer.fisherExact(c) >
            chance / (compared.length * 7)) {
          continue;
        }
        if (best != null && c.gap! >= best!.rate - best!.otherRate) continue;

        final canTakeOff =
            habit.scheduleType == ScheduleType.daily ||
            habit.scheduleType == ScheduleType.weekly;
        final left = [
          for (final d in onDays)
            if (d != weekday) d,
        ]..sort();
        best = WeekdayPattern(
          habitId: id,
          weekday: weekday,
          rate: c.withRate!,
          otherRate: c.withoutRate!,
          rates: [
            for (var d = 1; d <= 7; d++)
              switch (own.where((o) => o.day == d)) {
                final o when o.isEmpty => null,
                final o => o.where((e) => e.done).length / o.length,
              },
          ],
          since: own.first.date,
          daysLeft: canTakeOff && left.isNotEmpty ? left : null,
        );
      }
    });
    return best;
  }
}
