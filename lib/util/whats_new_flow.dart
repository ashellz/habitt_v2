import 'dart:async';

import 'package:flutter/material.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/providers/preferences_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/providers/support_provider.dart';
import 'package:habitt/services/ask_budget.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/whats_new.dart';
import 'package:habitt/widgets/dialogs/whats_new_dialog.dart';
import 'package:provider/provider.dart';

/// What the popup needs from [BillingService], apart from it so it can be
/// tested without the store.
class WhatsNewAccess {
  const WhatsNewAccess();

  bool get hasPlus => BillingService.hasPlus;

  Listenable get changes => BillingService.plus;

  /// Whether the store account was read, trying once more if it wasn't.
  Future<bool> isKnown() async {
    if (BillingService.statusKnown) return true;
    try {
      await BillingService.refresh().timeout(const Duration(seconds: 5));
    } on TimeoutException {
      // next time
    }
    return BillingService.statusKnown;
  }
}

bool _running = false;

/// Shows the one-time "What's new" popup if it is due, see [shouldShowWhatsNew].
///
/// It stays due for the next launch or resume while Plus isn't known (a
/// supporter must not be offered it), anything else is on screen or the streak
/// celebration runs. Without Plus it introduces it, so it takes the day's ask.
/// It counts as seen once it is closed, however that happens.
Future<void> maybeShowWhatsNew(
  BuildContext context, {
  WhatsNewAccess access = const WhatsNewAccess(),
}) async {
  if (!kWhatsNewEnabled || _running || !context.mounted) return;
  final prefs = context.read<PreferencesProvider>();
  if (!shouldShowWhatsNew(lastSeenVersion: prefs.lastSeenVersion)) return;

  // a launch and a resume can both be waiting
  _running = true;
  try {
    await _show(context, prefs, access);
  } finally {
    _running = false;
  }
}

Future<void> _show(
  BuildContext context,
  PreferencesProvider prefs,
  WhatsNewAccess access,
) async {
  try {
    await context.read<HabitProvider>().firstLoadDone.timeout(
      const Duration(seconds: 15),
    );
  } on TimeoutException {
    return;
  }
  if (!await access.isKnown()) return;
  // a Habitt Sync notice opens a frame after it was read
  await WidgetsBinding.instance.endOfFrame;
  if (!context.mounted) return;

  if (context.read<StateProvider>().streakCelebrationPendingOrActive) return;
  final backup = context.read<BackupProvider>();
  if (backup.pendingNotification != null) return;
  // another sheet, dialog or page is above the home page
  if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
  if (!access.hasPlus &&
      !context.read<SupportProvider>().tryClaimAsk(AskKind.whatsNew)) {
    return;
  }

  final canSeeInsights = context.read<InsightsProvider?>()?.visible ?? false;
  final seeInsights = await showDialogSheet<bool>(
    context: context,
    builder:
        (_) => ListenableBuilder(
          listenable: access.changes,
          builder:
              (_, _) => WhatsNewDialog(
                variant: whatsNewVariant(
                  hasPlus: access.hasPlus,
                  syncing: backup.isHabittSyncActive,
                  syncEnded: backup.habittSyncEnded,
                ),
                syncFreeUntil: backup.habittSyncFreeUntil,
                canSeeInsights: canSeeInsights,
              ),
        ),
  );
  prefs.setLastSeenVersion(kWhatsNewVersion);
  if ((seeInsights ?? false) && context.mounted) await openInsights(context);
}
