import 'package:habitt/providers/stats_provider.dart'
    show DayCompletionStatus, kStreakMissTolerance;
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/util/date_key.dart';

/// A finished month or year.
class RecapPeriod {
  const RecapPeriod.month(this.year, int this.month);
  const RecapPeriod.year(this.year) : month = null;

  final int year;

  /// Null for a year.
  final int? month;

  bool get isYear => month == null;
  DateTime get from => DateTime(year, month ?? 1);
  DateTime get to => isYear ? DateTime(year + 1) : DateTime(year, month! + 1);
  RecapPeriod get previous => _shift(-1);
  RecapPeriod get next => _shift(1);

  RecapPeriod _shift(int by) {
    if (isYear) return RecapPeriod.year(year + by);
    final d = DateTime(year, month! + by);
    return RecapPeriod.month(d.year, d.month);
  }

  /// Stable name for the "seen" flags: `2026-11` or `2026`.
  String get key => isYear ? '$year' : '$year-${'$month'.padLeft(2, '0')}';

  @override
  bool operator ==(Object other) =>
      other is RecapPeriod && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => key;
}

/// One habit in one period.
class HabitPeriodStats {
  const HabitPeriodStats({
    required this.habitId,
    required this.completions,
    required this.done,
    required this.planned,
    required this.optional,
    required this.anyDay,
  });

  final int habitId;

  /// Every completion, also those on days it wasn't planned.
  final int completions;

  /// Planned times completed, out of [planned]. For an any-day habit the
  /// completions up to its target, out of the target.
  final int done;
  final int planned;

  /// Always optional, not only on some weekdays.
  final bool optional;
  final bool anyDay;

  double get rate => planned == 0 ? 0 : done / planned;
  int get percent => (rate * 100).round();
}

class HabitChange {
  const HabitChange(this.before, this.after);

  final HabitPeriodStats before;
  final HabitPeriodStats after;

  int get points => after.percent - before.percent;
}

/// How much of a habit was logged in a period, in its current unit.
class HabitTotal {
  const HabitTotal({
    required this.habitId,
    required this.value,
    required this.unit,
    this.before,
  });

  final int habitId;

  /// A count, or seconds when [isTime].
  final int value;
  final String unit;

  /// The period before, when both can be compared.
  final int? before;

  bool get isTime => unit == InsightHistory.timeUnit;
}

/// One bar of the completion trend. [percent] is null for an unused month.
class TrendMonth {
  const TrendMonth(this.month, this.percent);

  final DateTime month;
  final int? percent;
}

/// The weekday on which the most gets done.
class BestWeekday {
  const BestWeekday(this.weekday, this.percent);

  /// 1 is Monday.
  final int weekday;

  /// Share of the day's required habits done, on average.
  final int percent;
}

/// The longest streak of perfect days, with the days in between that don't
/// count but didn't end it either.
class PerfectRun {
  const PerfectRun(this.from, this.days);

  /// A perfect day, as is the last one.
  final DateTime from;

  /// Every day of it, true for a perfect one.
  final List<bool> days;

  int get count => days.where((d) => d).length;

  /// The day after the last one.
  DateTime get to => addCalendarDays(from, days.length);
}

class Recap {
  const Recap({
    required this.period,
    required this.quiet,
    required this.loggedDays,
    required this.totalDays,
    required this.completed,
    required this.percent,
    required this.perfectDays,
    required this.comparable,
    required this.previousPercent,
    required this.habitOfPeriod,
    required this.habitOfPeriodBefore,
    required this.mostDone,
    required this.top,
    required this.bestWeekday,
    required this.perfectRun,
    required this.longestStreakHabitId,
    required this.longestStreak,
    required this.streakStillGoing,
    required this.totals,
    required this.changes,
    required this.comparedHabits,
    required this.trend,
    required this.bestMonth,
    required this.dayRates,
    required this.unusedMonths,
  });

  final RecapPeriod period;

  /// Under [RecapAnalyzer.quietDays] logged days: only what was done is shown.
  final bool quiet;
  final int loggedDays;

