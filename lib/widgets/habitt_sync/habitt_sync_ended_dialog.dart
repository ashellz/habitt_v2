import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// Habitt Sync is paused because it needs Habitt Plus: why, and the way to it.
/// The day the synced data is deleted comes in once it's read.
Future<void> showHabittSyncEndedDialog(BuildContext context) {
  final deletion = context.read<BackupProvider>().habittSyncDeletionDate();
  return showDialogSheet<void>(
    context: context,
    builder:
        (dialogContext) => FutureBuilder<DateTime?>(
          future: deletion,
          builder: (_, snapshot) {
            final loc = AppLocalizations.of(context)!;
            return _dialog(
              context,
              dialogContext,
              desc: switch (snapshot.data) {
                final date? => loc.plusSyncEndedDescDate(_format(loc, date)),
                null => loc.plusSyncEndedDesc,
              },
              reason: PaywallReason.syncEnded,
            );
          },
        ),
  );
}

/// Habitt Sync will need Habitt Plus: from when, and the way to it.
Future<void> showHabittSyncFreeUntilDialog(BuildContext context) async {
  final loc = AppLocalizations.of(context)!;
  final until = context.read<BackupProvider>().habittSyncFreeUntil;
  // bought in the meantime
  if (until == null) return;
  await showDialogSheet<void>(
    context: context,
    builder:
        (dialogContext) => _dialog(
          context,
          dialogContext,
          desc: loc.plusSyncFreeUntilDesc(_format(loc, until)),
          reason: PaywallReason.sync,
        ),
  );
}

String _format(AppLocalizations loc, DateTime date) =>
    DateFormat.yMMMd(loc.localeName).format(date);

/// Computers have no store, so there it says where to subscribe.
Widget _dialog(
  BuildContext context,
  BuildContext dialogContext, {
  required String desc,
  required PaywallReason reason,
}) {
  final loc = AppLocalizations.of(context)!;
  final canBuy = BillingService.canBuyPlus;
  return NewDefaultDialog(
    title: loc.habittSyncTitle,
    desc: canBuy ? desc : '$desc\n\n${loc.plusOnPhone}',
    primaryButtonLabel: canBuy ? loc.insightsUnlock : loc.done,
    secondaryButtonLabel: loc.notNow,
    showSecondaryButton: canBuy,
    onPrimaryButtonPressed: () {
      Navigator.pop(dialogContext);
      if (canBuy) openPaywall(context, reason);
    },
  );
}
