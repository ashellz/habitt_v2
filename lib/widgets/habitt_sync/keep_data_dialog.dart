import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_engine.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_state.dart';
import 'package:habitt/services/habitt_sync/synced_data.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/time_ago.dart';
import 'package:habitt/widgets/default/animated_radio.dart';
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
    }) => _KeepOption(
      icon: icon,
      tinted: tinted,
      title: title,
      desc: desc,
      choice: choice,
      selected: _selected,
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

class _KeepOption extends StatelessWidget {
  const _KeepOption({
    required this.icon,
    required this.tinted,
    required this.title,
    required this.desc,
    required this.choice,
    required this.selected,
    required this.onSelect,
  });

  final String icon;

  /// In the text colour; the Habitt Sync mark keeps its own.
  final bool tinted;
  final String title;
  final String desc;
  final KeepChoice choice;
  final KeepChoice selected;
  final ValueChanged<KeepChoice> onSelect;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final isSelected = choice == selected;
    final iconSize = tinted ? 20.0 : 24.0;

    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(choice),
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? cp.main.withValues(alpha: 0.1) : cp.field,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isSelected ? cp.main.withValues(alpha: 0.3) : cp.border,
            ),
          ),
          child: Row(
            spacing: 12,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: cp.isDark ? cp.border : Colors.white,
                  shape: BoxShape.circle,
                ),
                child: SvgPicture.asset(
                  'assets/images/new-svg/$icon.svg',
                  width: iconSize,
                  height: iconSize,
                  colorFilter:
                      tinted
                          ? ColorFilter.mode(cp.text, BlendMode.srcIn)
                          : null,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: cp.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      desc,
                      style: TextStyle(color: cp.greyText, fontSize: 14),
                    ),
                  ],
                ),
              ),
              AnimatedRadio<KeepChoice>(
                value: choice,
                groupValue: selected,
                onChanged: onSelect,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
