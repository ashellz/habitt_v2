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
/// Computers have no store, so there it says where to subscribe. The day the
/// synced data is deleted comes in once it's read.
Future<void> showHabittSyncEndedDialog(BuildContext context) {
  final loc = AppLocalizations.of(context)!;
  final canBuy = BillingService.canBuyPlus;
  final deletion = context.read<BackupProvider>().habittSyncDeletionDate();
  return showDialogSheet<void>(
    context: context,
    builder:
        (dialogContext) => FutureBuilder<DateTime?>(
          future: deletion,
          builder: (_, snapshot) {
            final desc = switch (snapshot.data) {
              final date? => loc.plusSyncEndedDescDate(
                DateFormat.yMMMd(loc.localeName).format(date),
              ),
              null => loc.plusSyncEndedDesc,
            };
            return NewDefaultDialog(
              title: loc.habittSyncTitle,
              desc: canBuy ? desc : '$desc\n\n${loc.plusOnPhone}',
              primaryButtonLabel: canBuy ? loc.insightsUnlock : loc.done,
              secondaryButtonLabel: loc.notNow,
              showSecondaryButton: canBuy,
              onPrimaryButtonPressed: () {
                Navigator.pop(dialogContext);
                if (canBuy) openPaywall(context, PaywallReason.syncEnded);
              },
            );
          },
        ),
  );
}
