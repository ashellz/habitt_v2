import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// A flat card that opens something. [child] draws the card itself and carries
/// a [CardChevron].
class TapCard extends StatelessWidget {
  const TapCard({super.key, required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: child,
    ),
  );
}

/// The chevron of a [TapCard], the same one the app's rows use.
class CardChevron extends StatelessWidget {
  const CardChevron({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => RotatedBox(
    quarterTurns: 2,
    child: SvgPicture.asset(
      'assets/images/new-svg/back.svg',
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    ),
  );
}
