import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/services/habit_notification_text_builder.dart';
import 'package:habitt/util/format_minutes_of_day.dart';
import 'package:habitt/util/onboarding_draft.dart';
import 'package:habitt/widgets/onboarding/notification_preview.dart';
import 'package:habitt/widgets/onboarding/onboarding_scaffold.dart';

/// Shows the reminders before asking for permission.
class RemindStep extends StatelessWidget {
  const RemindStep({
    super.key,
    required this.drafts,
    required this.onBack,
    required this.onRemind,
    required this.onSkip,
  });

  final List<OnboardingDraft> drafts;
  final VoidCallback onBack;
  final VoidCallback onRemind;
  final VoidCallback onSkip;

  static const _maxPreviews = 3;

  // the same wording the scheduled reminder gets
  String _body(OnboardingDraft draft, AppLocalizations loc) {
    final now = DateTime.now();
    final minutes = draft.reminderMinutes;
    return HabitNotificationTextBuilder.build(
      HabitNotificationContext(
        habit: draft.toHabit(loc),
        scheduledAt: DateTime(
          now.year,
          now.month,
          now.day,
          minutes ~/ 60,
          minutes % 60,
        ),
        appearsOnDay: (_, __) => true,
        localizations: loc,
      ),
    ).description;
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return OnboardingScaffold(
      progress: 0.6,
      onBack: onBack,
      title: loc.onboardingRemindTitle,
      subtitle: loc.onboardingRemindSubtitle,
      primaryLabel: loc.onboardingRemindMe,
      onPrimary: onRemind,
      secondaryLabel: loc.notNow,
      onSecondary: onSkip,
      children: [
        for (final draft in drafts.take(_maxPreviews))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: NotificationPreview(
              emoji: draft.icon,
              time: formatMinutesOfDay(context, draft.reminderMinutes),
              title: draft.name(loc),
              body: _body(draft, loc),
            ),
          ),
      ],
    );
  }
}

/// Permission was refused: say so and carry on.
class RemindDeniedStep extends StatelessWidget {
  const RemindDeniedStep({
    super.key,
    required this.onBack,
    required this.onNext,
    required this.onOpenSettings,
  });

  final VoidCallback onBack;
  final VoidCallback onNext;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return OnboardingScaffold(
      progress: 0.6,
      onBack: onBack,
      title: loc.onboardingDeniedTitle,
      subtitle: loc.onboardingDeniedSubtitle,
      primaryLabel: loc.next,
      onPrimary: onNext,
      secondaryLabel: loc.openSettings,
      onSecondary: onOpenSettings,
      children: [
        OnboardingInfoCard(
          emoji: '🔕',
          title: loc.onboardingDeniedCardTitle,
          desc: loc.onboardingDeniedCardDesc,
        ),
      ],
    );
  }
}
