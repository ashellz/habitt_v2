import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:habitt/services/habitt_sync/pairing.dart';
import 'package:habitt/services/habitt_sync/vault_store.dart';
import 'package:provider/provider.dart';
import 'package:tinycolor2/tinycolor2.dart';

/// Opens one of the Habitt Sync sheets, in the look of the backup sheets.
Future<T?> showHabittSyncSheet<T>(BuildContext context, Widget sheet) {
  final cp = context.read<ColorProvider>();
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: cp.isDark ? cp.habitBg : cp.bg,
    barrierColor: cp.greyText.darken().withValues(alpha: 0.3),
    isScrollControlled: true,
    builder: (_) => sheet,
  );
}

/// Header with a back button, a description and the content below it.
class HabittSyncFrame extends StatelessWidget {
  const HabittSyncFrame({
    super.key,
    required this.title,
    this.desc,
    required this.children,
  });

  final String title;
  final String? desc;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final mediaQuery = MediaQuery.of(context);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: mediaQuery.size.height - 59 - 16),
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(bottom: mediaQuery.viewInsets.bottom),
        child: GestureDetector(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              top: 20,
              bottom: mediaQuery.padding.bottom + 28,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.maybePop(context),
                      child: Container(
                        padding: const EdgeInsets.only(left: 16),
                        color: Colors.transparent,
                        height: 36,
                        width: 48,
                        alignment: Alignment.centerLeft,
                        child: SvgPicture.asset(
                          'assets/images/new-svg/back.svg',
                          colorFilter: ColorFilter.mode(
                            cp.text,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: cp.text,
                          fontSize: 22,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (desc != null) ...[
                        Text(
                          desc!,
                          style: TextStyle(color: cp.greyText, fontSize: 14),
                        ),
                        const SizedBox(height: 20),
                      ],
                      ...children,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded card with a divider between its [rows].
class HabittSyncCard extends StatelessWidget {
  const HabittSyncCard({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    return Container(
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
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) Divider(color: cp.border, height: 0),
            row,
          ],
        ],
      ),
    );
  }
}

/// What went wrong, right where the user is looking. Nothing when null.
class HabittSyncError extends StatelessWidget {
  const HabittSyncError(this.text, {super.key});

  final String? text;

  @override
  Widget build(BuildContext context) {
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        text!,
        style: TextStyle(
          color: context.watch<ColorProvider>().fail,
          fontSize: 14,
        ),
      ),
    );
  }
}

/// A small text button.
class HabittSyncLink extends StatelessWidget {
  const HabittSyncLink({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    return GestureDetector(
      onTap: onTap,
      child: Container(
        color: Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: cp.greyText,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// User-facing text for anything the Habitt Sync services throw. Null when
/// there is nothing to say (the user closed a sign-in window).
String? habittSyncErrorText(AppLocalizations loc, Object error) {
  switch (error) {
    case HabittAuthException(:final error):
      return switch (error) {
        HabittAuthError.cancelled => null,
        // the login page shows a dialog for it
        HabittAuthError.confirmationSent => null,
        HabittAuthError.notConfirmed => loc.habittSyncVerifyNotYet,
        HabittAuthError.network => loc.habittSyncErrorNetwork,
        HabittAuthError.wrongCredentials => loc.habittSyncErrorCredentials,
        HabittAuthError.invalidEmail => loc.habittSyncErrorInvalidEmail,
        HabittAuthError.emailInUse => loc.habittSyncErrorEmailInUse,
        HabittAuthError.weakPassword => loc.habittSyncErrorWeakPassword,
        HabittAuthError.tooManyRequests => loc.habittSyncErrorTooMany,
        HabittAuthError.otherMethodExists => loc.habittSyncErrorOtherMethod,
        HabittAuthError.wrongAccount => loc.habittSyncErrorWrongAccount,
        HabittAuthError.requiresRecentLogin ||
        HabittAuthError.unknown => loc.habittSyncErrorUnknown,
      };
    case RecoveryException(:final reason):
      return switch (reason) {
        RecoveryFailure.invalidCode => loc.habittSyncRecoveryInvalid,
        RecoveryFailure.wrongCode => loc.habittSyncRecoveryWrong,
        RecoveryFailure.noVault => loc.habittSyncErrorUnknown,
      };
    case VaultExistsException():
      return loc.habittSyncErrorVaultExists;
    case VaultChangedException():
      return loc.habittSyncKeysReplaced;
    default:
      // what's left are failed requests to the server
      return loc.habittSyncErrorNetwork;
  }
}

String habittSyncPairingText(AppLocalizations loc, PairingFailure failure) =>
    switch (failure) {
      PairingFailure.connection => loc.habittSyncPairConnection,
      PairingFailure.expired => loc.habittSyncPairExpired,
      PairingFailure.cancelledByOther => loc.habittSyncPairCancelled,
      PairingFailure.invalidQr => loc.habittSyncPairInvalidQr,
      PairingFailure.notFound => loc.habittSyncPairNotFound,
      PairingFailure.tampered => loc.habittSyncPairTampered,
      PairingFailure.wrongKeys => loc.habittSyncPairWrongKeys,
    };
