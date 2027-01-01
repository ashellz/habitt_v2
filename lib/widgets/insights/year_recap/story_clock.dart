import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habitt/widgets/insights/year_recap/story_sounds.dart';

/// How far a scene of the yearly story has played, in seconds.
class StoryClock {
  const StoryClock(this.animation, this.seconds);

  final Animation<double> animation;
  final double seconds;

  double get now => animation.value * seconds;

  /// 0 to 1 over [length] seconds from [start] on.
  double part(double start, double length, [Curve curve = Curves.linear]) =>
      curve.transform(((now - start) / length).clamp(0.0, 1.0));
}

enum StoryTap { tick, light, medium, heavy }

/// A vibration [at] seconds into a scene, with its sound when that is on.
class StoryCue {
  const StoryCue(this.at, this.tap, [this.sound]);

  final double at;
  final StoryTap tap;
  final StorySound? sound;

  void play() => switch (tap) {
    StoryTap.tick => HapticFeedback.selectionClick(),
    StoryTap.light => HapticFeedback.lightImpact(),
    StoryTap.medium => HapticFeedback.mediumImpact(),
    StoryTap.heavy => HapticFeedback.heavyImpact(),
  };
}

/// Something that runs fast and slows down until it stops: [count] steps, used
/// for numbers counting up and the emojis before the habit of the year.
class StorySlowdown {
  const StorySlowdown({
    required this.start,
    required this.length,
    required this.count,
  });

  final double start;
  final double length;
  final int count;

  double get end => start + length;

  int step(StoryClock clock) =>
      (count * clock.part(start, length, Curves.easeOutQuad)).floor();

  /// A tick for every step, the last one left out for a stronger one.
  List<StoryCue> ticks(StorySound sound) => [
    for (var k = 1; k < count; k++)
      StoryCue(
        start + length * (1 - math.sqrt(1 - k / count)),
        StoryTap.tick,
        sound,
      ),
  ];
}
