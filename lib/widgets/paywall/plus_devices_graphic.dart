import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:provider/provider.dart';

/// Two phones joined by one account. The account gets a check once signed in.
class PlusDevicesGraphic extends StatelessWidget {
  const PlusDevicesGraphic({super.key, this.signedIn = false});

  final bool signedIn;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [
          _circle(cp, 'phone', size: 44),
          _dots(cp),
          _circle(cp, signedIn ? 'check' : 'profile', size: 56, accent: true),
          _dots(cp),
          _circle(cp, 'phone', size: 44),
        ],
      ),
    );
  }

  Widget _circle(
    ColorProvider cp,
    String icon, {
    required double size,
    bool accent = false,
  }) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: ShapeDecoration(
      color: accent ? cp.mainTint : cp.field,
      shape: CircleBorder(
        side: BorderSide(color: accent ? cp.mainBorder : cp.border),
      ),
    ),
    child: SvgPicture.asset(
      'assets/images/new-svg/$icon.svg',
      width: size * 0.4,
      height: size * 0.4,
      colorFilter: ColorFilter.mode(
        accent ? cp.main : cp.lightGreyText,
        BlendMode.srcIn,
      ),
    ),
  );

  Widget _dots(ColorProvider cp) => Row(
    spacing: 4,
    children: [
      for (var i = 0; i < 3; i++)
        Container(
          width: 4,
          height: 4,
          decoration: BoxDecoration(
            color: cp.mainBorder,
            shape: BoxShape.circle,
          ),
        ),
    ],
  );
}
