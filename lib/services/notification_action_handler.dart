import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:flutter/material.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/pages/other_pages/habit_alarm_page.dart';
import 'package:habitt/pages/other_pages/habit_details_page.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/services/habit_route_tracker.dart';
import 'package:habitt/services/main_tab_controller.dart';
import 'package:habitt/services/miss_nudges.dart';
import 'package:habitt/services/notification_service.dart';
import 'package:habitt/services/goal_check_in_notifications.dart';
import 'package:habitt/services/pending_completion_queue.dart';
import 'package:habitt/services/pending_day_goal_queue.dart';
import 'package:habitt/util/goal_check_in_flow.dart';
import 'package:habitt/services/unsaved_changes_guard.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/dialogs/log_progress_dialog.dart';
import 'package:provider/provider.dart';

@pragma('vm:entry-point')
class NotificationActionHandler {
  NotificationActionHandler._();

  static const String _payloadHabitIdKey = 'habit_id';
  static const String _payloadTypeKey = 'notification_type';
  static const String _payloadTypeHabit = 'habit';
  static const String _payloadTypeTimerComplete = 'timer_complete';
  static const String _payloadDayKey = 'habit_day';

  static bool _isHandledType(String? type) =>
      type == _payloadTypeHabit ||
      type == _payloadTypeTimerComplete ||
      type == GoalCheckInNotifications.payloadType;

  /// Global navigator key so notifications can route without a widget context.
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  /// Set by the app (main isolate) to drain the pending-completion queue.
  /// Null in the background isolate, where we only enqueue.
  static Future<void> Function()? drainPending;

  /// Habit id captured before the navigator was ready (cold start). Consumed by
  /// [consumePendingRoute] once the app is up.
  static int? _pendingHabitRoute;

  /// Notification day paired with [_pendingHabitRoute], so cold-start replay
  /// still applies the correct `selectedDate`.
  static DateTime? _pendingHabitDay;

  /// True when [_pendingHabitRoute] must open the habit's details page
  /// (home screen widget rows) instead of Log progress.
  static bool _pendingHabitForceDetails = false;

  /// Alarm captured before the navigator was ready (cold start from a
  /// full-screen intent). Consumed by [consumePendingRoute].
  static HabitAlarm? _pendingAlarm;

  /// Notification id of the alarm page on screen, so a repeated launch for the
  /// same alarm doesn't stack a second page.
  static int? _openAlarmId;

  /// True while the log-progress dialog opened by a tap is on screen, so a
  /// second tap can't stack another one on top.
  static bool _logDialogOpen = false;

  /// True from the moment a tap (notification or home screen widget) starts
  /// opening a habit until its log-progress dialog closes, or right away when
  /// the tap opens something else. The streak celebration waits for it, so it
  /// never covers the dialog the user came for (see runStreakMoment).
  static final ValueNotifier<bool> tapOpening = ValueNotifier(false);

  /// Completes once no tap is opening a habit (immediately if none is).
  static Future<void> waitUntilTapHandled() {
    if (!tapOpening.value) return Future<void>.value();
    final done = Completer<void>();
    void listener() {
      if (tapOpening.value) return;
      tapOpening.removeListener(listener);
      done.complete();
    }

    tapOpening.addListener(listener);
    return done.future;
  }

  /// Register listeners with awesome_notifications. Call once after initialize().
  static Future<void> registerListeners() async {
    await AwesomeNotifications().setListeners(
      onActionReceivedMethod: onActionReceived,
    );
  }

