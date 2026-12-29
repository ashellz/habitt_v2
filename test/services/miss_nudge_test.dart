import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/habit_notification_time.dart';
import 'package:habitt/services/insights/insights_store.dart';
import 'package:habitt/services/miss_nudge.dart';
import 'package:habitt/services/miss_nudges.dart';
import 'package:habitt/services/notification_service.dart';
import 'package:habitt/util/date_key.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/insights_factory.dart';

// a Wednesday
final _today = DateTime(2026, 11, 25);
DateTime _in(int days) => addCalendarDays(_today, days);

/// [weekdays] is the plan, [missed] the planned days ago nothing was done.
MissNudge? _plan({
  List<int> weekdays = const [1, 2, 3, 4, 5, 6, 7],
  Set<int> missed = const {},
  bool doneToday = false,
  bool carriesOver = false,
  int? createdDaysAgo,
}) {
  bool planned(DateTime d) => weekdays.contains(d.weekday);
  return MissNudge.plan(
    today: _today,
    past: (d) {
      final ago = calendarDaysBetween(d, _today);
      if (createdDaysAgo != null && ago > createdDaysAgo) {
        return NudgeDay.inactive;
      }
      if (!planned(d)) return NudgeDay.off;
      return missed.contains(ago) ? NudgeDay.missed : NudgeDay.done;
    },
    doneToday: doneToday,
    planned: planned,
    carriesOver: carriesOver,
  );
}

Habit _habit(int id, {List<HabitNotificationTime>? at, int category = 1}) =>
    insightHabit(id, 'H$id')
      ..notificationTimes = at ?? []
      ..notificationsEnabled = at != null
      ..categoryId = category;

