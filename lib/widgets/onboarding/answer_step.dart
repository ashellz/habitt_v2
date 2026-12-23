import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/services/lighter_day_offers.dart';
import 'package:habitt/util/format_minutes_of_day.dart';
import 'package:habitt/util/get_duration_string.dart';
import 'package:habitt/util/onboarding_draft.dart';
import 'package:habitt/widgets/default/new_default_switch.dart';
import 'package:habitt/widgets/goal_check_in/lighter_day_goal_selector.dart';
import 'package:habitt/widgets/onboarding/notification_preview.dart';
import 'package:habitt/widgets/onboarding/onboarding_scaffold.dart';
import 'package:provider/provider.dart';

/// "It slips my mind": habits can ring like an alarm.
class AlarmAnswerStep extends StatefulWidget {
  const AlarmAnswerStep({
    super.key,
    required this.progress,
    required this.drafts,
    required this.notificationsOn,
    required this.onAlarmChanged,
    required this.onAllow,
    required this.onBack,
    required this.onNext,
  });

  final double progress;
  final List<OnboardingDraft> drafts;
  final bool notificationsOn;
  final Future<void> Function(OnboardingDraft draft, bool value) onAlarmChanged;
  final VoidCallback onAllow;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  State<AlarmAnswerStep> createState() => _AlarmAnswerStepState();
}

class _AlarmAnswerStepState extends State<AlarmAnswerStep> {
  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    if (!widget.notificationsOn) {
      return OnboardingScaffold(
        progress: widget.progress,
        onBack: widget.onBack,
        title: loc.onboardingAlarmTitle,
        subtitle: loc.onboardingAlarmSubtitleShort,
        primaryLabel: loc.onboardingAllow,
        onPrimary: widget.onAllow,
        secondaryLabel: loc.notNow,
        onSecondary: widget.onNext,
        children: [
          OnboardingInfoCard(
            emoji: '⏰',
            title: loc.onboardingAlarmNeedsTitle,
            desc: loc.onboardingAlarmNeedsDesc,
          ),
        ],
      );
    }

    final first = widget.drafts.first;

