import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/default/choice_option.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/dialogs/overwrite_local_data_dialog.dart';
import 'package:habitt/widgets/dialogs/replace_cloud_backup_dialog.dart';
import 'package:provider/provider.dart';

enum _RestoreChoice { thisDevice, cloud, merge }

/// Shown on sign-in (Google Drive or iCloud) when the cloud already has a
/// backup and this device has data: keep this device's data (and replace the
/// backup), keep the backup (and replace this device's data), or merge both.
/// The two that overwrite something ask for confirmation first.
class RestoreChoiceDialog extends StatefulWidget {
  const RestoreChoiceDialog({super.key});

  @override
  State<RestoreChoiceDialog> createState() => _RestoreChoiceDialogState();
}

class _RestoreChoiceDialogState extends State<RestoreChoiceDialog> {
  _RestoreChoice _selected = _RestoreChoice.merge;

  void _close() {
    if (mounted && Navigator.canPop(context)) Navigator.pop(context);
  }

  void _continue(BackupProvider bp, String cloudName) {
    switch (_selected) {
      case _RestoreChoice.merge:
        bp.confirmMerge();
        _close();
      case _RestoreChoice.cloud:
        showDialogSheet<void>(
          context: context,
          builder:
              (_) => OverwriteLocalDataDialog(
                backupTime: bp.restoreDecisionBackupTime,
                onConfirmed: () {
                  bp.confirmReplace();
                  _close();
                },
              ),
        );
      case _RestoreChoice.thisDevice:
        showDialogSheet<void>(
          context: context,
          builder:
              (_) => ReplaceCloudBackupDialog(
                cloudName: cloudName,
                onConfirmed: () {
                  bp.confirmUploadMine();
                  _close();
                },
              ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final bp = context.read<BackupProvider>();
    final isICloud = bp.restoreDecisionIsICloud;
    final cloudName = isICloud ? 'iCloud' : 'Google Drive';

    Widget option(
      _RestoreChoice choice,
      String icon,
      String title,
      String desc, {
      bool tinted = true,
    }) => ChoiceOption<_RestoreChoice>(
      icon: icon,
      tinted: tinted,
      title: title,
      desc: desc,
      value: choice,
      groupValue: _selected,
      onSelect: (choice) => setState(() => _selected = choice),
    );

    return NewDefaultDialog(
      title: loc.backupFound,
      desc: isICloud ? loc.backupFoundDescICloud : loc.backupFoundDesc,
      showSecondaryButton: false,
      primaryButtonLabel: loc.habittSyncContinue,
      onPrimaryButtonPressed: () => _continue(bp, cloudName),
      child: Column(
        spacing: 10,
        children: [
          option(
            _RestoreChoice.thisDevice,
            'phone',
            loc.useThisDevice,
            loc.useThisDeviceDesc(cloudName),
          ),
          option(
            _RestoreChoice.cloud,
            isICloud ? 'icloud' : 'google-drive',
            loc.useCloud(cloudName),
            loc.useCloudDesc,
            tinted: false,
          ),
          option(
            _RestoreChoice.merge,
            'merge',
            loc.mergeBoth,
            loc.habittSyncKeepBothDesc,
          ),
        ],
      ),
    );
  }
}
