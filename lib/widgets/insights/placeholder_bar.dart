import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:provider/provider.dart';

/// Stands where a result that needs Plus would be. Its size is fixed in code:
/// it must never follow the value it hides. Screen readers hear nothing from
/// the bar itself, wrap what belongs together in a [LockedValue].
class PlaceholderBar extends StatelessWidget {
  const PlaceholderBar(
    this.width, {
    super.key,
    this.height = 10,
    this.strong = false,
  });

  /// Pixels, or a share of the room when 1 or less.
  final double width;
  final double height;

  /// Where a number or a name would be, the others are sentences.
  final bool strong;

  static Color color(ColorProvider cp, {bool strong = false}) =>
      strong ? cp.disabled : cp.disabled.withValues(alpha: .55);

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final share = width <= 1;
    final bar = Container(
      width: share ? null : width,
      height: height,
      decoration: ShapeDecoration(
        color: color(cp, strong: strong),
        shape: const StadiumBorder(),
      ),
    );
    return Padding(
      // about the room the line of text takes
      padding: EdgeInsets.symmetric(vertical: height * .4),
      child:
          share
              ? FractionallySizedBox(
                widthFactor: width,
                alignment: Alignment.centerLeft,
                child: bar,
              )
              : Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1,
                heightFactor: 1,
                child: bar,
              ),
    );
  }
}

/// Read out as locked, whatever placeholders [child] draws. [name] is what is
/// hidden, when nothing next to it says so.
class LockedValue extends StatelessWidget {
  const LockedValue({super.key, this.name, required this.child});

  final String? name;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final locked = AppLocalizations.of(context)!.insightsLockedValue;
    return Semantics(
      container: true,
      label: name == null ? locked : '$name, $locked',
      child: ExcludeSemantics(child: child),
    );
  }
}
