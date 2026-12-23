import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';

/// Habitt Sync is paused because it needs Habitt Plus: why, and the way to it.
/// Computers have no store, so there it says where to subscribe.
Future<void> showHabittSyncEndedDialog(BuildContext context) {
  final loc = AppLocalizations.of(context)!;
  final canBuy = BillingService.canBuyPlus;
  return showDialogSheet<void>(
    context: context,
    builder:
        (dialogContext) => NewDefaultDialog(
          title: loc.habittSyncTitle,
          desc:
              canBuy
                  ? loc.plusSyncEndedDesc
                  : '${loc.plusSyncEndedDesc}\n\n${loc.plusOnPhone}',
          primaryButtonLabel: canBuy ? loc.insightsUnlock : loc.done,
          secondaryButtonLabel: loc.notNow,
          showSecondaryButton: canBuy,
          onPrimaryButtonPressed: () {
            Navigator.pop(dialogContext);
            if (canBuy) openPaywall(context, PaywallReason.syncEnded);
          },
        ),
  );
}
