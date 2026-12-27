import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/default/choice_option.dart';
import 'package:habitt/widgets/onboarding/onboarding_scaffold.dart';
import 'package:provider/provider.dart';

/// What usually breaks a streak, each with its own answer screen.
enum StreakBreaker { forgetting, noPlan, lowEnergy, missedDay }

class QuestionStep extends StatelessWidget {
  const QuestionStep({
    super.key,
    required this.selected,
    required this.onToggle,
    required this.onBack,
    required this.onNext,
    required this.onNone,
  });

  final Set<StreakBreaker> selected;
  final ValueChanged<StreakBreaker> onToggle;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final VoidCallback onNone;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    // the streak icon brings its own colours
    final options = [
      (
        StreakBreaker.forgetting,
        'notifications',
        // not cp.orange, which is see-through in dark mode
        cp.orange300,
        loc.onboardingBreakForgetting,
        loc.onboardingBreakForgettingDesc,
      ),
      (
        StreakBreaker.noPlan,
        'calendar',
        const Color(0xFF3B8CF0),
        loc.onboardingBreakNoPlan,
        loc.onboardingBreakNoPlanDesc,
      ),
      (
        StreakBreaker.lowEnergy,
        'decrease',
        const Color(0xFF8B6CF0),
        loc.onboardingBreakLowEnergy,
        loc.onboardingBreakLowEnergyDesc,
      ),
      (
        StreakBreaker.missedDay,
        'streak',
        null,
        loc.onboardingBreakMissed,
        loc.onboardingBreakMissedDesc,
      ),
    ];

    return OnboardingScaffold(
      progress: 0.8,
      onBack: onBack,
      title: loc.onboardingBreakTitle,
      subtitle: loc.onboardingBreakSubtitle,
      primaryLabel: selected.isEmpty ? null : loc.next,
      onPrimary: onNext,
      secondaryLabel: loc.onboardingNoneOfThese,
      onSecondary: onNone,
      children: [
        for (final (value, icon, color, title, desc) in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ChoiceOption<bool>(
              icon: icon,
              tinted: color != null,
              iconColor: color,
              checkbox: true,
              title: title,
              desc: desc,
              value: true,
              groupValue: selected.contains(value),
              onSelect: (_) => onToggle(value),
            ),
          ),
      ],
    );
  }
}
