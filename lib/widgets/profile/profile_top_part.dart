import 'package:cupertino_native_better/style/sf_symbol.dart';
import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/other_pages/habitt_account_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/util/status_overlay_popup.dart';
import 'package:habitt/util/user_identity.dart';
import 'package:habitt/widgets/default/new_circle_button.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/profile/edit_profile_sheet.dart';
import 'package:habitt/widgets/profile/profile_avatar.dart';
import 'package:provider/provider.dart';
import 'package:tinycolor2/tinycolor2.dart';

/// Who the user is, and the way to their account.
class ProfileTopPart extends StatelessWidget {
  const ProfileTopPart({
    super.key,
    required this.cp,
    required this.statusOverlay,
  });

  final ColorProvider cp;
  final StatusOverlayPopupController statusOverlay;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final names = watchNames(context);
    final name = names.own ?? names.account ?? loc.guest;
    final account = watchAccount(context);
    // without it there are no accounts to create
    final canLogIn = context.watch<HabittSyncProvider?>() != null;

    return Container(
      color: cp.bg,
      padding: EdgeInsets.only(
        top: 20 + MediaQuery.of(context).padding.top,
        left: 16,
        right: 16,
        bottom: 10,
      ),
      child: Column(
        children: [
          _topBar(context, loc),
          const SizedBox(height: 14),
          ProfileAvatar(name: name),
          const SizedBox(height: 16),
          Text(
            name,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: cp.text,
              fontSize: 22,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (account?.email case final email? when email.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              email,
              textAlign: TextAlign.center,
              style: TextStyle(color: cp.lightGreyText, fontSize: 16),
            ),
          ],
          if (account == null && canLogIn) ...[
            const SizedBox(height: 16),
            NewDefaultButton.primarySmall(
              width: null,
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              label: loc.createAccount,
              onPressed:
                  () => HabittAccountPage.open(context, signUp: true).ignore(),
            ),
            const SizedBox(height: 4),
            _logIn(context, loc),
          ],
          const SizedBox(height: 14),
        ],
      ),
    );
  }

  /// As on the sign-up page.
  Widget _logIn(BuildContext context, AppLocalizations loc) {
    TextStyle style(Color color) =>
        TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w500);
    return Wrap(
      spacing: 6,
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(loc.habittSyncHaveAccount, style: style(cp.greyText)),
        Semantics(
          button: true,
          child: GestureDetector(
            onTap: () => HabittAccountPage.open(context).ignore(),
            child: Container(
              color: Colors.transparent,
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(loc.habittSyncLogIn, style: style(cp.main)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _topBar(BuildContext context, AppLocalizations loc) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        loc.profile,
        style: TextStyle(
          color: cp.text,
          fontSize: 22,
          fontWeight: FontWeight.w500,
        ),
      ),
      NewCircleButton(
        svgPath: 'assets/images/new-svg/profile.svg',
        cnIcon: const CNSymbol('person', size: 14),
        width: 44,
        height: 44,
        color: cp.bg,
        padding: const EdgeInsets.all(12),
        onPressed:
            () => showModalBottomSheet<void>(
              context: context,
              backgroundColor: cp.isDark ? cp.habitBg : cp.bg,
              barrierColor: cp.greyText.darken().withValues(alpha: 0.3),
              isScrollControlled: true,
              builder: (_) => EditProfileSheet(statusOverlay: statusOverlay),
            ),
      ),
    ],
  );
}
