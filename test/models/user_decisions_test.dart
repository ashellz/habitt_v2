import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/user_decisions.dart';

DateTime _day(int day, [int hour = 9]) => DateTime.utc(2026, 11, day, hour);

FocusPick _pick(int habit, int day, {int hour = 9, String reason = 'driver'}) =>
    FocusPick(
      habitId: habit,
      reason: reason,
      start: DateTime(2026, 11, day),
      at: _day(day, hour),
    );

StoredResult _result(
  FocusPick pick, {
  int logged = 14,
  int done = 7,
  String name = 'Push-ups',
  bool seen = false,
}) =>
    StoredResult.fromMap({
      'habit': pick.habitId,
      'name': name,
      'icon': '💪',
      'reason': pick.reason,
      'start': pick.toMap()['start'],
      'at': pick.toMap()['at'],
      'days': ['done', 'missed'],
      'done': done,
      'planned': 14,
      'logged': logged,
      'others': .5,
      'before': 3,
      'othersBefore': null,
      'seen': seen,
    })!;

UserDecisions _decided({
  FocusPick? focus,
  List<FocusPick> stopped = const [],
  List<StoredResult> results = const [],
}) => const UserDecisions().copyWith(
  focus: focus,
  stopped: stopped,
  storedResults: results,
);

String _text(UserDecisions d) => jsonEncode(d.toMap());

UserDecisions _sent(UserDecisions d) =>
    UserDecisions.fromMap(jsonDecode(_text(d)))!;

/// [a] and [b] merged, after checking that the order doesn't matter.
UserDecisions _both(UserDecisions a, UserDecisions b) {
  final merged = a.merge(b);
  expect(_text(b.merge(a)), _text(merged));
  expect(_text(merged.merge(a)), _text(merged));
  return merged;
}

final _everything = UserDecisions(
  focus: _pick(2, 20),
  stopped: [_pick(3, 1).stopped(_day(4))],
  storedResults: [_result(_pick(1, 5), seen: true)],
  notNow: {'4|slipping': _day(3)},
  nudges: {5: (on: true, at: _day(6)), -6: (on: false, at: _day(7))},
  goals: {'7|lower': (on: false, at: _day(8))},
  goalSheetShown: _day(9),
  ideas: const {'2026-11-02': true, '2026-11-09': false},
  cards: {'result:x': (first: _day(10), closed: true)},
);