  /// Days that count: from the first day with data, unused months left out.
  final int totalDays;
  final int completed;

  /// Share of planned required habits that were done, null if none was planned.
  final int? percent;
  final int perfectDays;

  /// Whether the period before was used enough to compare with.
  final bool comparable;
  final int? previousPercent;

  final HabitPeriodStats? habitOfPeriod;

  /// The same habit in the period before, when [comparable].
  final HabitPeriodStats? habitOfPeriodBefore;
  final HabitPeriodStats? mostDone;

  /// Year only: the habits completed most often, [mostDone] first.
  final List<HabitPeriodStats> top;

  /// Year only, null when no weekday stands out.
  final BestWeekday? bestWeekday;

  /// Year only, null without a perfect day.
  final PerfectRun? perfectRun;
  final int? longestStreakHabitId;
  final int longestStreak;

  /// Whether [longestStreak] was still going at the end of the period.
  final bool streakStillGoing;

  /// In the app's habit order: units can't be ranked.
  final List<HabitTotal> totals;
  final List<HabitChange> changes;

  /// How many habits could be compared with the period before.
  final int comparedHabits;
  final List<TrendMonth> trend;

  /// Year only.
  final DateTime? bestMonth;

  /// Share of the day's required habits done, for every day since the first one
  /// with data.
  final Map<DateTime, double> dayRates;

  /// Year only: months without a logged day, between used ones or after the
  /// first.
  final List<DateTime> unusedMonths;

  /// Year only: whether Plus adds something to its story.
  bool get hasReveal =>
      period.isYear && (habitOfPeriod != null || top.length > 1);

  /// Completed habits on a day that counts.
  double get perDay => totalDays == 0 ? 0 : completed / totalDays;

  int? get percentChange =>
      comparable && percent != null && previousPercent != null
          ? percent! - previousPercent!
          : null;

  bool get aboutTheSame =>
      percentChange != null && percentChange!.abs() < RecapAnalyzer.samePoints;
}

/// An entry of the past recaps list.
class PastPeriod {
  const PastPeriod(this.period, {required this.completed, required this.used});

  final RecapPeriod period;
  final int completed;

  /// False for a month nothing was logged in: listed, but there is no recap.
  final bool used;
}

/// Works out recaps from the history each time, nothing is stored. Rules in
/// docs/advanced_stats.md.
class RecapAnalyzer {
  RecapAnalyzer(this.history);

  final InsightHistory history;

  static const int quietDays = 10;
  static const int minYearDays = 30;
  static const int minYearDaysToCompare = 60;
  static const int minPlannedMonth = 8;
  static const int minPlannedYear = 30;
  static const int minHabitPercent = 50;
  static const int minChangePoints = 10;
  static const int samePoints = 5;
  static const int maxChanges = 3;
  static const int trendMonths = 6;
  static const int minMonthsForBest = 3;
  static const int maxTop = 5;

  /// How many of a weekday are needed to compare it, and how far above the
  /// average of all it has to be.
  static const int minWeekdays = 8;
  static const int minWeekdayPoints = 5;

  final Map<RecapPeriod, _PeriodStats> _stats = {};

  _PeriodStats _statsOf(RecapPeriod p) =>
      _stats.putIfAbsent(p, () => _PeriodStats(history, p));

  bool isFinished(RecapPeriod p) => !p.to.isAfter(history.today);

  /// Whether [p] has a recap: finished, and used enough.
  bool exists(RecapPeriod p) {
    if (!isFinished(p)) return false;
    final s = _statsOf(p);
    // something of a habit that still exists has to be there to show
    if (!s.anythingKept) return false;
    return p.isYear ? s.loggedDays >= minYearDays : s.loggedDays > 0;
  }

  bool _comparable(RecapPeriod p) {
    final min = p.isYear ? minYearDaysToCompare : quietDays;
    return _statsOf(p).loggedDays >= min &&
        _statsOf(p.previous).loggedDays >= min;
  }

