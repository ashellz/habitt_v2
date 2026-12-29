import 'package:flutter/foundation.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/health_metric_type.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/providers/stats_provider.dart'
    show DayCompletionStatus, computeCurrentStreak, kStreakMissTolerance;
import 'package:habitt/util/amount_label_preset.dart';
import 'package:habitt/util/date_key.dart';

/// How a habit is planned. Only [fixed] habits have days that can be compared.
enum InsightSchedule { fixed, anyDayWeekly, anyDayMonthly }

/// One habit on one past day.
class InsightRecord {
  const InsightRecord({
    required this.schedule,
    required this.planned,
    required this.completed,
    required this.hasProgress,
    required this.optional,
    required this.target,
    this.logged = 0,
    this.goal = 0,
    this.unit,
    bool? alwaysOptional,
  }) : alwaysOptional = alwaysOptional ?? optional;

  final InsightSchedule schedule;

  /// Due that day: scheduled, already created and not paused on that day. For
  /// an any-day habit: one of the last days still needed to reach its target.
  final bool planned;
  final bool completed;
  final bool hasProgress;
  final bool optional;

  /// Optional whatever the day, not only on some weekdays.
  final bool alwaysOptional;

  /// Times a week or month, any-day habits only.
  final int target;

  /// How much was logged, in [unit]: a count, or seconds.
  final int logged;

  /// The usual goal that day, in [unit].
  final int goal;

  /// The amount's label or [InsightHistory.timeUnit]. Null when the habit
  /// tracks nothing that can be added up.
  final String? unit;

  /// Planned on fixed days and due.
  bool get plannedFixed => planned && schedule == InsightSchedule.fixed;
}

class InsightDay {
  const InsightDay({
    required this.date,
    required this.logged,
    required this.records,
  });

  final DateTime date;

  /// At least one habit has progress. Days the app filled in by itself are
  /// stored with nothing done, so they are not logged.
  final bool logged;
  final Map<int, InsightRecord> records;
}

/// The past days in the form every insight reads. Built from the stored days
/// and the live habits, today left out. See docs/advanced_stats.md.
class InsightHistory {
  InsightHistory._(this.days, this.habits, this.today)
    : _index = {for (var i = 0; i < days.length; i++) days[i].date: i},
      anyDayHabits = {
        for (final h in habits.values)
          if (scheduleOf(h) != InsightSchedule.fixed) h.id,
        for (final d in days)
          for (final r in d.records.entries)
            if (r.value.schedule != InsightSchedule.fixed) r.key,
      };

  /// Oldest first, without gaps from the first stored day to yesterday.
  final List<InsightDay> days;

  /// Live habits that are not deleted, in display order.
  final Map<int, Habit> habits;
  final DateTime today;

  /// Habits that are or once were planned without fixed days.
  final Set<int> anyDayHabits;
  final Map<DateTime, int> _index;

  /// First day the app has anything stored for.
  DateTime? get start => days.isEmpty ? null : days.first.date;

  factory InsightHistory.build({
    required Iterable<Day> days,
    required Iterable<Habit> habits,
    required DateTime today,
  }) {
    final todayDate = DateTime(today.year, today.month, today.day);
    final live = {
      for (final h in habits)
        if (h.isDeleted != true) h.id: h,
    };
    final created = {
      for (final h in live.values) h.id: _dateOf(h.createdAt.toLocal()),
    };
    // building local dates is slow, so habits never paused skip the check
    final everPaused = {
      for (final h in live.values)
        if (h.isPaused == true || h.pausedRanges.isNotEmpty) h.id,
    };
    // a set per habit: the stored lists are long and looked up for every day
    final liveCustom = <int, Set<String>>{};

    final byDate = <DateTime, InsightDay>{};
    for (final day in days) {
      final date = _dateOf(day.date);
      if (!date.isBefore(todayDate)) continue;
      var logged = false;
      final records = <int, InsightRecord>{};
      for (final copy in day.habits) {
        final progress = copy.hasAnyProgress();
        logged |= progress;
        final habit = live[copy.id];
        if (habit == null || copy.isDeleted == true) continue;
        final active =
            !date.isBefore(created[copy.id]!) &&
            copy.isPaused != true &&
            !(everPaused.contains(copy.id) && habit.pausedOnDay(date));
        records[copy.id] = InsightRecord(
          schedule: scheduleOf(copy),
          planned:
              active &&
              !(copy.skipped && !copy.completed) &&
              _isDue(copy, habit, date, liveCustom),
          completed: copy.completed,
          hasProgress: progress,
          optional: copy.isOptionalOn(date),
          alwaysOptional: copy.optional,
          target: targetOf(copy),
          logged:
              copy.trackingType == HabitTrackingType.duration
                  ? copy.durationCompleted
                  : copy.amountCompleted,
          goal:
              copy.trackingType == HabitTrackingType.duration
                  ? copy.duration
                  : copy.amount,
          unit: unitOf(copy),
        );
      }
      byDate[date] = InsightDay(date: date, logged: logged, records: records);
    }

    final filled = <InsightDay>[];
    if (byDate.isNotEmpty) {
      var date = byDate.keys.reduce((a, b) => a.isBefore(b) ? a : b);
      while (date.isBefore(todayDate)) {
        filled.add(
          byDate[date] ??
              InsightDay(date: date, logged: false, records: const {}),
        );
        date = addCalendarDays(date, 1);
      }
    }
    return InsightHistory._(filled, live, todayDate);
  }

