import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/premade_habit_template.dart';
import 'package:habitt/models/premade_habit_type.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/services/premade_habit_catalog.dart';
import 'package:habitt/util/onboarding_draft.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/show_emoji_picker_dialog.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/default/new_default_text_field.dart';
import 'package:habitt/widgets/onboarding/onboarding_scaffold.dart';
import 'package:provider/provider.dart';

const List<PremadeHabitType> kOnboardingPopularHabits = [
  PremadeHabitType.drinkWater,
  PremadeHabitType.read,
  PremadeHabitType.workoutCombined,
  PremadeHabitType.steps,
  PremadeHabitType.brushTeeth,
  PremadeHabitType.mindfulness,
  PremadeHabitType.studying,
  PremadeHabitType.medications,
];

/// Pick the first habits: popular ones, the whole premade list by category and
/// your own.
class PickStep extends StatefulWidget {
  const PickStep({
    super.key,
    required this.drafts,
    required this.onToggle,
    required this.onAddOwn,
    required this.onBack,
    required this.onNext,
    required this.onExplore,
  });

  final List<OnboardingDraft> drafts;
  final ValueChanged<PremadeHabitTemplate> onToggle;
  final void Function(String name, String icon) onAddOwn;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final VoidCallback onExplore;

  @override
  State<PickStep> createState() => _PickStepState();
}

class _PickStepState extends State<PickStep> {
  final Set<String> _open = {};

  Future<void> _addOwn() async {
    final result = await showDialogSheet<(String, String)>(
      context: context,
      builder: (_) => const AddOwnHabitDialog(),
    );
    if (result == null || !mounted) return;
    widget.onAddOwn(result.$1, result.$2);
  }

  bool _isSelected(PremadeHabitTemplate template) =>
      widget.drafts.any((d) => d.template?.type == template.type);

  Widget _chips(List<PremadeHabitTemplate> templates, AppLocalizations loc) =>
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final template in templates)
            _HabitChip(
              icon: template.iconPath,
              label: template.localizedName(loc),
              selected: _isSelected(template),
              onTap: () => widget.onToggle(template),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final isApple = Theme.of(context).platform == TargetPlatform.iOS;

    final sections = [
      for (final section in PremadeHabitCatalog.sections)
        if (section.title != 'Workouts') section,
      for (final section in PremadeHabitCatalog.sections)
        if (section.title == 'Workouts') section,
    ];
    final popular = [
      for (final type in kOnboardingPopularHabits)
        if (PremadeHabitCatalog.byType(type) case final template?) template,
    ];
    final own = widget.drafts.where((d) => d.template == null).toList();
    final headingStyle = TextStyle(
      color: cp.text,
      fontSize: 18,
      fontWeight: FontWeight.w500,
    );

    return OnboardingScaffold(
      progress: 0.2,
      onBack: widget.onBack,
      title: loc.onboardingPickTitle,
      subtitle: loc.onboardingPickSubtitle,
      footerNote:
          widget.drafts.isEmpty
              ? ''
              : loc.onboardingSelectedCount(widget.drafts.length),
      primaryLabel: loc.next,
      // nothing to set up without a pick, "Just exploring" is the way out
      onPrimary: widget.drafts.isEmpty ? null : widget.onNext,
      secondaryLabel: loc.onboardingJustExploring,
      onSecondary: widget.onExplore,
      children: [
        Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _addOwn,
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: cp.field,
                border: Border.all(color: cp.border),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  onboardingSvg('plus', cp.text, size: 16),
                  Text(
                    loc.onboardingAddOwn,
                    style: TextStyle(
                      color: cp.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (own.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(loc.onboardingYourOwn, style: headingStyle),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final draft in own)
                _HabitChip(
                  icon: draft.icon,
                  label: draft.customName,
                  selected: true,
                  onTap: () => setState(() => widget.drafts.remove(draft)),
                ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        Text(loc.onboardingPopular, style: headingStyle),
        const SizedBox(height: 12),
        _chips(popular, loc),
        const SizedBox(height: 12),
        for (final section in sections) ...[
          Semantics(
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap:
                  () => setState(() {
                    if (!_open.remove(section.title)) _open.add(section.title);
                  }),
              child: SizedBox(
                height: 48,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        section.localizedTitle(loc),
                        style: headingStyle,
                      ),
                    ),
                    AnimatedRotation(
                      turns: _open.contains(section.title) ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: cp.greyText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_open.contains(section.title))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _chips(
                section.habits.where((t) => isApple || !t.iosOnly).toList(),
                loc,
              ),
            ),
        ],
      ],
    );
  }
}

class _HabitChip extends StatelessWidget {
  const _HabitChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final color = selected ? cp.bg : cp.text;

    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? cp.main : cp.field,
            border: Border.all(color: selected ? cp.main : cp.border),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Text(icon, style: const TextStyle(fontSize: 20)),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (selected) Icon(Icons.check_rounded, size: 18, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// Emoji and name of a habit of your own. Pops `(name, emoji)`.
class AddOwnHabitDialog extends StatefulWidget {
  const AddOwnHabitDialog({super.key});

  @override
  State<AddOwnHabitDialog> createState() => _AddOwnHabitDialogState();
}

class _AddOwnHabitDialogState extends State<AddOwnHabitDialog> {
  final _name = TextEditingController();
  String _icon = '🙂';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop((name, _icon));
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return NewDefaultDialog(
      title: loc.onboardingAddOwn,
      primaryButtonLabel: loc.add,
      primaryButtonEnabled: _name.text.trim().isNotEmpty,
      onPrimaryButtonPressed: _submit,
      child: Row(
        spacing: 8,
        children: [
          GestureDetector(
            onTap: () async {
              final emoji = await showEmojiPickerDialog(context, cp);
              if (emoji != null && mounted) setState(() => _icon = emoji);
            },
            child: OnboardingEmoji(_icon, size: 52),
          ),
          Expanded(
            child: NewDefaultTextField(
              controller: _name,
              hint: loc.habitName,
              autofocus: true,
              maxTextLength: 60,
              counterText: '',
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
            ),
          ),
        ],
      ),
    );
  }
}
