import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/services/insights/insight_recap.dart';

import '../../fixtures/insights_factory.dart';

const _oct = RecapPeriod.month(2026, 10);
const _nov = RecapPeriod.month(2026, 11);
final _dec1 = DateTime(2026, 12, 1);

/// Done on the first [n] days of every month.
bool Function(DateTime) _first(int n) => (d) => d.day <= n;

/// [oct] days done in October, [nov] in November.
bool Function(DateTime) _days(int oct, int nov) =>
    (d) => d.day <= (d.month == 10 ? oct : nov);

RecapAnalyzer _recaps(
  Map<Habit, bool Function(DateTime)> done, {
  DateTime? from,
  DateTime? today,
  bool Function(DateTime)? away,
}) => RecapAnalyzer(
  insightHistory(from ?? DateTime(2026, 10), today ?? _dec1, done, away: away),
);

final _water = insightHabit(9, 'Drink water');

void main() {
  group('availability', () {
    test('from the first day of the next month', () {
      final done = {insightHabit(1, 'Read'): _first(20)};
      expect(
        _recaps(done, today: DateTime(2026, 11, 30)).exists(_nov),
        isFalse,
      );
      expect(_recaps(done).exists(_nov), isTrue);
      expect(_recaps(done).latest, _nov);
    });

    test('none for a month nothing was logged in', () {
      final r = _recaps({
        insightHabit(1, 'Read'): _first(20),
      }, away: (d) => d.month == 11);
      expect(r.recap(_nov), isNull);
      expect(r.latest, isNull);
      expect(r.lastMonthUnused, isTrue);
      expect(r.past().map((p) => p.period), [_oct]);
    });

    test('a year needs 30 logged days', () {
      RecapAnalyzer year(int days) => _recaps(
        {insightHabit(1, 'Read'): (d) => d.month == 12 || d.day <= days},
        from: DateTime(2026, 11),
        today: DateTime(2027, 1, 1),
        away: (d) => d.month == 12,
      );
      expect(year(29).exists(const RecapPeriod.year(2026)), isFalse);
      expect(year(30).exists(const RecapPeriod.year(2026)), isTrue);
    });

    test('in January the year comes first and December is in the list', () {
      final r = _recaps({
        insightHabit(1, 'Read'): (_) => true,
      }, today: DateTime(2027, 1, 5));
      expect(r.latest, const RecapPeriod.year(2026));
      expect(r.past().first.period, const RecapPeriod.month(2026, 12));
    });

    test('nothing without any days', () {
      final r = _recaps({}, today: DateTime(2026, 10));
      expect(r.latest, isNull);
      expect(r.past(), isEmpty);
      expect(r.lastMonthUnused, isFalse);
    });
  });

  group('quiet month', () {
    Recap month(int logged) =>
        _recaps({insightHabit(1, 'Read'): _days(31, logged)}).recap(_nov)!;

    test('9 logged days are too few to compare', () {
      final r = month(9);
      expect(r.quiet, isTrue);
      expect(r.habitOfPeriod, isNull);
      expect(r.changes, isEmpty);
      expect(r.trend, isEmpty);
      expect(r.percentChange, isNull);
      expect(r.longestStreak, 0);
      expect(r.mostDone!.completions, 9);
      expect((r.loggedDays, r.totalDays, r.completed), (9, 30, 9));
    });

    test('10 are enough', () => expect(month(10).quiet, isFalse));
  });

  group('habit of the month', () {
    test('improvement counts half', () {
      final read = insightHabit(1, 'Read');
      // 21 of 31 to 26 of 30, against a steady 28 of 30
      final r =
          _recaps({read: _days(21, 26), _water: _days(29, 28)}).recap(_nov)!;
      expect(r.habitOfPeriod!.habitId, 1);
      expect(r.habitOfPeriodBefore!.done, 21);
      expect(r.mostDone!.habitId, 9);
    });

    test('getting worse costs nothing extra', () {
      final read = insightHabit(1, 'Read');
      final r =
          _recaps({read: _days(31, 25), _water: _days(20, 20)}).recap(_nov)!;
      expect(r.habitOfPeriod!.habitId, 1);
    });

    test('needs half of the planned days', () {
      expect(
        _recaps({
          insightHabit(1, 'Read'): _days(31, 14),
        }).recap(_nov)!.habitOfPeriod,
        isNull,
      );
      expect(
        _recaps({
          insightHabit(1, 'Read'): _days(31, 15),
        }).recap(_nov)!.habitOfPeriod,
        isNotNull,
      );
    });

    test('needs 8 planned days, which three fixed days a week have', () {
      Habit fixed(List<int> days) => insightHabit(
        1,
        'Workout',
        schedule: ScheduleType.weekly,
        weekdays: days,
      );
      HabitPeriodStats? best(Habit h) =>
          _recaps({
            h: (_) => true,
            insightHabit(2, 'Read', optional: true): (_) => true,
          }).recap(_nov)!.habitOfPeriod;
      expect(best(fixed([1, 3, 5]))!.planned, 13);
      expect(best(fixed([3])), isNull);
    });

    test('optional habits cannot win', () {
      final r =
          _recaps({
            insightHabit(1, 'Read', optional: true): (_) => true,
            _water: _first(20),
          }).recap(_nov)!;
      expect(r.habitOfPeriod!.habitId, 9);
      expect(r.mostDone!.habitId, 1);
    });

    test('ties go to more completions, then to the habit order', () {
      final workout = insightHabit(
        1,
        'Workout',
        schedule: ScheduleType.weekly,
        weekdays: [1, 3, 5],
      );
      final a = insightHabit(2, 'A'), b = insightHabit(3, 'B');
      final r =
          _recaps({
            workout: (d) => [1, 3, 5].contains(d.weekday),
            a: (_) => true,
            b: (_) => true,
          }, from: DateTime(2026, 11)).recap(_nov)!;
      expect(r.habitOfPeriod!.habitId, 2);
    });
  });

  group('any-day habits', () {
    final yoga = insightHabit(
      1,
      'Yoga',
      schedule: ScheduleType.weekly,
      weeklyTarget: 3,
    );

    test('more than the target counts as the target', () {
      // November 2026 has weeks ending on 1, 8, 15, 22 and 29
      final r =
          _recaps({
            yoga: (d) => d.weekday <= 5,
            _water: (_) => true,
          }).recap(_nov)!;
      expect(r.percent, 100);
      final stats =
          _recaps({yoga: (d) => d.weekday <= 5}).recap(_nov)!.habitOfPeriod!;
      expect((stats.done, stats.planned, stats.anyDay), (15, 15, true));
      expect(stats.completions, 21);
    });

    test('a week belongs to the month it ends in', () {
      final stats = _recaps({yoga: (d) => d.weekday <= 2}).recap(_oct)!;
      // October 2026: weeks ending 4 (starts before the data), 11, 18, 25
      expect(stats.percent, 67);
    });

    test('monthly targets', () {
      final call = insightHabit(
        1,
        'Call home',
        schedule: ScheduleType.monthly,
        monthlyTarget: 10,
      );
      final stats =
          _recaps({call: _first(9), _water: (_) => true}).recap(_nov)!;
      expect(stats.percent, ((30 + 9) / 40 * 100).round());
    });

    test('a week the habit was paused in is left out', () {
      final paused = insightHabit(
          1,
          'Yoga',
          schedule: ScheduleType.weekly,
          weeklyTarget: 3,
        )
        ..pausedRanges = [
          DateTime(2026, 11, 10).toUtc(),
          DateTime(2026, 11, 12).toUtc(),
        ];
      final stats =
          _recaps({paused: (d) => d.weekday <= 3}).recap(_nov)!.habitOfPeriod!;
      expect(stats.planned, 12);
    });
  });

  group('comparisons', () {
    test('none in the first month', () {
      final r =
          _recaps({
            insightHabit(1, 'Read'): _first(25),
          }, from: DateTime(2026, 11)).recap(_nov)!;
      expect(r.comparable, isFalse);
      expect(r.habitOfPeriodBefore, isNull);
      expect(r.percentChange, isNull);
      expect(r.changes, isEmpty);
    });

    test('none after an unused month, also not with the one before it', () {
      final r =
          _recaps(
            {insightHabit(1, 'Read'): _first(25)},
            from: DateTime(2026, 9),
            away: (d) => d.month == 10,
          ).recap(_nov)!;
      expect(r.comparable, isFalse);
    });

    test('changes of 10 points or more, largest first, at most three', () {
      final habits = {
        for (var i = 0; i < 5; i++)
          insightHabit(i + 1, 'H$i'): _days(10, 10 + 3 * i),
      };
      final r = _recaps(habits).recap(_nov)!;
      expect(r.changes.map((c) => c.after.habitId), [5, 4, 3]);
      expect(r.changes.first.before.percent, 32);
      expect(r.changes.first.after.percent, 73);
    });

    test('a drop is a change too, 9 points are not', () {
      // 25 of 31 is 81 %, 18 of 30 is 60 %; 16 of 31 is 52 %, 18 of 30 60 %
      final r =
          _recaps({
            insightHabit(1, 'Down'): _days(25, 18),
            insightHabit(2, 'Same'): _days(16, 18),
          }).recap(_nov)!;
      expect(r.changes.single.after.habitId, 1);
      expect(r.changes.single.points, -21);
    });

    test('under 5 points overall is about the same', () {
      final same =
          _recaps({insightHabit(1, 'Read'): _days(24, 24)}).recap(_nov)!;
      expect(same.aboutTheSame, isTrue);
      final up = _recaps({insightHabit(1, 'Read'): _days(20, 24)}).recap(_nov)!;
      expect(up.aboutTheSame, isFalse);
      expect(up.percentChange, 15);
    });
  });

  group('numbers', () {
    test('perfect days and completion leave optional habits out', () {
      final r =
          _recaps({
            insightHabit(1, 'Read'): _first(20),
            insightHabit(2, 'Extra', optional: true): _first(5),
          }, from: DateTime(2026, 11)).recap(_nov)!;
      expect(r.perfectDays, 20);
      expect(r.percent, 67);
      expect(r.completed, 25);
      expect(r.dayRates[DateTime(2026, 11, 20)], 1);
      expect(r.dayRates[DateTime(2026, 11, 21)], 0);
    });

    test('optional on some days: left out on those, still in the running', () {
      final r =
          _recaps({
            insightHabit(1, 'Read', optionalDays: [6, 7]): (d) => d.weekday < 6,
            insightHabit(2, 'Water'): (_) => true,
          }, from: DateTime(2026, 11)).recap(_nov)!;
      expect(r.perfectDays, 30);
      expect(r.percent, 100);

      // November ends on a Monday; a last optional Sunday changes nothing
      final best =
          _recaps({
            insightHabit(1, 'Read', optionalDays: [1]): (_) => true,
          }).recap(_nov)!;
      expect(best.habitOfPeriod!.habitId, 1);
    });

    group('longest streak', () {
      Recap recap(bool Function(DateTime) done, {RecapPeriod period = _nov}) =>
          _recaps(
            {insightHabit(1, 'Read'): done},
            from: DateTime(2026, 9),
            today: DateTime(2027, 1, 1),
          ).recap(period)!;

      test('across two months counts from its first day', () {
        final r = recap(
          (d) =>
              (d.month == 10 && d.day >= 25) ||
              (d.month == 11 && (d.day <= 10 || d.day == 20)),
        );
        expect((r.longestStreak, r.longestStreakHabitId), (17, 1));
        expect(r.streakStillGoing, isFalse);
      });

      test('longer than the month, and still going', () {
        // 20 September to 10 December
        bool done(DateTime d) =>
            !d.isBefore(DateTime(2026, 9, 20)) &&
            !d.isAfter(DateTime(2026, 12, 10));
        final november = recap(done);
        expect((november.longestStreak, november.streakStillGoing), (72, true));
        // the days after it leave the old recap alone
        final december = recap(done, period: const RecapPeriod.month(2026, 12));
        expect(december.longestStreak, 82);
        expect(december.streakStillGoing, isFalse);
      });

      test('one that only ended in the month is not one of it', () {
        final r = recap(
          (d) => d.month == 10 || (d.month == 11 && d.day >= 10 && d.day < 21),
        );
        expect(r.longestStreak, 11);
      });

      test('a year', () {
        final r = recap(
          (d) => d.month < 12,
          period: const RecapPeriod.year(2026),
        );
        expect((r.longestStreak, r.streakStillGoing), (91, false));
      });
    });

    group('totals', () {
      Habit pages(int id, String label) =>
          insightHabit(id, 'Read')
            ..trackingType = HabitTrackingType.amount
            ..amount = 20
            ..amountLabel = label;

      /// [value] logged every day; [label] tells the unit of a day.
      Recap recap(
        Habit live,
        int Function(DateTime) value, {
        String Function(DateTime)? label,
        int octoberDays = 31,
      }) {
        final days = insightDays(DateTime(2026, 10), _dec1, {
          live: (d) => d.month == 11 || d.day <= octoberDays,
        });
        for (final day in days) {
          final copy = day.habits.first;
          if (day.date.month == 10 && day.date.day > octoberDays) continue;
          copy.amountCompleted = value(day.date);
          copy.completed = copy.amountCompleted >= copy.amount;
          if (label != null) copy.amountLabel = label(day.date);
        }
        return RecapAnalyzer(
          InsightHistory.build(days: days, habits: [live], today: _dec1),
        ).recap(_nov)!;
      }

      test('add up partial days and compare with the month before', () {
        final total =
            recap(
              pages(1, 'pages'),
              (d) => d.month == 11 ? 10 : 5,
            ).totals.single;
        expect((total.habitId, total.value, total.before), (1, 300, 155));
        expect(total.isTime, isFalse);
      });

      test('only days with the current unit, and no comparison then', () {
        final total =
            recap(
              pages(1, 'chapters'),
              (_) => 2,
              label: (d) => d.day <= 10 ? 'pages' : 'chapters',
            ).totals.single;
        expect((total.value, total.before), (40, null));
      });

      test('no comparison with a quiet month', () {
        final r = recap(pages(1, 'pages'), (_) => 10, octoberDays: 5);
        expect(r.totals.single.before, isNull);
      });

      test('none without amounts or time, or in a quiet month', () {
        expect(
          _recaps({insightHabit(1, 'Read'): (_) => true}).recap(_nov)!.totals,
          isEmpty,
        );
        final quiet = recap(pages(1, 'pages'), (d) => d.day <= 3 ? 10 : 0);
        expect((quiet.quiet, quiet.totals.isEmpty), (true, true));
      });
    });

    test('a user who joined mid-month is measured from their first day', () {
      final r =
          _recaps({
            insightHabit(1, 'Read'): (_) => true,
          }, from: DateTime(2026, 11, 11)).recap(_nov)!;
      expect((r.loggedDays, r.totalDays, r.percent), (20, 20, 100));
    });

    test('the trend covers six months and leaves unused ones empty', () {
      final r =
          _recaps(
            {insightHabit(1, 'Read'): (_) => true},
            from: DateTime(2026, 3),
            away: (d) => d.month == 8,
          ).recap(_nov)!;
      expect(r.trend.map((t) => t.month.month), [6, 7, 8, 9, 10, 11]);
      expect(r.trend[2].percent, isNull);
      expect(r.trend.last.percent, 100);
    });
  });

  test('pausing a habit in December leaves November alone', () {
    final read = insightHabit(1, 'Read');
    final days = insightDays(DateTime(2026, 10), DateTime(2026, 12, 6), {
      read: _days(20, 25),
    });
    Recap recap() =>
        RecapAnalyzer(
          InsightHistory.build(
            days: days,
            habits: [read],
            today: DateTime(2026, 12, 6),
          ),
        ).recap(_nov)!;
    final before = recap();
    read
      ..isPaused = true
      ..timestamps['isPaused'] = DateTime(2026, 12, 5).toUtc();
    final after = recap();
    expect(after.percent, before.percent);
    expect(after.habitOfPeriod!.habitId, 1);
    expect(after.completed, before.completed);

    // marking a forgotten day does change it
    days
        .firstWhere((d) => d.date == DateTime(2026, 11, 29))
        .habits
        .single
        .completed = true;
    expect(recap().completed, before.completed + 1);
  });

  group('year', () {
    const y2025 = RecapPeriod.year(2025), y2026 = RecapPeriod.year(2026);
    final jan = DateTime(2027, 1, 1);

    test('unused months are left out of the planned days', () {
      final r =
          _recaps(
            {insightHabit(1, 'Read'): _first(20)},
            from: DateTime(2025, 6),
            today: jan,
            away: (d) => d.year == 2026 && d.month == 8,
          ).recap(y2026)!;
      expect(r.totalDays, 365 - 31);
      expect(r.habitOfPeriod!.planned, 365 - 31);
      expect(r.habitOfPeriod!.done, 220);
      expect(r.unusedMonths, [DateTime(2026, 8)]);
      expect(r.trend, hasLength(12));
      expect(r.trend[7].percent, isNull);
      expect(r.comparable, isTrue);
    });

    test('names the best month', () {
      final r =
          _recaps(
            {insightHabit(1, 'Read'): (d) => d.day <= (d.month == 5 ? 29 : 20)},
            from: DateTime(2026),
            today: jan,
          ).recap(y2026)!;
      expect(r.bestMonth, DateTime(2026, 5));
    });

    test('compares only with a year of 60 logged days', () {
      RecapAnalyzer r(DateTime from) => _recaps(
        {insightHabit(1, 'Read'): (_) => true},
        from: from,
        today: jan,
      );
      expect(r(DateTime(2025, 11, 2)).recap(y2026)!.comparable, isTrue);
      expect(r(DateTime(2025, 11, 3)).recap(y2026)!.comparable, isFalse);
      expect(r(DateTime(2025, 11, 2)).exists(y2025), isTrue);
    });
  });

  group('past recaps', () {
    test('years first, unused months between used ones listed', () {
      final r = _recaps(
        {insightHabit(1, 'Read'): _first(20)},
        from: DateTime(2025, 12),
        today: DateTime(2026, 11, 3),
        // unused at the start, in the middle and at the end
        away: (d) => [1, 5, 10].contains(d.month) || d.year == 2025,
      );
      final past = r.past();
      expect(past.map((p) => p.period.key), [
        '2026-09',
        '2026-08',
        '2026-07',
        '2026-06',
        '2026-05',
        '2026-04',
        '2026-03',
        '2026-02',
      ]);
      expect(past.where((p) => !p.used).single.period.month, 5);
      expect(past.first.completed, 20);
    });

    test('previous and next skip unused months', () {
      final r = _recaps(
        {insightHabit(1, 'Read'): _first(20)},
        from: DateTime(2026, 7),
        away: (d) => d.month == 8,
      );
      const sep = RecapPeriod.month(2026, 9), jul = RecapPeriod.month(2026, 7);
      expect(r.neighbour(sep, forward: false), jul);
      expect(r.neighbour(jul, forward: true), sep);
      expect(r.neighbour(jul, forward: false), isNull);
      expect(r.neighbour(_nov, forward: true), isNull);
    });
  });

  group('only in a yearly recap', () {
    final from = DateTime(2026), today = DateTime(2027);
    const year = RecapPeriod.year(2026);

    test('the five habits completed most, most first', () {
      final done = {
        for (var i = 1; i <= 6; i++) insightHabit(i, 'Habit $i'): _first(i * 2),
      };
      final r = _recaps(done, from: from, today: today);
      expect(r.recap(year)!.top.map((h) => h.habitId), [6, 5, 4, 3, 2]);
      expect(r.recap(const RecapPeriod.month(2026, 12))!.top, isEmpty);
    });

    test('the best weekday', () {
      // every day until July, then only on Tuesdays
      bool often(DateTime d) => d.month < 7 || d.weekday == 2;
      final r = _recaps(
        {insightHabit(1, 'Read'): often, _water: _first(31)},
        from: from,
        today: today,
      );
      expect(r.recap(year)!.bestWeekday?.weekday, 2);
      expect(r.recap(const RecapPeriod.month(2026, 12))!.bestWeekday, isNull);
    });

    test('no best weekday when every day is the same', () {
      final r = _recaps({_water: _first(31)}, from: from, today: today);
      expect(r.recap(year)!.bestWeekday, isNull);
    });
  });

  group('longest perfect day streak', () {
    const year = RecapPeriod.year(2026);
    PerfectRun? run(
      bool Function(DateTime) done, {
      DateTime? from,
      Habit? other,
      bool Function(DateTime)? otherDone,
    }) =>
        _recaps(
          {insightHabit(1, 'Read'): done, if (other != null) other: otherDone!},
          from: from ?? DateTime(2026, 11),
          today: DateTime(2027, 1, 1),
        ).recap(year)!.perfectRun;
    bool Function(DateTime) without(Set<int> missed) =>
        (d) => d.month == 12 ? d.day <= 3 : !missed.contains(d.day);

    test('two misses in a row are forgiven but not counted', () {
      final r = run(without({10, 11}))!;
      expect(r.from, DateTime(2026, 11));
      expect(r.to, DateTime(2026, 12, 4));
      expect(r.days.length, 33);
      expect(r.count, 31);
      expect(r.days[9], isFalse);
      expect(r.days.last, isTrue);
    });

    test('three end it', () {
      final r = run(without({10, 11, 12}))!;
      expect(r.from, DateTime(2026, 11, 13));
      expect(r.count, 21);
      expect(r.days, everyElement(isTrue));
    });

    test('a day with one habit missing is not perfect', () {
      final r =
          run((_) => true, other: _water, otherDone: (d) => d.day.isEven)!;
      expect(r.days.first, isTrue);
      expect(r.days[1], isFalse);
      expect(r.count, r.days.where((d) => d).length);
    });

    test('counts from its real start, also in an earlier year', () {
      final going = run((_) => true, from: DateTime(2025, 2, 20))!;
      expect(going.from, DateTime(2025, 2, 20));
      expect(going.count, 315 + 365);

      // over before the year began: not part of it
      final over =
          run(
            (d) => d.year == 2025 ? d.month < 12 : d.day <= 5,
            from: DateTime(2025, 2, 20),
          )!;
      expect(over.from.year, 2026);
      expect(over.count, 5);
    });

    test('none for a month', () {
      expect(
        _recaps({insightHabit(1, 'Read'): (_) => true}).recap(_nov)!.perfectRun,
        isNull,
      );
    });
  });
}
