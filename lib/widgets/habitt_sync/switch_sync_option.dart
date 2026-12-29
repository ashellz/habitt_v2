import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/backup/cloud_options.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_confirm_dialog.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_frame.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_sheet.dart';
import 'package:provider/provider.dart';

/// From Drive or iCloud to Habitt Sync. The old option stays on until this
/// device is linked, so stopping halfway changes nothing.
Future<void> switchToHabittSync(BuildContext context) async {
  // before anything is turned off
  if (!await openPaywall(context, PaywallReason.sync)) return;
  if (!context.mounted) return;
  final loc = AppLocalizations.of(context)!;
  final backup = context.read<BackupProvider>();
  final sync = context.read<HabittSyncProvider>();
  final confirmed = await showDialogSheet<bool>(
    context: context,
    builder:
        (_) => HabittSyncConfirmDialog(
          title: loc.habittSyncSwitchTitle,
          desc: loc.habittSyncSwitchFrom(
            backup.isICloudConnected ? 'iCloud' : 'Google Drive',
          ),
          confirmLabel: loc.habittSyncContinue,
          onConfirm: (_) async {},
        ),
  );
  if (confirmed != true) return;
  if (sync.stage != HabittSyncStage.ready) {
    if (!context.mounted) return;
    await openHabittSync(context);
  }
  if (sync.stage == HabittSyncStage.ready) await backup.switchToHabittSync();
}

/// From Habitt Sync to the user's own cloud. Habitt Sync turns off once that
/// is connected, and this closes.
class SwitchSyncOptionSheet extends StatelessWidget {
  const SwitchSyncOptionSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return HabittSyncFrame(
      title: loc.habittSyncSwitch,
      desc: loc.habittSyncSwitchDesc,
      children: [
        CloudOptions(
          onDone: () {
            if (context.mounted &&
                context.read<BackupProvider>().isCloudConnected) {
              Navigator.pop(context);
            }
          },
        ),
      ],
    );
  }
}
