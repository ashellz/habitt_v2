import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_confirm_dialog.dart';
import 'package:provider/provider.dart';

/// Asks, then turns off whichever of Drive and iCloud is on. The user stays
/// logged in. True once it's off.
Future<bool> confirmDisconnectCloud(
  BuildContext context,
  BackupProvider backup,
) async {
  final loc = AppLocalizations.of(context)!;
  final iCloud = backup.isICloudConnected;
  final loggedIn = context.read<HabittSyncProvider?>()?.account != null;
  final done = await showDialogSheet<bool>(
    context: context,
    builder:
        (_) => HabittSyncConfirmDialog(
          title: iCloud ? loc.disconnectICloud : loc.disconnectGoogleDrive,
          desc: [
            iCloud ? loc.disconnectICloudDesc : loc.disconnectDriveDesc,
            if (loggedIn) loc.staysLoggedIn,
          ].join('\n\n'),
          confirmLabel: loc.disconnect,
          destructive: true,
          onConfirm:
              (_) =>
                  iCloud ? backup.deactivateICloud() : backup.disconnectDrive(),
        ),
  );
  return done == true;
}
