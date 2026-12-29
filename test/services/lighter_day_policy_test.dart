import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/services/lighter_day_policy.dart';

import '../fixtures/goal_history_factory.dart';
import '../fixtures/habit_factory.dart';

Habit _duration({int goalMin = 25, int doneMin = 0, int streak = 0}) =>
    buildTestHabit(
      trackingType: HabitTrackingType.duration,
      amount: 0,
      duration: goalMin * 60,
      durationCompleted: doneMin * 60,
    )..streak = streak;

LighterDayInput _input(
  Habit habit, {
  List<int> pastMinutes = const [25, 25, 25, 25, 25, 25, 25],
  int goalMin = 25,
  int lighterThisWeek = 0,
  int misses = 0,
  int perfectStreak = 0,
  int perfectMisses = 0,
  int order = 0,
  bool optional = false,
}) => LighterDayInput(
  habit: habit,
  scheduledToday: true,
  recent: goalHistory(minutes(pastMinutes), goal: goalMin * 60),
  lighterDaysThisWeek: lighterThisWeek,
  habitMisses: misses,
  perfectStreak: perfectStreak,
  perfectTailMisses: perfectMisses,
  order: order,
  optionalToday: optional,
);

void main() {
  group('offered values', () {
    test('partial progress: done value plus two in between', () {
      expect(
        LighterDayPolicy.offeredValues(
          progress: 18 * 60,
          goal: 30 * 60,
          isDuration: true,
        ),
        [18 * 60, 20 * 60, 25 * 60],
      );
    });

    test('no progress: 25%, 40% and 60% on clean steps', () {
      expect(
        LighterDayPolicy.offeredValues(
          progress: 0,
          goal: 25 * 60,
          isDuration: true,
        ),
        [5 * 60, 10 * 60, 15 * 60],
      );
    });

    test('small amounts never offer zero', () {
      expect(
        LighterDayPolicy.offeredValues(progress: 0, goal: 3, isDuration: false),
        [1],
      );
    });
  });

  group('eligibility', () {
    test('missed yesterday is eligible', () {
      final offer = LighterDayPolicy.evaluate(
        _input(_duration(), pastMinutes: [25, 25, 25, 25, 25, 25, 0]),
      )!;
      expect(offer.kind, LighterDayKind.lighter);
      expect(offer.missedYesterday, isTrue);
      expect(offer.values, [5 * 60, 10 * 60, 15 * 60]);
      expect(offer.daysLeft, 2);
    });

    test('doing well is not eligible', () {
      expect(LighterDayPolicy.evaluate(_input(_duration())), isNull);
    });

    test('low hit rate is eligible', () {
      expect(
        LighterDayPolicy.evaluate(
          _input(_duration(), pastMinutes: [10, 25, 10, 10, 25, 10, 25]),
        ),
        isNotNull,
      );
    });

    test('allowance used up is not eligible', () {
      expect(
        LighterDayPolicy.evaluate(
          _input(
            _duration(),
            pastMinutes: [25, 25, 25, 25, 25, 25, 0],
            lighterThisWeek: 2,
          ),
        ),
        isNull,
      );
    });

    test('completed and already lighter habits are not eligible', () {
      final past = [25, 25, 25, 25, 25, 25, 0];
      expect(
        LighterDayPolicy.evaluate(
          _input(_duration()..completed = true, pastMinutes: past),
        ),
        isNull,
      );
      expect(
        LighterDayPolicy.evaluate(
          _input(_duration()..dayGoal = 600, pastMinutes: past),
        ),
        isNull,
      );
    });
  });

  group('streak ends tonight', () {
    test('two misses in a row with allowance left: lighter offer', () {
      final offer = LighterDayPolicy.evaluate(
        _input(_duration(streak: 12), misses: 2),
      )!;
      expect(offer.kind, LighterDayKind.lighter);
      expect(offer.streakAtRisk, 12);
      expect(offer.values, [5 * 60, 10 * 60, 15 * 60]);
    });

    test('two misses in a row with allowance used up: save streak', () {
      final offer = LighterDayPolicy.evaluate(
        _input(_duration(streak: 12), misses: 2, lighterThisWeek: 2),
      )!;
      expect(offer.kind, LighterDayKind.saveStreak);
      expect(offer.values, isEmpty);
    });

    test('perfect-days streak at risk counts too', () {
      final offer = LighterDayPolicy.evaluate(
        _input(_duration(), perfectStreak: 20, perfectMisses: 2),
      )!;
      expect(offer.streakAtRisk, 20);
    });

    test('any progress today means the streak is safe tonight', () {
      final offer = LighterDayPolicy.evaluate(
        _input(_duration(doneMin: 5, streak: 12), misses: 2),
      );
      expect(offer?.streakAtRisk, isNull);
    });
  });

  group('optional today', () {
    test('offered, but the app does not bring it up', () {
      final offer =
          LighterDayPolicy.evaluate(
            _input(
              _duration(),
              pastMinutes: [25, 25, 0],
              optional: true,
            ),
          )!;
      expect(offer.optionalToday, isTrue);
      expect(offer.prompts, isFalse);
    });

    test('brought up when its own streak ends tonight', () {
      final offer =
          LighterDayPolicy.evaluate(
            _input(_duration(streak: 12), misses: 2, optional: true),
          )!;
      expect(offer.streakAtRisk, 12);
      expect(offer.prompts, isTrue);
    });

    test('never for the perfect days, which it does not count toward', () {
      LighterDayOffer? offer({required bool optional}) =>
          LighterDayPolicy.evaluate(
            _input(
              _duration(),
              perfectStreak: 20,
              perfectMisses: 2,
              optional: optional,
            ),
          );
      expect(offer(optional: false)?.streakAtRisk, 20);
      expect(offer(optional: false)?.perfectDaysAtRisk, isTrue);
      expect(offer(optional: true), isNull);
    });
  });

  test('priority: streak at risk, missed yesterday, closest, order', () {
    LighterDayOffer offer({
      int? risk,
      bool missed = false,
      int progress = 0,
      int order = 0,
    }) => LighterDayOffer(
      habit: _duration(),
      kind: LighterDayKind.lighter,
      values: const [],
      progress: progress,
      usualGoal: 100,
      isDuration: false,
      daysLeft: 2,
      missedYesterday: missed,
      order: order,
      streakAtRisk: risk,
    );
    final a = offer(progress: 90, order: 0);
    final b = offer(missed: true, order: 1);
    final c = offer(risk: 5, order: 2);
    expect(LighterDayPolicy.sorted([a, b, c]).first, same(c));
    expect(LighterDayPolicy.sorted([a, b]).first, same(b));
    final d = offer(progress: 50, order: 3);
    expect(LighterDayPolicy.sorted([d, a]).first, same(a));
  });

  group('evening sheet', () {
    LighterDayOffer offer(int order, {bool optional = false, int? risk}) =>
        LighterDayOffer(
          habit: _duration(),
          kind: LighterDayKind.lighter,
          values: const [],
          progress: 0,
          usualGoal: 100,
          isDuration: true,
          daysLeft: 2,
          missedYesterday: true,
          order: order,
          streakAtRisk: risk,
          optionalToday: optional,
        );

    test('habits that are optional today never open it', () {
      expect(
        LighterDayPolicy.evening([
          offer(0, optional: true),
          offer(1, optional: true),
        ]),
        isEmpty,
      );
    });

    test('one habit stays alone, also next to an optional one', () {
      final one = offer(1);
      expect(LighterDayPolicy.evening([offer(0, optional: true), one]), [one]);
    });

    test('from two on it lists every offer by priority', () {
      final a = offer(0);
      final b = offer(1, optional: true);
      final c = offer(2);
      final d = offer(3, risk: 9);
      expect(LighterDayPolicy.evening([a, b, c, d]), [d, a, b, c]);
    });

    test('an optional habit whose streak ends tonight counts', () {
      final a = offer(0);
      final b = offer(1, optional: true, risk: 9);
      expect(LighterDayPolicy.evening([a, b]), [b, a]);
    });
  });

  test('lighter days this week are counted from day snapshots', () {
    final thursday = DateTime(2026, 11, 26);
    Day day(DateTime date, {int dayGoal = 0, int doneMin = 0}) => Day(
      date: date,
      habits: [_duration(doneMin: doneMin)..dayGoal = dayGoal],
      timestamp: null,
    );
    final count = LighterDayPolicy.lighterDaysThisWeek(
      days: [
        day(DateTime(2026, 11, 22), dayGoal: 300), // last Sunday
        day(DateTime(2026, 11, 24), dayGoal: 300, doneMin: 5), // Tuesday (lighter)
        day(DateTime(2026, 11, 25), dayGoal: 300, doneMin: 25), // Wednesday (met usual)
        day(thursday, dayGoal: 300), // today, not counted here
      ],
      habitId: 1,
      today: thursday,
    );
    expect(count, 1);
  });
}