HabitNotificationTime _slot(int id, int hour, {List<int>? days}) =>
    HabitNotificationTime(id: id, minutesOfDay: hour * 60, days: days);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('plan', () {
    test('missed yesterday: today says yesterday', () {
      expect(_plan(missed: {1}), MissNudge(day: _today, yesterday: true));
    });

    test('nothing missed so far: tomorrow, should today be missed', () {
      expect(_plan(), MissNudge(day: _in(1), yesterday: true));
      expect(_plan(doneToday: true), MissNudge(day: _in(2), yesterday: true));
    });

    test('follows the schedule: never on a day off', () {
      // Monday, Wednesday, Friday; Monday was missed
      expect(
        _plan(weekdays: [1, 3, 5], missed: {2}),
        MissNudge(day: _today, yesterday: false),
      );
      // Tuesday and Friday; Tuesday was missed, today is off
      expect(
        _plan(weekdays: [2, 5], missed: {1}),
        MissNudge(day: _in(2), yesterday: false),
      );
      // Tuesday and Wednesday: planned days next to each other
      expect(
        _plan(weekdays: [2, 3], missed: {1}),
        MissNudge(day: _today, yesterday: true),
      );
      // Friday only, done last week: next Friday could only follow a miss
      // after the days reminders are planned for
      expect(_plan(weekdays: [5]), isNull);
    });

    test('one nudge per break: not after a second miss', () {
      expect(_plan(missed: {1, 2}), isNull);
      expect(_plan(weekdays: [1, 3, 5], missed: {2, 5}), isNull);
    });

    test('done today ends the break', () {
      expect(
        _plan(missed: {1}, doneToday: true),
        MissNudge(day: _in(2), yesterday: true),
      );
    });

    test('a habit that was never done gets none', () {
      expect(_plan(createdDaysAgo: 1, missed: {1}), isNull);
      expect(_plan(createdDaysAgo: 0), isNull);
      expect(
        _plan(createdDaysAgo: 0, doneToday: true),
        MissNudge(day: _in(2), yesterday: true),
      );
    });

    test('one that shows until it is done is planned the day after too', () {
      expect(
        _plan(weekdays: [2], missed: {1}, carriesOver: true),
        MissNudge(day: _today, yesterday: true),
      );
      expect(
        _plan(weekdays: [1], missed: {2}, carriesOver: true),
        isNull,
        reason: 'missed again yesterday',
      );
    });
  });

  test('says yesterday only when it was yesterday', () {
    final loc = lookupAppLocalizations(const Locale('en'));
    final y = MissNudge(day: _today, yesterday: true);
    final l = MissNudge(day: _today, yesterday: false);
    expect(y.text(loc), startsWith('You missed it yesterday.'));
    expect(y.text(loc, own: true), startsWith('You missed it yesterday.'));
    expect(l.text(loc), startsWith('You missed it last time.'));
    expect(l.text(loc, own: true), startsWith('You missed it last time.'));
    for (final locale in AppLocalizations.supportedLocales) {
      final t = lookupAppLocalizations(locale);
      expect(y.text(t), isNot(l.text(t)), reason: '$locale');
      expect(
        y.text(t, own: true),
        isNot(l.text(t, own: true)),
        reason: '$locale',
      );
    }
  });

  group('the reminder that says it', () {
    final nudge = MissNudge(day: _today, yesterday: true);

    test('is the first of that day only', () {
      final h = _habit(1, at: [_slot(1, 20), _slot(2, 8)]);
      expect(NotificationService.nudgeSlot(h, nudge, _today)!.id, 2);
      expect(NotificationService.nudgeSlot(h, nudge, _in(1)), isNull);
      expect(NotificationService.nudgeSlot(h, null, _today), isNull);
    });

    test('skips reminders that rest on that weekday', () {
      final h = _habit(
        1,
        at: [
          _slot(1, 8, days: [1]),
          _slot(2, 20, days: [3]),
        ],
      );
      expect(NotificationService.nudgeSlot(h, nudge, _today)!.id, 2);
    });

    test('is never an alarm', () {
      final h = _habit(1, at: [_slot(1, 8)])..isAlarm = true;
      expect(NotificationService.nudgeSlot(h, nudge, _today), isNull);
    });
  });

  group('without a reminder', () {
    final nudge = MissNudge(day: _today, yesterday: true);
    final morning = _today.add(const Duration(hours: 7));

    Map<DateTime, int> own(List<Habit> habits, {DateTime? now, Set<int> evening = const {}}) =>
        {
          for (final e
              in MissNudges.own(
                habits: habits,
                nudgeOf: (_) => nudge,
                evening: (_) => evening,
                now: now ?? morning,
              ).entries)
            e.key: e.value.$1.id,
        };

    test('one a day at most', () {
      expect(own([_habit(1), _habit(2)]), {_today: 1});
    });

    test('none for a habit whose reminder says it', () {
      expect(
        own([
          _habit(1, at: [_slot(1, 9)]),
          _habit(2),
        ]),
        {_today: 2},
      );
    });

    test('none for the habit of the evening check-in', () {
      expect(own([_habit(1)], evening: {1}), isEmpty);
      expect(own([_habit(1), _habit(2)], evening: {1, 2}), isEmpty);
    });

    test('comes later in the habit’s own time of day, never in the past', () {
      expect(MissNudges.timeOf(_habit(1, category: 2), nudge).hour, 12);
      expect(MissNudges.timeOf(_habit(1, category: 3), nudge).hour, 16);
      expect(MissNudges.timeOf(_habit(1, category: 4), nudge).hour, 18);
      expect(MissNudges.timeOf(_habit(1), nudge).hour, 18);
      expect(
        own([_habit(1)], now: _today.add(const Duration(hours: 18))),
        isEmpty,
      );
    });
  });

  test('only for habits it is on for, with Plus and the setting', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    InsightsStore(prefs)
      ..setNudge(1, true)
      ..setNudge(2, true)
      ..setNudge(2, false);
    Set<int> active({
      bool on = true,
      bool enabled = true,
      bool locked = false,
    }) => MissNudges.activeHabits(
      prefs,
      notificationsOn: on,
      enabled: enabled,
      plusLocked: locked,
    );
    expect(active(), {1});
    expect(active(on: false), isEmpty);
    expect(active(enabled: false), isEmpty);
    expect(active(locked: true), isEmpty);
  });
}
