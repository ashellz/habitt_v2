import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/user_decisions.dart';
import 'package:habitt/services/decision_store.dart';
import 'package:habitt/services/goal_check_in_analyzer.dart';
import 'package:habitt/services/goal_check_in_store.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/services/insights/insights_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late DateTime now;
  Future<DecisionStore> open([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(values);
    prefs = await SharedPreferences.getInstance();
    return DecisionStore.of(prefs);
  }

  setUp(() => now = DateTime(2026, 11, 25, 9));
  InsightsStore insights() => InsightsStore(prefs, clock: () => now);
  GoalCheckInStore goals() => GoalCheckInStore(prefs, clock: () => now);

  group('from an older version', () {
    test('a cooldown ends at the same time, and is sent', () async {
      final end = DateTime(2026, 12, 2, 18, 30);
      final store = await open({
        'goal_check_in_cooldown_5_lower': end.toIso8601String(),
        'goal_check_in_last_shown': DateTime(2026, 11, 20).toIso8601String(),
      });
      expect(goals().blocked(5), {GoalDirection.lower});
      expect(goals().weeklyDue, isFalse);
      now = end.subtract(const Duration(minutes: 1));
      expect(goals().blocked(5), {GoalDirection.lower});
      now = end;
      expect(goals().blocked(5), isEmpty);
      expect(goals().weeklyDue, isTrue);
      expect(store.changedSince(DateTime(2020)), isNotNull);
    });

    test('happens once', () async {
      final store = await open({
        'goal_check_in_cooldown_5_lower':
            DateTime(2026, 12, 2).toIso8601String(),
      });
      goals().clearCooldown(5, [GoalDirection.lower]);
      expect(prefs.containsKey('goal_check_in_cooldown_5_lower'), isTrue);
      expect(goals().blocked(5), isEmpty);
      expect(store.value.goals['5|lower']!.on, isFalse);
    });

    test('the focus, answers and cards', () async {
      await open({
        'insights_focus':
            '{"habit":1,"reason":"driver","start":"2026-11-20",'
            '"at":"2026-11-20T08:00:00.000Z"}',
        'insights_focus_not_now': ['2|slipping|2026-11-19T08:00:00.000Z'],
        'insights_nudges': [
          '1|1|2026-11-19T08:00:00.000Z',
          '2|0|2026-11-19T08:00:00.000Z',
        ],
        'insights_card_first_shown': [
          'focus:2026-11-23:1:driver|2026-11-23',
          'recap:2026-10|2026-11-01',
        ],
        'insights_cards_closed': ['result:2026-11-01-3', 'recap:2026-10'],
      });
      expect(insights().focus!.habitId, 1);
      expect(insights().focusHidden(2, FocusReason.slipping), isTrue);
      expect(insights().nudgedHabits, {1});
      expect(insights().cardAllowed('result:2026-11-01-3'), isFalse);
      expect(insights().cardAllowed('recap:2026-10'), isFalse);
      expect(insights().cardAllowed('focus:2026-11-23:1:driver'), isTrue);
      now = DateTime(2026, 12, 7);
      expect(insights().cardAllowed('focus:2026-11-23:1:driver'), isFalse);
    });

    test('nothing there: nothing to send', () async {
      final store = await open();
      expect(store.value.isEmpty, isTrue);
      expect(store.forUpload, isNull);
      expect(store.changedSince(DateTime(2020)), isNull);
    });

    test('values that make no sense are left out', () async {
      final store = await open({
        'insights_focus': 5,
        'insights_focus_results': 'x',
        'insights_nudges': ['1', '2|1|never'],
        'goal_check_in_cooldown_5_lower': 'soon',
        'goal_check_in_last_shown': 3,
      });
      expect(store.value.isEmpty, isTrue);
    });
  });

  group('decided here', () {
    test('is there after a restart and goes up', () async {
      final store = await open();
      var edits = 0;
      store.onEdited = () => edits++;
      final before = DateTime.now();
      insights().setNudge(1, true);
      expect(edits, 1);
      expect(store.changedSince(before), isNotNull);
      expect(store.changedSince(DateTime.now()), isNull);

      final stored = prefs.getString(DecisionStore.storageKey)!;
      await open({DecisionStore.storageKey: stored});
      expect(insights().nudgedHabits, {1});
    });

    test('the same again is no change', () async {
      final store = await open();
      insights().noteCardShown('focus:a');
      insights().noteFocusOffer(DateTime(2026, 11, 23));
      var edits = 0;
      store.onEdited = () => edits++;
      insights().noteCardShown('focus:a');
      insights().noteFocusOffer(DateTime(2026, 11, 23));
      insights().stopFocus();
      expect(edits, 0);
    });

    test('cards of recaps and connections stay here', () async {
      final store = await open();
      insights()
        ..closeCard('recap:2026-10')
        ..noteCardShown('connection:1-2')
        ..closeCard('result:x');
      expect(store.value.cards.keys, ['result:x']);
    });

    test('holds against a clock that is a bit ahead', () async {
      final store = await open();
      final ahead = now.toUtc().add(const Duration(hours: 3));
      store.merge(
        UserDecisions(
          focus: FocusPick(
            habitId: 9,
            reason: 'driver',
            start: DateTime(2026, 11, 25),
            at: ahead,
          ),
          nudges: {1: (on: true, at: ahead)},
          goals: {'1|lower': (on: true, at: ahead)},
        ),
        full: false,
        now: now,
      );
      final theirs = store.value;
      insights()
        ..setNudge(1, false)
        ..startFocus(2, FocusReason.slipping);
      goals().clearCooldown(1, [GoalDirection.lower]);
      final merged = store.value.merge(theirs);
      expect(merged.nudges[1]!.on, isFalse);
      expect(merged.goals['1|lower']!.on, isFalse);
      expect(merged.running!.habitId, 2);
    });

    test('stopping and picking again in one week', () async {
      await open();
      final week = DateTime(2026, 11, 23);
      final past = [DateTime(2026, 11, 9), DateTime(2026, 11, 16)];
      past.forEach(insights().noteFocusOffer);
      expect(insights().focusOffersAllowed(week), isFalse);
      insights().startFocus(1, FocusReason.driver);
      insights().stopFocus();
      expect(insights().focus, isNull);
      expect(insights().focusOffersAllowed(week), isTrue);
      now = now.add(const Duration(minutes: 1));
      insights().startFocus(1, FocusReason.driver);
      expect(insights().focus!.habitId, 1);
    });
  });

  group('from another device', () {
    final theirs = UserDecisions(
      nudges: {1: (on: true, at: DateTime.utc(2026, 11, 20))},
    );

    test('tells listeners only when something changed', () async {
      final store = await open();
      var told = 0, edits = 0;
      store
        ..addListener(() => told++)
        ..onEdited = () => edits++;
      expect(store.merge(theirs, full: true, now: now), isTrue);
      expect(store.merge(theirs, full: true, now: now), isFalse);
      expect(store.merge(null, full: false, now: now), isFalse);
      expect((told, edits), (1, 0));
      expect(store.changedSince(DateTime(2020)), isNull);
    });

    test('a full backup without them, or an older format', () async {
      final store = await open();
      store.merge(theirs, full: true, now: now);
      final before = DateTime.now();
      store.merge(null, full: true, now: now);
      expect(store.changedSince(before), isNotNull);
      final then = DateTime.now();
      store.merge(
        UserDecisions.fromMap(theirs.toMap()..['format'] = 0),
        full: true,
        now: now,
      );
      expect(store.changedSince(then), isNotNull);
      expect(insights().nudgedHabits, {1});
    });

    test('replaced: theirs, or ours for the habits there are', () async {
      final store = await open();
      insights()
        ..setNudge(2, true)
        ..setNudge(3, true);
      store.replace(null, habitIds: {3}, now: now);
      expect(insights().nudgedHabits, {3});
      store.replace(theirs, habitIds: {3}, now: now);
      expect(insights().nudgedHabits, {1});
    });
  });

  test('opening the app corrects a clock that was ahead', () async {
    now = DateTime(2027, 11, 25);
    final store = await open();
    goals().markShown();
    now = DateTime(2026, 11, 25);
    final before = DateTime.now();
    store.tidy(const {}, now: now);
    expect(goals().lastShown, now.toUtc());
    expect(store.changedSince(before), isNotNull);
    now = DateTime(2026, 12, 2);
    expect(goals().weeklyDue, isTrue);
  });

  test('damaged storage reads as nothing', () async {
    final store = await open({DecisionStore.storageKey: '{'});
    expect(store.value.isEmpty, isTrue);
    insights().setNudge(1, true);
    expect(jsonDecode(prefs.getString(DecisionStore.storageKey)!), isA<Map>());
  });
}
