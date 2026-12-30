import 'package:flutter/material.dart';

/// "Habitt Plus" with its gem, for inside a title.
class PlusBadge extends StatelessWidget {
  const PlusBadge({super.key});

  static const String label = 'Habitt Plus';

  /// The logo gradient, darker so that white text is easy to read on all of it.
  static const List<Color> colors = [
    Color(0xFF1467CC),
    Color(0xFF0177AE),
    Color(0xFF00805F),
  ];

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(9, 5, 14, 5),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: colors),
      borderRadius: BorderRadius.circular(100),
      border: Border.all(color: Colors.white.withValues(alpha: .3)),
      boxShadow: [
        BoxShadow(
          color: colors[1].withValues(alpha: .3),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    // with large text it may be wider than the title
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 7,
        children: [
          SizedBox.square(
            dimension: 24,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Image.asset(
                  'assets/images/widget-images/gem.png',
                  excludeFromSemantics: true,
                ),
                const Positioned(
                  right: -3,
                  top: -2,
                  child: Icon(Icons.star, color: Colors.white, size: 11),
                ),
              ],
            ),
          ),
          const Text(
            label,
            // the title around it already scales what is inside it
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              height: 1.25,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}
