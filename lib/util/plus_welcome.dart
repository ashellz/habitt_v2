import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/support_thanks.dart';
import 'package:habitt/widgets/default/confetti_burst.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';

/// The thank-you right after Habitt Plus became active, with confetti and the
/// completion sound. Completes when it is closed.
Future<void> showPlusWelcome(BuildContext context) {
  final loc = AppLocalizations.of(context)!;

  thanksFeedback(context);
  final closed = showDialogSheet<void>(
    context: context,
    builder:
        (sheet) => NewDefaultDialog(
          titleIconPath: 'assets/images/widget-images/gem.png',
          title: loc.plusWelcome,
          desc: loc.plusActiveDesc,
          primaryButtonLabel: loc.gotIt,
          showSecondaryButton: false,
          onPrimaryButtonPressed: () => Navigator.pop(sheet),
        ),
  );

  // after the sheet, so the confetti flies above it
  final size = MediaQuery.sizeOf(context);
  for (final direction in const [
    ConfettiDirection.topLeft,
    ConfettiDirection.top,
    ConfettiDirection.topRight,
  ]) {
    ConfettiBurst.show(
      context,
      origin: Offset(size.width / 2, size.height * 0.6),
      direction: direction,
      maxDistance: 220,
    );
  }
  return closed;
}
