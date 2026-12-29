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

Map<int, HabitBreaks> _analyze(
  Map<Habit, bool Function(DateTime)> done, {
  bool Function(DateTime)? away,
}) =>
    BounceBackAnalyzer.analyze(insightHistory(_from, _today, done, away: away));

void main() {
  test('counts all breaks and the long ones, per habit', () {
    // 91 days, 9 rounds of ten: misses of 1, 2 and 3 days in each
    final b = _analyze({
      insightHabit(1, 'Read'): _pattern('x.x..x...x'),
      insightHabit(2, 'Walk'): _pattern('x.'),
      insightHabit(3, 'Water'): (_) => true,
    });
    expect((b[1]!.total, b[1]!.long), (27, 9));
    expect(b[2]!.long, 0);
    expect(b.containsKey(3), isFalse);
  });

  test('late from 5 breaks of which 40 % are long', () {
    HabitBreaks breaks(int total, int long) =>
        HabitBreaks(total: total, long: long);
    expect(breaks(5, 2).comesBackLate, isTrue);
    expect(breaks(4, 4).comesBackLate, isFalse);
    expect(breaks(6, 2).comesBackLate, isFalse);
    expect(breaks(6, 3).comesBackLate, isTrue);
  });

  test('counts planned days, not calendar days', () {
    final workout = insightHabit(
      1,
      'Workout',
      schedule: ScheduleType.weekly,
      weekdays: [1, 3, 5],
    );
    // missed every Wednesday, done on Friday
    final b = _analyze({workout: (d) => d.weekday != 3})[1]!;
    expect((b.total, b.long), (13, 0));
  });

  test('a pause ends a miss without counting it', () {
    final read = insightHabit(1, 'Read')
      ..pausedRanges = [
        DateTime(2026, 9, 3).toUtc(),
        DateTime(2026, 9, 10).toUtc(),
      ];
    final without = insightHabit(2, 'Read');
    bool done(DateTime d) => calendarDaysBetween(_from, d).isEven;
    final b = _analyze({read: done})[1]!, all = _analyze({without: done})[2]!;
    // the miss on 2 September runs into the pause
    expect(b.total, lessThan(all.total));
    expect(b.long, 0);
  });

  test('a running miss counts once it is long', () {
    bool Function(DateTime) until(int day) =>
        (d) =>
            d.isBefore(DateTime(2026, 11, day)) &&
            calendarDaysBetween(_from, d).isEven;
    // the last completion before the 29th is on the 28th: 2 planned days
    expect(_analyze({insightHabit(1, 'Read'): until(29)})[1]!.long, 0);
    expect(_analyze({insightHabit(1, 'Read'): until(27)})[1]!.long, 1);
  });

  test('an unused month says nothing about coming back', () {
    final b =
        _analyze({
          insightHabit(1, 'Read'): _pattern('x.'),
        }, away: (d) => d.month == 10)[1]!;
    expect(b.long, 0);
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
      isEmpty,
    );
  });

  test('only the last 180 days', () {
    final h = InsightHistory.build(
      days: insightDays(DateTime(2025), DateTime(2026, 12), {
        insightHabit(1, 'Read'): _pattern2,
      }),
      habits: [insightHabit(1, 'Read')],
      today: _today,
    );
    expect(BounceBackAnalyzer.analyze(h), isEmpty);
  });
}

bool _pattern2(DateTime d) => d.year == 2026 || d.day.isEven;
