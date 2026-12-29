import 'package:flutter/material.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/dialogs/restore_choice_dialog.dart';
import 'package:habitt/widgets/profile/account_dialogs.dart';
import 'package:provider/provider.dart';

enum CloudOption { googleDrive, iCloud }

/// Connects Drive or iCloud, then asks what to do with a backup found there.
/// If Drive logged the user in, that's said last. Both come even when the
/// screen this started from was closed meanwhile. [onConnecting] reports when
/// the connecting itself starts and ends, while that screen is there.
Future<void> connectCloud(
  BuildContext context,
  CloudOption option, {
  required ValueChanged<bool> onConnecting,
}) async {
  final bp = context.read<BackupProvider>();
  final sync = context.read<HabittSyncProvider?>();
  final navigator = Navigator.of(context, rootNavigator: true);
  onConnecting(true);
  var loggedIn = false;
  switch (option) {
    case CloudOption.googleDrive:
      loggedIn = await bp.connectDrive();
    case CloudOption.iCloud:
      await bp.activateICloud();
  }
  if (context.mounted) onConnecting(false);
  if (bp.pendingRestoreDecision && navigator.mounted) {
    await showDialogSheet<void>(
      context: navigator.context,
      builder: (_) => const RestoreChoiceDialog(),
    );
  }
  final email = sync?.account?.email ?? bp.driveAccount?.email;
  if (loggedIn && email != null && navigator.mounted) {
    await showNowLoggedIn(navigator.context, email);
  }
}
