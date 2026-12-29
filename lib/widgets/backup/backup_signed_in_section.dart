import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/util/format_backup_date.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/status_overlay_popup.dart';
import 'package:habitt/widgets/backup/backup_local_options.dart';
import 'package:habitt/widgets/backup/disconnect_cloud.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/default/new_default_switch.dart';
import 'package:habitt/widgets/dialogs/pin_dialog.dart';
import 'package:habitt/widgets/dialogs/restore_choice_dialog.dart';
import 'package:habitt/widgets/profile/profile_options.dart';
import 'package:habitt/widgets/sheets/backup_history_sheet.dart';
import 'package:provider/provider.dart';
import 'package:tinycolor2/tinycolor2.dart';

// ignore: must_be_immutable
class BackupSignedInSection extends StatefulWidget {
  const BackupSignedInSection({
    super.key,
    required this.statusOverlay,
    this.isICloud = false,
  });

  final StatusOverlayPopupController statusOverlay;
  final bool isICloud;

  @override
  State<BackupSignedInSection> createState() => _BackupSignedInSectionState();
}

class _BackupSignedInSectionState extends State<BackupSignedInSection> {
  bool _localSyncLoading = false;

  String? _localizedSyncError(BackupProvider bp, AppLocalizations loc) {
    if (bp.syncState != SyncState.error || bp.lastError == null) return null;
    final raw = bp.lastError!;
    if (raw == 'icloud_unavailable') return loc.syncFailedICloud;
    if (raw == 'drive_quota_exceeded') return loc.syncFailedDriveQuota;
    return widget.isICloud ? loc.syncFailedICloud : loc.syncFailedDrive;
  }

  String _formatLastSync(DateTime? lastSync, AppLocalizations loc) {
    if (lastSync == null) return loc.neverBackedUp;
    return formatBackupDate(lastSync, loc);
  }

  /// Syncing is paused until the restore choice is made, so the sync buttons
  /// ask it again instead of doing nothing. True when it was shown.
  bool _askRestoreChoiceIfPending(BackupProvider bp) {
    if (!bp.pendingRestoreDecision) return false;
    showDialogSheet<void>(
      context: context,
      builder: (_) => const RestoreChoiceDialog(),
    );
    return true;
  }

  void _openBackupHistory(BuildContext context, ColorProvider cp) {
    showModalBottomSheet(
      context: context,
      backgroundColor: cp.isDark ? cp.habitBg : cp.bg,
      barrierColor: cp.greyText.darken().withValues(alpha: 0.3),
      isScrollControlled: true,
      builder: (context) => const BackupHistorySheet(),
    );
  }

  Future<void> _confirmDisconnect(BackupProvider bp) async {
    if (await confirmDisconnectCloud(context, bp) && mounted) {
      Navigator.of(context).pop();
    }
  }

  void _showPinDialog(
    BuildContext context, {
    required String title,
    required String desc,
    required String buttonLabel,
    Color? buttonColor,
    required Future<bool> Function(String pin) onConfirm,
  }) {
    showDialogSheet<bool>(
      context: context,
      builder:
          (ctx) => PinDialog(
            title: title,
            desc: desc,
            buttonLabel: buttonLabel,
            buttonColor: buttonColor,
            onConfirm: onConfirm,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final bp = context.watch<BackupProvider>();
    final loc = AppLocalizations.of(context)!;
    final isBackingUp = bp.isBackingUp;
    final isSyncing =
        _localSyncLoading ||
        (bp.syncState == SyncState.syncing && !isBackingUp);
    final lastSyncText = _formatLastSync(bp.lastSyncTime, loc);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).padding.bottom + 28,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: NewDefaultButton.secondary(
                  enabled: !isSyncing,
                  onPressed:
                      (isSyncing || isBackingUp)
                          ? null
                          : () {
                            if (_askRestoreChoiceIfPending(bp)) return;
                            bp.backupNow();
                          },
                  label: loc.backUpNow,
                  isLoading: isBackingUp,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: NewDefaultButton.primary(
                  enabled: !isBackingUp,
                  onPressed:
                      (isSyncing || isBackingUp)
                          ? null
                          : () async {
                            if (_askRestoreChoiceIfPending(bp)) return;
                            setState(() => _localSyncLoading = true);
                            try {
                              await bp.performSync(false, SyncMode.syncOnly);
                            } finally {
                              if (mounted) {
                                setState(() => _localSyncLoading = false);
                              }
                            }
                          },
                  label: loc.syncNow,
                  isLoading: isSyncing,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              loc.lastSynced(lastSyncText),
              style: TextStyle(
                color: bp.syncState == SyncState.error ? cp.error : cp.greyText,
                fontSize: 13,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          // it can be another one than the account they're logged in with
          if (bp.driveAccount?.email case final email? when !widget.isICloud)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 4),
              child: Text(
                loc.driveConnectedAs(email),
                style: TextStyle(color: cp.greyText, fontSize: 13),
              ),
            ),
          if (_localizedSyncError(bp, loc) case final errorMsg?)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 4),
              child: Text(
                errorMsg,
                style: TextStyle(
                  color: cp.error,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
            )
          else if (bp.syncWarning == 'icloud_quota_warning')
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 4),
              child: Text(
                loc.syncWarningICloudQuota,
                style: const TextStyle(
                  color: Colors.orange,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          const SizedBox(height: 24),
          Column(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: ShapeDecoration(
                  color: cp.field,
                  shape: RoundedRectangleBorder(
                    side: BorderSide(width: 1, color: cp.border),
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            loc.autoBackup,
                            style: TextStyle(
                              color: cp.text,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          NewDefaultSwitch(
                            value: bp.isAutoSyncEnabled,
                            onChanged: (v) => bp.setAutoSyncEnabled(v),
                          ),
                        ],
                      ),
                    ),
                    Divider(color: cp.border, height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            loc.pinProtection,
                            style: TextStyle(
                              color: cp.text,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          NewDefaultSwitch(
                            value: bp.isPinEnabled,
                            onChanged: (v) {
                              if (v) {
                                _showPinDialog(
                                  context,
                                  title: loc.setPinTitle,
                                  desc: loc.setPinDesc,
                                  buttonLabel: loc.enable,
                                  onConfirm: (pin) => bp.enablePin(pin),
                                );
                              } else {
                                _showPinDialog(
                                  context,
                                  title: loc.disablePinTitle,
                                  desc: loc.disablePinDesc,
                                  buttonLabel: loc.disable,
                                  buttonColor: cp.error,
                                  onConfirm: (pin) => bp.disablePin(pin),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    Divider(color: cp.border, height: 0),
                    ProfileOption(
                      cp: cp,
                      text: loc.restoreFromBackup,
                      onTap: () => _openBackupHistory(context, cp),
                    ),
                  ],
                ),
              ),

              const BackupLocalOptions(),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: ShapeDecoration(
                  color: cp.field,
                  shape: RoundedRectangleBorder(
                    side: BorderSide(width: 1, color: cp.border),
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: () => _confirmDisconnect(bp),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        color: Colors.transparent,
                        child: Row(
                          spacing: 12,
                          children: [
                            Text(
                              widget.isICloud
                                  ? loc.disconnectICloud
                                  : loc.disconnectGoogleDrive,
                              style: TextStyle(
                                color: cp.error,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const Spacer(),

                            SvgPicture.asset(
                              'assets/images/new-svg/log-out.svg',
                              width: 20,
                              height: 20,
                              colorFilter: ColorFilter.mode(
                                cp.error,
                                BlendMode.srcIn,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