void main() {
  group('stored', () {
    test('comes back as it was', () {
      final read = _sent(_everything);
      expect(_text(read), _text(_everything));
      expect(read.format, UserDecisions.currentFormat);
      expect(read.running!.habitId, 2);
      expect(read.nudges[-6]!.on, isFalse);
    });

    test('missing parts are empty, anything else is nothing', () {
      expect(UserDecisions.fromMap(const {})!.isEmpty, isTrue);
      expect(UserDecisions.fromMap(const {})!.format, 0);
      for (final raw in [null, 'x', 3, <Object>[]]) {
        expect(UserDecisions.fromMap(raw), isNull);
      }
    });

    test('a broken entry is left out by itself', () {
      final map = jsonDecode(_text(_everything)) as Map<String, dynamic>;
      final good = Map<String, dynamic>.of((map['results'] as List).single);
      (map['stopped'] as List).addAll([
        null,
        {'habit': 1},
        // never stopped
        _pick(9, 9).toMap(),
      ]);
      (map['results'] as List).addAll([
        'x',
        {...good, 'at': 'yesterday'},
        {...good, 'habit': 8, 'done': null},
        {
          ...good,
          'habit': 8,
          'days': [1],
        },
        {...good, 'habit': 8, 'others': 'many'},
      ]);
      (map['notNow'] as Map<String, dynamic>).addAll({
        'x|driver': good['at'],
        '1|driver': 5,
      });
      (map['nudges'] as Map<String, dynamic>).addAll({
        'x': <String, dynamic>{'on': true, 'at': good['at']},
        '1': <String, dynamic>{'on': 1, 'at': good['at']},
        '2': null,
      });
      (map['goals'] as Map<String, dynamic>).addAll({'1|lower': true, '1': 5});
      (map['ideas'] as Map<String, dynamic>).addAll({
        'someday': true,
        '2026-11-16': 'yes',
      });
      (map['cards'] as Map<String, dynamic>).addAll({'a': null, 'b': 1});
      expect(_text(UserDecisions.fromMap(map)!), _text(_everything));

      for (final key in map.keys.toList()) {
        for (final broken in [null, 'x', 1, <Object>[], <String, Object>{}]) {
          expect(
            UserDecisions.fromMap({...map, key: broken}),
            isNotNull,
            reason: '$key: $broken',
          );
        }
      }
    });

    test('a reason of a later version is kept, with new keys ignored', () {
      final later = _decided(focus: _pick(1, 3, reason: 'mood'));
      final map = {
        ..._sent(later).toMap(),
        'format': 7,
        'weather': {'sunny': true},
      };
      final read = UserDecisions.fromMap(map)!;
      expect(read.format, 7);
      expect(read.merge(const UserDecisions()).running!.reason, 'mood');
      expect(read.toMap(), isNot(contains('weather')));
    });
  });

  group('two devices', () {
    test('the focus picked later wins, then the higher habit', () {
      final monday = _decided(focus: _pick(5, 2));
      final tuesday = _decided(focus: _pick(1, 3));
      expect(_both(monday, tuesday).running!.habitId, 1);
      expect(_both(monday, _decided(focus: _pick(6, 2))).running!.habitId, 6);
      expect(
        _both(
          monday,
          _decided(focus: _pick(5, 2, reason: 'slipping')),
        ).running!.reason,
        'slipping',
      );
      expect(_both(monday, const UserDecisions()).running!.habitId, 5);
    });

    test('stopped on one is stopped on both, without a result', () {
      final pick = _pick(1, 2);
      final stopped = _decided(focus: pick, stopped: [pick.stopped(_day(12))]);
      final finished = _decided(focus: pick, results: [_result(pick)]);
      final merged = _both(stopped, finished);
      expect(merged.running, isNull);
      expect(merged.results, isEmpty);

      // also when the next one was picked long after
      final next = _both(merged, _decided(focus: _pick(2, 25)));
      expect(next.running!.habitId, 2);
      expect(_both(next, finished).results, isEmpty);
    });

    test('the same habit picked again after stopping runs', () {
      final first = _pick(1, 2), again = _pick(1, 2, hour: 11);
      final stopped = _decided(
        focus: first,
        stopped: [first.stopped(_day(2, 10))],
      );
      expect(_both(stopped, _decided(focus: again)).running!.id, again.id);
    });

    test('no result for a focus another was picked during', () {
      final first = _pick(1, 2), second = _pick(2, 3);
      final a = _decided(focus: first, results: [_result(first)]);
      expect(_both(a, _decided(focus: second)).results, isEmpty);

      // both finished one while apart
      final b = _decided(focus: second, results: [_result(second)]);
      expect(_both(a, b).results.single.habitId, 2);

      // and not again when the second one is stopped and a third picked
      final third = _decided(
        focus: _pick(3, 20),
        stopped: [second.stopped(_day(18))],
      );
      expect(_both(a, third).results, isEmpty);
    });

    test('a focus picked on the day the last one ended keeps its result', () {
      final first = _pick(1, 2, hour: 22);
      final merged = _both(
        _decided(focus: first, results: [_result(first)]),
        _decided(focus: _pick(2, 16, hour: 0)),
      );
      expect(merged.results.single.habitId, 1);
      expect(merged.running!.habitId, 2);
    });

    test('of two results the one that knew more days, seen on either', () {
      final pick = _pick(1, 2);
      StoredResult merged(StoredResult x, StoredResult y) =>
          _both(_decided(results: [x]), _decided(results: [y])).results.single;

      final fuller = merged(
        _result(pick, logged: 9, done: 9, seen: true),
        _result(pick, logged: 12, done: 6),
      );
      expect(fuller.json['logged'], 12);
      expect(fuller.seen, isTrue);
      expect(
        merged(_result(pick, done: 6), _result(pick, done: 8)).json['done'],
        8,
      );
      expect(
        merged(_result(pick, name: 'A'), _result(pick, name: 'B')).json['name'],
        'B',
      );
    });

    test('the newest 12 results, newest first', () {
      List<StoredResult> every(int from) => [
        for (var i = from; i < 14; i += 2)
          _result(
            FocusPick(
              habitId: i,
              reason: 'driver',
              start: DateTime(2026, 1, 1 + 14 * i),
              at: DateTime.utc(2026, 1, 1 + 14 * i, 9),
            ),
          ),
      ];
      final merged = _both(
        _decided(results: every(0)),
        _decided(results: every(1)),
      );
      expect(merged.results.map((r) => r.habitId), [
        for (var i = 13; i > 1; i--) i,
      ]);
    });

    test('the later answer counts, also a "no"', () {
      final merged = _both(
        UserDecisions(
          notNow: {'1|driver': _day(1), '2|driver': _day(2)},
          nudges: {1: (on: true, at: _day(1)), 2: (on: true, at: _day(3))},
          goals: {
            '1|lower': (on: true, at: _day(1)),
            '1|raise': (on: true, at: _day(3)),
          },
          goalSheetShown: _day(5),
        ),
        UserDecisions(
          notNow: {'1|driver': _day(4)},
          nudges: {1: (on: false, at: _day(2)), 2: (on: false, at: _day(3))},
          goals: {
            '1|lower': (on: false, at: _day(2)),
            '1|raise': (on: false, at: _day(3)),
          },
          goalSheetShown: _day(4),
        ),
      );
      expect(merged.notNow, {'1|driver': _day(4), '2|driver': _day(2)});
      // at the same moment: no reminder, and answered
      expect(merged.nudges.values.map((a) => a.on), [false, false]);
      expect(merged.goals['1|lower']!.on, isFalse);
      expect(merged.goals['1|raise']!.on, isTrue);
      expect(merged.goalSheetShown, _day(5));
    });

    test('seen once is seen', () {
      final merged = _both(
        UserDecisions(
          ideas: const {'2026-11-02': false, '2026-11-09': false},
          cards: {'a': (first: _day(3), closed: false)},
        ),
        UserDecisions(
          ideas: const {'2026-11-02': true, '2026-11-09': false},
          cards: {'a': (first: _day(5), closed: true)},
        ),
      );
      expect(merged.ideas, {'2026-11-02': true, '2026-11-09': false});
      expect(merged.cards, {'a': (first: _day(3), closed: true)});
    });

    test('weeks: the last three', () {
      final merged = _both(
        const UserDecisions(ideas: {'2026-11-02': true, '2026-11-16': true}),
        const UserDecisions(ideas: {'2026-11-09': true, '2026-11-23': true}),
      );
      expect(merged.ideas.keys, ['2026-11-09', '2026-11-16', '2026-11-23']);
    });
  });

  test('three devices agree, whatever arrives first', () {
    final random = Random(7);
    // few habits and moments, so they meet often
    FocusPick pick() => _pick(
      random.nextInt(3),
      1 + random.nextInt(28),
      hour: 9 + random.nextInt(2),
      reason: random.nextBool() ? 'driver' : 'slipping',
    );
    Answer answer() => (on: random.nextBool(), at: _day(1 + random.nextInt(3)));
    UserDecisions any() => const UserDecisions().copyWith(
      focus: random.nextInt(4) == 0 ? null : pick(),
      stopped: [
        for (var i = random.nextInt(9); i > 0; i--)
          pick().stopped(_day(1 + random.nextInt(28), random.nextInt(20))),
      ],
      storedResults: [
        for (var i = random.nextInt(14); i > 0; i--)
          _result(
            pick(),
            logged: 8 + random.nextInt(2),
            done: random.nextInt(2),
            seen: random.nextBool(),
          ),
      ],
      notNow: {
        for (var i = 0; i < 2; i++)
          '${random.nextInt(3)}|driver': _day(1 + random.nextInt(3)),
      },
      nudges: {for (var i = 0; i < 2; i++) random.nextInt(3): answer()},
      goals: {
        for (var i = 0; i < 2; i++) '${random.nextInt(3)}|lower': answer(),
      },
      goalSheetShown: random.nextBool() ? _day(1 + random.nextInt(9)) : null,
      ideas: {
        for (var i = 0; i < 3; i++)
          '2026-11-0${1 + random.nextInt(9)}': random.nextBool(),
      },
      cards: {
        for (var i = 0; i < 2; i++)
          'focus:${random.nextInt(3)}': (
            first: _day(1 + random.nextInt(3)),
            closed: random.nextBool(),
          ),
      },
    );
    for (var i = 0; i < 400; i++) {
      final (a, b, c) = (_sent(any()), _sent(any()), _sent(any()));
      final one = a.merge(b).merge(c);
      for (final other in [
        a.merge(c).merge(b),
        b.merge(a).merge(c),
        b.merge(c).merge(a),
        c.merge(a).merge(b),
        c.merge(b).merge(a),
        a.merge(b.merge(c)),
        one.merge(one),
        one.merge(b),
        _sent(a.merge(b)).merge(_sent(c)),
      ]) {
        expect(_text(other), _text(one), reason: 'round $i');
      }
    }
  });

  group('clocks', () {
    test('what is dated a year ahead is ignored by itself', () {
      final ahead = _day(1).add(const Duration(days: 365));
      final wrong = UserDecisions(
        focus: FocusPick(
          habitId: 1,
          reason: 'driver',
          start: DateTime(2027, 11),
          at: ahead,
        ),
        notNow: {'1|driver': ahead, '2|driver': _day(1)},
        nudges: {1: (on: true, at: ahead)},
        goals: {'1|lower': (on: true, at: ahead)},
        goalSheetShown: ahead,
        ideas: const {'2027-11-01': false},
        cards: {'a': (first: ahead, closed: true)},
      );
      final kept = wrong.withoutFuture(_day(2));
      expect(_text(kept), _text(UserDecisions(notNow: {'2|driver': _day(1)})));
    });

    test('a few hours ahead is fine', () {
      final a = UserDecisions(goalSheetShown: _day(2, 20));
      expect(a.withoutFuture(_day(2)).goalSheetShown, _day(2, 20));
    });

    test('a corrected clock: decided now', () {
      final now = DateTime(2026, 11, 2, 9);
      final ahead = now.add(const Duration(days: 365)).toUtc();
      final pick = FocusPick(
        habitId: 1,
        reason: 'driver',
        start: DateTime(2027, 11, 2),
        at: ahead,
      );
      final fixed = UserDecisions(
        focus: pick,
        goalSheetShown: ahead,
        nudges: {1: (on: true, at: ahead), 2: (on: true, at: _day(1))},
      ).withClockAt(now);
      expect(fixed.running!.at, now.toUtc());
      expect(fixed.running!.start, DateTime(2026, 11, 2));
      expect(fixed.goalSheetShown, now.toUtc());
      expect(fixed.nudges[1], (on: true, at: now.toUtc()));
      expect(fixed.nudges[2]!.at, _day(1));

      // one that was stopped stays stopped
      final stopped = UserDecisions(
        focus: pick,
        stopped: [pick.stopped(ahead)],
      ).withClockAt(now);
      expect(stopped.running, isNull);
    });
  });

  group('cleaning up', () {
    final late = DateTime.utc(2027, 1, 15);

    test('answers go after 60 days, choices only without their habit', () {
      final kept = _everything.cleanedUp(late, {5, 2});
      expect(kept.notNow, isEmpty);
      expect(kept.goals, isEmpty);
      expect(kept.nudges.keys, [5]);
      expect(kept.focus!.habitId, 2);
      expect(kept.storedResults, hasLength(1));
      expect(kept.goalSheetShown, _day(9));
    });

    test('not before, and a missing habit may still arrive', () {
      final soon = _everything.cleanedUp(_day(28), const {});
      expect(_text(soon), _text(_everything));
      final gone = _everything.cleanedUp(DateTime.utc(2027, 3), const {});
      expect(gone.focus, isNull);
      expect(gone.nudges, isEmpty);
    });

    test('only for the habits there are', () {
      final kept = _everything.onlyFor({5});
      expect(kept.focus, isNull);
      expect(kept.nudges.keys, [5]);
      expect(kept.notNow, isEmpty);
      expect(kept.goals, isEmpty);
      expect(kept.storedResults, hasLength(1));
    });
  });
}
