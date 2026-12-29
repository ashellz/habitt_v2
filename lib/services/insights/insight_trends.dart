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
    required this.easing,
    required this.low,
    required this.comparable,
    required this.daysSoFar,
  });

  /// Largest rise first, then the highest rate.
  final List<HabitTrend> goingWell;

  /// Largest fall first.
  final List<HabitTrend> slipping;

  /// Falls too small to be called slipping: a third of all weeks has one by
  /// chance. Only offered among the ideas for a focus. Largest fall first.
  final List<HabitTrend> easing;

  /// Done on few of their days without a fall, lowest rate first. Also only
  /// for a focus.
  final List<HabitTrend> low;

  /// Both periods were used enough to say that something slips.
  final bool comparable;

  /// Days since the first one stored, up to [TrendAnalyzer.neededDays].
  final int daysSoFar;

  bool get tooNew => daysSoFar < TrendAnalyzer.neededDays;
}

/// A weekday, or the weekend, on which a habit clearly fails more often.
class WeekdayPattern {
  const WeekdayPattern({
    required this.habitId,
    required this.weekdays,
    required this.rate,
    required this.otherRate,
    required this.rates,
    required this.since,
    required this.daysLeft,
    this.canBeOptional = false,
  });

  final int habitId;

  /// One day, or Saturday and Sunday. 1 is Monday, as in [DateTime.weekday].
  final List<int> weekdays;
  final double rate;

  /// All other days together.
  final double otherRate;

  /// Monday first, null for a day it wasn't planned on.
  final List<double?> rates;

  /// First day that was counted.
  final DateTime since;

  /// The weekdays left when [weekdays] are taken off, null when its schedule
  /// has no weekdays to take them from.
  final List<int>? daysLeft;

  /// [weekdays] can be made optional instead: the habit isn't always.
  final bool canBeOptional;

  bool get isWeekend => weekdays.length > 1;
  double get gap => otherRate - rate;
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
  static const double minEasing = 0.20;
  static const double minRise = 0.30;
  static const double goodRate = 0.85;
  static const double lowRate = 0.60;

  /// Below this a habit was given up rather than neglected.
  static const double givenUpRate = 0.10;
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
    final easing = <HabitTrend>[], low = <HabitTrend>[];
    final daysSoFar =
        start == null
            ? 0
            : calendarDaysBetween(start, history.today).clamp(0, neededDays);
    if (history.loggedDays(middle, end) < minLoggedDays) {
      return TrendReport(
        goingWell: well,
        slipping: slipping,
        easing: easing,
        low: low,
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

      final fell =
          compared &&
          trend.change <= -minEasing + _eps &&
          lower(now.where((d) => d.date.isBefore(halfway))) &&
          lower(now.where((d) => !d.date.isBefore(halfway)));
      if (fell && trend.change <= -minFall + _eps) {
        slipping.add(trend);
      } else if (trend.rate >= goodRate - _eps ||
          trend.change >= minRise - _eps) {
        well.add(trend);
      } else if (fell) {
        easing.add(trend);
      } else if (daysSoFar >= periodDays &&
          trend.rate >= givenUpRate - _eps &&
          trend.rate <= lowRate + _eps) {
        low.add(trend);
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
    int byFall(HabitTrend a, HabitTrend b) {
      final byChange = a.change.compareTo(b.change);
      return byChange != 0 ? byChange : inOrder(a, b);
    }

    slipping.sort(byFall);
    easing.sort(byFall);
    low.sort((a, b) {
      final byRate = a.rate.compareTo(b.rate);
      return byRate != 0 ? byRate : inOrder(a, b);
    });
    return TrendReport(
      goingWell: well.take(maxShown).toList(),
      slipping: slipping.take(maxShown).toList(),
      easing: [...slipping.skip(maxShown), ...easing],
      low: low,
      comparable: comparable,
      daysSoFar: daysSoFar,
    );
  }

  /// The pattern that stands out most of [weekdays].
  static WeekdayPattern? strongest(Iterable<WeekdayPattern> patterns) =>
      patterns.fold(null, (a, b) => a == null || b.gap > a.gap ? b : a);

  /// For each habit the weekday that stands out most in the [weekdayWindow]
  /// days before [end], the first day of a month. The weekend when that is a
  /// Saturday or Sunday and the other one stands out too. Days taken off or made
  /// optional since then don't count.
  static Map<int, WeekdayPattern> weekdays(
    InsightHistory history,
    DateTime end,
  ) {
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

    final found = <int, WeekdayPattern>{};
    compared.forEach((id, own) {
      final habit = history.habits[id]!;
      final onDays =
          habit.scheduleType == ScheduleType.weekly
              ? habit.selectedDaysAWeek
              : const [1, 2, 3, 4, 5, 6, 7];

      PairCounts split(
        List<int> weekdays,
        Iterable<({int day, bool done, DateTime date})> part,
      ) {
        var done = 0, total = 0, otherDone = 0, otherTotal = 0;
        for (final d in part) {
          if (weekdays.contains(d.day)) {
            total++;
            if (d.done) done++;
          } else {
            otherTotal++;
            if (d.done) otherDone++;
          }
        }
        return PairCounts(done, total, otherDone, otherTotal);
      }

      final weak = <int, double>{};
      for (final weekday in onDays) {
        if (habit.optionalDays.contains(weekday)) continue;
        final c = split([weekday], own);
        if (c.withTotal < minPlanned || c.withoutTotal < minPlanned) continue;
        if (c.gap! > -minWeekdayGap + _eps) continue;
        final middle = own.length ~/ 2;
        final halves = [
          split([weekday], own.take(middle)),
          split([weekday], own.skip(middle)),
        ];
        if (halves.any((h) => (h.gap ?? 0) >= 0)) continue;
        if (ConnectionAnalyzer.fisherExact(c) >
            chance / (compared.length * 7)) {
          continue;
        }
        weak[weekday] = c.gap!;
      }
      if (weak.isEmpty) return;

      const weekend = [DateTime.saturday, DateTime.sunday];
      final worst = weak.keys.reduce((a, b) => weak[b]! < weak[a]! ? b : a);
      final days =
          weekend.contains(worst) && weekend.every(weak.containsKey)
              ? weekend
              : [worst];
      final c = split(days, own);
      // planned on nothing else
      if (c.withoutTotal == 0) return;

      final canTakeOff =
          habit.scheduleType == ScheduleType.daily ||
          habit.scheduleType == ScheduleType.weekly;
      final left = [
        for (final d in onDays)
          if (!days.contains(d)) d,
      ]..sort();
      found[id] = WeekdayPattern(
        habitId: id,
        weekdays: days,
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
        canBeOptional: canTakeOff && left.isNotEmpty && !habit.optional,
      );
    });
    return found;
  }
}
