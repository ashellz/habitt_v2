import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/notifications_provider.dart';
import 'package:habitt/providers/stats_provider.dart' show kStreakMissTolerance;
import 'package:habitt/services/lighter_day_offers.dart';
import 'package:habitt/services/lighter_day_policy.dart';
import 'package:habitt/services/notification_service.dart';
import 'package:habitt/services/notification_sounds.dart';
import 'package:habitt/services/notification_text/locale_resolver.dart';
import 'package:habitt/util/custom_amount_label.dart';
import 'package:habitt/util/date_key.dart';
import 'package:habitt/util/goal_value_format.dart';

/// The evening goal check-in notification (20:25): one per evening, about the
/// one habit with a lighter-day offer or about all of them together. Re-evaluated whenever the goal check-in
/// flow runs (app open, resume, any habit change). See docs/goal_check_in.md.
class GoalCheckInNotifications {
  const GoalCheckInNotifications._();

  static const String payloadType = 'goal_check_in';
  static const String payloadHabitKey = 'habit_id';
  static const String payloadTypeKey = 'notification_type';
  static const String payloadDayKey = 'habit_day';
  static const String payloadGoalKey = 'goal';

  /// Sets today's goal to the logged progress, in the background.
  static const String countItAction = 'GOAL_COUNT_IT';

  /// Opens the app on the lighter-day sheet.
  static const String chooseAction = 'GOAL_CHOOSE';

  /// Dismisses it: "Keep 30m", or "Not today" for several habits.
  static const String keepAction = 'GOAL_KEEP';

  static const int todayId = 1950000000;

  /// The tentative one for tomorrow evening, replaced on the next app open.
  static const int tomorrowId = 1950000001;

  static bool _running = false;

  static Future<void> cancelAll() async {
    await AwesomeNotifications().cancel(todayId);
    await AwesomeNotifications().cancel(tomorrowId);
  }

  /// The habits that today's goal check-in is about, by priority, and the one
  /// of tomorrow's.
  static ({List<LighterDayOffer> today, LighterDayOffer? tomorrow}) offers(
    HabitProvider hp,
    NotificationsProvider np,
    DateTime now,
  ) {
    if (!np.isGoalCheckInEnabled) return (today: const [], tomorrow: null);
    return (
      today:
          now.isBefore(LighterDayOffers.eveningOf(now))
              ? LighterDayOffers.prompting(hp, now: now)
              : const [],
      tomorrow: _tomorrowCandidate(hp, now, addCalendarDays(now, 1)),
    );
  }

  /// Schedules or cancels today's and tomorrow's goal check-in.
  static Future<void> refresh(
    HabitProvider hp,
    NotificationsProvider np, {
    DateTime? now,
  }) async {
    if (_running) return;
    _running = true;
    try {
      if (!np.isGoalCheckInEnabled ||
          !await AwesomeNotifications().isNotificationAllowed()) {
        await cancelAll();
        return;
      }
      final current = now ?? DateTime.now();
      final loc =
          await HabitNotificationLocaleResolver.resolveFromPreferences();
      final singulars = await CustomAmountLabel.loadCustomSingularsFromPrefs();

      final found = offers(hp, np, current);

      // ─── Today ────────────────────────────────────────────
      if (found.today.isEmpty) {
        await AwesomeNotifications().cancel(todayId);
      } else {
        await _schedule(
          id: todayId,
          at: LighterDayOffers.eveningOf(current),
          offers: found.today,
          loc: loc,
          singulars: singulars,
        );
      }

      // ─── Tomorrow (tentative) ─────────────────────────────
      final tomorrow = addCalendarDays(current, 1);
      final next = found.tomorrow;
      if (next == null) {
        await AwesomeNotifications().cancel(tomorrowId);
      } else {
        await _schedule(
          id: tomorrowId,
          at: LighterDayOffers.eveningOf(tomorrow),
          offers: [next],
          loc: loc,
          singulars: singulars,
        );
      }
    } catch (e) {
      debugPrint('[GOAL_CHECK_IN] notification refresh failed: $e');
    } finally {
      _running = false;
    }
  }

  /// A habit not done today that is due tomorrow: if the app isn't opened, it
  /// has a missed day before tomorrow, so it qualifies with no progress. One
  /// that is optional today or tomorrow only when its streak would end then.
  static LighterDayOffer? _tomorrowCandidate(
    HabitProvider hp,
    DateTime now,
    DateTime tomorrow,
  ) {
    for (var i = 0; i < hp.todaysHabits.length; i++) {
      final h = hp.todaysHabits[i];
      if (h.completed || h.skipped || h.isPaused == true) continue;
      if (h.isDeleted == true || !hp.appearsOnDay(h, tomorrow)) continue;
      if (h.trackingType != HabitTrackingType.amount &&
          h.trackingType != HabitTrackingType.duration) {
        continue;
      }
      final streakEnds =
          h.streak > 0 &&
          !h.hasAnyProgress() &&
          hp.consecutiveMissesFor(h.id) + 1 >= kStreakMissTolerance;
      final optionalTomorrow = h.isOptionalOn(tomorrow);
      final optional = optionalTomorrow || h.isOptionalOn(now);
      if (optional && !streakEnds) continue;
      final isDuration = h.trackingType == HabitTrackingType.duration;
      final goal = isDuration ? h.duration : h.amount;
      final values = LighterDayPolicy.offeredValues(
        progress: 0,
        goal: goal,
        isDuration: isDuration,
      );
      if (values.isEmpty) continue;
      return LighterDayOffer(
        habit: h,
        kind: LighterDayKind.lighter,
        values: values,
        progress: 0,
        usualGoal: goal,
        isDuration: isDuration,
        daysLeft: LighterDayPolicy.allowancePerWeek,
        missedYesterday: true,
        order: i,
        streakAtRisk: optional ? h.streak : null,
        optionalToday: optionalTomorrow,
      );
    }
    return null;
  }