  Recap? recap(RecapPeriod p) {
    if (!exists(p)) return null;
    final s = _statsOf(p);
    final before = _statsOf(p.previous);
    final quiet = !p.isYear && s.loggedDays < quietDays;
    final comparable = !quiet && _comparable(p);
    final minPlanned = p.isYear ? minPlannedYear : minPlannedMonth;

    final best =
        quiet ? null : _habitOfPeriod(s, before, comparable, minPlanned);
    HabitPeriodStats? mostDone;
    for (final h in s.habits.values) {
      if (h.completions > (mostDone?.completions ?? 0)) mostDone = h;
    }

    var streak = 0;
    int? streakId;
    var stillGoing = false;
    if (!quiet) {
      for (final id in history.habits.keys) {
        final best = history.bestStreak(id, p.from, p.to);
        if (best.days > streak) {
          streak = best.days;
          streakId = id;
          stillGoing = best.stillGoing;
        }
      }
    }

    final trend = quiet ? const <TrendMonth>[] : _trend(p);
    final ranked = [
      for (final t in trend)
        if (t.percent != null &&
            _statsOf(
                  RecapPeriod.month(t.month.year, t.month.month),
                ).loggedDays >=
                quietDays)
          t,
    ];
    DateTime? bestMonth;
    if (p.isYear && ranked.length >= minMonthsForBest) {
      bestMonth =
          ranked.reduce((a, b) => b.percent! > a.percent! ? b : a).month;
    }

    final compared =
        comparable ? _compared(s, before, minPlanned) : const <HabitChange>[];

    return Recap(
      period: p,
      quiet: quiet,
      loggedDays: s.loggedDays,
      totalDays: s.days.length,
      completed: s.completed,
      percent: s.percent,
      perfectDays: s.perfectDays,
      comparable: comparable,
      previousPercent: comparable ? before.percent : null,
      habitOfPeriod: best,
      habitOfPeriodBefore:
          comparable && best != null ? before.habits[best.habitId] : null,
      mostDone: mostDone,
      top: p.isYear ? _top(s) : const [],
      bestWeekday: p.isYear ? _bestWeekday(s) : null,
      perfectRun: p.isYear ? _perfectRun(p) : null,
      longestStreakHabitId: streakId,
      longestStreak: streak,
      streakStillGoing: stillGoing,
      totals: quiet ? const [] : _totals(s, comparable ? before : null),
      changes: _largest(compared),
      comparedHabits: compared.length,
      trend: trend,
      bestMonth: bestMonth,
      dayRates: s.dayRates,
      unusedMonths: s.unusedMonths,
    );
  }

  HabitPeriodStats? _habitOfPeriod(
    _PeriodStats s,
    _PeriodStats before,
    bool comparable,
    int minPlanned,
  ) {
    HabitPeriodStats? best;
    var bestScore = 0.0;
    for (final h in s.habits.values) {
      if (h.optional || h.planned < minPlanned) continue;
      if (h.percent < minHabitPercent) continue;
      final old = before.habits[h.habitId];
      final improved =
          comparable && old != null && old.planned >= minPlanned
              ? h.rate - old.rate
              : 0.0;
      final score = h.rate + (improved > 0 ? improved / 2 : 0);
      final better =
          best == null ||
          score > bestScore + 1e-9 ||
          ((score - bestScore).abs() <= 1e-9 &&
              h.completions > best.completions);
      if (better) {
        best = h;
        bestScore = score;
      }
    }
    return best;
  }

  List<HabitPeriodStats> _top(_PeriodStats s) {
    // sort() isn't stable, so equal habits keep the habit order explicitly
    final order = history.habits.keys.toList();
    final done =
        s.habits.values.where((h) => h.completions > 0).toList()..sort((a, b) {
          final byCount = b.completions.compareTo(a.completions);
          if (byCount != 0) return byCount;
          return order.indexOf(a.habitId).compareTo(order.indexOf(b.habitId));
        });
    return done.take(maxTop).toList();
  }

