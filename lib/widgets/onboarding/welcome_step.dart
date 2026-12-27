import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/premade_habit_type.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/util/amount_label_preset.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/main_page/habits/habit_widget/new_habit_widget.dart';
import 'package:provider/provider.dart';

/// Demo cards to try on the accent background, over a white sheet with the
/// promise. Nothing done to them is saved.
class WelcomeStep extends StatefulWidget {
  const WelcomeStep({super.key, required this.onStart});

  final VoidCallback onStart;

  @override
  State<WelcomeStep> createState() => _WelcomeStepState();
}

class _WelcomeStepState extends State<WelcomeStep> {
  List<Habit>? _habits;

  List<Habit> _demoHabits(AppLocalizations loc) => [
    Habit(
      id: -101,
      name: PremadeHabitType.read.localizedName(loc),
      iconPath: '📖',
      categoryId: 1,
      amount: 5,
      amountCompleted: 5,
      amountLabel: AmountLabelPreset.pages.plural,
      trackingType: HabitTrackingType.amount,
      completed: true,
      // a completed card counts today on top
      streak: 11,
    ),
    Habit(
      id: -102,
      name: PremadeHabitType.drinkWater.localizedName(loc),
      iconPath: '💧',
      categoryId: 1,
      amount: 10,
      amountCompleted: 6,
      amountLabel: AmountLabelPreset.dl.plural,
      trackingType: HabitTrackingType.amount,
      streak: 4,
    ),
    Habit(
      id: -103,
      name: PremadeHabitType.workoutCombined.localizedName(loc),
      iconPath: '💪',
      categoryId: 1,
      duration: 30 * 60,
      trackingType: HabitTrackingType.duration,
      streak: 2,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final habits = _habits ??= _demoHabits(loc);

    return Scaffold(
      backgroundColor: cp.main,
      body: Column(
        children: [
          // they shrink on short screens
          Expanded(
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: MediaQuery.sizeOf(context).width - 32,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 12,
                      children: [
                        for (final habit in habits)
                          // the completed tint is see-through, on the
                          // accent it needs the app background behind it
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: cp.bg,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: NewHabitWidget(
                              habit: habit,
                              isDemo: true,
                              onDemoChanged: () => setState(() {}),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              20,
              24,
              20,
              MediaQuery.paddingOf(context).bottom + 20,
            ),
            decoration: BoxDecoration(
              color: cp.bg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(32),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loc.onboardingWelcomeTitle,
                  style: TextStyle(
                    color: cp.text,
                    fontSize: 32,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  loc.onboardingWelcomeSubtitle,
                  style: TextStyle(color: cp.greyText, fontSize: 16),
                ),
                const SizedBox(height: 20),
                NewDefaultButton.primary(
                  width: double.infinity,
                  label: loc.getStarted,
                  onPressed: widget.onStart,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
