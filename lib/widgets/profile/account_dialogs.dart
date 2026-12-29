import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/account_actions.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/status_overlay_popup.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_confirm_dialog.dart';
import 'package:provider/provider.dart';

/// Asks, naming what stops, and logs out. True once it's done.
Future<bool> confirmLogOut(BuildContext context) async {
  final loc = AppLocalizations.of(context)!;
  final sync = context.read<HabittSyncProvider?>();
  final backup = context.read<BackupProvider>();
  final done = await showDialogSheet<bool>(
    context: context,
    builder:
        (_) => HabittSyncConfirmDialog(
          title: loc.logOut,
          desc: [
            if (backup.isHabittSyncActive) loc.logOutStopsHabittSync,
            if (backup.isDriveConnected) loc.logOutStopsDrive,
            if (BillingService.canBuyPlus && BillingService.hasPlus)
              loc.logOutStopsPlus,
            loc.logOutKeeps,
          ].join('\n\n'),
          confirmLabel: loc.logOut,
          destructive: true,
          onConfirm: (_) => logOut(sync: sync, backup: backup),
        ),
  );
  return done == true;
}

/// Asks, lets the user sign in once more and deletes the account. True once
/// it's gone, which [overlay] then says.
Future<bool> confirmDeleteAccount(
  BuildContext context,
  StatusOverlayPopupController overlay,
) async {
  final loc = AppLocalizations.of(context)!;
  final sync = context.read<HabittSyncProvider?>();
  final backup = context.read<BackupProvider>();
  final withPassword = sync?.auth.reauthMethod == HabittSignInMethod.email;

  Future<void> delete(String password) async {
    if (sync != null) {
      return deleteAccount(
        sync: sync,
        backup: backup,
        password: withPassword ? password : null,
      );
    }
    if (!await backup.deleteAccountFromDrive()) {
      throw HabittAuthException(
        backup.lastError == null
            ? HabittAuthError.cancelled
            : HabittAuthError.unknown,
      );
    }
    await logOut(sync: null, backup: backup);
  }

  final deleted = await showDialogSheet<bool>(
    context: context,
    builder:
        (_) => HabittSyncConfirmDialog(
          title: loc.deleteAccount,
          desc: [
            if (sync == null)
              loc.deleteAccountDesc
            else ...[
              loc.habittSyncDeleteDesc,
              if (backup.isDriveConnected) loc.habittSyncDeleteDescDrive,
              if (!withPassword) loc.habittSyncSignInAgain,
            ],
          ].join('\n\n'),
          confirmLabel: loc.delete,
          destructive: true,
          askPassword: withPassword,
          onConfirm: delete,
        ),
  );
  if (deleted != true) return false;
  if (context.mounted) {
    overlay.show(
      context: context,
      cp: context.read<ColorProvider>(),
      title: loc.accountDeletedSuccessfully,
      isError: false,
    );
  }
  return true;
}

/// iCloud doesn't use the account, so it's still on after logging out or
/// deleting it. Says so and offers to turn it off; closing keeps it on.
/// Nothing when iCloud is off.
Future<void> askAboutICloud(BuildContext context) async {
  final backup = context.read<BackupProvider>();
  if (!backup.isICloudConnected) return;
  final loc = AppLocalizations.of(context)!;
  final turnOff = await showDialogSheet<bool>(
    context: context,
    builder:
        (dialog) => NewDefaultDialog(
          title: loc.iCloudStillOnTitle,
          desc: loc.iCloudStillOnDesc,
          primaryButtonLabel: loc.turnOff,
          onPrimaryButtonPressed: () => Navigator.pop(dialog, true),
          secondaryButtonLabel: loc.keepOn,
          onSecondaryButtonPressed: () => Navigator.pop(dialog),
        ),
  );
  if (turnOff == true) await backup.deactivateICloud();
}

/// After connecting Drive logged the user in as [email].
Future<void> showNowLoggedIn(BuildContext context, String email) {
  final loc = AppLocalizations.of(context)!;
  return showDialogSheet<void>(
    context: context,
    builder:
        (_) => NewDefaultDialog(
          title: loc.nowLoggedInTitle,
          desc: loc.nowLoggedInDesc(email),
          showSecondaryButton: false,
          primaryButtonLabel: loc.gotIt,
        ),
  );
}