    return OnboardingScaffold(
      progress: widget.progress,
      onBack: widget.onBack,
      title: loc.onboardingAlarmTitle,
      subtitle: loc.onboardingAlarmSubtitle,
      primaryLabel: loc.next,
      onPrimary: widget.onNext,
      children: [
        ExcludeSemantics(child: _AlarmPreview(draft: first)),
        const SizedBox(height: 16),
        for (final draft in widget.drafts)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OnboardingCard(
              child: Row(
                spacing: 12,
                children: [
                  OnboardingEmoji(draft.icon),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          draft.name(loc),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: cp.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          formatMinutesOfDay(context, draft.reminderMinutes),
                          style: TextStyle(color: cp.greyText, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    loc.onboardingAlarm,
                    style: TextStyle(color: cp.greyText, fontSize: 13),
                  ),
                  NewDefaultSwitch(
                    key: Key('alarm-${draft.key}'),
                    value: draft.alarm,
                    onChanged: (value) async {
                      await widget.onAlarmChanged(draft, value);
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _AlarmPreview extends StatelessWidget {
  const _AlarmPreview({required this.draft});

  final OnboardingDraft draft;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    Widget button(String label, Color color, Color textColor) => Expanded(
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: textColor,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );

    return OnboardingCard(
      filled: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        spacing: 4,
        children: [
          Text(draft.icon, style: const TextStyle(fontSize: 56)),
          Text(
            formatMinutesOfDay(context, draft.reminderMinutes),
            style: TextStyle(
              color: cp.text,
              fontSize: 40,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            draft.name(loc),
            style: TextStyle(color: cp.greyText, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Row(
            spacing: 8,
            children: [
              button(
                loc.notificationDismissAction,
                cp.secondaryButton,
                cp.text,
              ),
              button(loc.complete, cp.main, cp.bg),
            ],
          ),
        ],
      ),
    );
  }
}

/// "I don't know when to fit it in": the plan view.
class PlanAnswerStep extends StatelessWidget {
  const PlanAnswerStep({
    super.key,
    required this.progress,
    required this.drafts,
    required this.onUsePlan,
    required this.onKeepList,
    required this.onBack,
  });

  final double progress;
  final List<OnboardingDraft> drafts;
  final VoidCallback onUsePlan;
  final VoidCallback onKeepList;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final sorted = [...drafts]
      ..sort((a, b) => a.reminderMinutes.compareTo(b.reminderMinutes));

    return OnboardingScaffold(
      progress: progress,
      onBack: onBack,
      title: loc.onboardingPlanTitle,
      subtitle: loc.onboardingPlanSubtitle,
      primaryLabel: loc.onboardingUsePlan,
      onPrimary: onUsePlan,
      secondaryLabel: loc.onboardingKeepList,
      onSecondary: onKeepList,
      children: [
        OnboardingCard(
          filled: true,
          child: Column(
            spacing: 12,
            children: [
              for (final draft in sorted) ...[
                Row(
                  spacing: 8,
                  children: [
                    Text(
                      formatMinutesOfDay(context, draft.reminderMinutes),
                      style: TextStyle(color: cp.greyText, fontSize: 12),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder:
                            (_, constraints) => Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                for (
                                  var i = 0;
                                  i < constraints.maxWidth ~/ 8;
                                  i++
                                )
                                  Container(
                                    width: 4,
                                    height: 1,
                                    color: cp.lightGreyText,
                                  ),
                              ],
                            ),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cp.bg,
                    border: Border.all(color: cp.border),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    spacing: 12,
                    children: [
                      OnboardingEmoji(draft.icon, size: 36),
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
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// An example lighter day: today's goal can be smaller than usual.
class LighterDayExample extends StatefulWidget {
  const LighterDayExample({super.key});

  @override
  State<LighterDayExample> createState() => _LighterDayExampleState();
}

class _LighterDayExampleState extends State<LighterDayExample> {
  static const _usual = 30;
  int _today = 15;

  String _minutes(int minutes) => getDurationString(minutes * 60);

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    Widget amount(String label, int minutes, Color color) => Expanded(
      child: Column(
        children: [
          Text(label, style: TextStyle(color: cp.greyText, fontSize: 13)),
          Text(
            _minutes(minutes),
            style: TextStyle(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );

    // not filled: the goal pill inside is that grey already
    return OnboardingCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        spacing: 12,
        children: [
          const Text('💪', style: TextStyle(fontSize: 48)),
          Text(
            loc.lighterDayTitleZero,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: cp.text,
              fontSize: 22,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            loc.onboardingShorterStillCounts,
            textAlign: TextAlign.center,
            style: TextStyle(color: cp.greyText, fontSize: 14),
          ),
          Row(
            children: [
              amount(loc.lighterDayUsualGoal, _usual, cp.greyText),
              Icon(Icons.arrow_forward_rounded, color: cp.lightGreyText),
              amount(loc.lighterDayToday, _today, cp.main),
            ],
          ),
          LighterDayGoalSelector(
            labels: [_minutes(10), _minutes(15), _minutes(20)],
            values: const [10, 15, 20],
            selected: _today,
            onSelect: (value) => setState(() => _today = value),
          ),
          Text(
            loc.lighterDaysLeft(2),
            textAlign: TextAlign.center,
            style: TextStyle(color: cp.greyText, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// "The full goal feels too much".
class LighterAnswerStep extends StatelessWidget {
  const LighterAnswerStep({
    super.key,
    required this.progress,
    required this.onBack,
    required this.onNext,
  });

  final double progress;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return OnboardingScaffold(
      progress: progress,
      onBack: onBack,
      title: loc.onboardingLighterTitle,
      subtitle: loc.onboardingLighterSubtitle,
      primaryLabel: loc.next,
      onPrimary: onNext,
      children: const [LighterDayExample()],
    );
  }
}

/// "Hard to start again": the evening goal check-in.
class MissedAnswerStep extends StatelessWidget {
  const MissedAnswerStep({
    super.key,
    required this.progress,
    required this.notificationsOn,
    required this.checkInEnabled,
    required this.onCheckInChanged,
    required this.onBack,
    required this.onNext,
  });

  final double progress;
  final bool notificationsOn;
  final bool checkInEnabled;
  final ValueChanged<bool> onCheckInChanged;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final time = formatMinutesOfDay(
      context,
      LighterDayOffers.eveningHour * 60 + LighterDayOffers.eveningMinute,
    );

    return OnboardingScaffold(
      progress: progress,
      onBack: onBack,
      title: loc.onboardingMissedTitle,
      subtitle:
          notificationsOn
              ? loc.onboardingMissedSubtitle
              : loc.onboardingMissedSubtitleInApp,
      primaryLabel: loc.next,
      onPrimary: onNext,
      children: [
        if (!notificationsOn)
          const LighterDayExample()
        else ...[
          NotificationPreview(
            emoji: '💪',
            time: time,
            title: loc.goalCheckInNotifTitle(
              loc.premadeHabitWorkoutCombined,
              '0',
              getDurationString(30 * 60),
            ),
            body: loc.goalCheckInNotifBodyZero,
            action: loc.goalCheckInNotifChoose,
          ),
          const SizedBox(height: 12),
          OnboardingCard(
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        loc.goalCheckInSettingTitle,
                        style: TextStyle(
                          color: cp.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        loc.onboardingOnePerDay(time),
                        style: TextStyle(color: cp.greyText, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                NewDefaultSwitch(
                  key: const Key('checkInSwitch'),
                  value: checkInEnabled,
                  onChanged: onCheckInChanged,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
