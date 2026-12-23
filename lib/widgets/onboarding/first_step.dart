import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

class _DoneStepState extends State<DoneStep>
    with SingleTickerProviderStateMixin {
  final _iconKey = GlobalKey();
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..addListener(_onTick);
  bool _landed = false;

  // the flame pops in, the streak ticks up, the rest follows
  static const _flameLands = 0.4;

  late final _flame = _part(0.1, 0.5, Curves.easeOutBack);
  late final _glow = _part(0.3, 0.8, Curves.easeOut);
  late final _count = _part(0.3, 0.5, Curves.easeOut);
  late final _title = _part(0.45, 0.7);
  late final _desc = _part(0.55, 0.8);
  late final _card = _part(0.65, 0.9);
  late final _button = _part(0.75, 1);

  Animation<double> _part(
    double begin,
    double end, [
    Curve curve = Curves.easeOutCubic,
  ]) => CurvedAnimation(
    parent: _controller,
    curve: Interval(begin, end, curve: curve),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTick() {
    if (_landed || _controller.value < _flameLands) return;
    _landed = true;
    HapticFeedback.heavyImpact();
    final box = _iconKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final cp = context.read<ColorProvider>();
    // skipped by itself with reduced motion
    ConfettiBurst.show(
      context,
      origin: box.localToGlobal(box.size.center(Offset.zero)),
      colors: [cp.main, cp.orange300],
      direction: ConfettiDirection.top,
      maxDistance: 160,
    );
  }

  /// Fades in while rising into place.
  Widget _rise(Animation<double> animation, Widget child) => FadeTransition(
    opacity: animation,
    child: SlideTransition(
      position: Tween(
        begin: const Offset(0, 0.3),
        end: Offset.zero,
      ).animate(animation),
      child: child,
    ),
  );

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
                        _buildFlame(cp),
                        _buildCount(cp, streak),
                        _rise(
                          _title,
                          Text(
                            loc.onboardingDoneTitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: cp.text,
                              fontSize: 28,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        _rise(
                          _desc,
                          Text(
                            loc.onboardingDoneDesc(
                              streak,
                              widget.habit.resolvedName(loc.localeName),
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: cp.greyText, fontSize: 16),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _rise(
                          _card,
                          IgnorePointer(
                            child: NewHabitWidget(habit: widget.habit),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _rise(
                _button,
                NewDefaultButton.primary(
                  width: double.infinity,
                  label: loc.onboardingStart,
                  onPressed: widget.onStart,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The streak flame, with a ring of light spreading from it as it lands.
  Widget _buildFlame(ColorProvider cp) => SizedBox(
    width: 120,
    height: 96,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        AnimatedBuilder(
          animation: _glow,
          builder:
              (_, __) => Transform.scale(
                scale: 0.5 + _glow.value,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: cp.orange.withValues(
                      alpha: 0.25 * (1 - _glow.value) * (_landed ? 1 : 0),
                    ),
                  ),
                ),
              ),
        ),
        ScaleTransition(
          scale: _flame,
          child: SvgPicture.asset(
            'assets/images/new-svg/streak.svg',
            key: _iconKey,
            width: 88,
            height: 88,
          ),
        ),
      ],
    ),
  );

  /// Ticks from the day before up to [streak].
  Widget _buildCount(ColorProvider cp, int streak) {
    final style = TextStyle(
      color: cp.text,
      fontSize: 48,
      height: 1.2,
      fontWeight: FontWeight.w700,
    );

    return SizedBox(
      height: 58,
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _count,
          builder:
              (_, __) => Stack(
                alignment: Alignment.center,
                children: [
                  if (_count.value < 1)
                    FractionalTranslation(
                      translation: Offset(0, -_count.value),
                      child: Text('${streak - 1}', style: style),
                    ),
                  FractionalTranslation(
                    translation: Offset(0, 1 - _count.value),
                    child: Text('$streak', style: style),
                  ),
                ],
              ),
        ),
      ),
    );
  }
}
