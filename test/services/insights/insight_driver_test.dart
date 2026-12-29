import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/services/insights/insight_driver.dart';
import 'package:habitt/util/date_key.dart';

import '../../fixtures/insights_factory.dart';
import '../../fixtures/insights_simulation.dart';

final _end = DateTime(2026, 12, 1);

DriverReport _analyze(
  Map<Habit, bool Function(DateTime)> done, {
  int days = 120,
  bool Function(DateTime)? away,
}) => DriverAnalyzer.analyze(
  insightHistory(addCalendarDays(_end, -days), _end, done, away: away),
  _end,
);

/// Push-ups (1) every other day, [others] more habits done at [withIt] on
/// those days and at [without] on the rest.
Map<Habit, bool Function(DateTime)> _driven({
  double withIt = .9,
  double without = .3,
  int others = 6,
  bool Function(DateTime)? driver,
}) {
  final random = Random(3);
  final memo = <String, bool>{};
  final done = driver ?? (d) => calendarDaysBetween(DateTime(2020), d).isEven;
  return {
    insightHabit(1, 'Push-ups'): done,
    for (var i = 2; i <= others + 1; i++)
      insightHabit(i, 'H$i'):
          (d) => memo.putIfAbsent(
            '$i$d',
            () => random.nextDouble() < (done(d) ? withIt : without),
          ),
  };
}

