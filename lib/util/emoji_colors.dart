import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Card colours made from an emoji's own colours, dark enough for white text.
class EmojiColors {
  EmojiColors._(this.start, this.middle, this.end, this.ink);

  /// White text may stand on [start] to [middle], [end] is for the emoji.
  final Color start;
  final Color middle;
  final Color end;

  /// For text on white.
  final Color ink;

  static const _size = 48;
  static final _cache = <String, EmojiColors?>{};

  /// The colours if they were read before, null for a grey emoji as well.
  static EmojiColors? cached(String emoji) => _cache[emoji];

  static bool isRead(String emoji) => _cache.containsKey(emoji);

  /// Draws the emoji once and reads its colours. [style] picks the font.
  static Future<EmojiColors?> read(String emoji, {TextStyle? style}) async {
    if (_cache.containsKey(emoji)) return _cache[emoji];
    final painter = TextPainter(
      text: TextSpan(
        text: emoji,
        style: (style ?? const TextStyle()).copyWith(fontSize: _size * .8),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final recorder = ui.PictureRecorder();
    painter.paint(
      Canvas(recorder),
      Offset((_size - painter.width) / 2, (_size - painter.height) / 2),
    );
    painter.dispose();
    final picture = recorder.endRecording();
    final image = await picture.toImage(_size, _size);
    picture.dispose();
    final data = await image.toByteData();
    image.dispose();
    if (data == null) return null;
    return _cache[emoji] = fromPixels(data.buffer.asUint8List());
  }

  /// The strongest hue of RGBA [pixels] and one next to it, or null when
  /// nearly everything is black, white or grey.
  static EmojiColors? fromPixels(Uint8List pixels) {
    const buckets = 36;
    final weights = List.filled(buckets, 0.0);
    var opaque = 0, colourful = 0;
    for (var i = 0; i + 3 < pixels.length; i += 4) {
      if (pixels[i + 3] < 128) continue;
      opaque++;
      final hsv = HSVColor.fromColor(
        Color.fromARGB(255, pixels[i], pixels[i + 1], pixels[i + 2]),
      );
      if (hsv.saturation < .25 || hsv.value < .2) continue;
      colourful++;
      weights[(hsv.hue / 360 * buckets).floor() % buckets] +=
          hsv.saturation * hsv.value;
    }
    if (opaque == 0 || colourful < opaque * .12) return null;

    double around(int i) =>
        weights[(i - 1) % buckets] / 2 +
        weights[i % buckets] +
        weights[(i + 1) % buckets] / 2;
    double hueOf(int i) => (i + .5) * 360 / buckets;
    var first = 0;
    for (var i = 1; i < buckets; i++) {
      if (around(i) > around(first)) first = i;
    }
    final hue = hueOf(first);

    // a second colour of the emoji when it has one, at most 60 degrees away:
    // opposite hues turn grey where they meet
    double? shift;
    var best = around(first) * .2;
    for (var i = 0; i < buckets; i++) {
      final away = (hueOf(i) - hue + 540) % 360 - 180;
      if (away.abs() >= 30 && around(i) > best) {
        best = around(i);
        shift = away.clamp(-60.0, 60.0);
      }
    }
    return EmojiColors.fromHue(hue, shift);
  }

  factory EmojiColors.fromHue(double hue, [double? shift]) {
    // dark yellow and orange are brown: those go from red orange to gold
    if (hue >= 15 && hue < 75) {
      return EmojiColors._(
        _on(12, 5.8),
        _on(18, 5.2),
        _on(40, 2.1),
        _on(14, 8),
      );
    }
    // green to orange is muddy too
    final muddy = hue >= 75 && hue < 150 && (shift ?? 0) < 0;
    final second = hue + (muddy ? 28 : shift ?? 28);
    return EmojiColors._(
      _on(hue, 6.2),
      _on(_notBrown((hue + second) / 2), 5.2),
      _on(second, 3),
      _on(hue, 8),
    );
  }

  static double _notBrown(double hue) {
    final h = hue % 360;
    return h > 20 && h < 75 ? 20 : h;
  }

  /// The colour of [hue] on which white has this [contrast].
  static Color _on(double hue, double contrast) {
    final target = 1.05 / contrast - .05;
    var low = 0.0, high = 1.0;
    for (var i = 0; i < 16; i++) {
      final mid = (low + high) / 2;
      final c = HSLColor.fromAHSL(1, hue % 360, .9, mid).toColor();
      c.computeLuminance() > target ? high = mid : low = mid;
    }
    return HSLColor.fromAHSL(1, hue % 360, .9, low).toColor();
  }

  @override
  String toString() => 'EmojiColors($start, $middle, $end)';

  /// White on [color], as WCAG counts it.
  static double whiteContrast(Color color) =>
      1.05 / (max(0, color.computeLuminance()) + .05);
}
