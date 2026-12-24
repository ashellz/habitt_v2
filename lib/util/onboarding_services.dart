import 'dart:async';

import 'package:flutter/material.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/plus_plan.dart';
import 'package:habitt/providers/health_provider.dart';
import 'package:habitt/providers/notifications_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/services/notification_service.dart';
import 'package:habitt/services/plus_store.dart';
import 'package:habitt/util/onboarding_draft.dart';
import 'package:habitt/util/premade_health_sync.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/dialogs/premade_health_sync_dialog.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

/// The OS permissions, Health access and store onboarding asks for, apart from the
/// screens so the flow can be tested without the plugins.
class OnboardingServices {
  const OnboardingServices();

  /// Asks for notification permission and turns habit reminders on.
  Future<bool> enableReminders(BuildContext context) async {
    final provider = context.read<NotificationsProvider>();
    if (!await NotificationService.requestPermissions(context)) return false;
    if (!context.mounted) return false;
    return provider.applyGlobalToggles(
      context: context,
      masterEnabled: true,
      periodsEnabled: false,
      habitsEnabled: true,
    );
  }

  Future<bool> notificationsAllowed() =>
      NotificationService.areNotificationsAllowed();

  Future<void> requestAlarmPermissions() =>
      NotificationService.requestAlarmPermissions();

  Future<void> openSystemSettings() => openAppSettings();

  Future<void> loadHealth(BuildContext context) =>
      context.read<HealthProvider>().ensureAvailabilityChecked();

  bool canSync(BuildContext context, OnboardingDraft draft) {
    final metric = draft.healthMetric;
    if (metric == null) return false;
    final health = context.read<HealthProvider>();
    return health.isAvailable && health.isMetricSupported(metric);
  }

  /// Asks before turning Health on for [draft], like adding a premade habit
  /// does. Returns whether it ended up on.
  Future<bool> connectHealth(BuildContext context) async {
    if (await loadPremadeHealthSync() != true) {
      if (!context.mounted) return false;
      final accepted = await showDialogSheet<bool>(
        context: context,
        dismissible: false,
        builder: (_) => const PremadeHealthSyncDialog(),
      );
      if (accepted == null) return false;
      await savePremadeHealthSync(accepted);
      if (!accepted) return false;
    }
    if (!context.mounted) return false;
    return requestHealthAccessOrRevert(context, onDenied: () {});
  }

  PlusStore get plusStore => const PlusStore();

  /// What the paywall at the end offers. Empty when there is nothing to sell:
  /// Plus is active already, or the store can't be reached.
  Future<List<PlusPlan>> plusPlans() async =>
      BillingService.plusLocked ? plusStore.plans() : const [];

  /// Today's Health progress for the new habits.
  void syncHealth(BuildContext context, List<Habit> habits) {
    final health = context.read<HealthProvider>();
    for (final habit in habits) {
      if (habit.healthMetric != null) unawaited(health.syncHabit(habit));
    }
  }
}
