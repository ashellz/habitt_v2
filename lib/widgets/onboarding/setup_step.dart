import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/util/format_minutes_of_day.dart';
import 'package:habitt/util/health_source_name.dart';
import 'package:habitt/util/onboarding_draft.dart';
import 'package:habitt/widgets/default/health_connect_icon.dart';
import 'package:habitt/widgets/default/new_default_switch.dart';
import 'package:habitt/widgets/onboarding/onboarding_scaffold.dart';
import 'package:habitt/widgets/onboarding/setup_dialogs.dart';
import 'package:provider/provider.dart';

/// Goal, time and repeat of every picked habit, already filled in.
class SetupStep extends StatefulWidget {
  const SetupStep({
    super.key,
    required this.drafts,
    required this.canSync,
    required this.onHealthChanged,
    required this.onRemove,
    required this.onBack,
    required this.onNext,
  });

  final List<OnboardingDraft> drafts;

  /// Health can feed this habit on this device.
  final bool Function(OnboardingDraft draft) canSync;
  final Future<void> Function(OnboardingDraft draft, bool value)
  onHealthChanged;
  final ValueChanged<OnboardingDraft> onRemove;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  State<SetupStep> createState() => _SetupStepState();
}

class _SetupStepState extends State<SetupStep> {
  String _timeText(OnboardingDraft draft, AppLocalizations loc) {
    final start = draft.startMinutes;
    if (start == null) {
      return switch (draft.categoryId) {
        2 => loc.morning,
        3 => loc.afternoon,
        4 => loc.evening,
        _ => loc.anyTime,
      };
    }
    final text = formatMinutesOfDay(context, start);
    if (!draft.isRange) return text;
    // one line each: side by side they'd shrink to fit the narrow tile
    return '$text –\n${formatMinutesOfDay(context, draft.endMinutes!)}';
  }

  String _repeatText(OnboardingDraft draft, AppLocalizations loc) {
    final days = switch (draft.schedule) {
      ScheduleType.weekly => draft.weekdays.length,
      ScheduleType.monthly => draft.monthDays.length,
      _ => 0,
    };
    return days == 0 ? loc.daily : loc.onboardingDaysCount(days);
  }

  Future<void> _edit(Future<void> Function() dialog) async {
    await dialog();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return OnboardingScaffold(
      progress: 0.4,
      onBack: widget.onBack,
      title: loc.onboardingSetupTitle,
      subtitle: loc.onboardingSetupSubtitle,
      primaryLabel: loc.next,
      onPrimary: widget.onNext,
      children: [
        for (final draft in widget.drafts)
          Padding(
            key: ValueKey(draft.key),
            padding: const EdgeInsets.only(bottom: 12),
            child: OnboardingCard(
              child: Column(
                spacing: 12,
                children: [
                  Row(
                    spacing: 12,
                    children: [
                      OnboardingEmoji(draft.icon),
                      Expanded(
                        child: Text(
                          draft.name(loc),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: cp.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      IconButton(
                        key: Key('remove-${draft.key}'),
                        tooltip: loc.delete,
                        icon: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: cp.greyText,
                        ),
                        onPressed: () => widget.onRemove(draft),
                      ),
                    ],
                  ),
                  // all as tall as the tallest, a time range takes two lines
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        _Tile(
                          key: Key('goal-${draft.key}'),
                          label: loc.onboardingGoal,
                          value: onboardingGoalText(context, draft),
                          onTap:
                              () => _edit(
                                () => showOnboardingGoalDialog(context, draft),
                              ),
                        ),
                        _Tile(
                          key: Key('time-${draft.key}'),
                          label: loc.onboardingTime,
                          value: _timeText(draft, loc),
                          onTap:
                              () => _edit(
                                () => showOnboardingTimeDialog(context, draft),
                              ),
                        ),
                        _Tile(
                          key: Key('repeat-${draft.key}'),
                          label: loc.onboardingRepeat,
                          value: _repeatText(draft, loc),
                          onTap:
                              () => _edit(
                                () =>
                                    showOnboardingRepeatDialog(context, draft),
                              ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.canSync(draft)) ...[
                    Divider(height: 1, color: cp.border),
                    Row(
                      spacing: 12,
                      children: [
                        // the logo of the store this device syncs with
                        defaultTargetPlatform == TargetPlatform.iOS
                            ? SvgPicture.asset(
                              'assets/images/widget-images/apple-health.svg',
                              width: 24,
                              height: 24,
                            )
                            : const HealthConnectIcon(size: 24),
                        Expanded(
                          child: Text(
                            loc.onboardingSyncWith(healthSourceName()),
                            style: TextStyle(color: cp.text, fontSize: 14),
                          ),
                        ),
                        NewDefaultSwitch(
                          key: Key('health-${draft.key}'),
                          value: draft.health,
                          onChanged: (value) async {
                            await widget.onHealthChanged(draft, value);
                            if (mounted) setState(() {});
                          },
                        ),
                      ],
                    ),
                    if (draft.health)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          loc.onboardingHealthCaption(healthSourceName()),
                          style: TextStyle(color: cp.greyText, fontSize: 13),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Expanded(
      child: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: cp.field,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // shrinks instead of being cut off in the longer languages
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    style: TextStyle(color: cp.greyText, fontSize: 13),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: TextStyle(
                      color: cp.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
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