  /// Handle a notification action. MUST be a static top-level/class method with
  /// the entry-point pragma so it survives AOT for background-isolate dispatch.
  @pragma('vm:entry-point')
  static Future<void> onActionReceived(ReceivedAction action) async {
    // When the app is terminated, this runs in a background isolate whose Flutter
    // engine has no plugins registered. Without this, SharedPreferences (used by
    // the pending-completion queue) throws MissingPluginException and the
    // "Complete" press is silently lost.
    DartPluginRegistrant.ensureInitialized();

    final payload = action.payload ?? const {};
    debugPrint(
      '[NOTIF_ACTION] received button="${action.buttonKeyPressed}" '
      'payload=$payload drainPending=${drainPending != null}',
    );

    // other type of notif, just ignore inputs
    if (!_isHandledType(payload[_payloadTypeKey])) return;

    final habitId = int.tryParse(payload[_payloadHabitIdKey] ?? '');
    if (habitId == null) return;

    if (payload[_payloadTypeKey] == GoalCheckInNotifications.payloadType) {
      await _handleGoalCheckIn(action, habitId, payload);
      return;
    }

    // complete button action
    if (action.buttonKeyPressed == NotificationService.completeActionKey) {
      final day = _parseDay(payload[_payloadDayKey]);
      if (day == null) {
        // this should never happen in this case but if it ever does
        // it will ignore the complete button input
        debugPrint(
          '[NOTIF_ACTION] missing/invalid habit_day; skipping completion '
          'habit=$habitId',
        );
        return;
      }
      await PendingCompletionQueue.enqueue(habitId, day);
      debugPrint('[NOTIF_ACTION] enqueued completion habit=$habitId day=$day');
      if (drainPending == null) {
        await MissNudges.completedInBackground(habitId, day);
      }
      // if user is in the app it will drain immediately
      await drainPending?.call();
      return;
    }

    // if user just tapped it takes them to habit details page
    // with the correct day when the notification was fired on
    final day = _parseDay(payload[_payloadDayKey]);
    if (NotificationService.isAlarmChannel(action.channelKey)) {
      _openAlarm(_alarmFrom(action, habitId, day));
      return;
    }
    _navigateToHabit(habitId, day);
  }

  /// Goal check-in notification: "Count it" sets today's goal to the logged
  /// progress through [PendingDayGoalQueue], "Keep" and "Not today" do
  /// nothing, a tap or "Choose" opens the lighter-day sheet, the combined one
  /// when several habits have an offer.
  static Future<void> _handleGoalCheckIn(
    ReceivedAction action,
    int habitId,
    Map<String, String?> payload,
  ) async {
    final button = action.buttonKeyPressed;
    if (button == GoalCheckInNotifications.keepAction) return;
    if (button == GoalCheckInNotifications.countItAction) {
      final day = _parseDay(payload[GoalCheckInNotifications.payloadDayKey]);
      final goal = int.tryParse(
        payload[GoalCheckInNotifications.payloadGoalKey] ?? '',
      );
      if (day == null || goal == null || goal <= 0) return;
      await PendingDayGoalQueue.enqueue(habitId, day, goal);
      await drainPending?.call();
      return;
    }
    GoalCheckInFlow.requestLighterDay(habitId);
  }

  /// On cold start, route to a habit if the app was launched from a tap.
  static Future<void> handleColdStart() async {
    final action = await AwesomeNotifications().getInitialNotificationAction(
      removeFromActionEvents: true,
    );
    if (action == null) return;
    final payload = action.payload ?? const {};
    if (!_isHandledType(payload[_payloadTypeKey])) return;
    if (action.buttonKeyPressed == NotificationService.completeActionKey ||
        action.buttonKeyPressed == GoalCheckInNotifications.countItAction ||
        action.buttonKeyPressed == GoalCheckInNotifications.keepAction) {
      return; // handled via the queue (or nothing to do), not navigation
    }
    if (payload[_payloadTypeKey] == GoalCheckInNotifications.payloadType) {
      final id = int.tryParse(payload[_payloadHabitIdKey] ?? '');
      if (id != null) GoalCheckInFlow.requestLighterDay(id);
      return;
    }
    final habitId = int.tryParse(payload[_payloadHabitIdKey] ?? '');
    if (habitId != null) {
      final day = _parseDay(payload[_payloadDayKey]);
      if (NotificationService.isAlarmChannel(action.channelKey)) {
        _openAlarm(_alarmFrom(action, habitId, day));
        return;
      }
      _navigateToHabit(habitId, day);
    }
  }