  /// From the days something was required on, unused months left out.
  BestWeekday? _bestWeekday(_PeriodStats s) {
    final rates = <int, List<double>>{};
    for (final d in s.plannedDays) {
      (rates[d.weekday] ??= []).add(s.dayRates[d]!);
    }
    if (rates.length < 2) return null;
    if (rates.values.any((r) => r.length < minWeekdays)) return null;
    double average(Iterable<double> r) => r.reduce((a, b) => a + b) / r.length;
    final averages = {for (final e in rates.entries) e.key: average(e.value)};
    final best = averages.entries.reduce((a, b) => b.value > a.value ? b : a);
    final all = average(rates.values.expand((r) => r));
    if ((best.value - all) * 100 < minWeekdayPoints) return null;
    return BestWeekday(best.key, (best.value * 100).round());
  }

  /// By the rule of the app's perfect days streak. The longest one that was
  /// running in [p], counted from its first day even when that is earlier.
  PerfectRun? _perfectRun(RecapPeriod p) {
    final start = history.start;
    if (start == null) return null;
    final days = history.between(start, p.to);
    final perfect = <bool>[];
    var best = 0, bestFrom = 0, bestTo = 0;
    var count = 0, from = 0, misses = 0;
    for (final (i, day) in days.indexed) {
      final status = _statusOf(day);
      perfect.add(status == DayCompletionStatus.perfect);
      if (perfect.last) {
        if (count == 0) from = i;
        count++;
        misses = 0;
        if (count > best && !day.date.isBefore(p.from)) {
          best = count;
          bestFrom = from;
          bestTo = i + 1;
        }
      } else if (status == DayCompletionStatus.miss &&
          ++misses > kStreakMissTolerance) {
        count = 0;
      }
    }
    return best == 0
        ? null
        : PerfectRun(days[bestFrom].date, perfect.sublist(bestFrom, bestTo));
  }

  static DayCompletionStatus _statusOf(InsightDay day) {
    final required = day.records.values.where(
      (r) => !r.optional && (r.planned || r.hasProgress),
    );
    if (required.isEmpty) return DayCompletionStatus.none;
    if (required.every((r) => r.completed)) return DayCompletionStatus.perfect;
    return required.every((r) => r.completed || r.hasProgress)
        ? DayCompletionStatus.partial
        : DayCompletionStatus.miss;
  }

  List<HabitTotal> _totals(_PeriodStats s, _PeriodStats? before) => [
    for (final h in history.habits.values)
      if (InsightHistory.unitOf(h) case final unit?)
        if (s.total(h.id, unit) case final now when now.value > 0)
          HabitTotal(
            habitId: h.id,
            value: now.value,
            unit: unit,
            before: switch (before?.total(h.id, unit)) {
              // days in another unit are missing from the sum
              final old? when now.whole && old.whole && old.value > 0 =>
                old.value,
              _ => null,
            },
          ),
  ];

  List<HabitChange> _compared(
    _PeriodStats s,
    _PeriodStats before,
    int minPlanned,
  ) => [
    for (final h in s.habits.values)
      if (before.habits[h.habitId] case final old?
          when h.planned >= minPlanned && old.planned >= minPlanned)
        HabitChange(old, h),
  ];

  List<HabitChange> _largest(List<HabitChange> compared) {
    final changes =
        compared.where((c) => c.points.abs() >= minChangePoints).toList();
    // sort() isn't stable, so equal changes keep the habit order explicitly
    final order = history.habits.keys.toList();
    changes.sort((a, b) {
      final bySize = b.points.abs().compareTo(a.points.abs());
      if (bySize != 0) return bySize;
      return order
          .indexOf(a.after.habitId)
          .compareTo(order.indexOf(b.after.habitId));
    });
    return changes.take(maxChanges).toList();
  }

