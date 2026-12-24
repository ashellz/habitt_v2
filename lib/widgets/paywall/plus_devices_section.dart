import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/other_pages/habitt_account_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/paywall/plus_devices_graphic.dart';
import 'package:provider/provider.dart';

/// On the plan card: how Plus gets to the user's other devices, which is by
/// being signed in to the same account there.
class PlusDevicesSection extends StatelessWidget {
  const PlusDevicesSection({super.key});

  @override
  Widget build(BuildContext context) {
    // not there without Habitt accounts
    final sync = context.watch<HabittSyncProvider?>();
    if (sync == null) return const SizedBox.shrink();
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final user = sync.existingAccount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Divider(color: cp.border, height: 0),
        PlusDevicesGraphic(signedIn: user != null),
        Column(
          spacing: 4,
          children: [
            Text(
              user == null ? loc.plusDevicesTitle : _signedInAs(loc, user),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: cp.text,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              user == null ? loc.plusDevicesDesc : loc.plusDevicesSignedInDesc,
              textAlign: TextAlign.center,
              style: TextStyle(color: cp.greyText, fontSize: 14),
            ),
          ],
        ),
        if (user == null)
          NewDefaultButton.primary(
            height: 44,
            label: loc.habittSyncLogIn,
            onPressed: () => HabittAccountPage.open(context).ignore(),
          ),
      ],
    );
  }

  /// Apple's hidden addresses mean nothing to anyone.
  String _signedInAs(AppLocalizations loc, User user) {
    final email = user.email;
    return email == null || email.endsWith('@privaterelay.appleid.com')
        ? loc.plusDevicesSignedInApple
        : loc.plusDevicesSignedIn(email);
  }
}
