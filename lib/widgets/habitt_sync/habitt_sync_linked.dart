import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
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

/// What a linked device offers: the devices, the Recovery Code, another sync
/// option and turning it off. [overlay] has to outlive this widget, which goes
/// away with that.
class HabittSyncLinkedOptions extends StatelessWidget {
  const HabittSyncLinkedOptions({super.key, required this.overlay});

  final StatusOverlayPopupController overlay;

  Future<void> _disconnect(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final sync = context.read<HabittSyncProvider>();
    return showDialogSheet<bool>(
      context: context,
      builder:
          (_) => HabittSyncConfirmDialog(
            title: loc.habittSyncDisconnect,
            desc: '${loc.habittSyncDisconnectDesc}\n\n${loc.staysLoggedIn}',
            confirmLabel: loc.disconnect,
            onConfirm: (_) => sync.disconnect(),
          ),
    );
  }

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
              text: loc.habittSyncSwitch,
              svgPath: 'assets/images/new-svg/switch.svg',
              onTap:
                  () => showHabittSyncSheet<void>(
                    context,
                    const SwitchSyncOptionSheet(),
                  ),
            ),
            ProfileOption(
              cp: cp,
              text: loc.habittSyncDisconnect,
              svgPath: 'assets/images/new-svg/log-out.svg',
              onTap: () => _disconnect(context),
            ),
          ],
        ),
      ],
    );
  }
}