void main() {
  test('names the habit the others go with, though every pair is alike', () {
    final d = _analyze(_driven()).driver!;
    expect(d.habitId, 1);
    expect(d.withRate, closeTo(.9, .05));
    // a little over .3: days on which nothing at all was done don't count
    expect(d.withoutRate, closeTo(.34, .05));
    expect(d.carried.keys, unorderedEquals([2, 3, 4, 5, 6, 7]));
    final gaps = [for (final c in d.carried.values) c.gap!];
    expect(gaps, [...gaps]..sort((a, b) => b.compareTo(a)));
  });

  test('lists only the habits that go with it', () {
    final d =
        _analyze({
          ..._driven(others: 5),
          // done as often on any day
          insightHabit(20, 'Water'): chanceOf(.6, 1),
          insightHabit(21, 'Walk'): chanceOf(.5, 2),
        }).driver!;
    expect(d.habitId, 1);
    expect(d.carried.keys, unorderedEquals([2, 3, 4, 5, 6]));
  });

  test('a habit done mostly on its days does not take its place', () {
    bool sparse(DateTime d) => calendarDaysBetween(DateTime(2020), d) % 3 == 0;
    final all = _driven(withIt: .8, without: .4);
    final pushUps = all.values.first;
    final sometimes = chanceOf(.85, 4);
    final squats = insightHabit(
      20,
      'Squats',
      schedule: ScheduleType.custom,
      customDates: [
        for (
          var d = addCalendarDays(_end, -120);
          d.isBefore(_end);
          d = addCalendarDays(d, 1)
        )
          if (sparse(d)) dateKey(d),
      ],
    );
    final d =
        _analyze({...all, squats: (d) => pushUps(d) && sometimes(d)}).driver!;
    expect(d.habitId, 1);
    expect(d.carried.containsKey(20), isTrue);
  });

  group('needs', () {
    test('3 other habits planned that day', () {
      expect(_analyze(_driven(others: 3)).driver?.habitId, 1);
      final two = _analyze(_driven(others: 2));
      expect((two.driver, two.mostDays), (null, 0));
    });

    test('15 days on each side', () {
      final start = addCalendarDays(_end, -120);
      bool Function(DateTime) with_(int n) =>
          (d) =>
              calendarDaysBetween(start, d) % 8 == 0 &&
              calendarDaysBetween(start, d) < n * 8;
      expect(_analyze(_driven(driver: with_(15))).driver?.habitId, 1);
      expect(_analyze(_driven(driver: with_(14))).driver, isNull);
    });

    test('3 habits it goes with, and half of those compared', () {
      final water = {
        for (var i = 20; i < 24; i++) insightHabit(i, 'W$i'): chanceOf(.6, i),
      };
      expect(
        _analyze({
          ..._driven(withIt: 1, without: .05, others: 2),
          insightHabit(20, 'Water'): chanceOf(.6, 20),
        }).driver,
        isNull,
      );
      expect(
        _analyze({
          ..._driven(withIt: 1, without: .05, others: 3),
          ...water,
        }).driver,
        isNull,
      );
    });

    test('20 points', () {
      expect(_analyze(_driven(withIt: .75, without: .6)).driver, isNull);
    });

    test('the same direction in both halves', () {
      final turn = addCalendarDays(_end, -60);
      bool even(DateTime d) => calendarDaysBetween(DateTime(2020), d).isEven;
      final done = <Habit, bool Function(DateTime)>{
        insightHabit(1, 'Push-ups'): even,
        for (var i = 2; i <= 7; i++)
          insightHabit(i, 'H$i'):
              (d) =>
                  d.isBefore(turn)
                      ? even(d)
                      : calendarDaysBetween(DateTime(2020), d) % 6 != i % 6,
      };
      expect(_analyze(done).driver?.habitId, isNot(1));
    });
  });

  test('good and bad days overall name nobody', () {
    final random = Random(5);
    final good = <DateTime, bool>{};
    final memo = <String, bool>{};
    final done = {
      for (var i = 1; i <= 8; i++)
        insightHabit(i, 'H$i'):
            (DateTime d) => memo.putIfAbsent(
              '$i$d',
              () =>
                  random.nextDouble() <
                  (good.putIfAbsent(d, random.nextBool) ? .9 : .4),
            ),
    };
    expect(_analyze(done).driver, isNull);
  });

  test('days nothing was logged on and any-day habits are left out', () {
    final away = _analyze(
      _driven(),
      away: (d) => calendarDaysBetween(d, _end) <= 20,
    );
    expect(away.mostDays, lessThanOrEqualTo(100));
    final yoga = insightHabit(
      9,
      'Yoga',
      schedule: ScheduleType.weekly,
      weeklyTarget: 3,
    );
    final d = _analyze({..._driven(), yoga: (d) => d.day.isEven}).driver!;
    expect(d.carried.containsKey(9), isFalse);
  });

  test('simulation: rarely a false driver, real ones are found', () {
    const habits = 8, checks = 18;
    final from = DateTime(2025, 1);
    final ends = [for (var i = 1; i <= checks; i++) DateTime(2025, 1 + i)];

    Set<int> named(int seed, {double goodDays = 0, double drive = 0}) {
      final random = Random(seed);
      final base = [
        for (var i = 0; i < habits; i++) .45 + random.nextDouble() * .45,
      ];
      if (drive > 0) base[0] = .5;
      final h = simulatedHistory(
        habits: habits,
        from: from,
        to: ends.last,
        done: (_) {
          final day = goodDays * (random.nextBool() ? 1 : -1);
          final first = random.nextDouble() < base[0] + day;
          final lift = drive == 0 ? 0 : (first ? drive / 2 : -drive / 2);
          return [
            first,
            for (var i = 1; i < habits; i++)
              random.nextDouble() < base[i] + day + lift,
          ];
        },
      );
      return {
        for (final e in ends)
          if (DriverAnalyzer.analyze(h, e).driver case final d?) d.habitId,
      };
    }

    int count(int users, bool Function(int) test) =>
        [for (var u = 0; u < users; u++) test(u)].where((b) => b).length;

    final unrelated = count(1000, (u) => named(u).isNotEmpty);
    final moody = count(1000, (u) => named(5000 + u, goodDays: .2).isNotEmpty);
    final found = count(300, (u) => named(9000 + u, drive: .35).contains(1));
    // ignore: avoid_print
    print('false: $unrelated and $moody of 1000, found $found of 300');
    expect(unrelated, lessThanOrEqualTo(100));
    expect(moody, lessThanOrEqualTo(100));
    expect(found, greaterThanOrEqualTo(270));
  }, timeout: const Timeout(Duration(minutes: 4)));
}
