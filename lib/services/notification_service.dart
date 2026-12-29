import 'dart:io';

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/habit_notification_time.dart';
import 'package:habitt/models/notification.dart';
import 'package:habitt/providers/notifications_provider.dart';
import 'package:habitt/services/alarm_kit_service.dart';
import 'package:habitt/services/alarm_ring_service.dart';
import 'package:habitt/services/alarm_screen_service.dart';
import 'package:habitt/services/habit_notification_text_builder.dart';
import 'package:habitt/services/miss_nudge.dart';
import 'package:habitt/services/notification_sounds.dart';
import 'package:habitt/services/notification_text/locale_resolver.dart';
import 'package:habitt/util/custom_amount_label.dart';
import 'package:habitt/util/date_key.dart';
import 'package:habitt/widgets/notification/system_notifications_disabled_dialog.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static const String _habitPayloadKey = 'habit_id';
  static const String _habitPayloadTypeKey = 'notification_type';
  static const String _habitPayloadTypeValue = 'habit';
  static const String _habitDayKey = 'habit_day';

  /// Payload type for target reached alert on timer
  /// distinct from [_habitPayloadTypeValue] so it isn't canceled  by
  /// [cancelAllHabitNotifications], which only targets scheduled reminders.
  static const String _timerCompletePayloadTypeValue = 'timer_complete';
  static const String _timerCompletedChannelKey = 'timer_completed_channel';

  /// Channel for habits set to "alarm": max importance, system alarm ringtone,
  /// bypasses Do Not Disturb. See docs/habit_alarms.md.
  static const String alarmChannelKey = 'habit_alarm_channel';

  /// Android alarm channel without sound: the sound is played natively on the
  /// alarm audio stream instead (rings in silent mode), see [AlarmRingService].
  /// [alarmChannelKey] remains the fallback when that can't be scheduled.
  static const String alarmSilentChannelKey = 'habit_alarm_silent_channel';

  static bool isAlarmChannel(String? key) =>
      key == alarmChannelKey || key == alarmSilentChannelKey;

  /// Action button key for the "Dismiss" button on alarm reminders.
  static const String dismissActionKey = 'DISMISS_ALARM';

  /// Action button key for the "Complete" button on habit reminders.
  static const String completeActionKey = 'COMPLETE';

  /// Stable ISO date string (yyyy-MM-dd) used in the payload so the background
  /// "Complete" handler knows which day the reminder targeted.
  static String _dayKeyString(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  static List<NotificationActionButton> _habitActionButtons(
    AppLocalizations localizations, {
    bool isAlarm = false,
  }) => [
    if (isAlarm)
      NotificationActionButton(
        key: dismissActionKey,
        label: localizations.notificationDismissAction,
        actionType: ActionType.DismissAction,
        autoDismissible: true,
      ),
    NotificationActionButton(
      key: completeActionKey,
      label: localizations.notificationCompleteAction,
      actionType: ActionType.SilentBackgroundAction,
      autoDismissible: true,
    ),
  ];

  /// Payload of a reminder that carries a nudge: what it says without one, or
  /// empty when it exists only for the nudge (see MissNudges).
  static const String usualTextKey = 'usual_text';
  static const String habitPayloadKey = _habitPayloadKey;

  /// The nudge a habit's reminders carry, set by HabitProvider.
  static MissNudge? Function(Habit habit)? missNudgeOf;

  /// The slot that carries a nudge on [day]: the first reminder of the day.
  /// None for an alarm, which only shows its title.
  @visibleForTesting
  static HabitNotificationTime? nudgeSlot(
    Habit habit,
    MissNudge? nudge,
    DateTime day,
  ) {
    if (nudge == null || nudge.day != day || habit.isAlarm) return null;
    HabitNotificationTime? first;
    for (final slot in habit.notificationTimes) {
      if (!slot.firesOnWeekday(day.weekday)) continue;
      if (first == null || slot.minutesOfDay < first.minutesOfDay) first = slot;
    }
    return first;
  }

  /// A nudge for a habit without a reminder that day.
  static Future<void> scheduleOwnNudge({
    required int id,
    required Habit habit,
    required MissNudge nudge,
    required DateTime at,
    required bool Function(Habit habit, DateTime day) appearsOnDay,
  }) async {
    final localizations =
        await HabitNotificationLocaleResolver.resolveFromPreferences();
    final text = HabitNotificationTextBuilder.build(
      HabitNotificationContext(
        habit: habit,
        scheduledAt: at,
        appearsOnDay: appearsOnDay,
        localizations: localizations,
        now: DateTime.now(),
      ),
    );
    await AwesomeNotifications().createNotification(
      content: NotificationContent(
        id: id,
        channelKey: NotificationSounds.channelForKeyOrDefault(
          habit.soundKey ?? globalSoundKey,
        ),
        title: text.title,
        body: nudge.text(localizations, own: true),
        notificationLayout: NotificationLayout.Default,
        category: NotificationCategory.Reminder,
        payload: {
          _habitPayloadKey: habit.id.toString(),
          _habitPayloadTypeKey: _habitPayloadTypeValue,
          _habitDayKey: _dayKeyString(nudge.day),
          usualTextKey: '',
        },
      ),
      actionButtons:
          habit.healthMetric == null
              ? _habitActionButtons(localizations)
              : null,
      schedule: NotificationCalendar.fromDate(date: at, allowWhileIdle: true),
    );
  }

  /// App-wide default notification sound key. Kept in sync by NotificationsProvider
  /// so the static scheduling methods can resolve the correct sound channel without
  /// threading it through every call site.
  static String globalSoundKey = NotificationSounds.defaultKey;

  static const MethodChannel _statusChannel = MethodChannel(
    'habitt/notification_status',
  );

  /// iOS only: notifications are turned off for Habitt in the OS, so the system
  /// prompt can't be shown again. See `HabitNotificationStatusBridge` in
  /// `ios/Runner/AppDelegate.swift`.
  static Future<bool> isPermissionDeniedInSystem() async {
    if (!Platform.isIOS) return false;
    try {
      return await _statusChannel.invokeMethod<bool>('isDenied') ?? false;
    } catch (e) {
      debugPrint('notification status check failed: $e');
      return false;
    }
  }

  /// True when the user turned notifications off for Habitt in the OS settings
  /// (on iOS, not when they were never asked).
  static Future<bool> areDisabledInSystem() async {
    if (Platform.isIOS) return isPermissionDeniedInSystem();
    return !await areNotificationsAllowed();
  }

  /// True when the system prompt can't be shown anymore and only the OS
  /// settings can allow notifications.
  static Future<bool> cannotRequestPermission() async {
    if (Platform.isIOS) return isPermissionDeniedInSystem();
    final locked = await AwesomeNotifications().shouldShowRationaleToRequest();
    return locked.isNotEmpty;
  }

  /// Request notification permissions.
  ///
  /// When the OS permission is denied and can't be asked again, explains how to
  /// turn it on in the OS settings and returns false. (Requesting anyway makes
  /// awesome_notifications wait forever on iOS 18+: it sends the user to
  /// Settings with a call iOS ignores, then waits for them to come back.)
  static Future<bool> requestPermissions(BuildContext context) async {
    final isAllowed = await AwesomeNotifications().isNotificationAllowed();
    if (isAllowed) return true;

    if (await isPermissionDeniedInSystem()) {
      if (context.mounted) await showSystemNotificationsDisabledDialog(context);
      return false;
    }

    return await AwesomeNotifications().requestPermissionToSendNotifications();
  }

  /// Asks for the extra permissions alarm-style reminders need: full-screen
  /// intent and exact alarms (Android), critical alerts (iOS, only honoured
  /// when the app has Apple's entitlement) and Do Not Disturb override.
  /// Denial is not fatal: alarms then degrade to high-priority notifications.
  static Future<void> requestAlarmPermissions() async {
    // iOS 26+: AlarmKit is the real alarm; it has its own permission prompt.
    await AlarmKitService.requestAuthorization();
    try {
      final wanted = [
        NotificationPermission.Alert,
        NotificationPermission.Sound,
        NotificationPermission.Vibration,
        NotificationPermission.FullScreenIntent,
        NotificationPermission.PreciseAlarms,
        // Android maps these two to the Do Not Disturb access page, which
        // needs ACCESS_NOTIFICATION_POLICY and could never be granted, so
        // every request sent the user to Settings. Alarm-category
        // notifications already ring through DND (alarms are allowed by
        // default), so Android doesn't need them.
        if (Platform.isIOS) ...[
          NotificationPermission.CriticalAlert,
          NotificationPermission.OverrideDnD,
        ],
      ];
      // Only ask for what's missing: awesome_notifications opens a Settings
      // page for each special permission it requests.
      final allowed = await AwesomeNotifications().checkPermissionList(
        channelKey: alarmChannelKey,
        permissions: wanted,
      );
      final missing = wanted.where((p) => !allowed.contains(p)).toList();
      if (missing.isNotEmpty) {
        await AwesomeNotifications().requestPermissionToSendNotifications(
          channelKey: alarmChannelKey,
          permissions: missing,
        );
      }
      // Android 14+: without this the alarm is only a heads-up notification
      // and never opens the full-screen alarm page.
      if (!await AlarmScreenService.canUseFullScreenIntent()) {
        await AlarmScreenService.openFullScreenIntentSettings();
      }
    } catch (e) {
      debugPrint('alarm permission request failed: $e');
    }
  }

  /// Check if notifications are allowed
  static Future<bool> areNotificationsAllowed() async {
    return await AwesomeNotifications().isNotificationAllowed();
  }

  /// Schedule all enabled notifications based on provider settings
  static Future<void> scheduleAllNotifications(
    NotificationsProvider provider,
  ) async {
    await _cancelGlobalNotifications();

    for (final period in NotificationPeriod.values) {
      final settings = provider.getSettings(period);

      if (settings.enabled) {
        await _schedulePeriodNotifications(period, settings);
      }
    }
  }

  /// Schedule notifications for a specific period
  static Future<void> _schedulePeriodNotifications(
    NotificationPeriod period,
    NotificationSettings settings,
  ) async {
    for (final weekday in settings.weekdays) {
      final notificationId = _getNotificationId(period, weekday);

      await AwesomeNotifications().createNotification(
        content: NotificationContent(
          id: notificationId,
          channelKey: NotificationSounds.channelForKeyOrDefault(globalSoundKey),
          title: 'Habitt',
          body: period.notificationMessage,
          notificationLayout: NotificationLayout.Default,
          wakeUpScreen: true,
          category: NotificationCategory.Reminder,
        ),
        schedule: NotificationCalendar(
          hour: settings.time.hour,
          minute: settings.time.minute,
          second: 0,
          millisecond: 0,
          weekday: weekday,
          repeats: true,
          allowWhileIdle: true,
        ),
      );
    }
  }

  /// Cancel notifications for a specific period
  static Future<void> cancelPeriodNotifications(
    NotificationPeriod period,
  ) async {
    for (int weekday = 1; weekday <= 7; weekday++) {
      final notificationId = _getNotificationId(period, weekday);
      await AwesomeNotifications().cancel(notificationId);
    }
    debugPrint('Cancelled all ${period.name} notifications');
  }

  static Future<void> _cancelGlobalNotifications() async {
    for (final period in NotificationPeriod.values) {
      for (int weekday = 1; weekday <= 7; weekday++) {
        final notificationId = _getNotificationId(period, weekday);
        await AwesomeNotifications().cancel(notificationId);
      }
    }
  }

  /// Reschedule a specific period's notifications
  static Future<void> reschedulePeriod(
    NotificationPeriod period,
    NotificationsProvider provider,
  ) async {
    await cancelPeriodNotifications(period);

    final settings = provider.getSettings(period);
    if (settings.enabled) {
      await _schedulePeriodNotifications(period, settings);
    }
  }

  /// Generate unique notification ID for period + weekday combination
  /// Format: period_index * 10 + weekday (e.g., morning=0, monday=1 -> ID: 1)
  static int _getNotificationId(NotificationPeriod period, int weekday) {
    return period.index * 10 + weekday;
  }

  /// Cancel all notifications
  static Future<void> cancelAllNotifications() async {
    await AwesomeNotifications().cancelAll();
    debugPrint('Cancelled all notifications');
  }

  static Future<void> rescheduleHabitNotifications({
    required Habit habit,
    required bool Function(Habit habit, DateTime day) appearsOnDay,
    int horizonDays = 7,
    bool skipToday = false,
  }) async {
    final allowed = await areNotificationsAllowed();
    if (!allowed) {
      debugPrint(
        "[NOTIFICATIONS] Skipping habit notification sync because no permissions",
      );
      return;
    }

    await cancelHabitNotifications(habit, horizonDays: horizonDays);
    final localizations =
        await HabitNotificationLocaleResolver.resolveFromPreferences();
    final customSingulars =
        await CustomAmountLabel.loadCustomSingularsFromPrefs();
    debugPrint(
      "[NOTIFICATIONS] Rescheduling notifications for habit ${habit.name} over next $horizonDays days (skipToday: $skipToday)",
    );
    await _scheduleHabitNotifications(
      habit: habit,
      appearsOnDay: appearsOnDay,
      horizonDays: horizonDays,
      localizations: localizations,
      customSingulars: customSingulars,
      startDayOffset: skipToday ? 1 : 0,
    );
  }

  static Future<void> scheduleAllHabitNotifications({
    required Iterable<Habit> habits,
    required bool Function(Habit habit, DateTime day) appearsOnDay,
    int horizonDays = 7,
  }) async {
    final allowed = await areNotificationsAllowed();
    if (!allowed) {
      return;
    }

    // Full sync: wipe every pending habit notification, not just the ids of the
    // habits' current slots. Slots replaced or removed since the last sync (edit
    // path, backup / device-sync merge) are unreachable by id and, being
    // non-repeating but scheduled up to horizonDays ahead, would otherwise keep
    // ringing at their old time (task 61). This runs at most once a day (plus
    // forced syncs), so the single listScheduledNotifications() call is fine.
    await cancelAllHabitNotifications();

    final localizations =
        await HabitNotificationLocaleResolver.resolveFromPreferences();
    final customSingulars =
        await CustomAmountLabel.loadCustomSingularsFromPrefs();

    // debugPrint('Scheduling notifications for ${habits.length} habits over next $horizonDays days',);
    for (final habit in habits) {
      //debugPrint('Scheduling notifications for habit ${habit.name}');
      await _scheduleHabitNotifications(
        habit: habit,
        appearsOnDay: appearsOnDay,
        horizonDays: horizonDays,
        localizations: localizations,
        customSingulars: customSingulars,
      );
    }

    debugPrint('Scheduled notifications for all habits');
  }

  // Whether the live habit is completed for [now]'s day. The live habit only
  // holds today's state once the day rollover has reset it, so the completion
  // must also be stamped today: a "completed" left over from yesterday (app
  // opened on a new day, scheduling before the reset) must not swallow
  // today's reminders. No stamp counts as not done, so a doubt costs an extra
  // reminder rather than a missing one.
  @visibleForTesting
  static bool isCompletedToday(Habit habit, DateTime now) {
    if (!habit.completed) return false;
    final ts = habit.timestamps['completed']?.toLocal();
    if (ts == null) return false;
    return ts.year == now.year && ts.month == now.month && ts.day == now.day;
  }

  // Everything about a habit's definition that decides which reminders it
  // has and what they say (slots, schedule, pause/delete, sound, text), as one
  // comparable value. Day state (completion, progress) is left out on
  // purpose: it changes all day long and is handled per habit. A deleted
  // habit has no reminders whatever its fields say, so it collapses to one
  // key and edits to it don't count as changes.
  static String reminderDefinitionKey(Habit habit) {
    if (habit.isDeleted == true) return 'deleted';
    // sorted, so a merge that only reorders a list or map isn't a change
    final slots = [
      for (final slot in habit.notificationTimes)
        '${slot.id}@${slot.minutesOfDay}:${slot.days.join(',')}',
    ]..sort();
    final localizedNames = [
      for (final e in habit.localizedNames.entries) '${e.key}=${e.value}',
    ]..sort();
    return [
      habit.isPaused == true,
      habit.notificationsEnabled,
      slots.join(';'),
      habit.isAlarm,
      habit.soundKey,
      habit.scheduleType.name,
      habit.weeklyTarget,
      habit.monthlyTarget,
      habit.customIntervalDays,
      habit.selectedDaysAWeek.join(','),
      habit.selectedDaysAMonth.join(','),
      habit.customAppearance.join(','),
      habit.showIfMissed,
      habit.createdAt.millisecondsSinceEpoch,
      habit.name,
      localizedNames.join(','),
      habit.iconPath,
      habit.premadeHabitType?.name,
      habit.trackingType?.name,
      habit.amount,
      habit.amountLabel,
      habit.duration,
      habit.healthMetric?.name,
      // the text says so on an optional day
      habit.optional,
      habit.optionalDays.join(','),
    ].join('|');
  }

  // Whether a reminder definition changed between [before] and [after]
  // (habit id -> [reminderDefinitionKey]): a habit appeared or disappeared,
  // or one's key differs.
  static bool reminderDefinitionsChanged(
    Map<int, String> before,
    Map<int, String> after,
  ) {
    if (before.length != after.length) return true;
    for (final entry in after.entries) {
      if (before[entry.key] != entry.value) return true;
    }
    return false;
  }

  static Future<void> _scheduleHabitNotifications({
    required Habit habit,
    required bool Function(Habit habit, DateTime day) appearsOnDay,
    required int horizonDays,
    required AppLocalizations localizations,
    Map<String, String>? customSingulars,
    int startDayOffset = 0,
  }) async {
    if (habit.isDeleted == true ||
        !habit.notificationsEnabled ||
        habit.notificationTimes.isEmpty) {
      return;
    }

    // iOS 26+ with permission: schedule a real AlarmKit alarm instead of a
    // notification (rings through silent/Focus until stopped).
    final useAlarmKit = habit.isAlarm && await AlarmKitService.isAvailable();
    // Android: ring natively on the alarm stream, the notification goes on a
    // silent channel (see AlarmRingService).
    final useNativeRing =
        habit.isAlarm && !useAlarmKit && await AlarmRingService.canRing();
    if (useNativeRing) {
      await AlarmRingService.configure(
        channelName: localizations.alarmRingingChannelName,
        silenceLabel: localizations.alarmSilenceAction,
      );
    }

    final now = DateTime.now();
    final startDay = DateTime(now.year, now.month, now.day);
    final nudge = missNudgeOf?.call(habit);

    for (
      int dayOffset = startDayOffset;
      dayOffset < horizonDays + startDayOffset;
      dayOffset++
    ) {
      final day = addCalendarDays(startDay, dayOffset);
      if (!appearsOnDay(habit, day)) {
        continue;
      }
      // already done today: a reschedule must not put back the reminders that
      // completing it cancelled
      if (dayOffset == 0 && isCompletedToday(habit, now)) {
        continue;
      }
      final nudged = nudgeSlot(habit, nudge, day);

      for (final slot in habit.notificationTimes) {
        // skips notifications that shouldn't fire on the current day based on selected days
        if (!slot.firesOnWeekday(day.weekday)) {
          continue;
        }

        final hour = slot.minutesOfDay ~/ 60;
        final minute = slot.minutesOfDay % 60;
        final scheduledAt = DateTime(
          day.year,
          day.month,
          day.day,
          hour,
          minute,
        );

        if (!scheduledAt.isAfter(now)) {
          continue;
        }

        final notificationId = _getHabitNotificationId(habit.id, slot.id, day);
        final text = HabitNotificationTextBuilder.build(
          HabitNotificationContext(
            habit: habit,
            scheduledAt: scheduledAt,
            appearsOnDay: appearsOnDay,
            localizations: localizations,
            now: now,
            customSingulars: customSingulars,
          ),
        );

        if (useAlarmKit) {
          final scheduled = await AlarmKitService.schedule(
            id: notificationId,
            at: scheduledAt,
            title: text.title,
            stopLabel: localizations.notificationDismissAction,
          );
          if (scheduled) continue;
        }

        await AwesomeNotifications().createNotification(
          content: NotificationContent(
            id: notificationId,
            channelKey:
                habit.isAlarm
                    ? (useNativeRing ? alarmSilentChannelKey : alarmChannelKey)
                    : NotificationSounds.channelForKeyOrDefault(
                      habit.soundKey ?? globalSoundKey,
                    ),
            title: text.title,
            body:
                slot == nudged ? nudge!.text(localizations) : text.description,
            notificationLayout: NotificationLayout.Default,
            wakeUpScreen: true,
            category:
                habit.isAlarm
                    ? NotificationCategory.Alarm
                    : NotificationCategory.Reminder,
            // Alarms keep ringing until the user acts: no swipe-away, show
            // over the lock screen, and break through Do Not Disturb.
            fullScreenIntent: habit.isAlarm,
            autoDismissible: !habit.isAlarm,
            locked: habit.isAlarm,
            payload: {
              _habitPayloadKey: habit.id.toString(),
              _habitPayloadTypeKey: _habitPayloadTypeValue,
              _habitDayKey: _dayKeyString(day),
              if (slot == nudged) usualTextKey: text.description,
            },
          ),
          // Health-linked habits get no "Complete" button: completing from the
          // notification is a hand edit that pauses Health sync for the day,
          // so the real Health value would never replace it. Tapping the
          // notification still opens the habit.
          actionButtons:
              habit.healthMetric == null
                  ? _habitActionButtons(localizations, isAlarm: habit.isAlarm)
                  : null,
          schedule: NotificationCalendar(
            year: day.year,
            month: day.month,
            day: day.day,
            hour: hour,
            minute: minute,
            second: 0,
            millisecond: 0,
            repeats: false,
            allowWhileIdle: true,
            // alarms must show on time, together with the native sound
            preciseAlarm: habit.isAlarm,
          ),
        );

        if (useNativeRing) {
          await AlarmRingService.schedule(
            id: notificationId,
            at: scheduledAt,
            title: text.title,
          );
        }
      }
    }
  }

  // Cancels notifications for a specific habit using deterministic ID computation,
  // avoiding the expensive listScheduledNotifications() platform call.
  // Note: notifications for removed slots are cleaned up by scheduleAllHabitNotifications on app init.
  static Future<void> cancelHabitNotifications(
    Habit habit, {
    int horizonDays = 7,
  }) async {
    if (habit.notificationTimes.isEmpty) return;
    final now = DateTime.now();
    final startDay = DateTime(now.year, now.month, now.day);
    for (int dayOffset = 0; dayOffset < horizonDays; dayOffset++) {
      final day = addCalendarDays(startDay, dayOffset);
      for (final slot in habit.notificationTimes) {
        final id = _getHabitNotificationId(habit.id, slot.id, day);
        await AwesomeNotifications().cancel(id);
        await AlarmKitService.cancel(id);
        await AlarmRingService.cancel(id);
      }
    }
  }

  // Cancels the pending notifications of reminder slots that were replaced or
  // removed from [habit] (see HabitNotificationTime.removedSlots). Rescheduling
  // only cancels the habit's *current* slots, so without this the old slots'
  // already-scheduled notifications (up to [horizonDays] days of them) would
  // still fire, e.g. an alarm at the old time after moving it to a new one.
  static Future<void> cancelRemovedSlotNotifications(
    int habitId,
    Iterable<HabitNotificationTime> removedSlots, {
    int horizonDays = 7,
  }) async {
    if (removedSlots.isEmpty) return;
    final now = DateTime.now();
    final startDay = DateTime(now.year, now.month, now.day);
    for (int dayOffset = 0; dayOffset < horizonDays; dayOffset++) {
      final day = addCalendarDays(startDay, dayOffset);
      for (final slot in removedSlots) {
        final id = _getHabitNotificationId(habitId, slot.id, day);
        await AwesomeNotifications().cancel(id);
        await AlarmKitService.cancel(id);
        await AlarmRingService.cancel(id);
      }
    }
  }

  // Cancels only the notification slots for a single day. Used when a habit is
  // completed today and its future schedule is unaffected (daily habits).
  static Future<void> cancelHabitNotificationsForDay(
    Habit habit,
    DateTime day,
  ) async {
    if (habit.notificationTimes.isEmpty) return;
    final normalizedDay = DateTime(day.year, day.month, day.day);
    for (final slot in habit.notificationTimes) {
      final id = _getHabitNotificationId(habit.id, slot.id, normalizedDay);
      await AwesomeNotifications().cancel(id);
      await AlarmKitService.cancel(id);
      await AlarmRingService.cancel(id);
    }
  }

  static Future<void> cancelAllHabitNotifications() async {
    await AlarmKitService.cancelAll();
    await AlarmRingService.cancelAll();
    final scheduled = await AwesomeNotifications().listScheduledNotifications();
    for (final model in scheduled) {
      final content = model.content;
      if (content == null) {
        continue;
      }

      final payload = content.payload;
      final isHabitNotification =
          payload?[_habitPayloadTypeKey] == _habitPayloadTypeValue;
      if (!isHabitNotification) {
        continue;
      }

      final id = content.id;
      if (id == null) {
        continue;
      }
      await AwesomeNotifications().cancel(id);
    }
  }

  static int _getHabitNotificationId(int habitId, int slotId, DateTime day) {
    final dayKey = (day.year * 10000) + (day.month * 100) + day.day;
    final raw = (habitId * 31) ^ (slotId * 17) ^ dayKey;
    final normalized = raw.abs() % 900000000;
    return 1000000000 + normalized;
  }

  // doesn't match the habit-reminder id range (one timer can be
  // active at a time, so one pending id per habit is enough).
  static int _timerCompletionNotificationId(int habitId) =>
      1900000000 + (habitId.abs() % 90000000);

  // time before the scheduled completion notification fires, to give the in-app
  // completion handler a chance to cancel it first if the app is still alive
  static const Duration _completionNotificationBuffer = Duration(seconds: 3);

  static Future<void> scheduleTimerCompletionNotification({
    required Habit habit,
    required DateTime fireAt,
    required DateTime day,
  }) => _createTimerCompletionNotification(
    habit: habit,
    day: day,
    schedule: NotificationCalendar.fromDate(
      date: fireAt.add(_completionNotificationBuffer),
      allowWhileIdle: true,
      preciseAlarm: true,
    ),
  );

  /// Fires the alert immediately instead of scheduling it — used when the
  /// completion is detected while the app is backgrounded (a live tick that
  /// still managed to run, rather than the originally scheduled time), so
  /// the user is notified immediately instead of waiting on a schedule this
  /// call's caller has already cancelled.
  static Future<void> fireTimerCompletionNotificationNow({
    required Habit habit,
    required DateTime day,
  }) => _createTimerCompletionNotification(
    habit: habit,
    day: day,
    schedule: null,
  );

  static Future<void> _createTimerCompletionNotification({
    required Habit habit,
    required DateTime day,
    required NotificationCalendar? schedule,
  }) async {
    try {
      if (!await AwesomeNotifications().isNotificationAllowed()) return;
      final localizations =
          await HabitNotificationLocaleResolver.resolveFromPreferences();
      final icon = habit.iconPath.trim();
      final title =
          icon.isNotEmpty
              ? '$icon ${localizations.timerCompletedNotificationTitle}'
              : localizations.timerCompletedNotificationTitle;
      await AwesomeNotifications().createNotification(
        content: NotificationContent(
          id: _timerCompletionNotificationId(habit.id),
          channelKey: _timerCompletedChannelKey,
          title: title,
          body: localizations.timerCompletedNotificationBody(habit.name),
          notificationLayout: NotificationLayout.Default,
          category: NotificationCategory.Reminder,
          payload: {
            _habitPayloadKey: habit.id.toString(),
            _habitPayloadTypeKey: _timerCompletePayloadTypeValue,
            _habitDayKey: _dayKeyString(day),
          },
        ),
        schedule: schedule,
      );
    } catch (e) {
      // A missed notification must never break the timer itself.
      debugPrint('timer completion notification failed: $e');
    }
  }

  /// Cancels the pending timer-completion alert for [habitId], e.g. once the
  /// timer is paused/stopped or the completion already happened live.
  static Future<void> cancelTimerCompletionNotification(int habitId) async {
    await AwesomeNotifications().cancel(
      _timerCompletionNotificationId(habitId),
    );
  }

  /// List all scheduled notifications (for debugging)
  static Future<List<NotificationModel>> listScheduledNotifications() async {
    return await AwesomeNotifications().listScheduledNotifications();
  }
}
