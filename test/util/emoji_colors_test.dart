import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/util/emoji_colors.dart';

Uint8List _pixels(Map<Color, int> colors) => Uint8List.fromList([
  for (final MapEntry(key: c, value: n) in colors.entries)
    for (var i = 0; i < n; i++) ...[
      (c.r * 255).round(),
      (c.g * 255).round(),
      (c.b * 255).round(),
      (c.a * 255).round(),
    ],
]);

double _hue(Color c) => HSLColor.fromColor(c).hue;

void main() {
  test('white text is readable on every hue', () {
    for (var hue = 0.0; hue < 360; hue += 5) {
      for (final shift in [null, -60.0, -30.0, 30.0, 60.0]) {
        final c = EmojiColors.fromHue(hue, shift);
        final why = 'hue $hue, shift $shift';
        double contrast(Color c) => EmojiColors.whiteContrast(c);
        expect(contrast(c.start), greaterThan(4.5), reason: why);
        expect(contrast(c.middle), greaterThan(4.5), reason: why);
        expect(contrast(c.ink), greaterThan(4.5), reason: why);
      }
    }
  });

  test('takes the strongest colour, not the outline or the background', () {
    final c = EmojiColors.fromPixels(
      _pixels({
        const Color(0x00FFFFFF): 500,
        const Color(0xFFFFFFFF): 200,
        const Color(0xFF111111): 100,
        const Color(0xFF29B6F6): 300,
        const Color(0xFFFF5252): 20,
      }),
    );
    expect(_hue(c!.start), closeTo(200, 12));
  });

  test('a grey emoji has no colours', () {
    expect(
      EmojiColors.fromPixels(
        _pixels({const Color(0xFF222222): 300, const Color(0xFFEEEEEE): 300}),
      ),
      isNull,
    );
    expect(EmojiColors.fromPixels(Uint8List(400)), isNull);
  });

  testWidgets('reads an emoji once', (tester) async {
    await tester.runAsync(() => EmojiColors.read('x'));
    expect(EmojiColors.isRead('x'), isTrue);
  });
}
