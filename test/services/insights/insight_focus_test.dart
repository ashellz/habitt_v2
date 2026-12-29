import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/services/insights/insight_trends.dart';
import 'package:habitt/services/insights/insights_store.dart';
import 'package:habitt/util/date_key.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fixtures/insights_factory.dart';

final _start = DateTime(2026, 11, 2);
final _end = addCalendarDays(_start, 14);

InsightHistory _history(
  Map<Habit, bool Function(DateTime)> done, {
  DateTime? today,
  bool Function(DateTime)? away,
  DateTime? from,
}) => insightHistory(
  from ?? addCalendarDays(_start, -60),
  today ?? _end,
  done,
  away: away,
);

Focus _focus([int habit = 1]) => Focus(
  habitId: habit,
  reason: FocusReason.driver,
  start: _start,
  decidedAt: _start,
);

FocusResult _result(
  FocusNumbers n, {
  int habit = 1,
  DateTime? start,
  DateTime? decidedAt,
}) => FocusResult(
  habitId: habit,
  name: 'Push-ups',
  icon: '💪',
  reason: FocusReason.driver,
  start: start ?? _start,
  decidedAt: decidedAt ?? start ?? _start,
  numbers: n,
);

/// Every other day before the focus, [during] in it.
bool Function(DateTime) _then(bool Function(DateTime) during) =>
    (d) =>
        d.isBefore(_start)
            ? calendarDaysBetween(DateTime(2020), d).isEven
            : during(d);

