import 'package:flutter/material.dart';

/// Fades [child] to half and back while [active], to show something is loading.
/// The last fade is finished, so even a quick answer is seen.
class BreathingOpacity extends StatefulWidget {
  const BreathingOpacity({
    super.key,
    required this.active,
    required this.child,
  });

  final bool active;
  final Widget child;

  @override
  State<BreathingOpacity> createState() => _BreathingOpacityState();
}

class _BreathingOpacityState extends State<BreathingOpacity>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  late final Animation<double> _opacity = Tween<double>(
    begin: 1,
    end: 0.5,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(BreathingOpacity oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    widget.active ? _controller.repeat(reverse: true) : _settle();
  }

  // a newer animation cancels this one, then the reverse is never reached
  Future<void> _settle() async {
    await _controller.forward();
    if (mounted) await _controller.reverse();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _opacity, child: widget.child);
}
