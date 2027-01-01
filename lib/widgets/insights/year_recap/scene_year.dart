import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/insights/year_recap/story_clock.dart';
import 'package:habitt/widgets/insights/year_recap/story_parts.dart';
import 'package:habitt/widgets/insights/year_recap/story_sounds.dart';
import 'package:habitt/widgets/insights/year_recap/year_digits.dart';
import 'package:provider/provider.dart';

/// First and last scene: the year, one digit up and one down, with the habits
/// around it.
class YearScene extends StatelessWidget {
  const YearScene({
    super.key,
    required this.clock,
    required this.year,
    required this.emojis,
    this.closing = false,
  });

  final StoryClock clock;
  final int year;
  final List<String> emojis;
  final bool closing;

  // the first one waits for the glow
  double get _digitsAt => closing ? .2 : 1.0;
  double get _emojisAt => closing ? .7 : 1.75;

  static const double _digitGap = .14;

  // left, top and size of each habit
  static const _spots = [
    (22.0, 30.0, 74.0),
    (282.0, 44.0, 82.0),
    (34.0, 478.0, 66.0),
    (164.0, 506.0, 72.0),
    (296.0, 470.0, 62.0),
    (150.0, 8.0, 58.0),
    (30.0, 136.0, 50.0),
    (322.0, 150.0, 48.0),
  ];

  /// The glow swells, every digit lands, every habit pops up.
  static List<StoryCue> cues(int emojis) => [
    const StoryCue(.05, StoryTap.light, StorySound.whoosh),
    const StoryCue(.35, StoryTap.light),
    const StoryCue(.65, StoryTap.medium),
    const StoryCue(.95, StoryTap.heavy),
    for (var i = 0; i < 4; i++)
      StoryCue(1.0 + i * _digitGap + .3, StoryTap.medium, StorySound.thud),
    for (var i = 0; i < math.min(emojis, _spots.length); i++)
      StoryCue(1.85 + i * .09, StoryTap.tick, StorySound.pop),
  ];

  static const closingCues = [
    StoryCue(.4, StoryTap.light, StorySound.thud),
    StoryCue(.54, StoryTap.light, StorySound.thud),
    StoryCue(.68, StoryTap.light, StorySound.thud),
    StoryCue(.82, StoryTap.medium, StorySound.thud),
  ];

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return Stack(
      children: [
        for (final (i, emoji) in emojis.take(_spots.length).indexed)
          Positioned(
            left: _spots[i].$1,
            top: _spots[i].$2,
            child: _Floating(
              clock: clock,
              phase: i * 1.3,
              child: StoryPop(
                clock: clock,
                at: _emojisAt + i * .09,
                child: StoryEmoji(emoji, size: _spots[i].$3),
              ),
            ),
          ),
        Positioned.fill(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 16,
              children: [
                if (closing)
                  StoryRise(
                    clock: clock,
                    child: StoryLine(
                      loc.recapStoryEnd,
                      align: TextAlign.center,
                    ),
                  ),
                YearDigits(
                  year: year,
                  size: 148,
                  color: cp.text,
                  animation: clock.animation,
                  progress:
                      (i) => clock.part(
                        _digitsAt + i * _digitGap,
                        .75,
                        Curves.easeOutBack,
                      ),
                ),
                StoryRise(
                  clock: clock,
                  at: closing ? .9 : 2.5,
                  child: StoryLine(
                    closing ? loc.recapStoryEndText : loc.recapStoryStart,
                    quiet: closing,
                    align: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Drifts up and down a little while the scene plays.
class _Floating extends StatelessWidget {
  const _Floating({
    required this.clock,
    required this.phase,
    required this.child,
  });

  final StoryClock clock;
  final double phase;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock.animation,
    child: child,
    builder:
        (_, child) => Transform.translate(
          offset: Offset(0, 6 * math.sin(clock.now * 1.5 + phase)),
          child: child,
        ),
  );
}
