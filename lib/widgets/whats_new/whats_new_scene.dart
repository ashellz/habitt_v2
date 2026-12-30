import 'package:flutter/material.dart';

/// What a What's new picture is drawn on: always the same size, smaller as a
/// whole on a narrow phone. A picture only, so nothing in it can be tapped or
/// read out, and large text doesn't change it.
///
/// Plays once when it appears; with reduced motion it is finished right away.
class WhatsNewScene extends StatefulWidget {
  const WhatsNewScene({
    super.key,
    this.duration = const Duration(milliseconds: 1500),
    required this.builder,
  });

  static const Size size = Size(326, 276);

  /// How high the scene is when it is [width] wide.
  static double heightFor(double width) =>
      width < size.width ? size.height * width / size.width : size.height;

  final Duration duration;
  final Widget Function(BuildContext context, Animation<double> play) builder;

  @override
  State<WhatsNewScene> createState() => _WhatsNewSceneState();
}

class _WhatsNewSceneState extends State<WhatsNewScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _play = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _play.value = 1;
    } else if (_play.isDismissed) {
      _play.forward();
    }
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ExcludeFocus(
      child: IgnorePointer(
        child: MediaQuery.withNoTextScaling(
          child: FittedBox(
            child: SizedBox.fromSize(
              size: WhatsNewScene.size,
              child: widget.builder(context, _play),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Lets [child] settle into its place, tilted by [angle], during [from] to [to]
/// of [play].
class WhatsNewSettle extends StatelessWidget {
  const WhatsNewSettle({
    super.key,
    required this.play,
    required this.from,
    required this.to,
    this.angle = 0,
    required this.child,
  });

  final Animation<double> play;
  final double from;
  final double to;
  final double angle;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: play,
    child: child,
    builder: (_, child) {
      final t = Interval(
        from,
        to,
        curve: Curves.easeOutCubic,
      ).transform(play.value);
      return Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - t)),
          child: Transform.rotate(
            angle: angle * t,
            child: Transform.scale(scale: .94 + .06 * t, child: child),
          ),
        ),
      );
    },
  );
}
