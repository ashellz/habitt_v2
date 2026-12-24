import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/other_pages/habitt_account_page.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/paywall/plus_devices_graphic.dart';
import 'package:provider/provider.dart';

/// Right after buying Plus without an account: offers to sign in, so it also
/// works on the other devices. Nothing when signed in already.
Future<void> showPlusDevicesSheet(BuildContext context) async {
  final sync = context.read<HabittSyncProvider?>();
  if (sync == null || sync.existingAccount != null) return;
  final loc = AppLocalizations.of(context)!;

  final logIn = await showDialogSheet<bool>(
    context: context,
    builder:
        (sheet) => NewDefaultDialog(
          title: loc.plusDevicesTitle,
          desc: loc.plusDevicesDesc,
          primaryButtonLabel: loc.habittSyncLogIn,
          secondaryButtonLabel: loc.notNow,
          onPrimaryButtonPressed: () => Navigator.pop(sheet, true),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: PlusDevicesGraphic(),
          ),
        ),
  );
  if (logIn == true && context.mounted) await HabittAccountPage.open(context);
}
