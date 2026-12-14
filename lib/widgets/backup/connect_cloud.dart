import 'package:flutter/material.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/dialogs/restore_choice_dialog.dart';
import 'package:provider/provider.dart';

enum CloudOption { googleDrive, iCloud }

/// Connects Drive or iCloud, then asks what to do with a backup found there.
/// [onConnecting] reports when the connecting itself starts and ends.
Future<void> connectCloud(
  BuildContext context,
  CloudOption option, {
  required ValueChanged<bool> onConnecting,
}) async {
  final bp = context.read<BackupProvider>();
  onConnecting(true);
  switch (option) {
    case CloudOption.googleDrive:
      await bp.signIn(context);
    case CloudOption.iCloud:
      await bp.activateICloud();
  }
  if (!context.mounted) return;
  onConnecting(false);
  if (bp.pendingRestoreDecision) {
    await showDialogSheet<void>(
      context: context,
      builder: (_) => const RestoreChoiceDialog(),
    );
  }
}
