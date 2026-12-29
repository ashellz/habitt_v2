import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:habitt/config/feature_flags.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/notifications_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/services/goal_check_in_notifications.dart';
import 'package:habitt/services/insights/insights_store.dart';
import 'package:habitt/services/lighter_day_policy.dart';
import 'package:habitt/services/miss_nudge.dart';
import 'package:habitt/services/notification_service.dart';
import 'package:habitt/util/date_key.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The reminder after a miss (Insights, Habitt Plus). A habit's first reminder
/// of that day says it; without a reminder it gets a notification of its own.
/// See docs/advanced_stats.md.
class MissNudges {
  const MissNudges._();

  /// One fixed id for each of the next [MissNudge.horizonDays] days.
  static const int firstId = 1951000000;

  // `habit|nudge` as reminders were last scheduled with
  static const String _kScheduled = 'miss_nudges_scheduled';

  static bool _running = false;
  static bool _again = false;

  /// Habits whose nudge may come now.
  static Set<int> activeHabits(
    SharedPreferences prefs, {
    required bool notificationsOn,
    bool enabled = kWeeklyFocusEnabled,
    bool? plusLocked,
  }) {
    if (!enabled || !notificationsOn) return const {};
    // not while it is only unknown: a subscriber may be offline
    if (plusLocked ?? BillingService.plusKnownLocked) return const {};
    return InsightsStore.nudgedHabitsIn(prefs);
  }

  /// Whether [habit] rings or notifies on [day].
  static bool hasReminderOn(Habit habit, DateTime day) =>
      habit.notificationsEnabled &&
      habit.notificationTimes.any((s) => s.firesOnWeekday(day.weekday));

  /// The notifications of their own, at most one a day. [evening] are the
  /// habits that day's goal check-in is about.
  static Map<DateTime, (Habit, MissNudge)> own({
    required Iterable<Habit> habits,
    required MissNudge? Function(Habit habit) nudgeOf,
    required Set<int> Function(DateTime day) evening,
    required DateTime now,
  }) {
    final days = <DateTime, (Habit, MissNudge)>{};
    for (final habit in habits) {
      final nudge = nudgeOf(habit);
      if (nudge == null || days.containsKey(nudge.day)) continue;
      if (hasReminderOn(habit, nudge.day)) continue;
      if (evening(nudge.day).contains(habit.id)) continue;
      if (!timeOf(habit, nudge).isAfter(now)) continue;
      days[nudge.day] = (habit, nudge);
    }
    return days;
  }

  static DateTime timeOf(Habit habit, MissNudge nudge) => DateTime(
    nudge.day.year,
    nudge.day.month,
    nudge.day.day,
    MissNudge.hourFor(habit.categoryId),
  );

  /// Brings reminders and notifications in line with what was done. Cheap when
  /// nothing changed, so it can run after every change.
  static Future<void> refresh(
    HabitProvider hp,
    NotificationsProvider? np, {
    DateTime? now,
  }) async {
    if (!kWeeklyFocusEnabled) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        await _refresh(hp, np, now ?? DateTime.now());
      } while (_again);
    } catch (e) {
      debugPrint('[MISS_NUDGE] refresh failed: $e');
    } finally {
      _running = false;
    }
  }

  static Future<void> _refresh(
    HabitProvider hp,
    NotificationsProvider? np,
    DateTime now,
  ) async {
    if (!hp.isInitialized) return;
    final nudges = {
      for (final h in hp.habits)
        if (hp.missNudgeOf(h) case final nudge?) h.id: nudge,
    };

    // ─── In the reminders ─────────────────────────────────
    final prefs = await SharedPreferences.getInstance();
    final before = (prefs.getStringList(_kScheduled) ?? const []).toSet();
    final after = {for (final e in nudges.entries) '${e.key}|${e.value}'};
    final changed = {
      for (final e in [
        ...before.difference(after),
        ...after.difference(before),
      ])
        int.tryParse(e.split('|').first),
    };
    for (final habit in hp.habits) {
      if (!changed.contains(habit.id) || habit.isAlarm) continue;
      await hp.syncSingleHabitNotifications(habit);
    }
    if (changed.isNotEmpty) {
      await prefs.setStringList(_kScheduled, after.toList());
    }

    // ─── On their own ─────────────────────────────────────
    final today = DateTime(now.year, now.month, now.day);
    final evenings =
        nudges.isEmpty || np == null
            ? (today: const <LighterDayOffer>[], tomorrow: null)
            : GoalCheckInNotifications.offers(hp, np, now);
    final days = own(
      habits: hp.habits,
      nudgeOf: (h) => nudges[h.id],
      evening:
          (day) => switch (calendarDaysBetween(today, day)) {
            0 => {for (final o in evenings.today) o.habit.id},
            1 => {if (evenings.tomorrow case final o?) o.habit.id},
            _ => const {},
          },
      now: now,
    );
    final allowed =
        days.isNotEmpty && await NotificationService.areNotificationsAllowed();
    for (var i = 0; i < MissNudge.horizonDays; i++) {
      final day = addCalendarDays(today, i);
      // by date, so a day keeps its id until it is over
      final id = firstId + calendarDaysBetween(DateTime(2000), day) % 7;
      if (days[day] case (final habit, final nudge) when allowed) {
        await NotificationService.scheduleOwnNudge(
          id: id,
          habit: habit,
          nudge: nudge,
          at: timeOf(habit, nudge),
          appearsOnDay: hp.appearsOnDay,
        );
      } else {
        await AwesomeNotifications().cancel(id);
      }
    }
  }

  /// The habit was completed from a notification while the app wasn't running,
  /// so nothing can be planned anew: its pending nudges would be wrong. Their
  /// own notifications go, reminders get back what they usually say.
  static Future<void> completedInBackground(int habitId, DateTime day) async {
    if (!kWeeklyFocusEnabled) return;
    for (final model
        in await AwesomeNotifications().listScheduledNotifications()) {
      final content = model.content;
      final payload = content?.payload;
      final id = content?.id;
      if (id == null ||
          payload == null ||
          payload[NotificationService.habitPayloadKey] != '$habitId' ||
          !payload.containsKey(NotificationService.usualTextKey)) {
        continue;
      }
      final usual = payload[NotificationService.usualTextKey];
      if (usual == null || usual.isEmpty) {
        await AwesomeNotifications().cancel(id);
        continue;
      }
      final next = {...payload}..remove(NotificationService.usualTextKey);
      await AwesomeNotifications().createNotification(
        content: NotificationContent(
          id: id,
          channelKey: content!.channelKey!,
          title: content.title,
          body: usual,
          notificationLayout: NotificationLayout.Default,
          wakeUpScreen: true,
          category: NotificationCategory.Reminder,
          payload: next,
        ),
        schedule: model.schedule,
        actionButtons: model.actionButtons,
      );
    }
    // makes the next refresh schedule this habit again
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final scheduled = prefs.getStringList(_kScheduled) ?? const [];
    await prefs.setStringList(_kScheduled, [
      for (final e in scheduled)
        if (!e.startsWith('$habitId|')) e,
    ]);
  }
}
