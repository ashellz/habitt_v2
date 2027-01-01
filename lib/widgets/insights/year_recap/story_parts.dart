import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:habitt/widgets/insights/year_recap/story_clock.dart';
import 'package:provider/provider.dart';

/// Every scene is drawn on a canvas of this size and scaled to the screen.
const Size kStoryCanvas = Size(390, 584);

/// The second text colour: grey gets lost on the glow.
Color storyGrey(ColorProvider cp) => cp.text.withValues(alpha: .72);

/// What an emoji stands on.
Color storyCircle(ColorProvider cp) =>
    Colors.white.withValues(alpha: cp.isDark ? .13 : .72);

/// A centred scene, drawn smaller when its words need more room than there is.
class StoryFit extends StatelessWidget {
  const StoryFit({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(width: kStoryCanvas.width, child: child),
    ),
  );
}

/// Rises in with a small hop, [at] seconds into the scene.
class StoryRise extends StatelessWidget {
  const StoryRise({
    super.key,
    required this.clock,
    this.at = 0,
    this.from = 24,
    this.length = .6,
    required this.child,
  });

  final StoryClock clock;
  final double at;

  /// How far below its place it starts, negative for above.
  final double from;
  final double length;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock.animation,
    child: child,
    builder:
        (_, child) => Opacity(
          opacity: clock.part(at, length * .6, Curves.easeOut),
          child: Transform.translate(
            offset: Offset(
              0,
              from * (1 - clock.part(at, length, Curves.easeOutBack)),
            ),
            child: child,
          ),
        ),
  );
}

/// Pops up from nothing.
class StoryPop extends StatelessWidget {
  const StoryPop({
    super.key,
    required this.clock,
    this.at = 0,
    required this.child,
  });

  final StoryClock clock;
  final double at;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock.animation,
    child: child,
    builder: (_, child) {
      final v = clock.part(at, .55, Curves.easeOutBack);
      return Transform.rotate(
        angle: -.5 * (1 - v),
        child: Transform.scale(scale: v, child: child),
      );
    },
  );
}

class StoryEmoji extends StatelessWidget {
  const StoryEmoji(this.emoji, {super.key, required this.size});

  final String emoji;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: storyCircle(context.watch<ColorProvider>()),
        shape: BoxShape.circle,
      ),
      child: TextIcon(emoji, size: size * .54),
    ),
  );
}

/// A line above or below the big number of a scene.
class StoryLine extends StatelessWidget {
  const StoryLine(this.text, {super.key, this.quiet = false, this.align});

  final String text;
  final bool quiet;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    return Text(
      text,
      textAlign: align,
      style: TextStyle(
        color: quiet ? storyGrey(cp) : cp.text,
        fontSize: quiet ? 16 : 22,
        height: 1.3,
        fontWeight: quiet ? FontWeight.w400 : FontWeight.w500,
      ),
    );
  }
}

/// The number a scene is about, as large as fits.
class StoryNumber extends StatelessWidget {
  const StoryNumber(
    this.text, {
    super.key,
    this.size = 112,
    this.alignment = Alignment.centerLeft,
  });

  final String text;
  final double size;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: size * 1.1,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(
        text,
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: context.watch<ColorProvider>().text,
          fontSize: size,
          height: 1.1,
          letterSpacing: -size * .03,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ),
  );
}

/// Small shapes around a circle that pop up [at] seconds into the scene, then
/// turn clockwise, very slowly and for as long as it shows.
class StoryRing extends StatefulWidget {
  const StoryRing({
    super.key,
    required this.clock,
    required this.at,
    required this.radius,
    required this.child,
  });

  final StoryClock clock;
  final double at;

  /// From the centre of [child] to the shapes.
  final double radius;
  final Widget child;

  @override
  State<StoryRing> createState() => _StoryRingState();
}

class _StoryRingState extends State<StoryRing>
    with SingleTickerProviderStateMixin {
  static const int _count = 14;
  static const _colors = [
    Color(0xFF3F7BEF),
    Color(0xFF8CA4FF),
    Color(0xFF02D382),
    Color(0xFFFFB764),
  ];

  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 40),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.stop();
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    clipBehavior: Clip.none,
    children: [
      RotationTransition(
        turns: _turn,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (var i = 0; i < _count; i++)
              Transform.rotate(
                angle: i * 2 * math.pi / _count,
                child: Transform.translate(
                  offset: Offset(0, -widget.radius),
                  child: StoryPop(
                    clock: widget.clock,
                    at: widget.at,
                    child: Container(
                      width: i % 3 == 0 ? 5 : 12,
                      height: 12,
                      decoration: ShapeDecoration(
                        color: _colors[i % _colors.length],
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      widget.child,
    ],
  );
}
