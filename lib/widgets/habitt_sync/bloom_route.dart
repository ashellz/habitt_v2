import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Opens the Habitt account (login) page with a "bloom": the page's blue and
/// green glows swell from their centres until they wash over the whole screen,
/// settle back into place, and then the card and its contents rise in one
/// after another.
///
/// Only the push is special. Popping, and the iOS back swipe, use the usual
/// platform transition, so the route still feels like a normal page.
///
/// The page reads the intro progress with [BloomRoute.introOf]: 0 → 1 while the
/// route is being pushed, then held at 1 for good, so popping never plays the
/// intro backwards. With reduced motion it is 1 from the start and the page
/// simply fades in.
class BloomRoute<T> extends MaterialPageRoute<T> {
  BloomRoute({required super.builder, super.settings});

  final ValueNotifier<double> _intro = ValueNotifier(0);

  /// The intro progress of the [BloomRoute] around [context], or a fixed 1
  /// when the page was opened some other way.
  static ValueListenable<double> introOf(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route is! BloomRoute || MediaQuery.disableAnimationsOf(context)) {
      return const _Done();
    }
    return route._intro;
  }

  @override
  Duration get transitionDuration => const Duration(milliseconds: 2100);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 500);

  /// Follows [controller] rather than [animation]: the latter is a proxy that
  /// reads "complete" while a hero flight holds the route offstage for its
  /// first frame, which would end the intro before it starts.
  @override
  TickerFuture didPush() {
    controller!
      ..addListener(_follow)
      ..addStatusListener(_followStatus);
    return super.didPush();
  }

  void _follow() {
    if (controller!.status == AnimationStatus.forward) {
      _intro.value = controller!.value;
    }
  }

  void _followStatus(AnimationStatus status) {
    if (!status.isCompleted) return;
    _intro.value = 1;
    controller!
      ..removeListener(_follow)
      ..removeStatusListener(_followStatus);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final pushing =
        animation.status == AnimationStatus.forward && !popGestureInProgress;
    if (!pushing) {
      return super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      return FadeTransition(
        opacity: CurvedAnimation(
          parent: animation,
          curve: const Interval(0, 0.3),
        ),
        child: child,
      );
    }
    // the page draws the bloom itself, see [BloomRoute.introOf]
    return child;
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }
}

class _Done implements ValueListenable<double> {
  const _Done();

  @override
  double get value => 1;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}

/// How the intro progress [t] maps onto each part of the bloom.
abstract final class Bloom {
  /// The page background fading in over the screen it was opened from.
  static double background(double t) =>
      Curves.easeOut.transform((t / 0.3).clamp(0, 1));

  /// How strong the glows are.
  static double glowOpacity(double t) =>
      Curves.easeOut.transform((t / 0.25).clamp(0, 1));

  /// How big the glows are: they grow past the screen edges, then shrink back
  /// to their place behind the card.
  static double glowScale(double t) {
    const peak = 1.9;
    if (t <= 0.5) {
      return lerpDouble(0.15, peak, Curves.easeOutCubic.transform(t / 0.5));
    }
    return lerpDouble(
      peak,
      1,
      Curves.easeInOutCubic.transform(((t - 0.5) / 0.4).clamp(0, 1)),
    );
  }

  /// The card's surface coming up out of the settling glow.
  static double card(double t) =>
      Curves.easeOutCubic.transform(((t - 0.4) / 0.35).clamp(0, 1));

  /// The [index]th element on the card, staggered after the card itself.
  /// Elements past the tenth come in together, so all of them are at rest
  /// by the end.
  static double element(double t, int index) {
    final start = 0.5 + math.min(index, 10) * 0.02;
    return Curves.easeOut.transform(((t - start) / 0.3).clamp(0, 1));
  }

  static double lerpDouble(double a, double b, double t) => a + (b - a) * t;
}

/// The card around the page contents: fades and scales up with [Bloom.card].
class BloomCard extends StatelessWidget {
  const BloomCard({super.key, required this.intro, required this.child});

  final ValueListenable<double> intro;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: intro,
    child: child,
    builder: (context, t, child) {
      final v = Bloom.card(t);
      return Opacity(
        opacity: v,
        child: Transform.scale(scale: 0.94 + 0.06 * v, child: child),
      );
    },
  );
}

/// Gives every visible element in [children] a slot in the stagger, starting
/// at [firstIndex]; spacers keep their place but take no slot. Each element
/// rises a little and fades in, with a small overshoot so it lands with a hop.
///
/// Keys are carried over to the wrappers, so switching between login and sign
/// up still keeps each text field's state.
List<Widget> bloomStagger(
  ValueListenable<double> intro,
  List<Widget> children, {
  int firstIndex = 0,
}) {
  var index = firstIndex;
  return [
    for (final child in children)
      if (child is SizedBox && child.child == null)
        child
      else
        _Rise(
          key: child.key == null ? null : ValueKey(('rise', child.key)),
          intro: intro,
          index: index++,
          child: child,
        ),
  ];
}

/// How many slots [bloomStagger] gives [children].
int bloomSlots(List<Widget> children) =>
    children.where((c) => !(c is SizedBox && c.child == null)).length;

class _Rise extends StatelessWidget {
  const _Rise({
    super.key,
    required this.intro,
    required this.index,
    required this.child,
  });

  final ValueListenable<double> intro;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: intro,
    child: child,
    builder: (context, t, child) {
      final v = Bloom.element(t, index);
      final hop = Curves.easeOutBack.transform(v);
      return Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, 22 * (1 - hop)),
          child: child,
        ),
      );
    },
  );
}