  List<TrendMonth> _trend(RecapPeriod p) {
    final start = history.start;
    if (start == null) return const [];
    final months =
        p.isYear
            ? [for (var m = 1; m <= 12; m++) DateTime(p.year, m)]
            : [
              for (var i = trendMonths - 1; i >= 0; i--) monthStart(p.from, -i),
            ].where((m) => !m.isBefore(monthStart(start))).toList();
    return [
      for (final m in months)
        TrendMonth(m, _statsOf(RecapPeriod.month(m.year, m.month)).percent),
    ];
  }

  /// The recap to put first: last month's, or in January last year's.
  RecapPeriod? get latest {
    final lastMonth =
        RecapPeriod.month(history.today.year, history.today.month).previous;
    final lastYear = RecapPeriod.year(lastMonth.year);
    if (lastMonth.month == 12 && exists(lastYear)) return lastYear;
    return exists(lastMonth) ? lastMonth : null;
  }

  /// Every finished period with a recap except [latest], years first, newest
  /// first. Unused months between used ones are listed too.
  List<PastPeriod> past() {
    final start = history.start;
    if (start == null) return const [];
    final newest = latest;
    final years = <PastPeriod>[], months = <PastPeriod>[];
    for (var y = history.today.year - 1; y >= start.year; y--) {
      final p = RecapPeriod.year(y);
      if (p != newest && exists(p)) {
        years.add(PastPeriod(p, completed: _statsOf(p).completed, used: true));
      }
    }
    // unused months wait here until an older used one shows they lie between
    final waiting = <PastPeriod>[];
    var sawUsed = false;
    var p = RecapPeriod.month(history.today.year, history.today.month).previous;
    while (!p.from.isBefore(monthStart(start))) {
      if (exists(p)) {
        months.addAll(waiting);
        waiting.clear();
        sawUsed = true;
        if (p != newest) {
          months.add(
            PastPeriod(p, completed: _statsOf(p).completed, used: true),
          );
        }
      } else if (sawUsed) {
        waiting.add(PastPeriod(p, completed: 0, used: false));
      }
      p = p.previous;
    }
    return [...years, ...months];
  }

  /// The nearest recap of the same kind before or after [p], unused periods
  /// skipped.
  RecapPeriod? neighbour(RecapPeriod p, {required bool forward}) {
    final start = history.start;
    if (start == null) return null;
    var q = forward ? p.next : p.previous;
    while (forward ? isFinished(q) : q.to.isAfter(start)) {
      if (exists(q)) return q;
      q = forward ? q.next : q.previous;
    }
    return null;
  }

  /// No recap for last month because nothing was logged, though older days
  /// were.
  bool get lastMonthUnused {
    final last =
        RecapPeriod.month(history.today.year, history.today.month).previous;
    return !exists(last) &&
        history.start != null &&
        history.loggedDays(history.start!, last.from) > 0;
  }
}

class _PeriodStats {
  _PeriodStats(this.history, this.period) {
    _collect();
  }

  final InsightHistory history;
  final RecapPeriod period;

  final List<InsightDay> days = [];
  final Map<int, HabitPeriodStats> habits = {};
  final Map<DateTime, double> dayRates = {};

  /// Days on which at least one required habit was due or done.
  final List<DateTime> plannedDays = [];
  final List<DateTime> unusedMonths = [];
  int loggedDays = 0;
  int completed = 0;
  int perfectDays = 0;
  int _done = 0;
  int _planned = 0;
  bool anythingKept = false;

  /// What was logged of a habit in [unit]. Not [whole] when some of it was
  /// logged in another unit.
  ({int value, bool whole}) total(int id, String unit) {
    var value = 0;
    var whole = true;
    for (final d in days) {
      final r = d.records[id];
      if (r == null || r.logged <= 0) continue;
      if (r.unit == unit) {
        value += r.logged;
      } else {
        whole = false;
      }
    }
    return (value: value, whole: whole);
  }

  int? get percent => _planned == 0 ? null : (_done / _planned * 100).round();

