import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/health_metric_type.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/util/custom_appearance.dart';
import 'package:habitt/util/date_key.dart';

import '../../fixtures/insights_factory.dart';

final _from = DateTime(2026, 11, 2); // a Monday
final _today = DateTime(2026, 11, 30);

List<int> _plannedDays(InsightHistory h, int id) => [
  for (final d in h.days)
    if (d.records[id]?.planned ?? false) d.date.day,
];

void main() {
  group('planned days', () {
    test('daily: every day', () {
      final h = insightHistory(_from, _today, {
        insightHabit(1, 'Read'): (_) => false,
      });
      expect(_plannedDays(h, 1), [for (var i = 2; i < 30; i++) i]);
    });

    test('fixed weekdays', () {
      final habit = insightHabit(
        1,
        'Workout',
        schedule: ScheduleType.weekly,
        weekdays: [1, 3],
      );
      final h = insightHistory(_from, _today, {habit: (_) => false});
      expect(_plannedDays(h, 1), [2, 4, 9, 11, 16, 18, 23, 25]);
    });

    test('fixed days of the month', () {
      final habit = insightHabit(
        1,
        'Rent',
        schedule: ScheduleType.monthly,
        monthDays: [5, 20],
      );
      final h = insightHistory(_from, _today, {habit: (_) => false});
      expect(_plannedDays(h, 1), [5, 20]);
    });

    test('every N days, from the copy and else from the live habit', () {
      final dates = buildCustomAppearance(
        anchor: DateTime(2026, 11, 3),
        intervalDays: 7,
      );
      final habit = insightHabit(
        1,
        'Plants',
        schedule: ScheduleType.custom,
        customDates: dates,
      );
      final days = insightDays(_from, _today, {habit: (_) => false});
      expect(
        _plannedDays(
          InsightHistory.build(days: days, habits: [habit], today: _today),
          1,
        ),
        [3, 10, 17, 24],
      );
      for (final d in days) {
        d.habits.single.customAppearance = [];
      }
      expect(
        _plannedDays(
          InsightHistory.build(days: days, habits: [habit], today: _today),
          1,
        ),
        [3, 10, 17, 24],
      );
    });

    test('any-day weekly: only the last days still needed', () {
      final habit = insightHabit(
        1,
        'Yoga',
        schedule: ScheduleType.weekly,
        weeklyTarget: 2,
      );
      final h = insightHistory(_from, DateTime(2026, 11, 9), {
        habit: (d) => d.day == 3,
      });
      // one of two done on Tuesday, so only Sunday is left as due
      expect(_plannedDays(h, 1), [8]);
      expect(h.days.first.records[1]!.schedule, InsightSchedule.anyDayWeekly);
      expect(h.days.first.records[1]!.plannedFixed, isFalse);
    });

    test('any-day monthly: only the last days still needed', () {
      final habit = insightHabit(
        1,
        'Call home',
        schedule: ScheduleType.monthly,
        monthlyTarget: 2,
      );
      final h = insightHistory(DateTime(2026, 10), DateTime(2026, 11), {
        habit: (_) => false,
      });
      expect(_plannedDays(h, 1), [30, 31]);
    });

    test('a changed schedule leaves earlier days alone', () {
      final habit = insightHabit(1, 'Read');
      final days = insightDays(_from, _today, {habit: (_) => false});
      habit
        ..scheduleType = ScheduleType.weekly
        ..selectedDaysAWeek = [1];
      final h = InsightHistory.build(
        days: days,
        habits: [habit],
        today: _today,
      );
      expect(_plannedDays(h, 1), hasLength(28));
    });

    test('nothing before the habit was created', () {
      final habit = insightHabit(1, 'Read', createdAt: DateTime(2026, 11, 20));
      final h = insightHistory(_from, _today, {habit: (_) => false});
      expect(_plannedDays(h, 1).first, 20);
    });

    test('calendar days stay right across clock changes', () {
      final h = insightHistory(DateTime(2026, 3, 1), DateTime(2026, 11, 1), {
        insightHabit(1, 'Read'): (_) => true,
      });
      expect(h.days, hasLength(245));
      expect(h.days.every((d) => d.date.hour == 0), isTrue);
      expect(
        h.between(DateTime(2026, 3, 1), DateTime(2026, 4, 1)),
        hasLength(31),
      );
      expect(
        h.between(DateTime(2026, 10, 1), DateTime(2026, 11, 1)),
        hasLength(31),
      );
    });
  });

  group('pauses', () {
    test('pausing today keeps the earlier days', () {
      final habit = insightHabit(1, 'Read');
      final days = insightDays(_from, _today, {habit: (_) => true});
      habit
        ..isPaused = true
        ..timestamps['isPaused'] = _today.toUtc();
      final h = InsightHistory.build(
        days: days,
        habits: [habit],
        today: _today,
      );
      expect(_plannedDays(h, 1), hasLength(28));
    });

    test('days inside an old pause are not planned', () {
      final habit = insightHabit(1, 'Read')
        ..pausedRanges = [
          DateTime(2026, 11, 10).toUtc(),
          DateTime(2026, 11, 15).toUtc(),
        ];
      final h = insightHistory(_from, _today, {habit: (_) => false});
      expect(_plannedDays(h, 1).where((d) => d >= 10 && d < 15), isEmpty);
      expect(_plannedDays(h, 1), contains(15));
    });
  });

  test('days the app filled in are not logged', () {
    final h = insightHistory(_from, _today, {
      insightHabit(1, 'Read'): (_) => true,
    }, away: (d) => d.day >= 10);
    expect(h.loggedDays(_from, _today), 8);
  });

  test('an off-schedule completion is completed but not planned', () {
    final habit = insightHabit(
      1,
      'Workout',
      schedule: ScheduleType.weekly,
      weekdays: [1],
    );
    final h = insightHistory(_from, _today, {habit: (d) => d.weekday == 2});
    final tuesday = h.days[1].records[1]!;
    expect(tuesday.completed, isTrue);
    expect(tuesday.planned, isFalse);
  });

  test('a reached lighter goal is completed, partial progress is not', () {
    final habit = Habit(
      id: 1,
      name: 'Read',
      iconPath: '📖',
      categoryId: 1,
      amount: 20,
      trackingType: HabitTrackingType.amount,
      createdAt: DateTime(2020),
    );
    Day day(int d, int amount) {
      final copy = habit.forDay()..amountCompleted = amount;
      copy.setDayGoal(5);
      return Day(date: DateTime(2026, 11, d), habits: [copy], timestamp: null);
    }

    final h = InsightHistory.build(
      days: [day(2, 5), day(3, 3)],
      habits: [habit],
      today: _today,
    );
    expect(h.days[0].records[1]!.completed, isTrue);
    expect(h.days[1].records[1]!.completed, isFalse);
    expect(h.days[1].records[1]!.hasProgress, isTrue);
    expect(h.days[1].logged, isTrue);
  });

  test('deleted habits are left out, skipped days are neither', () {
    final gone = insightHabit(1, 'Old')..isDeleted = true;
    final kept = insightHabit(2, 'Read');
    final days = insightDays(_from, _today, {
      gone: (_) => true,
      kept: (_) => false,
    });
    days.first.habits[1].skipped = true;
    final h = InsightHistory.build(
      days: days,
      habits: [gone, kept],
      today: _today,
    );
    expect(h.habits.keys, [2]);
    expect(h.days.every((d) => !d.records.containsKey(1)), isTrue);
    // the app was used that day all the same
    expect(h.days.first.logged, isTrue);
    expect(h.days.first.records[2]!.planned, isFalse);
  });

  test('optional is read from the day', () {
    final habit = insightHabit(1, 'Read', optional: true);
    final h = insightHistory(_from, _today, {habit: (_) => true});
    expect(h.days.first.records[1]!.optional, isTrue);
  });

  test('today and later are left out', () {
    final habit = insightHabit(1, 'Read');
    final h = InsightHistory.build(
      days: insightDays(_from, addCalendarDays(_today, 3), {
        habit: (_) => true,
      }),
      habits: [habit],
      today: DateTime(2026, 11, 30, 14, 30),
    );
    expect(h.days.last.date, DateTime(2026, 11, 29));
  });

  test('streaks forgive two misses in a row, like the app', () {
    final habit = insightHabit(1, 'Read');
    // done 2-8, missed 9-10, done 11-15, missed 16-18, done 19-20
    final h = insightHistory(_from, DateTime(2026, 11, 21), {
      habit: (d) => ![9, 10, 16, 17, 18].contains(d.day),
    });
    expect(h.bestStreak(1, _from, h.today).days, 12);
    expect(h.currentStreak(1), 2);
  });

  group('what was logged', () {
    InsightRecord record(Habit habit) =>
        InsightHistory.build(
          days: [
            Day(
              date: DateTime(2026, 11, 10),
              habits: [habit.forDay()],
              timestamp: DateTime(2026, 11, 10),
            ),
          ],
          habits: [habit],
          today: DateTime(2026, 11, 12),
        ).days.first.records[1]!;

    test('an amount with its label, a duration in seconds', () {
      final pages = record(
        insightHabit(1, 'Read')
          ..trackingType = HabitTrackingType.amount
          ..amount = 20
          ..amountLabel = 'Pages'
          ..amountCompleted = 12,
      );
      expect((pages.logged, pages.goal, pages.unit), (12, 20, 'pages'));
      final time = record(
        insightHabit(1, 'Read')
          ..trackingType = HabitTrackingType.duration
          ..duration = 1200
          ..durationCompleted = 600,
      );
      expect((time.logged, time.unit), (600, InsightHistory.timeUnit));
    });

    test('nothing to add up for sleep, times of day and plain habits', () {
      final sleep =
          insightHabit(1, 'Sleep')
            ..trackingType = HabitTrackingType.amount
            ..amount = 480
            ..amountCompleted = 450
            ..healthMetric = HealthMetricType.sleep;
      final bedtime =
          insightHabit(1, 'Bed')
            ..trackingType = HabitTrackingType.timeOfDay
            ..amount = 1320
            ..amountCompleted = 1300;
      expect(record(sleep).unit, isNull);
      expect(record(bedtime).unit, isNull);
      expect(record(insightHabit(1, 'Read')..completed = true).unit, isNull);
    });
  });

  test('three days without anything logged are time away, two are not', () {
    final h = insightHistory(_from, DateTime(2026, 11, 21), {
      insightHabit(1, 'Read'): (d) => ![5, 6, 11, 12, 13].contains(d.day),
    });
    final used = [for (final d in h.usedDays(_from, h.today)) d.date.day];
    expect(used, containsAll([5, 6]));
    expect(used.any([11, 12, 13].contains), isFalse);
    // also when only the end of it lies in the range
    expect(h.usedDays(DateTime(2026, 11, 13), h.today).first.date.day, 14);
  });
}
