import 'package:flutter/material.dart';
import 'package:habitt/widgets/habitt_sync/bloom_route.dart';

/// Fades in over the story it replaces. Leaving the page looks as usual.
class FadeInRoute<T> extends MaterialPageRoute<T> {
  FadeInRoute({required super.builder, super.settings});

  @override
  Duration get transitionDuration => const Duration(milliseconds: 450);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 400);

  // the story stays still below
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) =>
      previousRoute is! BloomRoute && super.canTransitionFrom(previousRoute);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (animation.status == AnimationStatus.forward && !popGestureInProgress) {
      return FadeTransition(opacity: animation, child: child);
    }
    return super.buildTransitions(
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}
