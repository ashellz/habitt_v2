import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/services/insights/insight_bounce_back.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/util/date_key.dart';

import '../../fixtures/insights_factory.dart';

final _from = DateTime(2026, 9, 1);
final _today = DateTime(2026, 12, 1);

/// Follows [pattern] over the days, `x` done and `.` missed, repeating.
bool Function(DateTime) _pattern(String pattern) =>
    (d) => pattern[calendarDaysBetween(_from, d) % pattern.length] == 'x';

BounceBack? _analyze(
  Map<Habit, bool Function(DateTime)> done, {
  bool Function(DateTime)? away,
}) =>
    BounceBackAnalyzer.analyze(insightHistory(_from, _today, done, away: away));

void main() {
  test('splits misses by how long they lasted', () {
    // 91 days, 9 rounds of ten: misses of 1, 2 and 3 days in each
    final b = _analyze({insightHabit(1, 'Read'): _pattern('x.x..x...x')})!;
    expect((b.next, b.second, b.later), (9, 9, 9));
    expect(b.percents.reduce((x, y) => x + y), 100);
  });

  test('percentages add up to 100', () {
    for (final (a, b, c) in [(1, 1, 1), (7, 3, 1), (64, 21, 14), (10, 0, 0)]) {
      final p = BounceBack(next: a, second: b, later: c).percents;
      expect(p.reduce((x, y) => x + y), 100, reason: '$a $b $c');
    }
  });

  test('counts planned days, not calendar days', () {
    final workout = insightHabit(
      1,
      'Workout',
      schedule: ScheduleType.weekly,
      weekdays: [1, 3, 5],
    );
    // missed every Wednesday, done on Friday
    final b = _analyze({workout: (d) => d.weekday != 3})!;
    expect(b.next, b.total);
  });

  test('needs 10 misses', () {
    bool Function(DateTime) misses(int n) => (d) {
      final i = calendarDaysBetween(_from, d);
      return i.isEven || i > n * 2;
    };
    expect(_analyze({insightHabit(1, 'Read'): misses(9)}), isNull);
    expect(_analyze({insightHabit(1, 'Read'): misses(10)})!.total, 10);
  });

  test('a pause ends a miss without counting it', () {
    final read = insightHabit(1, 'Read')
      ..pausedRanges = [
        DateTime(2026, 9, 3).toUtc(),
        DateTime(2026, 9, 10).toUtc(),
      ];
    final without = insightHabit(2, 'Read');
    bool done(DateTime d) => calendarDaysBetween(_from, d).isEven;
    final b = _analyze({read: done})!, all = _analyze({without: done})!;
    // the miss on 2 September runs into the pause
    expect(b.total, lessThan(all.total));
    expect(b.next, b.total);
  });

  test('a running miss counts once it is long', () {
    bool Function(DateTime) until(int day) =>
        (d) =>
            d.isBefore(DateTime(2026, 11, day)) &&
            calendarDaysBetween(_from, d).isEven;
    // the last completion before the 29th is on the 28th: 2 planned days
    expect(_analyze({insightHabit(1, 'Read'): until(29)})!.later, 0);
    expect(_analyze({insightHabit(1, 'Read'): until(27)})!.later, 1);
  });

  test('an unused month says nothing about coming back', () {
    final b =
        _analyze({
          insightHabit(1, 'Read'): _pattern('x.'),
        }, away: (d) => d.month == 10)!;
    expect(b.later, 0);
  });

  test('any-day habits are not counted', () {
    expect(
      _analyze({
        insightHabit(
          1,
          'Yoga',
          schedule: ScheduleType.weekly,
          weeklyTarget: 3,
        ): _pattern('x.'),
      }),
      isNull,
    );
  });

  group('slowest habit', () {
    test('named when it is clearly slower', () {
      final b =
          _analyze({
            insightHabit(1, 'Read'): _pattern('x.'),
            insightHabit(2, 'Meditate'): _pattern('x....'),
          })!;
      expect(b.slowestId, 2);
      expect(b.slowestAverage, greaterThan(3.5));
    });

    test('not named when all are alike', () {
      final b =
          _analyze({
            insightHabit(1, 'Read'): _pattern('x.'),
            insightHabit(2, 'Meditate'): _pattern('x.x..'),
          })!;
      expect(b.slowestId, isNull);
    });
  });

  test('only the last 180 days', () {
    final h = InsightHistory.build(
      days: insightDays(DateTime(2025), DateTime(2026, 12), {
        insightHabit(1, 'Read'): _pattern2,
      }),
      habits: [insightHabit(1, 'Read')],
      today: _today,
    );
    expect(BounceBackAnalyzer.analyze(h), isNull);
  });
}

bool _pattern2(DateTime d) => d.year == 2026 || d.day.isEven;
