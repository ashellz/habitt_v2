import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/util/emoji_colors.dart';
import 'package:habitt/widgets/insights/insight_tones.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
  return max(x, y) / min(x, y);
}

void main() {
  test('every hue is as easy to read, in light and dark', () {
    for (final dark in [false, true]) {
      for (var hue = 0.0; hue < 360; hue += 15) {
        final tint = EmojiColors.fromHue(hue).end;
        final card = Color.alphaBlend(
          tint.withValues(alpha: dark ? .24 : .16),
          dark ? const Color(0xFF0C0C0C) : Colors.white,
        );
        final t = InsightTones.tinted(card: card, tint: tint, isDark: dark);
        final reason = 'hue $hue, dark: $dark';
        expect(_contrast(t.text, card), greaterThan(4.5), reason: reason);
        expect(_contrast(t.fill, card), greaterThan(1.4), reason: reason);
        // the button's label
        expect(
          _contrast(dark ? Colors.white : const Color(0xFF0C0C0C), t.button),
          greaterThan(4.5),
          reason: reason,
        );
      }
    }
  });
}
