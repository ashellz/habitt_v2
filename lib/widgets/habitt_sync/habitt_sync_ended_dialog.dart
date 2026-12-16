import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/services/feedback_service.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';

/// The free period is over and this version can't sell Habitt Plus, so all it
/// can offer is the update.
Future<void> showHabittSyncEndedDialog(BuildContext context) {
  final loc = AppLocalizations.of(context)!;
  return showDialogSheet<void>(
    context: context,
    builder:
        (context) => NewDefaultDialog(
          title: loc.habittSyncTitle,
          desc: loc.habittSyncEnded,
          primaryButtonLabel: loc.habittSyncUpdate,
          secondaryButtonLabel: loc.notNow,
          onPrimaryButtonPressed: () {
            Navigator.pop(context);
            FeedbackService.openStorePage();
          },
        ),
  );
}
