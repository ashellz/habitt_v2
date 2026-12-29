import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/default/blur_fade.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_tones.dart';
import 'package:provider/provider.dart';

/// One emoji, or several taking turns. Stays on the first with reduced motion.
class ShufflingEmoji extends StatefulWidget {
  const ShufflingEmoji(
    this.emojis, {
    super.key,
    required this.size,
    this.delay = Duration.zero,
  });

  final List<String> emojis;
  final double size;

  /// Added before the first change, so two next to each other take turns.
  final Duration delay;

  static const Duration interval = Duration(seconds: 3);

  @override
  State<ShufflingEmoji> createState() => _ShufflingEmojiState();
}

class _ShufflingEmojiState extends State<ShufflingEmoji> {
  Timer? _timer;
  int _index = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _schedule();
  }

  @override
  void didUpdateWidget(ShufflingEmoji old) {
    super.didUpdateWidget(old);
    if (old.emojis.length != widget.emojis.length) _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    if (widget.emojis.length < 2 ||
        MediaQuery.disableAnimationsOf(context) ||
        // covered by another page
        !TickerMode.of(context)) {
      return;
    }
    void next() => setState(() => _index++);
    _timer = Timer(ShufflingEmoji.interval + widget.delay, () {
      next();
      _timer = Timer.periodic(ShufflingEmoji.interval, (_) => next());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.emojis.isEmpty) return SizedBox.square(dimension: widget.size);
    final emoji = widget.emojis[_index % widget.emojis.length];
    return ExcludeSemantics(
      child: AnimatedSwitcher(
        duration:
            MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 400),
        transitionBuilder: BlurFade.transition,
        child: TextIcon(emoji, key: ValueKey(emoji), size: widget.size),
      ),
    );
  }
}

/// A habit's circle in which several emojis can take turns.
class ShufflingCircle extends StatelessWidget {
  const ShufflingCircle(
    this.emojis, {
    super.key,
    this.size = 42,
    this.color,
    this.delay = Duration.zero,
  });

  final List<String> emojis;
  final double size;
  final Color? color;
  final Duration delay;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color:
          color ??
          (InsightSurface.of(context) == null
              ? context.watch<ColorProvider>().habitIconBg
              : context.watch<ColorProvider>().bg),
      shape: BoxShape.circle,
    ),
    child: ShufflingEmoji(emojis, size: size * .56, delay: delay),
  );
}

/// Two overlapping habits joined by a link. A side with several emojis shuffles
/// through them, for when the pair isn't known or mustn't be given away.
class LinkedHabits extends StatelessWidget {
  const LinkedHabits({
    super.key,
    required this.left,
    required this.right,
    this.size = 40,
    this.color,
    this.ringColor,
  });

  final List<String> left;
  final List<String> right;
  final double size;

  /// Of the circles.
  final Color? color;

  /// What is behind them, cuts the link out. Transparent for no ring.
  final Color? ringColor;

  double get width => size * 1.94;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final badge = size * .4;

    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              left: 0,
              child: ShufflingCircle(left, size: size, color: color),
            ),
            Positioned(
              right: 0,
              child: ShufflingCircle(
                right,
                size: size,
                color: color,
                delay: ShufflingEmoji.interval ~/ 2,
              ),
            ),
            Container(
              width: badge + 5,
              height: badge + 5,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: ringColor ?? InsightSurface.of(context) ?? cp.bg,
                shape: BoxShape.circle,
              ),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: cp.main,
                  shape: BoxShape.circle,
                ),
                child: SvgPicture.asset(
                  insightIcon('link'),
                  width: badge * .7,
                  height: badge * .7,
                  colorFilter: ColorFilter.mode(
                    cp.main.computeLuminance() > .18
                        ? const Color(0xFF0C0C0C)
                        : Colors.white,
                    BlendMode.srcIn,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
