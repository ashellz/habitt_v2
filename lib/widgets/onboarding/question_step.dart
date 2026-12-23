import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/widgets/default/choice_option.dart';
import 'package:habitt/widgets/onboarding/onboarding_scaffold.dart';

/// What usually breaks a streak, each with its own answer screen.
enum StreakBreaker { forgetting, noPlan, lowEnergy, missedDay }

class QuestionStep extends StatelessWidget {
  const QuestionStep({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.onBack,
    required this.onNext,
    required this.onNone,
  });

  final StreakBreaker? selected;
  final ValueChanged<StreakBreaker> onSelect;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final VoidCallback onNone;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final options = [
      (
        StreakBreaker.forgetting,
        'notifications',
        loc.onboardingBreakForgetting,
        loc.onboardingBreakForgettingDesc,
      ),
      (
        StreakBreaker.noPlan,
        'calendar',
        loc.onboardingBreakNoPlan,
        loc.onboardingBreakNoPlanDesc,
      ),
      (
        StreakBreaker.lowEnergy,
        'decrease',
        loc.onboardingBreakLowEnergy,
        loc.onboardingBreakLowEnergyDesc,
      ),
      (
        StreakBreaker.missedDay,
        'streak',
        loc.onboardingBreakMissed,
        loc.onboardingBreakMissedDesc,
      ),
    ];

    return OnboardingScaffold(
      progress: 0.8,
      onBack: onBack,
      title: loc.onboardingBreakTitle,
      subtitle: loc.onboardingBreakSubtitle,
      primaryLabel: loc.next,
      onPrimary: selected == null ? null : onNext,
      secondaryLabel: loc.onboardingNoneOfThese,
      onSecondary: onNone,
      children: [
        for (final (value, icon, title, desc) in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ChoiceOption<StreakBreaker?>(
              icon: icon,
              title: title,
              desc: desc,
              value: value,
              groupValue: selected,
              onSelect: (v) {
                if (v != null) onSelect(v);
              },
            ),
          ),
      ],
    );
  }
}
