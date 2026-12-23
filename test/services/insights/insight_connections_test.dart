import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/util/date_key.dart';

import '../../fixtures/insights_factory.dart';

final _end = DateTime(2026, 12);

/// Two daily habits on the last days before December. Each entry is
/// (A done, B done, how many days); the kinds are spread evenly over time.
/// A third, always-done habit keeps every day logged.
InsightHistory _pair(
  List<(bool, bool, int)> kinds, {
  Habit? a,
  Habit? b,
  bool spread = true,
}) {
  final slots = <(double, bool, bool)>[
    for (final (x, y, n) in kinds)
      for (var i = 0; i < n; i++) ((i + .5) / n, x, y),
  ];
  if (spread) slots.sort((p, q) => p.$1.compareTo(q.$1));
  final from = addCalendarDays(_end, -slots.length);
  (double, bool, bool) at(DateTime d) => slots[calendarDaysBetween(from, d)];
  return insightHistory(from, _end, {
    a ?? insightHabit(1, 'Walk'): (d) => at(d).$2,
    b ?? insightHabit(2, 'Read'): (d) => at(d).$3,
    insightHabit(3, 'Water'): (_) => true,
  });
}

List<HabitConnection> _found(InsightHistory h) =>
    ConnectionAnalyzer.analyze(h, _end).connections;

