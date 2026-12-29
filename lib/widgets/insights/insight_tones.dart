import 'dart:math';

import 'package:flutter/material.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

/// The quiet colours on a card: grey on a plain one, on a coloured one a soft
/// shade of its own colour, since grey looks dirty there.
class InsightTones {
  const InsightTones._({
    required this.text,
    required this.fill,
    required this.line,
    required this.button,
  });

  factory InsightTones.neutral(ColorProvider cp) => InsightTones._(
    text: insightGrey(cp),
    fill: cp.disabled,
    line: cp.disabled.withValues(alpha: .6),
    button: cp.secondaryButton,
  );

  /// For a [card] in a light shade of [tint]. Every tone has a fixed contrast
  /// with the card, so all hues are equally easy to read.
  factory InsightTones.tinted({
    required Color card,
    required Color tint,
    required bool isDark,
  }) {
    Color tone(double saturation, double contrast) =>
        _tone(card, tint, saturation, contrast, lighter: isDark);
    return InsightTones._(
      text: tone(isDark ? .28 : .2, isDark ? 6 : 5),
      // close to grey: on a green card it must not pass for a done day
      fill: tone(.16, isDark ? 1.75 : 1.45),
      line: tone(.28, isDark ? 1.3 : 1.18),
      button: tone(.32, isDark ? 1.5 : 1.25),
    );
  }

  /// Second to the text colour.
  final Color text;

  /// Missed days and the outline of those to come.
  final Color fill;

  /// Dividers and the empty part of a bar.
  final Color line;

  /// A secondary button.
  final Color button;

  static InsightTones of(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    return InsightSurface.toneOf(context) ?? InsightTones.neutral(cp);
  }

  static Color _tone(
    Color card,
    Color tint,
    double saturation,
    double contrast, {
    required bool lighter,
  }) {
    final hsl = HSLColor.fromColor(tint);
    final s = min(saturation, hsl.saturation);
    final from = card.computeLuminance() + .05;
    final target = (lighter ? from * contrast : from / contrast) - .05;
    var low = 0.0, high = 1.0;
    for (var i = 0; i < 16; i++) {
      final mid = (low + high) / 2;
      final c = HSLColor.fromAHSL(1, hsl.hue, s, mid).toColor();
      c.computeLuminance() > target ? high = mid : low = mid;
    }
    return HSLColor.fromAHSL(1, hsl.hue, s, lighter ? high : low).toColor();
  }
}

/// The colour of the filled card around, null on the page or an outlined card.
/// Circles, rings and lines on it pick theirs from this.
class InsightSurface extends InheritedWidget {
  const InsightSurface({
    super.key,
    required this.color,
    this.tones,
    required super.child,
  });

  final Color color;

  /// Only on a coloured card.
  final InsightTones? tones;

  static InsightSurface? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<InsightSurface>();

  static Color? of(BuildContext context) => _of(context)?.color;

  static InsightTones? toneOf(BuildContext context) => _of(context)?.tones;

  @override
  bool updateShouldNotify(InsightSurface old) =>
      color != old.color || tones?.text != old.tones?.text;
}
