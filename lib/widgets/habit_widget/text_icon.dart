import 'package:flutter/material.dart';

class TextIcon extends StatelessWidget {
  const TextIcon(this.text, {super.key, this.size = 24, this.color});

  final String text;
  final double size;
  final Color? color;

  /// The emoji drawn for [text], habits from old versions have an asset path.
  static String shown(String text) => text.contains("assets") ? "📘" : text;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: FittedBox(
          fit: BoxFit.contain,
          child: Text(
            shown(text),
            textAlign: TextAlign.center,
            textHeightBehavior: const TextHeightBehavior(
              applyHeightToFirstAscent: false,
              applyHeightToLastDescent: false,
            ),
            style: TextStyle(
              fontSize: size,
              height: 1,
              leadingDistribution: TextLeadingDistribution.even,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}