void main() {
  test('Fisher exact matches known values', () {
    // tea tasting, and two tables checked with R's fisher.test
    double p(int a, int b, int c, int d) =>
        ConnectionAnalyzer.fisherExact(PairCounts(a, a + b, c, c + d));
    expect(p(3, 1, 1, 3), closeTo(0.4857, 0.0001));
    expect(p(1, 9, 11, 3), closeTo(0.002759, 0.000001));
    expect(p(10, 10, 10, 10), closeTo(1, 0.0001));
  });

  test('finds a clear connection and keeps its counts', () {
    final c =
        _found(
          _pair([
            (true, true, 60),
            (true, false, 15),
            (false, true, 10),
            (false, false, 25),
          ]),
        ).single;
    expect((c.withId, c.habitId), (1, 2));
    expect(c.more, isTrue);
    expect((c.counts.withDone, c.counts.withTotal), (60, 75));
    expect((c.counts.withoutDone, c.counts.withoutTotal), (10, 35));
    expect((c.reverse.withDone, c.reverse.withTotal), (60, 70));
    expect((c.reverse.withoutDone, c.reverse.withoutTotal), (15, 40));
    expect(c.pairKey, '1-2');
  });

  test('finds a negative connection', () {
    final c =
        _found(
          _pair([
            (true, true, 15),
            (true, false, 40),
            (false, true, 40),
            (false, false, 10),
          ]),
        ).single;
    expect(c.more, isFalse);
  });

  group('limits', () {
    test('28 shared days, not 27', () {
      expect(
        _found(_pair([(true, true, 14), (false, false, 14)])),
        hasLength(1),
      );
      expect(_found(_pair([(true, true, 14), (false, false, 13)])), isEmpty);
    });

    test('8 days on each side, not 7', () {
      expect(
        _found(_pair([(true, true, 60), (false, false, 8)])),
        hasLength(1),
      );
      expect(_found(_pair([(true, true, 60), (false, false, 7)])), isEmpty);
      expect(_found(_pair([(true, true, 7), (false, false, 60)])), isEmpty);
    });

    test('20 points, also when the difference is certain', () {
      // 100 % and 80 % against 100 % and 82 %, both far from chance
      expect(
        _found(
          _pair([(true, true, 90), (false, true, 72), (false, false, 18)]),
        ),
        hasLength(1),
      );
      final below = _pair([
        (true, true, 90),
        (false, true, 74),
        (false, false, 16),
      ]);
      final c = ConnectionAnalyzer.fisherExact(
        const PairCounts(90, 90, 74, 90),
      );
      expect(c, lessThan(0.01));
      // the other direction has a gap over 20 points but only 16 days a side
      expect(_found(below).where((c) => c.withId == 1), isEmpty);
    });

    test('both halves have to agree', () {
      // together in the second half only, slightly apart in the first
      final h = _pair([
        (true, true, 20),
        (false, true, 21),
        (true, false, 8),
        (false, false, 7),
        (true, true, 28),
        (false, false, 28),
      ], spread: false);
      expect(_found(h), isEmpty);
    });

    test('a weak link that could be chance is left out', () {
      final h = _pair([
        (true, true, 13),
        (true, false, 7),
        (false, true, 8),
        (false, false, 12),
      ]);
      expect(_found(h), isEmpty);
    });
  });

  test('habits that all move together are no connection', () {
    // good days and bad days: everything is done, or little is
    final good = chanceOf(.5, 1);
    bool Function(DateTime) follow(int seed) {
      final often = chanceOf(.85, seed), rarely = chanceOf(.35, seed + 50);
      return (d) => good(d) ? often(d) : rarely(d);
    }

    final h = insightHistory(addCalendarDays(_end, -180), _end, {
      for (var i = 1; i <= 6; i++) insightHabit(i, 'Habit $i'): follow(i * 10),
    });
    final report = ConnectionAnalyzer.analyze(h, _end);
    expect(report.enoughDays, isTrue);
    expect(report.connections, isEmpty);
  });

  group('days that count', () {
    test('days nothing was logged on are dropped', () {
      final walk = insightHabit(1, 'Walk'), read = insightHabit(2, 'Read');
      // unrelated, but both are "not done" while the user is away
      final h = insightHistory(addCalendarDays(_end, -120), _end, {
        walk: everyTen(9),
        read: chanceOf(.9, 3),
      }, away: (d) => d.month == 10);
      final report = ConnectionAnalyzer.analyze(h, _end);
      expect(report.connections, isEmpty);
      expect(report.closestDays[1], lessThanOrEqualTo(89));
    });

    test('paused days are dropped', () {
      final walk = insightHabit(1, 'Walk')
        ..pausedRanges = [
          DateTime(2026, 11, 1).toUtc(),
          DateTime(2026, 11, 15).toUtc(),
        ];
      final h = insightHistory(DateTime(2026, 10, 1), _end, {
        walk: (_) => true,
        insightHabit(2, 'Read'): (_) => true,
      });
      expect(ConnectionAnalyzer.analyze(h, _end).closestDays[1], 61 - 14);
    });

    test('off-schedule completions are dropped', () {
      final workout = insightHabit(
        1,
        'Workout',
        schedule: ScheduleType.weekly,
        weekdays: [1],
      );
      final h = insightHistory(DateTime(2026, 9, 7), DateTime(2026, 10, 5), {
        workout: (_) => true,
        insightHabit(2, 'Read'): (_) => true,
      });
      expect(
        ConnectionAnalyzer.analyze(h, DateTime(2026, 10, 5)).closestDays[1],
        4,
      );
    });

    test('any-day habits are never compared', () {
      final h = _pair(
        [(true, true, 40), (false, false, 40)],
        a: insightHabit(
          1,
          'Yoga',
          schedule: ScheduleType.weekly,
          weeklyTarget: 3,
        ),
      );
      final report = ConnectionAnalyzer.analyze(h, _end);
      expect(report.connections, isEmpty);
      expect(report.closestDays.containsKey(1), isFalse);
    });

    test('only the 180 days before the end', () {
      final h = insightHistory(DateTime(2025), DateTime(2026, 12, 20), {
        insightHabit(1, 'Walk'): (_) => true,
        insightHabit(2, 'Read'): (_) => true,
      });
      final report = ConnectionAnalyzer.analyze(h, _end);
      expect(report.closestDays[1], 180);
      expect(report.to, _end);
    });
  });

  test('a pair shows once, in the direction with the larger gap', () {
    final h = _pair([
      (true, true, 40),
      (true, false, 2),
      (false, true, 40),
      (false, false, 40),
    ]);
    final found = _found(h);
    expect(found, hasLength(1));
    expect(
      found.single.gap.abs(),
      greaterThanOrEqualTo(found.single.reverse.gap!.abs()),
    );
  });

  test('months without shared days have no rates', () {
    final h = insightHistory(DateTime(2026, 6), _end, {
      insightHabit(1, 'Walk'): everyTen(6),
      insightHabit(2, 'Read'): everyTen(6),
      insightHabit(3, 'Water'): (_) => true,
    }, away: (d) => d.month == 8);
    final months = _found(h).first.months;
    expect(months.map((m) => m.month.month), [6, 7, 8, 9, 10, 11]);
    expect(months[2].counts.withRate, isNull);
    expect(months[2].counts.withoutRate, isNull);
    expect(months[3].counts.withRate, 1);
  });

  test('simulation: rarely a false connection, real ones are found', () {
    const users = 1000, habits = 8, checks = 18;
    final from = DateTime(2025, 1);
    final ends = [for (var i = 1; i <= checks; i++) DateTime(2025, 1 + i)];

    final people = [for (var i = 1; i <= habits; i++) insightHabit(i, 'H$i')];
    final dates = [
      for (var d = from; d.isBefore(ends.last); d = addCalendarDays(d, 1)) d,
    ];
    InsightRecord record(bool done) => InsightRecord(
      schedule: InsightSchedule.fixed,
      planned: true,
      completed: done,
      hasProgress: done,
      optional: false,
      target: 0,
    );

    InsightHistory user(int seed, {double link = 0}) {
      final random = Random(seed);
      final base = [
        for (var i = 0; i < habits; i++) .45 + random.nextDouble() * .45,
      ];
      InsightDay day(DateTime date) {
        final done = [for (final p in base) random.nextDouble() < p];
        if (link > 0) {
          done[1] =
              random.nextDouble() < (done[0] ? .5 + link / 2 : .5 - link / 2);
        }
        return InsightDay(
          date: date,
          logged: done.contains(true),
          records: {for (var i = 0; i < habits; i++) i + 1: record(done[i])},
        );
      }

      return InsightHistory.of(
        [for (final d in dates) day(d)],
        people,
        ends.last,
      );
    }

    var fooled = 0, hit = 0;
    for (var u = 0; u < users; u++) {
      final h = user(u);
      if (ends.any(
        (e) => ConnectionAnalyzer.analyze(h, e).connections.isNotEmpty,
      )) {
        fooled++;
      }
    }
    for (var u = 0; u < users ~/ 2; u++) {
      final h = user(1000 + u, link: .4);
      if (ends.any(
        (e) => ConnectionAnalyzer.analyze(
          h,
          e,
        ).connections.any((c) => c.pairKey == '1-2'),
      )) {
        hit++;
      }
    }
    // ignore: avoid_print
    print('false for $fooled of $users, found $hit of ${users ~/ 2}');
    expect(fooled / users, lessThanOrEqualTo(.10));
    expect(hit / (users ~/ 2), greaterThanOrEqualTo(.90));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('5 years of 20 habits stay within the time budget', () {
    final from = DateTime(2021, 12);
    final done = {
      for (var i = 1; i <= 20; i++) insightHabit(i, 'H$i'): chanceOf(.7, i),
    };
    final days = insightDays(from, _end, done);
    InsightHistory build() =>
        InsightHistory.build(days: days, habits: done.keys, today: _end);
    ConnectionAnalyzer.analyze(build(), _end); // warm up the compiler
    final watch = Stopwatch()..start();
    ConnectionAnalyzer.analyze(build(), _end);
    // ignore: avoid_print
    print('history and connections: ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsedMilliseconds, lessThan(300));
  });
}