  /// What the notification says about [offers], the first one leading.
  @visibleForTesting
  static ({String title, String body}) textFor(
    List<LighterDayOffer> offers,
    AppLocalizations loc, {
    Map<String, String>? singulars,
  }) {
    if (offers.length > 1) return _textForSeveral(offers, loc);
    final offer = offers.first;
    final habit = offer.habit;
    String fmt(int v) =>
        formatGoalValue(habit, v, loc, customSingulars: singulars);
    final icon = habit.iconPath.trim();
    final rawTitle = loc.goalCheckInNotifTitle(
      habit.name,
      fmt(offer.progress),
      fmt(offer.usualGoal),
    );
    final title =
        icon.isNotEmpty && !icon.contains('assets')
            ? '$icon $rawTitle'
            : rawTitle;
    final String body;
    if (offer.streakAtRisk != null) {
      body = loc.goalCheckInNotifStreakBody(offer.streakAtRisk!);
    } else if (offer.progress > 0) {
      body = loc.goalCheckInNotifBody(fmt(offer.usualGoal));
    } else {
      body = loc.goalCheckInNotifBodyZero;
    }
    return (title: title, body: body);
  }

  static ({String title, String body}) _textForSeveral(
    List<LighterDayOffer> offers,
    AppLocalizations loc,
  ) {
    String name(LighterDayOffer o) => o.habit.resolvedName(loc.localeName);
    bool canLower(LighterDayOffer o) => o.kind == LighterDayKind.lighter;

    // ─── A habit's own streak ends tonight ────────────────
    LighterDayOffer? own;
    for (final o in offers) {
      final streak = o.streakAtRisk;
      if (streak == null || o.perfectDaysAtRisk) continue;
      if (own == null || streak > own.streakAtRisk!) own = o;
    }
    if (own != null) {
      final others = offers.where((o) => o != own && canLower(o)).length;
      return (
        title: loc.lighterDayStreakTitle(own.streakAtRisk!),
        body: [
          loc.lighterEveningNotifStreak(name(own)),
          if (others > 0) loc.lighterEveningNotifOthers(others),
        ].join(' '),
      );
    }

    // ─── Perfect days, or no streak ───────────────────────
    // the perfect days need all of them, so no single habit is named as enough
    final perfect = offers.first.streakAtRisk;
    final first = name(offers[0]);
    final second = name(offers[1]);
    return (
      title:
          perfect == null
              ? loc.lighterEveningTitle
              : loc.lighterDayStreakTitle(perfect),
      body: [
        offers.length == 2
            ? loc.lighterEveningNotifTwo(first, second)
            : loc.lighterEveningNotifMore(offers.length - 2, first, second),
        if (offers.any(canLower)) loc.lighterEveningNotifLower,
      ].join(' '),
    );
  }

  static Future<void> _schedule({
    required int id,
    required DateTime at,
    required List<LighterDayOffer> offers,
    required AppLocalizations loc,
    required Map<String, String> singulars,
  }) async {
    final offer = offers.first;
    final several = offers.length > 1;
    final habit = offer.habit;
    String fmt(int v) =>
        formatGoalValue(habit, v, loc, customSingulars: singulars);
    final (:title, :body) = textFor(offers, loc, singulars: singulars);
    final isSave = offer.kind == LighterDayKind.saveStreak;
    await AwesomeNotifications().createNotification(
      content: NotificationContent(
        id: id,
        channelKey: NotificationSounds.channelForKeyOrDefault(
          NotificationService.globalSoundKey,
        ),
        title: title,
        body: body,
        notificationLayout: NotificationLayout.Default,
        category: NotificationCategory.Reminder,
        payload: {
          payloadHabitKey: habit.id.toString(),
          payloadTypeKey: payloadType,
          payloadDayKey: dateKey(at),
          payloadGoalKey: offer.progress.toString(),
        },
      ),
      actionButtons: [
        // for several it would be unclear which one it counts
        if (!several && !isSave && offer.progress > 0)
          NotificationActionButton(
            key: countItAction,
            label: loc.goalCheckInNotifCountIt(fmt(offer.progress)),
            actionType: ActionType.SilentBackgroundAction,
            autoDismissible: true,
          ),
        NotificationActionButton(
          key: chooseAction,
          label:
              several
                  ? loc.lighterEveningNotifChoose
                  : (isSave ? loc.saveStreakLog : loc.goalCheckInNotifChoose),
          actionType: ActionType.Default,
          autoDismissible: true,
        ),
        NotificationActionButton(
          key: keepAction,
          label:
              several
                  ? loc.lighterEveningNotifSkip
                  : loc.lighterDayKeep(fmt(offer.usualGoal)),
          actionType: ActionType.DismissAction,
          autoDismissible: true,
        ),
      ],
      schedule: NotificationCalendar.fromDate(date: at, allowWhileIdle: true),
    );
  }
}
