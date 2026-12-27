import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/other_pages/habitt_account_page.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_frame.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_sheet.dart';
import 'package:habitt/widgets/habitt_sync/switch_sync_option.dart';
import 'package:provider/provider.dart';

/// The login page, then [offerHabittSync].
Future<void> logInAndOfferSync(
  BuildContext context, {
  bool signUp = false,
}) async {
  // what the login was started from may be gone once it worked
  final root = Navigator.of(context, rootNavigator: true).context;
  if (!await HabittAccountPage.open(root, signUp: signUp)) return;
  if (root.mounted) await offerHabittSync(root);
}

/// Right after logging in: when the account has synced data and Plus is active,
/// asks whether to turn Habitt Sync on here. Logging in alone turns nothing on.
Future<void> offerHabittSync(BuildContext context) async {
  final sync = context.read<HabittSyncProvider?>();
  final uid = sync?.account?.uid;
  if (sync == null || uid == null) return;
  if (sync.stage != HabittSyncStage.signedOut) return;
  // Plus bought on another device is known only once the account is
  await BillingService.identify(uid);
  if (!BillingService.hasPlus) return;
  try {
    if (await sync.keys.readVault(uid) == null) return;
  } catch (e) {
    // offline: Backup & Sync still offers it
    debugPrint(
      '[HABITT_SYNC] looking for synced data failed: ${e.runtimeType}',
    );
    return;
  }
  if (!context.mounted) return;

  // with Drive or iCloud on, the question is whether to switch
  if (context.read<BackupProvider?>()?.isCloudConnected ?? false) {
    return switchToHabittSync(context);
  }
  final loc = AppLocalizations.of(context)!;
  final turnOn = await showDialogSheet<bool>(
    context: context,
    builder:
        (dialog) => NewDefaultDialog(
          title: loc.habittSyncOfferTitle,
          desc: loc.habittSyncOfferDesc,
          primaryButtonLabel: loc.turnOn,
          secondaryButtonLabel: loc.notNow,
          onPrimaryButtonPressed: () => Navigator.pop(dialog, true),
        ),
  );
  if (turnOn != true) return;
  await sync.turnOn();
  // the key still has to get to this device
  if (sync.stage != HabittSyncStage.ready && context.mounted) {
    await showHabittSyncSheet<void>(context, const HabittSyncSheet());
  }
}