  void _collect() {
    // unused months don't count against the period
    final used = <DateTime>[];
    for (var m = period.from; m.isBefore(period.to); m = monthStart(m, 1)) {
      final next = monthStart(m, 1);
      final monthDays = history.between(m, next);
      if (monthDays.any((d) => d.logged)) {
        days.addAll(monthDays);
        used.add(m);
      } else if (monthDays.isNotEmpty) {
        unusedMonths.add(m);
        for (final d in monthDays) {
          dayRates[d.date] = 0;
        }
      }
    }

    for (final day in days) {
      if (day.logged) loggedDays++;
      var required = 0, done = 0, planned = 0, plannedDone = 0;
      for (final r in day.records.values) {
        if (r.completed) completed++;
        anythingKept |= r.hasProgress;
        if (r.optional) continue;
        if (r.planned || r.hasProgress) {
          required++;
          if (r.completed) done++;
        }
        if (r.plannedFixed) {
          planned++;
          if (r.completed) plannedDone++;
        }
      }
      _planned += planned;
      _done += plannedDone;
      if (required > 0) plannedDays.add(day.date);
      if (required > 0 && done == required) perfectDays++;
      dayRates[day.date] = required == 0 ? 0 : done / required;
    }

    for (final id in history.habits.keys) {
      final h = _habit(id, used);
      if (h == null) continue;
      habits[id] = h;
      if (h.anyDay && !h.optional) {
        // fixed days of the same habit are already counted day by day
        final fixed =
            days.where((d) {
              final r = d.records[id];
              return r != null && r.plannedFixed;
            }).toList();
        _planned += h.planned - fixed.length;
        _done += h.done - fixed.where((d) => d.records[id]!.completed).length;
      }
    }
  }

  HabitPeriodStats? _habit(int id, List<DateTime> usedMonths) {
    var completions = 0, done = 0, planned = 0;
    InsightRecord? last;
    for (final d in days) {
      final r = d.records[id];
      if (r == null) continue;
      last = r;
      if (r.completed) completions++;
      if (r.plannedFixed) {
        planned++;
        if (r.completed) done++;
      }
    }

    var anyDay = false;
    void add(DateTime from, DateTime to, InsightSchedule kind) {
      final target = _targetFor(id, from, to, kind);
      if (target == null) return;
      final n =
          history
              .between(from, to)
              .where((d) => d.records[id]?.completed ?? false)
              .length;
      anyDay = true;
      planned += target;
      done += n < target ? n : target;
    }

    final anyDayMonths =
        history.anyDayHabits.contains(id) ? usedMonths : const <DateTime>[];
    for (final m in anyDayMonths) {
      final next = monthStart(m, 1);
      add(m, next, InsightSchedule.anyDayMonthly);
      // weeks count in the month they end in
      var sunday = addCalendarDays(m, 7 - m.weekday);
      while (sunday.isBefore(next)) {
        add(
          addCalendarDays(sunday, -6),
          addCalendarDays(sunday, 1),
          InsightSchedule.anyDayWeekly,
        );
        sunday = addCalendarDays(sunday, 7);
      }
    }

    if (last == null && planned == 0) return null;
    return HabitPeriodStats(
      habitId: id,
      completions: completions,
      done: done,
      planned: planned,
      optional: last?.alwaysOptional ?? history.habits[id]!.optional,
      anyDay: anyDay,
    );
  }

  /// The any-day target for a week or month, or null when the habit wasn't
  /// planned that way for all of it. A day it wasn't due on may hold no copy,
  /// so without any the live schedule decides.
  int? _targetFor(int id, DateTime from, DateTime to, InsightSchedule kind) {
    final habit = history.habits[id]!;
    int? target;
    var seen = false;
    for (final d in history.between(from, to)) {
      final r = d.records[id];
      if (r == null) continue;
      if (r.schedule != kind) return null;
      seen = true;
      target = r.target;
    }
    if (!seen) {
      if (InsightHistory.scheduleOf(habit) != kind) return null;
      target = InsightHistory.targetOf(habit);
    }
    if (history.start == null || from.isBefore(history.start!)) return null;
    return history.activeThroughout(habit, from, to) ? target : null;
  }
}
