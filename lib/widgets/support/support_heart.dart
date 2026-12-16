import 'package:flutter/material.dart';

/// The round heart badge at the top of the support asks. Pink in every accent
/// theme, so the asks read the same whichever theme is picked.
class SupportHeart extends StatelessWidget {
  const SupportHeart({super.key});

  static const Color _pink = Color(0xFFFF6B93);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _pink.withValues(alpha: 0.16),
      ),
      child: const Icon(Icons.favorite_border_rounded, size: 22, color: _pink),
    );
  }
}
