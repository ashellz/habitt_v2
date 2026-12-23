import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/widgets/default/confetti_burst.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/main_page/habits/habit_widget/new_habit_widget.dart';
import 'package:habitt/widgets/onboarding/onboarding_scaffold.dart';
import 'package:provider/provider.dart';

/// The new habits, ready to be logged.
class FirstStep extends StatelessWidget {
  const FirstStep({
    super.key,
    required this.habits,
    required this.onBack,
    required this.onNotYet,
  });

  final List<Habit> habits;
  final VoidCallback onBack;
  final VoidCallback onNotYet;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    context.watch<HabitProvider>();

    return OnboardingScaffold(
      progress: 1,
      onBack: onBack,
      title: loc.onboardingFirstTitle,
      subtitle: loc.onboardingFirstSubtitle,
      secondaryLabel: loc.onboardingNotYet,
      onSecondary: onNotYet,
      children: [
        for (final habit in habits)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: NewHabitWidget(key: ValueKey(habit.id), habit: habit),
          ),
        Text(
          loc.onboardingFirstHint,
          textAlign: TextAlign.center,
          style: TextStyle(color: cp.greyText, fontSize: 13),
        ),
      ],
    );
  }
}

/// The first completion, celebrated.
class DoneStep extends StatefulWidget {
  const DoneStep({super.key, required this.habit, required this.onStart});

  final Habit habit;
  final VoidCallback onStart;

  @override
  State<DoneStep> createState() => _DoneStepState();
}

class _DoneStepState extends State<DoneStep> {
  final _iconKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _iconKey.currentContext?.findRenderObject() as RenderBox?;
      if (!mounted || box == null) return;
      final cp = context.read<ColorProvider>();
      // skipped by itself with reduced motion
      ConfettiBurst.show(
        context,
        origin: box.localToGlobal(box.size.center(Offset.zero)),
        colors: [cp.main, cp.orange300],
        direction: ConfettiDirection.top,
        maxDistance: 160,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final streak = math.max(1, widget.habit.streak);

    return Scaffold(
      backgroundColor: cp.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        SvgPicture.asset(
                          'assets/images/new-svg/streak.svg',
                          key: _iconKey,
                          width: 72,
                          height: 72,
                        ),
                        Text(
                          '$streak',
                          style: TextStyle(
                            color: cp.text,
                            fontSize: 40,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          loc.onboardingDoneTitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: cp.text,
                            fontSize: 28,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          loc.onboardingDoneDesc(
                            streak,
                            widget.habit.resolvedName(loc.localeName),
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: cp.greyText, fontSize: 16),
                        ),
                        const SizedBox(height: 12),
                        IgnorePointer(
                          child: NewHabitWidget(habit: widget.habit),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              NewDefaultButton.primary(
                width: double.infinity,
                label: loc.onboardingStart,
                onPressed: widget.onStart,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
