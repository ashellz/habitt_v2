import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:habitt/util/emoji_colors.dart';
import 'package:habitt/widgets/habitt_sync/bloom_route.dart';

/// One of the two lights behind the story, on a screen of 375 x 812.
class StoryLight {
  const StoryLight(this.center, this.rx, this.ry, this.color);

  final Offset center;
  final double rx;
  final double ry;
  final Color color;

  static StoryLight lerp(StoryLight a, StoryLight b, double t) => StoryLight(
    Offset.lerp(a.center, b.center, t)!,
    lerpDouble(a.rx, b.rx, t)!,
    lerpDouble(a.ry, b.ry, t)!,
    Color.lerp(a.color, b.color, t)!,
  );
}

/// The glow of the login page, which moves and changes its colours from scene
/// to scene.
class StoryGlow {
  const StoryGlow(this.first, this.second);

  final StoryLight first;
  final StoryLight second;

  static Color _blue(bool dark) =>
      dark ? const Color(0xFF1F5FA8) : const Color(0xFF94BCEB);
  static Color _green(bool dark) =>
      dark ? const Color(0xFF0B7F58) : const Color(0xFF7CE4BB);

  /// Where the login page has it.
  factory StoryGlow.home(bool dark) => StoryGlow(
    StoryLight(const Offset(-10, 300), 190, 240, _blue(dark)),
    StoryLight(const Offset(300, 395), 210, 320, _green(dark)),
  );

  factory StoryGlow.completed(bool dark) => StoryGlow(
    StoryLight(const Offset(-20, 60), 210, 250, _green(dark)),
    StoryLight(const Offset(310, 690), 230, 270, _blue(dark)),
  );

  /// Blue only, so that the accent of the done days stands out.
  factory StoryGlow.days(bool dark) => StoryGlow(
    StoryLight(const Offset(330, 20), 220, 210, _blue(dark)),
    StoryLight(const Offset(10, 800), 240, 200, _blue(dark)),
  );

  factory StoryGlow.most(bool dark) => StoryGlow(
    StoryLight(const Offset(0, 640), 210, 260, _blue(dark)),
    StoryLight(const Offset(360, 60), 220, 260, _green(dark)),
  );

  /// Orange means a streak.
  factory StoryGlow.streak(bool dark) => StoryGlow(
    StoryLight(
      const Offset(190, 210),
      230,
      260,
      dark ? const Color(0xFFA5481A) : const Color(0xFFFFC79A),
    ),
    StoryLight(
      const Offset(290, 720),
      220,
      250,
      dark ? const Color(0xFF7D271B) : const Color(0xFFFFB5A4),
    ),
  );

  /// Warm yellow, apart from the red of the streak before it.
  factory StoryGlow.perfect(bool dark) => StoryGlow(
    StoryLight(
      const Offset(60, 110),
      210,
      240,
      dark ? const Color(0xFF8A5A12) : const Color(0xFFFFE3A8),
    ),
    StoryLight(
      const Offset(300, 690),
      230,
      270,
      dark ? const Color(0xFF6B4A17) : const Color(0xFFFFD08A),
    ),
  );

  /// The question without Plus. Never the habit's colours, they would tell.
  factory StoryGlow.locked(bool dark) => StoryGlow(
    StoryLight(
      const Offset(150, 290),
      230,
      270,
      dark ? const Color(0xFF14538F) : const Color(0xFF8CC4F5),
    ),
    StoryLight(
      const Offset(270, 610),
      230,
      270,
      dark ? const Color(0xFF2F3FA0) : const Color(0xFFB3BEFB),
    ),
  );

  factory StoryGlow.waiting(bool dark) => StoryGlow(
    StoryLight(const Offset(0, 80), 210, 250, _blue(dark)),
    StoryLight(const Offset(330, 700), 230, 270, _green(dark)),
  );

  /// The colours of the habit's emoji, or the usual ones for a grey one.
  factory StoryGlow.habit(bool dark, EmojiColors? colors) {
    Color soft(Color c) =>
        dark
            ? Color.lerp(c, Colors.black, .3)!
            : Color.lerp(c, Colors.white, .5)!;
    return StoryGlow(
      StoryLight(
        const Offset(150, 300),
        230,
        280,
        colors == null ? _blue(dark) : soft(colors.middle),
      ),
      StoryLight(
        const Offset(270, 600),
        230,
        270,
        colors == null ? _green(dark) : soft(colors.end),
      ),
    );
  }

  static StoryGlow lerp(StoryGlow a, StoryGlow b, double t) => StoryGlow(
    StoryLight.lerp(a.first, b.first, t),
    StoryLight.lerp(a.second, b.second, t),
  );
}

/// Blooms in with the route ([Bloom]), then moves from [from] to [to].
class StoryGlowPainter extends CustomPainter {
  StoryGlowPainter({
    required this.background,
    required this.intro,
    required this.shift,
    required this.from,
    required this.to,
  }) : super(repaint: Listenable.merge([intro, shift]));

  final Color background;
  final ValueListenable<double> intro;
  final Animation<double> shift;
  final StoryGlow from;
  final StoryGlow to;

  @override
  void paint(Canvas canvas, Size size) {
    final t = intro.value;
    final scale = Bloom.glowScale(t);
    final opacity = Bloom.glowOpacity(t);
    final glow = StoryGlow.lerp(
      from,
      to,
      Curves.easeInOutCubic.transform(shift.value),
    );
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(
        Offset.zero & size,
        Paint()..color = background.withValues(alpha: Bloom.background(t)),
      )
      ..scale(size.width / 375, size.height / 812);
    for (final (light, angle) in [(glow.first, 30.0), (glow.second, 34.0)]) {
      canvas
        ..save()
        ..translate(light.center.dx, light.center.dy)
        ..rotate(angle * math.pi / 180)
        ..drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: light.rx * 2 * scale,
            height: light.ry * 2 * scale,
          ),
          Paint()
            ..color = light.color.withValues(alpha: opacity)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 112.9),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(StoryGlowPainter old) =>
      old.background != background ||
      old.intro != intro ||
      old.from != from ||
      old.to != to;
}
