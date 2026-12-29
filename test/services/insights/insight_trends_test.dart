import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/services/insights/insight_trends.dart';
import 'package:habitt/util/date_key.dart';

import '../../fixtures/insights_factory.dart';
import '../../fixtures/insights_simulation.dart';

/// A Monday.
final _end = DateTime(2026, 11, 30);
final _middle = addCalendarDays(_end, -28);

/// [before] of ten days done until 4 weeks ago, [now] of ten since.
bool Function(DateTime) _rates(int before, int now) =>
    (d) => everyTen(d.isBefore(_middle) ? before : now)(d);

TrendReport _analyze(
  Map<Habit, bool Function(DateTime)> done, {
  int days = 70,
  DateTime? today,
  bool Function(DateTime)? away,
}) {
  final now = today ?? _end;
  return TrendAnalyzer.analyze(
    insightHistory(addCalendarDays(_end, -days), now, done, away: away),
    TrendAnalyzer.weekStart(now),
  );
}

final _steady = insightHabit(9, 'Water');

void main() {
  group('slipping', () {
    test('a clear fall, with both rates', () {
      final r = _analyze({
        insightHabit(1, 'Meditate'): _rates(8, 4),
        _steady: (_) => true,
      });
      final t = r.slipping.single;
      expect(t.habitId, 1);
      expect(t.before, closeTo(.8, .05));
      expect(t.rate, closeTo(.4, .06));
      expect(r.goingWell.map((w) => w.habitId), [9]);
    });

    test('25 points are not enough', () {
      final r = _analyze({
        insightHabit(1, 'Meditate'): _rates(9, 7),
        _steady: (_) => true,
      });
      expect(r.slipping, isEmpty);
    });

    test('not when only one half fell', () {
      final half = addCalendarDays(_end, -14);
      final r = _analyze({
        insightHabit(1, 'Meditate'): (d) => d.isBefore(half) || d == half,
        _steady: (_) => true,
      });
      expect(r.slipping, isEmpty);
    });

    test('8 planned days in each period', () {
      Habit on(List<int> days) => insightHabit(
        1,
        'Workout',
        schedule: ScheduleType.weekly,
        weekdays: days,
      );
      bool done(DateTime d) => d.isBefore(_middle);
      expect(
        _analyze({
          on([1]): done,
          _steady: (_) => true,
        }).slipping,
        isEmpty,
      );
      expect(
        _analyze({
          on([1, 4]): done,
          _steady: (_) => true,
        }).slipping,
        hasLength(1),
      );
    });

    test('paused habits are left out', () {
      final r = _analyze({
        insightHabit(1, 'Meditate')..isPaused = true: _rates(9, 2),
        _steady: (_) => true,
      });
      expect(r.slipping, isEmpty);
    });

    test('time away is not a fall', () {
      final r = _analyze({
        insightHabit(1, 'Meditate'): (_) => true,
      }, away: (d) => calendarDaysBetween(d, _end) <= 14);
      expect(r.slipping, isEmpty);
      expect((r.comparable, r.goingWell.single.rate), (true, 1));
    });

    test('nothing is said below 10 logged days', () {
      final r = _analyze({
        insightHabit(1, 'Meditate'): (_) => true,
      }, away: (d) => calendarDaysBetween(d, _end) <= 19);
      expect((r.comparable, r.tooNew), (false, false));
      expect(r.goingWell, isEmpty);
    });
  });

  test('the same from Monday to Sunday', () {
    final done = {
      insightHabit(1, 'Meditate'):
          (DateTime d) =>
              d.isBefore(_middle) ? true : d.isBefore(_end) && d.day % 3 == 0,
      _steady: (DateTime d) => true,
    };
    TrendReport on(int day) =>
        _analyze(done, today: addCalendarDays(_end, day));
    expect(on(0).slipping.single.rate, on(6).slipping.single.rate);
    expect(on(7).slipping.single.rate, lessThan(on(6).slipping.single.rate));
  });

  group('only for a focus', () {
    test('a fall below 30 points, and a rate that was always low', () {
      final r = _analyze({
        insightHabit(1, 'Meditate'): _rates(8, 6),
        insightHabit(2, 'Read'): _rates(4, 4),
        insightHabit(3, 'Walk'): _rates(2, 2),
        insightHabit(4, 'Stretch'): _rates(7, 7),
        _steady: (_) => true,
      });
      expect(r.slipping, isEmpty);
      expect(r.easing.map((t) => t.habitId), [1]);
      expect(r.low.map((t) => t.habitId), [3, 2]);
    });

    test('not one that was given up', () {
      final r = _analyze({
        insightHabit(1, 'Meditate'): (d) => d.isAtSameMomentAs(_middle),
        insightHabit(2, 'Read'): (_) => false,
        _steady: (_) => true,
      });
      expect(r.low, isEmpty);
    });
  });

  group('going well', () {
    test('the largest rise first, then the highest rate, at most 3', () {
      final r = _analyze({
        insightHabit(1, 'A'): _rates(9, 9),
        insightHabit(2, 'B'): (_) => true,
        insightHabit(3, 'C'): _rates(3, 7),
        insightHabit(4, 'D'): _rates(2, 8),
        insightHabit(5, 'E'): _rates(7, 7),
      });
      expect(r.goingWell.map((t) => t.habitId), [4, 3, 2]);
    });

    test('works before there is anything to compare with', () {
      final r = _analyze({insightHabit(1, 'A'): (_) => true}, days: 30);
      expect(
        (r.goingWell.single.habitId, r.goingWell.single.before),
        (1, null),
      );
      expect((r.comparable, r.tooNew, r.daysSoFar), (false, true, 30));
    });
  });

  group('weekday', () {
    final end = DateTime(2026, 12);
    WeekdayPattern? weekday(
      Habit habit,
      bool Function(DateTime) done, {
      int days = 120,
    }) =>
        TrendAnalyzer.weekdays(
          insightHistory(addCalendarDays(end, -days), end, {
            habit: done,
            _steady: (_) => true,
          }),
          end,
        )[habit.id];
    bool weakSaturday(DateTime d) =>
        d.weekday == 6
            ? calendarDaysBetween(DateTime(2020), d) ~/ 7 % 4 == 0
            : everyTen(9)(d);

    test('a weak Saturday, with every day and what is left', () {
      final p = weekday(insightHabit(1, 'Read'), weakSaturday)!;
      expect(p.weekdays, [6]);
      expect(p.rate, closeTo(.25, .1));
      expect(p.otherRate, closeTo(.9, .05));
      expect(p.rates[5], p.rate);
      expect(p.daysLeft, [1, 2, 3, 4, 5, 7]);
    });

    test('needs 8 of that day and 25 points', () {
      expect(weekday(insightHabit(1, 'Read'), weakSaturday, days: 49), isNull);
      expect(
        weekday(
          insightHabit(1, 'Read'),
          (d) => everyTen(d.weekday == 1 ? 7 : 9)(d),
        ),
        isNull,
      );
    });

    // done on a day in [weak] every fourth week, on most others
    bool Function(DateTime) weakOn(Set<int> weak) =>
        (d) =>
            weak.contains(d.weekday)
                ? calendarDaysBetween(DateTime(2020), d) ~/ 7 % 4 == 0
                : everyTen(9)(d);

    test('both days of a weekend are one pattern', () {
      final p = weekday(insightHabit(1, 'Read'), weakOn({6, 7}))!;
      expect(p.weekdays, [6, 7]);
      expect(p.isWeekend, isTrue);
      expect(p.rate, closeTo(.25, .1));
      // Monday to Friday only
      expect(p.otherRate, closeTo(.9, .05));
      expect(p.daysLeft, [1, 2, 3, 4, 5]);
    });

    test('of two other weak days the weaker one', () {
      final p =
          weekday(
            insightHabit(1, 'Read'),
            (d) => d.weekday != 2 && weakOn({4})(d),
          )!;
      expect(p.weekdays, [2]);
    });

    test('nothing when every day or most days are weak', () {
      for (final weak in [
        {1, 2, 3, 4, 5, 6, 7},
        {1, 2, 3, 4, 5},
      ]) {
        expect(weekday(insightHabit(1, 'Read'), weakOn(weak)), isNull);
      }
    });

    test('each habit has its own, and the clearest is the strongest', () {
      final all = TrendAnalyzer.weekdays(
        insightHistory(addCalendarDays(end, -120), end, {
          insightHabit(1, 'Read'): weakSaturday,
          insightHabit(2, 'Run'): (d) => d.weekday != 2,
          _steady: (_) => true,
        }),
        end,
      );
      expect(all.keys, unorderedEquals([1, 2]));
      expect(TrendAnalyzer.strongest(all.values)!.habitId, 2);
      expect(TrendAnalyzer.strongest(const []), isNull);
    });

    test('gone once the day was taken off', () {
      expect(
        weekday(
          insightHabit(
            1,
            'Read',
            schedule: ScheduleType.weekly,
            weekdays: [1, 2, 3, 4, 5, 7],
          ),
          weakSaturday,
        ),
        isNull,
      );
    });

    test('gone once the day was made optional, unlike a habit that always is', () {
      expect(
        weekday(insightHabit(1, 'Read', optionalDays: [6]), weakSaturday),
        isNull,
      );
      expect(
        weekday(insightHabit(1, 'Read'), weakSaturday)!.canBeOptional,
        isTrue,
      );
      final always =
          weekday(insightHabit(1, 'Read', optional: true), weakSaturday)!;
      expect(always.canBeOptional, isFalse);
      expect(always.daysLeft, isNotNull);
    });

    test('no days to take off from a custom schedule', () {
      final custom = insightHabit(
        1,
        'Read',
        schedule: ScheduleType.custom,
        customDates: [
          for (var i = 0; i <= 120; i++) dateKey(addCalendarDays(end, -i)),
        ],
      );
      final p = weekday(custom, weakSaturday)!;
      expect(p.weekdays, [6]);
      expect(p.daysLeft, isNull);
      expect(p.canBeOptional, isFalse);
    });
  });

  group('simulation', () {
    const habits = 8;
    final from = DateTime(2025, 1, 6); // a Monday

    List<double> rates(Random random) => [
      for (var i = 0; i < habits; i++) .45 + random.nextDouble() * .5,
    ];

    test('at most 8 % of weeks name a slip that is none', () {
      const users = 1000;
      var weeks = 0, wrong = 0;
      for (var u = 0; u < users; u++) {
        final random = Random(u);
        final base = rates(random);
        final h = simulatedHistory(
          habits: habits,
          from: from,
          to: addCalendarDays(from, 364),
          done: (_) => [for (final p in base) random.nextDouble() < p],
        );
        for (var w = 8; w <= 52; w++) {
          weeks++;
          final r = TrendAnalyzer.analyze(h, addCalendarDays(from, w * 7));
          if (r.slipping.isNotEmpty) wrong++;
        }
      }
      // ignore: avoid_print
      print('false slips in ${(wrong / weeks * 100).toStringAsFixed(1)} %');
      expect(wrong / weeks, lessThanOrEqualTo(.08));
    }, timeout: const Timeout(Duration(minutes: 4)));

    test('at most 10 % ever see a weekday that is none, real ones show', () {
      final ends = [for (var i = 1; i <= 18; i++) DateTime(2025, 1 + i)];
      Set<(int, int)> named(int seed, {bool weak = false}) {
        final random = Random(seed);
        final base = rates(random);
        if (weak) base[0] = .85;
        final h = simulatedHistory(
          habits: habits,
          from: DateTime(2025),
          to: ends.last,
          done:
              (d) => [
                for (var i = 0; i < habits; i++)
                  random.nextDouble() <
                      (weak && i == 0 && d.weekday == 6 ? .3 : base[i]),
              ],
        );
        return {
          for (final e in ends)
            for (final p in TrendAnalyzer.weekdays(h, e).values)
              (p.habitId, p.weekdays.first),
        };
      }

      var fooled = 0, found = 0;
      for (var u = 0; u < 1000; u++) {
        if (named(u).isNotEmpty) fooled++;
      }
      for (var u = 0; u < 200; u++) {
        if (named(5000 + u, weak: true).contains((1, 6))) found++;
      }
      // ignore: avoid_print
      print('false weekday for $fooled of 1000, found $found of 200');
      expect(fooled, lessThanOrEqualTo(100));
      expect(found, greaterThanOrEqualTo(180));
    }, timeout: const Timeout(Duration(minutes: 4)));
  });
}
