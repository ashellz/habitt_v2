import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shownPref = 'plus_thanks_done';

/// Whoever buys on the paywall is welcomed there.
Future<void> skipPlusThanks() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_shownPref, true);
}

/// Tells people who supported Habitt before Plus existed that they have it now.
/// Decided once, on the first launch that knows their subscription.
Future<void> maybeShowPlusThanks(BuildContext context) async {
  if (!BillingService.statusKnown) return;
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(_shownPref) ?? false) return;
  final active = BillingService.plus.value;
  if (active &&
      (!context.mounted || ModalRoute.of(context)?.isCurrent == false)) {
    return; // something else is open, next time
  }
  await prefs.setBool(_shownPref, true);
  if (!active || !context.mounted) return;

  final loc = AppLocalizations.of(context)!;
  await showDialogSheet<void>(
    context: context,
    builder:
        (_) => NewDefaultDialog(
          titleIconPath: 'assets/images/widget-images/gem.png',
          title: loc.supporterThankYouTitle,
          desc: loc.plusThanksDesc,
          primaryButtonLabel: loc.gotIt,
          showSecondaryButton: false,
          onPrimaryButtonPressed: () => Navigator.pop(context),
        ),
  );
}