  static HabitAlarm _alarmFrom(
    ReceivedAction action,
    int habitId,
    DateTime? day,
  ) {
    return HabitAlarm(
      notificationId: action.id ?? -1,
      habitId: habitId,
      day: day,
      title: action.title ?? '',
      body: action.body ?? '',
    );
  }

  /// An alarm notification was tapped or opened the app through its
  /// full-screen intent: show the full-screen alarm page on top of whatever is
  /// open. The alarm keeps ringing until the page dismisses its notification.
  static void _openAlarm(HabitAlarm alarm) {
    final nav = navigatorKey.currentState;
    if (nav == null) {
      _pendingAlarm = alarm;
      return;
    }
    if (_openAlarmId == alarm.notificationId) return;

    _openAlarmId = alarm.notificationId;
    unawaited(
      nav
          .push(
            MaterialPageRoute<void>(
              fullscreenDialog: true,
              builder: (_) => HabitAlarmPage(alarm: alarm),
            ),
          )
          .whenComplete(() {
            if (_openAlarmId == alarm.notificationId) _openAlarmId = null;
          }),
    );
  }

  /// Completes the alarm's habit through the same queue as the notification's
  /// "Complete" button.
  static Future<void> completeFromAlarm(HabitAlarm alarm) async {
    final day = alarm.day;
    if (day == null) return;
    await PendingCompletionQueue.enqueue(alarm.habitId, day);
    await drainPending?.call();
  }

  /// Opens [habitId] the way a notification tap does (see
  /// [_navigateToHabit]): the log-progress dialog over the main page when the
  /// habit can be logged by hand, its details page otherwise. Safe before the
  /// navigator exists: the route is replayed by [consumePendingRoute]. Also
  /// used for home screen widget taps (WidgetLaunchHandler).
  static void openHabit(int habitId, {DateTime? day}) =>
      _navigateToHabit(habitId, day);

  /// Opens [habitId]'s details page for [day], whatever its type or progress
  /// (home screen widget Up next rows). Same cold-start replay, `selectedDate`
  /// and stack reconciliation as [openHabit].
  static void openHabitDetails(int habitId, {DateTime? day}) =>
      _navigateToHabit(habitId, day, forceDetails: true);

  /// Resolves a notification tap.
  ///
  /// Amount and duration habits that can be logged by hand open the
  /// log-progress dialog over the main page (an open habit details page is
  /// closed first), with no navigation to details. Anything
  /// else (checkbox habits, Health-linked habits, habits already done or
  /// skipped) opens the habit's details page, see [_openDetails].
  static void _navigateToHabit(
    int habitId,
    DateTime? day, {
    bool forceDetails = false,
  }) {
    if (UnsavedChangesGuard.isBlocking) {
      return;
    }

    final nav = navigatorKey.currentState;
    if (nav == null) {
      _pendingHabitRoute = habitId;
      _pendingHabitDay = day;
      _pendingHabitForceDetails = forceDetails;
      return;
    }

    unawaited(_handleTap(nav, habitId, day, forceDetails: forceDetails));
  }

  static Future<void> _handleTap(
    NavigatorState nav,
    int habitId,
    DateTime? day, {
    bool forceDetails = false,
  }) async {
    // a dialog from an earlier tap is still up; a second one would stack on
    // top of it and, with another day selected, log into the wrong day
    if (_logDialogOpen) return;

    tapOpening.value = true;
    try {
      await _openFromTap(nav, habitId, day, forceDetails: forceDetails);
    } finally {
      // the dialog clears it when it closes
      if (!_logDialogOpen) tapOpening.value = false;
    }
  }

