import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// A card that looks like a key: it stands on an [edge] in a stronger shade and
/// goes down onto it while pressed. [child] draws the card itself and carries a
/// [RaisedArrow], which says that it opens something.
class RaisedCard extends StatefulWidget {
  const RaisedCard({
    super.key,
    required this.edge,
    required this.onTap,
    required this.child,
    this.corner,
  });

  final Gradient edge;
  final VoidCallback onTap;
  final Widget child;

  /// In the top right corner, tapped on its own: the Home card's dismiss.
  final Widget? corner;

  @override
  State<RaisedCard> createState() => _RaisedCardState();
}

class _RaisedCardState extends State<RaisedCard> {
  static const _height = 5.0;

  bool _pressed = false;

  void _press(bool pressed) => setState(() => _pressed = pressed);

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);

    return AnimatedContainer(
      duration: still ? Duration.zero : const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      margin: EdgeInsets.only(top: _pressed ? _height : 0),
      padding: EdgeInsets.only(bottom: _pressed ? 0 : _height),
      decoration: BoxDecoration(
        gradient: widget.edge,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        children: [
          Semantics(
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => _press(true),
              onTapUp: (_) => _press(false),
              onTapCancel: () => _press(false),
              onTap: widget.onTap,
              child: widget.child,
            ),
          ),
          if (widget.corner != null)
            Positioned(top: 0, right: 9, child: widget.corner!),
        ],
      ),
    );
  }
}

/// The round arrow of a [RaisedCard]. Taps go to the card.
class RaisedArrow extends StatelessWidget {
  const RaisedArrow({super.key, required this.color, required this.iconColor});

  final Color color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: SvgPicture.asset(
        'assets/images/new-svg/arrow.svg',
        width: 16,
        height: 16,
        colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
      ),
    ),
  );
}
