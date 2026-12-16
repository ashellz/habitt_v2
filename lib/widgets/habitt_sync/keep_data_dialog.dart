import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_engine.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_state.dart';
import 'package:habitt/services/habitt_sync/synced_data.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/time_ago.dart';
import 'package:habitt/widgets/default/choice_option.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:provider/provider.dart';

/// Asks which data to keep, if that is still open. Nothing syncs until it's
/// answered; closing it without an answer changes nothing.
Future<void> askWhichDataToKeep(BuildContext context) async {
  final backup = context.read<BackupProvider>();
  final question = backup.keepQuestion;
  if (question == null) return;
  final choice = await showDialogSheet<KeepChoice>(
    context: context,
    builder: (_) => KeepDataDialog(question: question),
  );
  if (choice != null) await backup.answerKeepQuestion(choice);
}

/// "Which data do you want to keep?". Pops with the [KeepChoice].
class KeepDataDialog extends StatefulWidget {
  const KeepDataDialog({super.key, required this.question});

  final KeepQuestion question;

  @override
  State<KeepDataDialog> createState() => _KeepDataDialogState();
}

class _KeepDataDialogState extends State<KeepDataDialog> {
  KeepChoice _selected = KeepChoice.both;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    String describe(DataSummary data) {
      final habits = loc.habittSyncHabitCount(data.habitCount);
      final changed = data.lastChange;
      return changed == null
          ? habits
          : loc.habittSyncHabitsChanged(habits, timeAgo(changed, loc));
    }

    Widget option(
      KeepChoice choice,
      String icon,
      String title,
      String desc, {
      bool tinted = true,
    }) => ChoiceOption<KeepChoice>(
      icon: icon,
      tinted: tinted,
      title: title,
      desc: desc,
      value: choice,
      groupValue: _selected,
      onSelect: (choice) => setState(() => _selected = choice),
    );

    return NewDefaultDialog(
      title: loc.habittSyncKeepTitle,
      desc: loc.habittSyncKeepDesc,
      showSecondaryButton: false,
      primaryButtonLabel: loc.habittSyncContinue,
      onPrimaryButtonPressed: () => Navigator.pop(context, _selected),
      child: Column(
        spacing: 10,
        children: [
          option(
            KeepChoice.both,
            'merge',
            loc.habittSyncKeepBoth,
            loc.habittSyncKeepBothDesc,
          ),
          option(
            KeepChoice.synced,
            'habitt-sync',
            loc.habittSyncTitle,
            describe(widget.question.synced),
            tinted: false,
          ),
          option(
            KeepChoice.thisDevice,
            'phone',
            loc.habittSyncThisPhone,
            describe(widget.question.thisDevice),
          ),
        ],
      ),
    );
  }
}
