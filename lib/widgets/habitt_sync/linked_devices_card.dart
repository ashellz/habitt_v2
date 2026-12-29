import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/time_ago.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_confirm_dialog.dart';
import 'package:provider/provider.dart';

/// The devices of the account with [footer] below them. Every other device can
/// be removed from here.
class LinkedDevicesCard extends StatefulWidget {
  const LinkedDevicesCard({super.key, required this.footer});

  final Widget footer;

  @override
  State<LinkedDevicesCard> createState() => _LinkedDevicesCardState();
}

class _LinkedDevicesCardState extends State<LinkedDevicesCard> {
  Stream<List<LinkedDevice>>? _devices;
  bool _active = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the sync starts a moment after the device is linked
    final backup = context.watch<BackupProvider>();
    if (_active == backup.isHabittSyncActive) return;
    _active = backup.isHabittSyncActive;
    _devices = backup.watchLinkedDevices();
  }

  Future<void> _remove(LinkedDevice device, String name) async {
    final loc = AppLocalizations.of(context)!;
    final backup = context.read<BackupProvider>();
    await showDialogSheet<bool>(
      context: context,
      builder:
          (_) => HabittSyncConfirmDialog(
            title: loc.habittSyncRemoveTitle(name),
            desc: loc.habittSyncRemoveDesc,
            confirmLabel: loc.habittSyncRemove,
            destructive: true,
            onConfirm: (_) => backup.removeLinkedDevice(device.id),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: ShapeDecoration(
        color: cp.field,
        shape: RoundedRectangleBorder(
          side: BorderSide(width: 1, color: cp.border),
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      child: StreamBuilder<List<LinkedDevice>>(
        stream: _devices,
        builder:
            (context, snapshot) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final device
                    in snapshot.data ?? const <LinkedDevice>[]) ...[
                  _row(cp, loc, device),
                  Divider(color: cp.border, height: 0),
                ],
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: widget.footer,
                ),
              ],
            ),
      ),
    );
  }

  Widget _row(ColorProvider cp, AppLocalizations loc, LinkedDevice device) {
    final name =
        device.name.isEmpty ? loc.habittSyncUnknownDevice : device.name;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: device.isThisDevice ? null : () => _remove(device, name),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Row(
          spacing: 12,
          children: [
            SvgPicture.asset(
              'assets/images/new-svg/phone.svg',
              width: 20,
              height: 20,
              colorFilter: ColorFilter.mode(cp.lightGreyText, BlendMode.srcIn),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: cp.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    device.isThisDevice
                        ? loc.habittSyncThisPhone
                        : timeAgo(device.lastSeen, loc),
                    style: TextStyle(color: cp.greyText, fontSize: 14),
                  ),
                ],
              ),
            ),
            if (!device.isThisDevice)
              Semantics(
                button: true,
                label: loc.habittSyncRemove,
                child: Container(
                  width: 32,
                  height: 32,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: cp.fail.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: SvgPicture.asset(
                    'assets/images/new-svg/close.svg',
                    colorFilter: ColorFilter.mode(cp.fail, BlendMode.srcIn),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
