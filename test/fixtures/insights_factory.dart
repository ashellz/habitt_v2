import 'dart:math';

import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/util/date_key.dart';

/// A live habit for insight tests, tracked by completion only.
Habit insightHabit(
  int id,
  String name, {
  ScheduleType schedule = ScheduleType.daily,
  List<int>? weekdays,
  List<int>? monthDays,
  List<String>? customDates,
  int weeklyTarget = 1,
  int monthlyTarget = 1,
  bool optional = false,
  List<int>? optionalDays,
  DateTime? createdAt,
}) => Habit(
  id: id,
  name: name,
  iconPath: '📖',
  categoryId: 1,
  notificationTimes: const [],
  optional: optional,
  optionalDays: optionalDays,
  scheduleType: schedule,
  selectedDaysAWeek: weekdays,
  selectedDaysAMonth: monthDays,
  customAppearance: customDates,
  weeklyTarget: weeklyTarget,
  monthlyTarget: monthlyTarget,
  createdAt: createdAt ?? DateTime(2020),
);

/// One stored day per calendar day from [from] up to and without [to], holding
/// a copy of every habit in [done]; [done] says whether it was completed. Days
/// in [away] are stored the way the app fills in days it wasn't opened on:
/// there, with nothing done. [logged] is how much of a goal was done, null for
/// habits without one.
List<Day> insightDays(
  DateTime from,
  DateTime to,
  Map<Habit, bool Function(DateTime day)> done, {
  bool Function(DateTime day)? away,
  int? Function(Habit habit, DateTime day)? logged,
}) {
  final counts = <int, Map<String, int>>{};
  final days = <Day>[];
  for (var d = from; d.isBefore(to); d = addCalendarDays(d, 1)) {
    final gone = away?.call(d) ?? false;
    final copies = <Habit>[];
    done.forEach((habit, isDone) {
      final copy = habit.forDay()..completed = !gone && isDone(d);
      if (logged?.call(habit, d) case final value? when !gone) {
        if (habit.trackingType == HabitTrackingType.duration) {
          copy.durationCompleted = value;
        } else {
          copy.amountCompleted = value;
        }
      }
      // the counters the app keeps for any-day habits
      final week = 'w${dateKey(addCalendarDays(d, 1 - d.weekday))}';
      final month = 'm${d.year}-${d.month}';
      final c = counts.putIfAbsent(habit.id, () => {});
      if (copy.completed) {
        c[week] = (c[week] ?? 0) + 1;
        c[month] = (c[month] ?? 0) + 1;
      }
      copy.timesCompletedThisWeek = c[week] ?? 0;
      copy.timesCompletedThisMonth = c[month] ?? 0;
      copy.timestamps['timesCompletedThisWeek'] = d.toUtc();
      copy.timestamps['timesCompletedThisMonth'] = d.toUtc();
      copies.add(copy);
    });
    days.add(
      Day(date: d, habits: copies, timestamp: d.toUtc(), isAutoCreated: gone),
    );
  }
  return days;
}

InsightHistory insightHistory(
  DateTime from,
  DateTime today,
  Map<Habit, bool Function(DateTime day)> done, {
  bool Function(DateTime day)? away,
}) => InsightHistory.build(
  days: insightDays(from, today, done, away: away),
  habits: done.keys,
  today: today,
);

/// Done on the first [n] planned days of every ten.
bool Function(DateTime) everyTen(int n) =>
    (d) => calendarDaysBetween(DateTime(2020), d) % 10 < n;

/// Done with probability [p], the same every run.
bool Function(DateTime) chanceOf(double p, int seed) {
  final random = Random(seed);
  final known = <DateTime, bool>{};
  return (d) => known.putIfAbsent(d, () => random.nextDouble() < p);
}

/// Two years of a realistic user, used by screens and the time budget: Walk and
/// Read go together, Workout and Meditate rather don't, August is empty.
Map<Habit, bool Function(DateTime)> sampleHabits() {
  final r = Random(7);
  final memo = <String, bool>{};
  bool roll(String key, double p) =>
      memo.putIfAbsent(key, () => r.nextDouble() < p);
  final walk = insightHabit(1, 'Walk')..iconPath = '🚶';
  final read = insightHabit(2, 'Read')..iconPath = '📖';
  final water = insightHabit(3, 'Drink water')..iconPath = '💧';
  final workout = insightHabit(
    4,
    'Workout',
    schedule: ScheduleType.weekly,
    weekdays: [1, 3, 5],
  )..iconPath = '🏋️';
  final meditate = insightHabit(5, 'Meditate')..iconPath = '🧘';
  final yoga = insightHabit(
    6,
    'Yoga',
    schedule: ScheduleType.weekly,
    weeklyTarget: 3,
  )..iconPath = '🤸';
  bool walked(DateTime d) => roll('walk$d', .7);
  return {
    walk: walked,
    read: (d) => roll('read$d', walked(d) ? .9 : .4),
    water: (d) => roll('water$d', .92),
    workout: (d) => [1, 3, 5].contains(d.weekday) && roll('workout$d', .7),
    meditate: (d) => roll('meditate$d', .6),
    yoga: (d) => roll('yoga$d', .35),
  };
}

/// Everything Insights can find, up to Monday 7 December 2026: Push-ups go
/// with better days, Meditate slips and stops near 10 of 20 minutes, Read
/// rarely happens on Saturdays, Stretch went up.
({
  Map<Habit, bool Function(DateTime)> done,
  int? Function(Habit habit, DateTime day) logged,
})
adviceHabits() {
  final r = Random(11);
  final memo = <String, double>{};
  double roll(String key, DateTime d) =>
      memo.putIfAbsent('$key$d', r.nextDouble);
  bool pushed(DateTime d) => roll('push', d) < .6;
  bool with_(String key, DateTime d, {double yes = .92, double no = .45}) =>
      roll(key, d) < (pushed(d) ? yes : no);
  final slip = DateTime(2026, 11, 9);

  final push =
      insightHabit(1, 'Push-ups')
        ..iconPath = '💪'
        ..trackingType = HabitTrackingType.amount
        ..amount = 40
        ..amountLabel = 'push-ups';
  final meditate =
      insightHabit(2, 'Meditate')
        ..iconPath = '🧘'
        ..trackingType = HabitTrackingType.duration
        ..duration = 20 * 60;
  final read = insightHabit(3, 'Read')..iconPath = '📖';
  final water = insightHabit(4, 'Drink water')..iconPath = '💧';
  final teeth = insightHabit(5, 'Brush teeth')..iconPath = '🪥';
  final stretch = insightHabit(6, 'Stretch')..iconPath = '🤸';
  bool meditated(DateTime d) =>
      d.isBefore(slip)
          ? with_('meditate', d, yes: .95, no: .7)
          : roll('meditate', d) < .15;

  return (
    done: {
      push: pushed,
      meditate: meditated,
      read: (d) => d.weekday == 6 ? roll('read', d) < .25 : with_('read', d),
      water: (d) => with_('water', d),
      teeth: (_) => true,
      stretch:
          (d) =>
              d.isBefore(slip)
                  ? with_('stretch', d, yes: .65, no: .2)
                  : roll('stretch', d) < .95,
    },
    logged:
        (h, d) => switch (h.id) {
          1 => pushed(d) ? 40 : (roll('some', d) < .3 ? 15 : 0),
          2 =>
            meditated(d)
                ? 20 * 60
                : (d.isBefore(slip) ? 0 : (8 + d.day % 5) * 60),
          _ => null,
        },
  );
}
