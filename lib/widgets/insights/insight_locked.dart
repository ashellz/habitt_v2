import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/widgets/default/new_default_button.dart';

/// Opens the paywall. When it closes with Plus, InsightsProvider hears about it
/// and the page behind unlocks.
class UnlockButton extends StatelessWidget {
  const UnlockButton({super.key, this.secondary = false});

  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context)!.insightsUnlock;
    void open() => openPaywall(context, PaywallReason.insights);

    return secondary
        ? NewDefaultButton.secondary(
          height: 44,
          width: double.infinity,
          label: label,
          onPressed: open,
        )
        : NewDefaultButton.primary(
          width: double.infinity,
          label: label,
          onPressed: open,
        );
  }
}
