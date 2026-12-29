import 'dart:async';

import 'package:flutter/material.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/notifications_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/services/goal_check_in_notifications.dart';
import 'package:habitt/services/goal_check_in_store.dart';
import 'package:habitt/services/goal_suggestions.dart';
import 'package:habitt/services/lighter_day_offers.dart';
import 'package:habitt/services/lighter_day_policy.dart';
import 'package:habitt/util/opening_sync_wait.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/dialogs/log_progress_dialog.dart';
import 'package:habitt/widgets/goal_check_in/goal_check_in_sheet.dart';
import 'package:habitt/widgets/goal_check_in/lighter_day_sheet.dart';
import 'package:habitt/widgets/goal_check_in/lighter_evening_sheet.dart';
import 'package:provider/provider.dart';

/// Decides when the goal check-in sheets show on the main page: the evening
/// lighter-day sheet first, then the weekly check-in. Replaces the old
/// per-habit insight sheets. See docs/goal_check_in.md.
class GoalCheckInFlow {
  GoalCheckInFlow({@visibleForTesting DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  /// The (first) habit of a goal check-in notification that was tapped: its
  /// sheet, or the combined one when several habits have an offer.
  /// The main page listens and evaluates right away.
  static final ValueNotifier<int?> requestedHabit = ValueNotifier(null);

  static void requestLighterDay(int habitId) => requestedHabit.value = habitId;

  Timer? _debounce;
  Timer? _retry;
  final _syncWait = OpeningSyncWait();
  bool _sheetOpen = false;
  bool _evaluating = false;

  /// How soon an evaluation held back by a busy app (backup starting or
  /// syncing, the streak moment) runs again.
  static const Duration retryDelay = Duration(seconds: 1);

  /// How long the sheets stay away after the streak moment asked for a store
  /// review: the system prompt can't be waited for, and its own
  /// inactive → resumed would otherwise bring a sheet up right under it.
  static const Duration afterReviewPause = Duration(minutes: 10);

  void dispose() {
    _debounce?.cancel();
    _retry?.cancel();
  }

  // The streak moment raises its gate on every launch and resume, right
  // before the main page's own evaluation runs, and the backup finishes
  // starting up after the first one. Neither tells anyone when it is done,
  // so try again shortly instead of waiting for the next habit change.
  void _retryLater(BuildContext context, bool Function() isActive) {
    _retry?.cancel();
    _retry = Timer(retryDelay, () {
      scheduleEvaluation(context, isActive: isActive, immediate: true);
    });
  }

  void scheduleEvaluation(
    BuildContext context, {
    required bool Function() isActive,
    bool immediate = false,
  }) {
    if (!context.mounted || !isActive()) return;

    _debounce?.cancel();
    if (immediate) {
      unawaited(_evaluate(context: context, isActive: isActive));
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () {
      unawaited(_evaluate(context: context, isActive: isActive));
    });
  }

  bool _canProceed(BuildContext context, bool Function() isActive) =>
      context.mounted && isActive();

  Future<void> _evaluate({
    required BuildContext context,
    required bool Function() isActive,
  }) async {
    if (!_canProceed(context, isActive) || _sheetOpen || _evaluating) return;

    final backupProvider = context.read<BackupProvider>();
    final syncing =
        !backupProvider.isInitialized ||
        backupProvider.syncState == SyncState.syncing;
    final waits = _syncWait.holds(
      syncing: syncing || backupProvider.isOpeningSyncPending,
      opened: backupProvider.openedAt,
      now: DateTime.now(),
    );
    if (syncing && waits) {
      _retryLater(context, isActive);
      return;
    }
    // the streak celebration takes precedence, the two sheets never overlap
    if (context.read<StateProvider>().streakCelebrationPendingOrActive) {
      _retryLater(context, isActive);
      return;
    }

    _evaluating = true;
    try {
      final hp = context.read<HabitProvider>();
      if (!hp.isInitialized) return;
      unawaited(
        GoalCheckInNotifications.refresh(
          hp,
          context.read<NotificationsProvider>(),
        ),
      );
      hp.refreshNudges();
      // the notification above still gets scheduled; only the sheets wait
      final reviewAskedAt = context.read<StateProvider>().reviewAskedAt;
      if (reviewAskedAt != null &&
          DateTime.now().difference(reviewAskedAt) < afterReviewPause) {
        return;
      }
      final store = await GoalCheckInStore.load();
      if (!_canProceed(context, isActive)) return;
      final now = _clock();

      // ─── Asked for by a notification ──────────────────────
      final requested = requestedHabit.value;
      if (requested != null) {
        requestedHabit.value = null;
        // also what was already shown today: it was asked for
        final all = LighterDayOffers.forToday(hp, now: now);
        final evening = LighterDayPolicy.evening(all);
        final offers =
            evening.length > 1
                ? evening
                : all.where((o) => o.habit.id == requested).toList();
        if (offers.isNotEmpty) {
          await _markAndShow(context, isActive, store, offers);
          return;
        }
      }

      // ─── Evening lighter-day sheet ────────────────────────
      if (LighterDayOffers.isEvening(now)) {
        final offers = LighterDayPolicy.evening(
          LighterDayOffers.forToday(
            hp,
            now: now,
          ).where((o) => !store.lighterShownToday(o.habit.id)),
        );
        if (offers.isNotEmpty) {
          await _markAndShow(context, isActive, store, offers);
          return;
        }
      }

      // ─── Weekly check-in ──────────────────────────────────
      if (!store.weeklyDue) return;
      // it may have shown on another device meanwhile
      if (waits) {
        _retryLater(context, isActive);
        return;
      }
      final items = weeklyItems(hp, store, now: now);
      if (items.isEmpty || !_canProceed(context, isActive)) return;
      store.markShown();
      await _showWeekly(context, items, store);
    } finally {
      _evaluating = false;
    }
  }

  Future<void> _markAndShow(
    BuildContext context,
    bool Function() isActive,
    GoalCheckInStore store,
    List<LighterDayOffer> offers,
  ) async {
    for (final o in offers) {
      await store.markLighterShown(o.habit.id);
    }
    if (!_canProceed(context, isActive)) return;
    if (offers.length == 1) {
      await _showLighterDay(context, offers.single);
    } else {
      await _showLighterEvening(context, offers);
    }
  }

  /// Every active habit's goal suggestion, in app order.
  static List<GoalCheckInItem> weeklyItems(
    HabitProvider hp,
    GoalCheckInStore store, {
    DateTime? now,
  }) {
    return GoalSuggestions.items(
      habits: hp.habits,
      days: hp.daysBox.values,
      inactiveOnDay: hp.inactiveOnPastDay,
      blocked: store.blocked,
      now: now ?? DateTime.now(),
    );
  }

  Future<void> _showWeekly(
    BuildContext context,
    List<GoalCheckInItem> items,
    GoalCheckInStore store,
  ) async {
    _sheetOpen = true;
    try {
      await showDialogSheet(
        context: context,
        builder:
            (_) => GoalCheckInSheet(
              items: items,
              actions: GoalSuggestions(context.read<HabitProvider>(), store),
            ),
      );
    } finally {
      _sheetOpen = false;
    }
  }

  Future<void> _showLighterDay(
    BuildContext context,
    LighterDayOffer offer,
  ) async {
    _sheetOpen = true;
    try {
      await showLighterDay(context, offer);
    } finally {
      _sheetOpen = false;
    }
  }

  Future<void> _showLighterEvening(
    BuildContext context,
    List<LighterDayOffer> offers,
  ) async {
    final hp = context.read<HabitProvider>();
    _sheetOpen = true;
    try {
      await showDialogSheet(
        context: context,
        builder:
            (_) => LighterEveningSheet(
              offers: offers,
              onSetGoal:
                  (offer, goal) =>
                      hp.setTodayGoal(offer.habit.id, goal, context: context),
              onLogProgress: (offer) async {
                await openLogProgress(context, offer.habit);
                for (final h in hp.habits) {
                  if (h.id != offer.habit.id) continue;
                  return offer.isDuration
                      ? h.durationCompleted
                      : h.amountCompleted;
                }
                return 0;
              },
            ),
      );
    } finally {
      _sheetOpen = false;
    }
  }

  /// The lighter-day sheet, here and from the habit's details.
  static Future<void> showLighterDay(
    BuildContext context,
    LighterDayOffer offer,
  ) {
    final hp = context.read<HabitProvider>();
    return showDialogSheet(
      context: context,
      builder:
          (_) => LighterDaySheet(
            offer: offer,
            onSetGoal:
                (goal) =>
                    hp.setTodayGoal(offer.habit.id, goal, context: context),
            onLogProgress: () => openLogProgress(context, offer.habit),
          ),
    );
  }

  /// Opens the log progress dialog for today's [habit] (the "save your
  /// streak" path). Done once it is closed.
  static Future<void> openLogProgress(
    BuildContext context,
    Habit habit,
  ) async {
    if (!context.mounted) return;
    context.read<HabitProvider>().setSelectedDate(DateTime.now());
    final type =
        habit.trackingType == HabitTrackingType.duration
            ? ProgressType.duration
            : ProgressType.amount;
    await showDialogSheet(
      context: context,
      builder: (_) => LogProgressDialog(progressType: type, habit: habit),
    );
  }
}
