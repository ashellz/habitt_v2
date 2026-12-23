import 'package:flutter/material.dart';

/// A step with the progress bar: it pushes the one before it out sideways.
class OnboardingSlidePage extends Page<void> {
  const OnboardingSlidePage({
    super.key,
    super.canPop,
    super.onPopInvoked,
    required this.child,
  });

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _OnboardingSlideRoute(this);
}

class _OnboardingSlideRoute extends PageRoute<void> {
  _OnboardingSlideRoute(OnboardingSlidePage page) : super(settings: page);

  @override
  bool get maintainState => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);

  // only another sliding step pushes this one out, "done" has its own way in
  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      nextRoute is _OnboardingSlideRoute;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => (settings as OnboardingSlidePage).child;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    Widget slide(
      Animation<double> parent,
      Offset begin,
      Offset end,
      Widget child,
    ) => SlideTransition(
      position: Tween(
        begin: begin,
        end: end,
      ).chain(CurveTween(curve: Curves.easeInOut)).animate(parent),
      textDirection: Directionality.of(context),
      child: child,
    );

    return slide(
      secondaryAnimation,
      Offset.zero,
      const Offset(-1, 0),
      slide(animation, const Offset(1, 0), Offset.zero, child),
    );
  }
}
