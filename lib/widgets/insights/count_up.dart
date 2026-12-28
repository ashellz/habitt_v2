import 'package:flutter/material.dart';

/// Counts from 0 to [value] once it first comes into view. At once with reduced
/// motion. Screen readers only get the final value.
class CountUp extends StatefulWidget {
  const CountUp({super.key, required this.value, required this.builder});

  final int value;
  final Widget Function(BuildContext context, int value) builder;

  static const Duration duration = Duration(milliseconds: 900);

  @override
  State<CountUp> createState() => _CountUpState();
}

class _CountUpState extends State<CountUp> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: CountUp.duration,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  ScrollPosition? _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _controller.value = 1;
    if (_controller.value == 1) return;
    _scroll?.removeListener(_check);
    _scroll = Scrollable.maybeOf(context)?.position?..addListener(_check);
    // after the first layout, and after the page has slid in
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  void _check() {
    if (!mounted || _controller.isAnimating || _controller.value > 0) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return;
    final top = box.localToGlobal(Offset.zero).dy;
    if (top + box.size.height > MediaQuery.sizeOf(context).height || top < 0) {
      return;
    }
    _scroll?.removeListener(_check);
    _scroll = null;
    _controller.forward();
  }

  @override
  void dispose() {
    _scroll?.removeListener(_check);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _curve,
    builder:
        (context, _) =>
            widget.builder(context, (widget.value * _curve.value).round()),
  );
}