  /// Ready-made records, for simulations. [days] oldest first, without gaps.
  @visibleForTesting
  factory InsightHistory.of(
    List<InsightDay> days,
    Iterable<Habit> habits,
    DateTime today,
  ) => InsightHistory._(days, {for (final h in habits) h.id: h}, today);

  static DateTime _dateOf(DateTime d) => DateTime(d.year, d.month, d.day);

  static InsightSchedule scheduleOf(Habit h) {
    if (h.scheduleType == ScheduleType.weekly && h.selectedDaysAWeek.isEmpty) {
      return InsightSchedule.anyDayWeekly;
    }
    if (h.scheduleType == ScheduleType.monthly &&
        h.selectedDaysAMonth.isEmpty) {
      return InsightSchedule.anyDayMonthly;
    }
    return InsightSchedule.fixed;
  }

  static int targetOf(Habit h) => switch (scheduleOf(h)) {
    InsightSchedule.fixed => 0,
    InsightSchedule.anyDayWeekly => h.weeklyTarget,
    InsightSchedule.anyDayMonthly => h.monthlyTarget,
  };

  /// [InsightRecord.unit] of a habit that tracks time.
  static const String timeUnit = '#time';

  /// What [h]'s logged values count. Sleep and times of day hold minutes in
  /// their amount, which can't be added up to anything useful.
  static String? unitOf(Habit h) => switch (h.trackingType) {
    HabitTrackingType.duration => timeUnit,
    HabitTrackingType.amount when h.healthMetric != HealthMetricType.sleep =>
      AmountLabelPreset.canonicalize(h.amountLabel),
    _ => null,
  };

  /// Reads the schedule from that day's copy, so changing a schedule leaves the
  /// days before it alone.
  static bool _isDue(
    Habit copy,
    Habit live,
    DateTime date,
    Map<int, Set<String>> liveCustom,
  ) {
    switch (scheduleOf(copy)) {
      case InsightSchedule.anyDayWeekly:
        final since = addCalendarDays(date, 1 - date.weekday);
        final done = _countInPeriod(
          copy.timestamps['timesCompletedThisWeek'],
          copy.timesCompletedThisWeek,
          since,
          addCalendarDays(since, 7),
        );
        final owed = copy.weeklyTarget - done;
        return owed > 0 && owed >= 8 - date.weekday;
      case InsightSchedule.anyDayMonthly:
        final next = DateTime(date.year, date.month + 1);
        final done = _countInPeriod(
          copy.timestamps['timesCompletedThisMonth'],
          copy.timesCompletedThisMonth,
          DateTime(date.year, date.month),
          next,
        );
        final owed = copy.monthlyTarget - done;
        return owed > 0 && owed >= calendarDaysBetween(date, next);
      case InsightSchedule.fixed:
        return switch (copy.scheduleType) {
          ScheduleType.daily => true,
          ScheduleType.weekly => copy.selectedDaysAWeek.contains(date.weekday),
          ScheduleType.monthly => copy.selectedDaysAMonth.contains(date.day),
          ScheduleType.custom =>
            copy.customAppearance.isNotEmpty
                ? copy.customAppearance.contains(dateKey(date))
                : liveCustom
                    .putIfAbsent(live.id, () => live.customAppearance.toSet())
                    .contains(dateKey(date)),
        };
    }
  }

