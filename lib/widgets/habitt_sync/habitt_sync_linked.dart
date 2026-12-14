import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/status_overlay_popup.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_confirm_dialog.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_frame.dart';
import 'package:habitt/widgets/habitt_sync/linked_devices_card.dart';
import 'package:habitt/widgets/habitt_sync/pairing_sheets.dart';
import 'package:habitt/widgets/habitt_sync/recovery_code_sheet.dart';
import 'package:habitt/widgets/habitt_sync/switch_sync_option.dart';
import 'package:habitt/widgets/profile/profile_options.dart';
import 'package:provider/provider.dart';

/// What a linked device offers: the devices, the Recovery Code, the account
/// and another sync option. [overlay] has to outlive this widget, which goes away with the
/// account.
class HabittSyncLinkedOptions extends StatelessWidget {
  const HabittSyncLinkedOptions({
    super.key,
    required this.overlay,
    this.onAccountDeleted,
  });

  final StatusOverlayPopupController overlay;

  /// Called once the account is deleted, to close the sheet this is shown in.
  final VoidCallback? onAccountDeleted;

  Future<void> _linkAnother(BuildContext context) async {
    final linked = await showHabittSyncSheet<bool>(
      context,
      const LinkAnotherDeviceSheet(),
    );
    if (linked != true || !context.mounted) return;
    overlay.show(
      context: context,
      cp: context.read<ColorProvider>(),
      title: AppLocalizations.of(context)!.habittSyncLinkedDone,
      isError: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        LinkedDevicesCard(
          footer: NewDefaultButton.primary(
            height: 48,
            prefix: SvgPicture.asset(
              'assets/images/new-svg/plus.svg',
              width: 14,
              height: 14,
              colorFilter: ColorFilter.mode(cp.bg, BlendMode.srcIn),
            ),
            label: loc.habittSyncLinkAnother,
            onPressed: () => _linkAnother(context),
          ),
        ),
        HabittSyncCard(
          rows: [
            ProfileOption(
              cp: cp,
              text: loc.habittSyncRecoveryCode,
              svgPath: 'assets/images/new-svg/key.svg',
              onTap:
                  () => showHabittSyncSheet<void>(
                    context,
                    const ViewRecoveryCodeSheet(),
                  ),
            ),
            ProfileOption(
              cp: cp,
              text: loc.habittSyncAccount,
              svgPath: 'assets/images/new-svg/profile.svg',
              onTap:
                  () => showHabittSyncSheet<void>(
                    context,
                    HabittSyncAccountSheet(
                      overlay: overlay,
                      onAccountDeleted: onAccountDeleted,
                    ),
                  ),
            ),
            ProfileOption(
              cp: cp,
              text: loc.habittSyncSwitch,
              svgPath: 'assets/images/new-svg/switch.svg',
              onTap:
                  () => showHabittSyncSheet<void>(
                    context,
                    const SwitchSyncOptionSheet(),
                  ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Which account it is, and the two ways out. Closes after either.
class HabittSyncAccountSheet extends StatelessWidget {
  const HabittSyncAccountSheet({
    super.key,
    required this.overlay,
    this.onAccountDeleted,
  });

  final StatusOverlayPopupController overlay;
  final VoidCallback? onAccountDeleted;

  Future<void> _disconnect(BuildContext context) async {
    final loc = AppLocalizations.of(context)!;
    final sync = context.read<HabittSyncProvider>();
    final done = await showDialogSheet<bool>(
      context: context,
      builder:
          (_) => HabittSyncConfirmDialog(
            title: loc.habittSyncDisconnect,
            desc: loc.habittSyncDisconnectDesc,
            confirmLabel: loc.confirm,
            onConfirm: (_) => sync.disconnect(),
          ),
    );
    if (done == true && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    return HabittSyncFrame(
      title: loc.habittSyncAccount,
      desc: context.watch<HabittSyncProvider>().email,
      children: [
        HabittSyncCard(
          rows: [
            ProfileOption(
              cp: cp,
              text: loc.habittSyncDisconnect,
              onTap: () => _disconnect(context),
            ),
            ProfileOption(
              cp: cp,
              text: loc.deleteAccount,
              textColor: cp.fail,
              arrowColor: cp.fail,
              onTap: () async {
                final deleted = await deleteHabittAccount(context, overlay);
                if (!deleted) return;
                if (context.mounted) Navigator.pop(context);
                onAccountDeleted?.call();
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// Asks first. True once the account is gone.
Future<bool> deleteHabittAccount(
  BuildContext context,
  StatusOverlayPopupController overlay,
) async {
  final loc = AppLocalizations.of(context)!;
  final sync = context.read<HabittSyncProvider>();
  final backup = context.read<BackupProvider>();
  final withPassword = sync.auth.reauthMethod == HabittSignInMethod.email;
  final deleted = await showDialogSheet<bool>(
    context: context,
    builder:
        (_) => HabittSyncConfirmDialog(
          title: loc.deleteAccount,
          desc: [
            loc.habittSyncDeleteDesc,
            if (sync.driveConnected) loc.habittSyncDeleteDescDrive,
            if (!withPassword) loc.habittSyncSignInAgain,
          ].join('\n\n'),
          confirmLabel: loc.delete,
          destructive: true,
          askPassword: withPassword,
          onConfirm:
              (password) => sync.deleteAccount(
                password: withPassword ? password : null,
                disconnectDrive: backup.signOut,
              ),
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
