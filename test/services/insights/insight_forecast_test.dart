import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/services/insights/insight_forecast.dart';

import '../../fixtures/insights_factory.dart';

final _dec1 = DateTime(2026, 12, 1);

void main() {
  test('a range out of the month at the start of it', () {
    final h = insightHistory(DateTime(2026, 9), _dec1, {
      insightHabit(1, 'Read'): everyTen(8),
    });
    final f = ForecastAnalyzer.month(h)!;
    expect(f.planned, 31);
    expect(f.low, lessThan(25));
    expect(f.high, greaterThan(25));
    expect(f.high, lessThanOrEqualTo(31));
  });

  test('during the month it adds what is done', () {
    final h = insightHistory(DateTime(2026, 9), DateTime(2026, 12, 11), {
      insightHabit(1, 'Read'): (d) => d.month != 12 || d.day <= 9,
    });
    final f = ForecastAnalyzer.month(h)!;
    expect(f.planned, 31);
    expect(f.low, greaterThanOrEqualTo(9));
    expect(f.high, lessThanOrEqualTo(9 + 21));
  });

  test('takes the preferred habit, else the most completed one', () {
    final h = insightHistory(DateTime(2026, 9), _dec1, {
      insightHabit(1, 'Read'): everyTen(8),
      insightHabit(2, 'Water'): everyTen(9),
    });
    expect(ForecastAnalyzer.month(h)!.habitId, 2);
    expect(ForecastAnalyzer.month(h, preferredId: 1)!.habitId, 1);
    expect(ForecastAnalyzer.month(h, preferredId: 99)!.habitId, 2);
  });

  test('none without 28 planned days, for any-day or paused habits', () {
    final short = insightHistory(DateTime(2026, 11, 4), _dec1, {
      insightHabit(1, 'Read'): (_) => true,
    });
    expect(ForecastAnalyzer.month(short), isNull);
    final anyDay = insightHistory(DateTime(2026, 9), _dec1, {
      insightHabit(1, 'Yoga', schedule: ScheduleType.weekly, weeklyTarget: 5):
          (_) => true,
    });
    expect(ForecastAnalyzer.month(anyDay), isNull);
    final paused = insightHistory(DateTime(2026, 9), _dec1, {
      insightHabit(1, 'Read')..isPaused = true: (_) => true,
    });
    expect(ForecastAnalyzer.month(paused), isNull);
  });

  test('none when the range says too little', () {
    // one planned day left, done half of the time: 0 to 1 of 1
    final h = insightHistory(DateTime(2026, 9), _dec1, {
      insightHabit(1, 'Rent', schedule: ScheduleType.monthly, monthDays: [31]):
          (_) => true,
    });
    expect(ForecastAnalyzer.month(h), isNull);
    expect(ForecastAnalyzer.likelyRange(done: 14, planned: 28, left: 1), (
      low: 0,
      high: 1,
    ));
  });

  test('simulation: at least 75 % of months end inside the range', () {
    final random = Random(42);
    var inside = 0, width = 0;
    const months = 4000;
    for (var i = 0; i < months; i++) {
      final p = .3 + random.nextDouble() * .65;
      int draw(int n) => List.generate(
        n,
        (_) => random.nextDouble() < p ? 1 : 0,
      ).reduce((a, b) => a + b);
      final r = ForecastAnalyzer.likelyRange(
        done: draw(56),
        planned: 56,
        left: 30,
      );
      final actual = draw(30);
      if (actual >= r.low && actual <= r.high) inside++;
      width += r.high - r.low;
    }
    // ignore: avoid_print
    print('inside ${inside / months}, average width ${width / months}');
    expect(inside / months, greaterThanOrEqualTo(.75));
  });

  group('milestone', () {
    test('the soonest one, with its date', () {
      final h = insightHistory(DateTime(2026, 11), _dec1, {
        insightHabit(1, 'Read'): (d) => d.day >= 28,
        insightHabit(2, 'Water'): (d) => d.day >= 23,
      });
      final m = ForecastAnalyzer.milestone(h)!;
      // 8 in a row on 30 November, 14 on 6 December
      expect((m.habitId, m.days, m.date), (1, 7, DateTime(2026, 12, 4)));
    });

    test('counts planned days', () {
      final h = insightHistory(DateTime(2026, 11), _dec1, {
        insightHabit(
              1,
              'Workout',
              schedule: ScheduleType.weekly,
              weekdays: [1],
            ):
            (d) => d.day >= 9 && d.weekday == 1,
      });
      // four done by 30 November, three more Mondays
      expect(ForecastAnalyzer.milestone(h)!.date, DateTime(2026, 12, 21));
    });

    test('none without a streak or further than 31 days away', () {
      final broken = insightHistory(DateTime(2026, 11), _dec1, {
        insightHabit(1, 'Read'): (d) => d.day < 20,
      });
      expect(ForecastAnalyzer.milestone(broken), isNull);
      final far = insightHistory(DateTime(2026, 8), _dec1, {
        insightHabit(1, 'Read'): (d) => d.month >= 8,
      });
      // 122 in a row, the next one is 200
      expect(ForecastAnalyzer.milestone(far), isNull);
    });

    test('goes on after a year', () {
      expect(ForecastAnalyzer.nextMilestone(6), 7);
      expect(ForecastAnalyzer.nextMilestone(7), 14);
      expect(ForecastAnalyzer.nextMilestone(200), 365);
      expect(ForecastAnalyzer.nextMilestone(365), 730);
    });
  });
}