  static int _countInPeriod(
    DateTime? stamp,
    int count,
    DateTime from,
    DateTime to,
  ) {
    if (stamp == null) return 0;
    final day = _dateOf(stamp.toLocal());
    return day.isBefore(from) || !day.isBefore(to) ? 0 : count;
  }

  /// Days from [from] up to and without [to].
  List<InsightDay> between(DateTime from, DateTime to) {
    if (days.isEmpty) return const [];
    final first = days.first.date;
    final a = from.isBefore(first) ? 0 : _index[from] ?? days.length;
    final b = to.isAfter(days.last.date) ? days.length : _index[to] ?? 0;
    return a >= b ? const [] : days.sublist(a, b);
  }

  /// This many days in a row without anything logged are time away.
  static const int awayDays = 3;

  late final Set<DateTime> _away = () {
    final away = <DateTime>{};
    var empty = <DateTime>[];
    for (final d in [...days, null]) {
      if (d != null && !d.logged) {
        empty.add(d.date);
        continue;
      }
      if (empty.length >= awayDays) away.addAll(empty);
      empty = [];
    }
    return away;
  }();

  /// [between] without time away. A single day with nothing logged stays: it
  /// was missed.
  List<InsightDay> usedDays(DateTime from, DateTime to) => [
    for (final d in between(from, to))
      if (!_away.contains(d.date)) d,
  ];

  int loggedDays(DateTime from, DateTime to) =>
      between(from, to).where((d) => d.logged).length;

  /// Whether [habit] existed and wasn't paused on any day of the range, also
  /// for days that hold no copy of it.
  bool activeThroughout(Habit habit, DateTime from, DateTime to) {
    if (from.isBefore(_dateOf(habit.createdAt.toLocal()))) return false;
    if (habit.isPaused != true && habit.pausedRanges.isEmpty) return true;
    for (var d = from; d.isBefore(to); d = addCalendarDays(d, 1)) {
      if (habit.pausedOnDay(d)) return false;
    }
    return true;
  }

  List<DayCompletionStatus> _statuses(int habitId, Iterable<InsightDay> range) {
    return [
      for (final day in range)
        switch (day.records[habitId]) {
          null => DayCompletionStatus.none,
          final r when r.completed => DayCompletionStatus.perfect,
          final r when r.hasProgress => DayCompletionStatus.partial,
          final r when r.planned => DayCompletionStatus.miss,
          _ => DayCompletionStatus.none,
        },
    ];
  }

  final Map<int, List<int>> _runs = {};

  /// The habit's streak as it stood after each of [days], 0 without one. Same
  /// rule as [computeCurrentStreak].
  List<int> _runsOf(int habitId) => _runs.putIfAbsent(habitId, () {
    var run = 0, missesLeft = kStreakMissTolerance;
    return [
      for (final status in _statuses(habitId, days))
        switch (status) {
          DayCompletionStatus.perfect => () {
            missesLeft = kStreakMissTolerance;
            return ++run;
          }(),
          DayCompletionStatus.miss => () {
            if (run > 0 && missesLeft-- == 0) {
              run = 0;
              missesLeft = kStreakMissTolerance;
            }
            return run;
          }(),
          _ => run,
        },
    ];
  });

  /// The longest streak the habit reached on a day it was done from [from] up
  /// to [to], counted from its first day even when that is earlier, and
  /// whether that streak was still going at the end.
  ({int days, bool stillGoing}) bestStreak(
    int habitId,
    DateTime from,
    DateTime to,
  ) {
    final range = between(from, to);
    if (range.isEmpty) return (days: 0, stillGoing: false);
    final runs = _runsOf(habitId);
    final first = _index[range.first.date]!;
    var best = 0;
    for (var i = 0; i < range.length; i++) {
      final done = range[i].records[habitId]?.completed ?? false;
      if (done && runs[first + i] > best) best = runs[first + i];
    }
    return (
      days: best,
      stillGoing: best > 0 && runs[first + range.length - 1] == best,
    );
  }

  /// The streak running up to yesterday.
  int currentStreak(int habitId) =>
      computeCurrentStreak(_statuses(habitId, days)).streak;
}

/// First day of the month [offset] months from [date]'s.
DateTime monthStart(DateTime date, [int offset = 0]) =>
    DateTime(date.year, date.month + offset);
