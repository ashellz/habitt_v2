import 'package:flutter/material.dart';

/// A year in very large digits, one up and one down.
class YearDigits extends StatelessWidget {
  const YearDigits({
    super.key,
    required this.year,
    required this.size,
    required this.color,
    required this.animation,
    required this.progress,
    this.drop = 260,
  });

  final int year;
  final double size;
  final Color color;
  final Animation<double> animation;

  /// How far the digit at an index has come in, 0 to 1 and a little over.
  final double Function(int index) progress;

  /// Where the digits come from: the upper ones from above, the lower ones
  /// from below.
  final double drop;

  /// How far each digit is from the middle.
  double get _step => size * .16;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$year',
    excludeSemantics: true,
    child: Padding(
      padding: EdgeInsets.symmetric(vertical: _step),
      // in case a wider font stands in
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, digit) in '$year'.characters.indexed)
              AnimatedBuilder(
                animation: animation,
                builder: (_, child) {
                  final side = i.isEven ? -1 : 1;
                  final v = progress(i);
                  return Opacity(
                    opacity: (v * 1.6).clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, side * (_step + drop * (1 - v))),
                      child: child,
                    ),
                  );
                },
                child: yearDigit(digit, size, color),
              ),
          ],
        ),
      ),
    ),
  );
}

Widget yearDigit(String digit, double size, Color color) => Text(
  digit,
  textScaler: TextScaler.noScaling,
  style: TextStyle(
    color: color,
    fontSize: size,
    height: 1,
    letterSpacing: -size * .034,
    fontWeight: FontWeight.w700,
  ),
);