void main() {
  group('numbers', () {
    test('while it runs: days so far, the rest ahead', () {
      final n = FocusAnalyzer.numbers(
        _history({
          insightHabit(1, 'Push-ups'): (d) => d.day != 4,
          insightHabit(2, 'Read'): (_) => true,
        }, today: addCalendarDays(_start, 5)),
        _focus(),
      );
      expect(n.days, hasLength(14));
      expect(n.days.where((d) => d == FocusDay.ahead), hasLength(9));
      expect(n.days[2], FocusDay.missed);
      expect((n.done, n.planned), (4, 5));
      expect(n.othersNow, 1);
      expect(n.perWeekBefore, 7);
    });

    test('now and before are both a share of the planned days', () {
      final n = FocusAnalyzer.numbers(
        _history({
          insightHabit(1, 'Push-ups'): _then((d) => d.day != 4),
          insightHabit(2, 'Read'): (_) => true,
        }, today: addCalendarDays(_start, 5)),
        _focus(),
      );
      expect(n.rateNow, .8);
      expect(n.rateBefore, .5);
    });

    test('no share before the first day is over or without a past', () {
      final n = FocusAnalyzer.numbers(
        _history(
          {insightHabit(1, 'Push-ups'): (_) => true},
          today: _start,
          from: addCalendarDays(_start, -3),
        ),
        _focus(),
      );
      expect((n.rateNow, n.rateBefore), (null, null));
    });

    test('days it is not planned on are neither done nor missed', () {
      final n = FocusAnalyzer.numbers(
        _history({
          insightHabit(1, 'Swim', weekdays: [1, 3]): (_) => true,
          insightHabit(2, 'Read'): (_) => true,
        }),
        _focus(),
      );
      expect(n.days[0], isNot(FocusDay.missed));
      expect(n.days.where((d) => d == FocusDay.missed), isEmpty);
    });

    test('no comparison without 10 logged days in the 4 weeks before', () {
      final n = FocusAnalyzer.numbers(
        _history({
          insightHabit(1, 'Push-ups'): (_) => true,
        }, from: addCalendarDays(_start, -9)),
        _focus(),
      );
      expect(n.perWeekBefore, isNull);
      expect(_result(n).comparable, isFalse);
    });
  });

  group('result', () {
    FocusResult result(
      bool Function(DateTime) own,
      bool Function(DateTime) others, {
      bool Function(DateTime)? away,
    }) => _result(
      FocusAnalyzer.numbers(
        _history({
          insightHabit(1, 'Push-ups'): _then(own),
          insightHabit(2, 'Read'): _then(others),
        }, away: away),
        _focus(),
      ),
    );
    bool same(DateTime d) => calendarDaysBetween(DateTime(2020), d).isEven;

    test('up, same and down, for the habit and the rest', () {
      final up = result((_) => true, same);
      expect(
        (up.habitChange, up.othersChange),
        (FocusChange.up, FocusChange.same),
      );
      expect(up.perWeekNow, 7);
      final down = result((d) => d.day % 7 == 0, (_) => true);
      expect(
        (down.habitChange, down.othersChange),
        (FocusChange.down, FocusChange.up),
      );
    });

    test('too few logged days say nothing about change', () {
      final r = result(
        (_) => true,
        (_) => true,
        away: (d) => !d.isBefore(addCalendarDays(_start, 7)),
      );
      expect(r.tooFewDays, isTrue);
      expect(r.comparable, isFalse);
    });

    test('survives being stored', () {
      final r = result((_) => true, same);
      final again = FocusResult.fromJson(r.toJson());
      expect(again.toJson(), r.toJson());
      expect(again.key, r.key);
    });
  });

  group('suggestion', () {
    final week = DateTime(2026, 11, 30);
    HabitTrend slip(int id) =>
        HabitTrend(habitId: id, done: 8, planned: 28, before: .8);

    List<FocusSuggestion> ideas({
      double driverRate = .5,
      int? driver = 1,
      List<HabitTrend>? slipping,
      List<HabitTrend> easing = const [],
      List<HabitTrend> low = const [],
      Set<int> fixed = const {},
      Set<(int, FocusReason)> hidden = const {},
    }) => FocusAnalyzer.ideas(
      history: _history(
        {
          insightHabit(1, 'Push-ups'): everyTen((driverRate * 10).round()),
          insightHabit(2, 'Read'): (_) => true,
          insightHabit(3, 'Walk'): (_) => true,
        },
        today: week,
        from: DateTime(2026, 9),
      ),
      week: week,
      driverId: driver,
      trends: TrendReport(
        goingWell: const [],
        slipping: slipping ?? [slip(2), slip(3)],
        easing: easing,
        low: low,
        comparable: true,
        daysSoFar: 56,
      ),
      skip: (id, _) => fixed.contains(id),
      hidden: (id, reason) => hidden.contains((id, reason)),
    );
    List<int> ids(List<FocusSuggestion> found) => [
      for (final i in found) i.habitId,
    ];

    test('the driver while it has room to grow', () {
      final s = ideas().first;
      expect((s.habitId, s.reason), (1, FocusReason.driver));
      expect(s.planned, 28);
      expect(ids(ideas(driverRate: .9)), [2, 3]);
    });

    test('then what slips, unless something else fixes it', () {
      expect(ids(ideas()), [1, 2, 3]);
      expect(ids(ideas(driver: null, fixed: {2})), [3]);
      expect(ideas(driver: null, fixed: {2, 3}), isEmpty);
      expect(ideas(driver: null, slipping: const []), isEmpty);
    });

    test('then smaller falls and what is seldom done, each habit once', () {
      final found = ideas(
        slipping: [slip(2)],
        easing: [slip(3)],
        low: [slip(1), slip(4)],
      );
      expect(ids(found), [1, 2, 3, 4]);
      expect(found.last.reason, FocusReason.low);
    });

    test('knows a large fall from a small one', () {
      HabitTrend trend(int id, double before) =>
          HabitTrend(habitId: id, done: 14, planned: 28, before: before);
      final found = ideas(
        driver: null,
        slipping: [trend(2, .8)],
        easing: [trend(3, .75)],
        low: [trend(1, .6)],
      );
      expect([for (final i in found) i.before], [.8, .75, null]);
      expect([for (final i in found) i.fellFar], [true, false, false]);
    });

    test('never more than five', () {
      expect(
        ideas(low: [for (var i = 4; i < 12; i++) slip(i)]),
        hasLength(FocusAnalyzer.maxIdeas),
      );
    });

    test('nothing the user said not now to', () {
      expect(ids(ideas(hidden: {(1, FocusReason.driver)})), [2, 3]);
      expect(ids(ideas(driver: null, hidden: {(2, FocusReason.slipping)})), [
        3,
      ]);
      // not again right away for a weaker reason
      expect(
        ids(
          ideas(
            slipping: const [],
            low: [slip(1)],
            hidden: {(1, FocusReason.driver)},
          ),
        ),
        isEmpty,
      );
    });
  });

  group('store', () {
    late DateTime now;
    late InsightsStore store;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      now = DateTime(2026, 11, 2, 9);
      store = InsightsStore(
        await SharedPreferences.getInstance(),
        clock: () => now,
      );
    });
    const numbers = FocusNumbers(
      days: [],
      done: 10,
      planned: 14,
      loggedDays: 14,
      othersNow: .7,
      perWeekBefore: 3,
      othersBefore: .6,
    );

    test('"Not now" and a result hide the same idea for 4 weeks', () {
      store.focusNotNow(1, FocusReason.driver);
      expect(store.focusHidden(1, FocusReason.driver), isTrue);
      expect(store.focusHidden(1, FocusReason.slipping), isFalse);
      expect(store.focusHidden(2, FocusReason.driver), isFalse);
      now = addCalendarDays(now, 27);
      expect(store.focusHidden(1, FocusReason.driver), isTrue);
      now = addCalendarDays(now, 1);
      expect(store.focusHidden(1, FocusReason.driver), isFalse);
    });

    test('keeps the running focus, then its result', () {
      final focus = store.startFocus(1, FocusReason.driver);
      expect(store.focus!.end, DateTime(2026, 11, 16));
      now = DateTime(2026, 11, 16);
      store.concludeFocus(_result(numbers, decidedAt: focus.decidedAt));
      expect(store.focus, isNull);
      expect(store.focusResults.single.seen, isFalse);
      expect(store.focusHidden(1, FocusReason.driver), isTrue);
      store.markResultSeen(store.focusResults.single.key);
      expect(store.focusResults.single.seen, isTrue);
    });

    test('newest result first, 12 at most', () {
      for (var i = 0; i < 14; i++) {
        store.concludeFocus(
          _result(numbers, start: addCalendarDays(_start, i * 14)),
        );
      }
      expect(store.focusResults, hasLength(InsightsStore.maxResults));
      expect(store.focusResults.first.start, addCalendarDays(_start, 13 * 14));
    });

    test(
      'Home stops offering after two ignored weeks, until one is opened',
      () {
        final weeks = [
          for (var i = 0; i < 4; i++) DateTime(2026, 11, 2 + 7 * i),
        ];
        for (final w in weeks.take(2)) {
          expect(store.focusOffersAllowed(w), isTrue);
          store.noteFocusOffer(w);
          // still the same week
          expect(store.focusOffersAllowed(w), isTrue);
        }
        expect(store.focusOffersAllowed(weeks[2]), isFalse);
        store.startFocus(1, FocusReason.driver);
        expect(store.focusOffersAllowed(weeks[3]), isTrue);
      },
    );

    test('damaged values read as nothing', () async {
      SharedPreferences.setMockInitialValues({
        'insights_focus': '{',
        'insights_focus_results': ['x'],
      });
      final broken = InsightsStore(await SharedPreferences.getInstance());
      expect(broken.focus, isNull);
      expect(broken.focusResults, isEmpty);
    });
  });
}