  static Future<void> _openFromTap(
    NavigatorState nav,
    int habitId,
    DateTime? day, {
    bool forceDetails = false,
  }) async {
    final habitProvider = nav.context.read<HabitProvider>();
    // cold start: habits may still be loading when the tap is replayed
    await _waitUntilInitialized(habitProvider);

    // `selectedDate` decides which day the dialog (and the details page)
    // writes to, so it has to follow the notification's day
    if (day != null) habitProvider.setSelectedDate(day);

    final habit = _habitForDay(habitProvider, habitId, day);
    final progressType =
        habit == null || forceDetails ? null : _logProgressTypeFor(habit);
    // the navigator may have changed while waiting on a cold start
    final liveNav = navigatorKey.currentState;
    if (liveNav == null) return;
    final overlayContext = liveNav.overlay?.context;
    if (habit == null || progressType == null || overlayContext == null) {
      _openDetails(liveNav, habitId);
      return;
    }

    if (!overlayContext.mounted) return;

    // a habit details page is open: close it so the dialog sits on the main
    // page instead of on top of whatever habit the user was looking at
    if (HabitRouteTracker.currentTopHabitId != null) {
      liveNav.pop();
    }

    _logDialogOpen = true;
    unawaited(
      showDialogSheet(
        context: overlayContext,
        builder:
            (_) => LogProgressDialog(progressType: progressType, habit: habit),
      ).whenComplete(() {
        _logDialogOpen = false;
        tapOpening.value = false;
      }),
    );
  }

  static Future<void> _waitUntilInitialized(HabitProvider habitProvider) async {
    final deadline = DateTime.now().add(const Duration(seconds: 3));
    while (!habitProvider.isInitialized && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  /// The dialog to log progress with, or null when the habit should open its
  /// details page instead. Health-linked habits are excluded because their
  /// progress comes from Health and a hand edit would pause that sync.
  static ProgressType? _logProgressTypeFor(Habit habit) {
    if (habit.healthMetric != null || habit.completed || habit.skipped) {
      return null;
    }
    if (habit.tracksAmount) return ProgressType.amount;
    if (habit.tracksDuration) return ProgressType.duration;
    return null;
  }

  /// Opens a fixed target stack (MainPage -> HabitDetails(habitId)) by
  /// reconciling against whatever is currently on screen, rather than
  /// unconditionally stacking a new page:
  ///  - that habit's details page is already showing -> no-op
  ///  - a different habit's details page is showing -> replace it
  ///  - anything else -> pop back to the root (MainPage) and push
  static void _openDetails(NavigatorState nav, int habitId) {
    final currentTopHabitId = HabitRouteTracker.currentTopHabitId;
    if (currentTopHabitId == habitId) {
      return;
    }

    if (currentTopHabitId != null) {
      nav.pop();
    } else {
      MainTabController.resetToMainTab();
      nav.popUntil((route) => route.isFirst);
    }

    nav.push(_habitDetailsRoute(habitId));
  }

  static Route<void> _habitDetailsRoute(int habitId) {
    return MaterialPageRoute(
      settings: RouteSettings(arguments: habitId),
      builder: (_) => HabitDetailsPage(habitId: habitId),
    );
  }

  /// Called once the app UI is ready to flush any route captured before the
  /// navigator existed (cold start). Routes back through [_navigateToHabit]
  /// so the cold-start tap gets the same handling as any other tap.
  static void consumePendingRoute() {
    final alarm = _pendingAlarm;
    if (alarm != null) {
      _pendingAlarm = null;
      _openAlarm(alarm);
    }

    final habitId = _pendingHabitRoute;
    if (habitId == null) return;
    final day = _pendingHabitDay;
    final forceDetails = _pendingHabitForceDetails;
    _pendingHabitRoute = null;
    _pendingHabitDay = null;
    _pendingHabitForceDetails = false;
    _navigateToHabit(habitId, day, forceDetails: forceDetails);
  }

  static Habit? _habitForDay(
    HabitProvider habitProvider,
    int habitId,
    DateTime? day,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final source =
        day == null || day == today
            ? habitProvider.habits
            : habitProvider.getHabitsFromDay(day, hydrateMissing: true);
    for (final habit in source) {
      if (habit.id == habitId) return habit;
    }
    return null;
  }

  static DateTime? _parseDay(String? raw) {
    if (raw == null) return null;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }
}
