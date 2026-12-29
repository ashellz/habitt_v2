import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/widgets/default/blur_fade.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/linked_habits.dart';
import 'package:provider/provider.dart';

/// One of the things a [LockedSheet] says Plus adds: three in a row, or four two
/// by two.
typedef LockedFeature = ({String icon, String label});

const Color _blue = Color(0xFF0374A8);
const Color _green = Color(0xFF02D382);

/// Pins [sheet] to the bottom while the page scrolls behind it, blurred more the
/// closer it gets. [page] gets the room to leave under its content.
class PinnedSheetLayout extends StatefulWidget {
  const PinnedSheetLayout({super.key, required this.sheet, required this.page});

  final Widget sheet;
  final Widget Function(double bottomPadding) page;

  /// Over which the page fades into the sheet.
  static const double fade = 128;

  /// The blur grows over [fade] in this many steps. More of them cost a lot more.
  static const int _steps = 3;
  static const double _maxSigma = 4;

  @override
  State<PinnedSheetLayout> createState() => _PinnedSheetLayoutState();
}

class _PinnedSheetLayoutState extends State<PinnedSheetLayout> {
  double _sheet = 0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final cp = context.watch<ColorProvider>();
      // the page starts below the protruding habits of the sheet
      final panelTop = max(0.0, _sheet - LockedSheet.overlap);

      // 0 where the fade starts, 1 at the panel, easing in from nothing
      double ramp(int step) =>
          pow(step / PinnedSheetLayout._steps, 1.5).toDouble();

      // bands that don't overlap, so every pixel is blurred once
      Widget band(int step) {
        const height = PinnedSheetLayout.fade / PinnedSheetLayout._steps;
        final sigma = PinnedSheetLayout._maxSigma * ramp(step);
        return Positioned(
          left: 0,
          right: 0,
          bottom: panelTop + (PinnedSheetLayout._steps - step) * height,
          height: height,
          child: ClipRect(
            child: BackdropFilter.grouped(
              filter: ImageFilter.blur(
                sigmaX: sigma,
                sigmaY: sigma,
                tileMode: TileMode.clamp,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        );
      }

      return BackdropGroup(
        child: Stack(
          children: [
            Positioned.fill(
              child: widget.page(_sheet + PinnedSheetLayout.fade),
            ),
            if (_sheet > 0) ...[
              for (var step = 1; step <= PinnedSheetLayout._steps; step++)
                band(step),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: panelTop + PinnedSheetLayout.fade,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          for (var i = 0; i <= PinnedSheetLayout._steps; i++)
                            cp.bg.withValues(alpha: .55 * ramp(i)),
                        ],
                        stops: [
                          for (var i = 0; i <= PinnedSheetLayout._steps; i++)
                            PinnedSheetLayout.fade *
                                i /
                                PinnedSheetLayout._steps /
                                (panelTop + PinnedSheetLayout.fade),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _MeasureHeight(
                onChange: (height) {
                  if (mounted && height != _sheet) {
                    setState(() => _sheet = height);
                  }
                },
                child: ConstrainedBox(
                  // with large text the sheet scrolls, the page stays in sight
                  constraints: BoxConstraints(maxHeight: box.maxHeight * .85),
                  child: widget.sheet,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Tells [onChange] the height of its child after each layout that changed it.
class _MeasureHeight extends SingleChildRenderObjectWidget {
  const _MeasureHeight({required this.onChange, required super.child});

  final ValueChanged<double> onChange;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureHeight(onChange);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureHeight renderObject,
  ) => renderObject.onChange = onChange;
}

class _RenderMeasureHeight extends RenderProxyBox {
  _RenderMeasureHeight(this.onChange);

  ValueChanged<double> onChange;
  double? _height;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _height) return;
    _height = height;
    WidgetsBinding.instance.addPostFrameCallback((_) => onChange(height));
  }
}

/// What Plus adds on a screen that needs it: frosted glass with a slow glow,
/// three of the user's habits linked on its top edge.
class LockedSheet extends StatelessWidget {
  const LockedSheet({
    super.key,
    required this.title,
    required this.subtitle,
    required this.features,
    required this.onUnlock,
  });

  final String title;
  final String subtitle;
  final List<LockedFeature> features;
  final VoidCallback onUnlock;

  /// How far the habits stand out above the panel.
  static const double overlap = 36;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    const radius = BorderRadius.vertical(top: Radius.circular(32));

    final content = Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        52,
        16,
        MediaQuery.paddingOf(context).bottom + 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: cp.text,
                fontSize: 24,
                height: 1.25,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 4),
          InsightCaption(subtitle, textAlign: TextAlign.center),
          const SizedBox(height: 20),
          if (features.length > 3)
            // one column where two would be too narrow
            InsightGrid(
              children: [for (final f in features) _Feature(f, beside: true)],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                for (final f in features) Expanded(child: _Feature(f)),
              ],
            ),
          const SizedBox(height: 20),
          NewDefaultButton.primary(
            width: double.infinity,
            label: loc.insightsUnlockPlus,
            textColor: const Color(0xFF0C0C0C),
            prefix: const Icon(
              Icons.lock_open_rounded,
              size: 18,
              color: Color(0xFF0C0C0C),
            ),
            onPressed: onUnlock,
          ),
          const SizedBox(height: 12),
          InsightCaption(loc.insightsStaysFree, textAlign: TextAlign.center),
        ],
      ),
    );

    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: overlap),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0D4FA3).withValues(alpha: .14),
                  blurRadius: 40,
                  offset: const Offset(0, -12),
                  blurStyle: BlurStyle.outer,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: ColoredBox(
                  color: (cp.isDark ? cp.habitBg : cp.bg).withValues(
                    alpha: .76,
                  ),
                  child: Stack(
                    children: [
                      const Positioned.fill(child: _Glow()),
                      SingleChildScrollView(child: content),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Center(child: _LinkedTrio()),
        ),
      ],
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature(this.feature, {this.beside = false});

  final LockedFeature feature;

  /// The label next to the icon instead of under it.
  final bool beside;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final icon = feature.icon;

    final circle = InsightCircle.icon(
      icon,
      size: 44,
      color: cp.bg,
      keepColors: icon == 'increase' || icon == 'sparkle-star',
      // drawn with a wide margin
      iconSize: icon == 'sparkle-star' ? 32 : 22,
    );
    final label = Text(
      feature.label,
      textAlign: beside ? TextAlign.start : TextAlign.center,
      style: TextStyle(color: cp.text, fontSize: 13, height: 1.3),
    );

    return MergeSemantics(
      child:
          beside
              ? Row(spacing: 8, children: [circle, Expanded(child: label)])
              : Column(spacing: 8, children: [circle, label]),
    );
  }
}

/// Blue and green drifting behind the sheet. Still when animations are off.
class _Glow extends StatefulWidget {
  const _Glow();

  @override
  State<_Glow> createState() => _GlowState();
}

class _GlowState extends State<_Glow> with TickerProviderStateMixin {
  late final AnimationController _left = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 11),
  );
  late final AnimationController _right = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    for (final c in [_left, _right]) {
      if (still) {
        c
          ..stop()
          ..value = 0;
      } else if (!c.isAnimating) {
        c.repeat(reverse: true);
      }
    }
  }

  @override
  void dispose() {
    _left.dispose();
    _right.dispose();
    super.dispose();
  }

  // a soft gradient, a blur filter would cost a lot on every frame
  Widget _blob(Animation<double> animation, Color color, double direction) =>
      AnimatedBuilder(
        animation: CurvedAnimation(parent: animation, curve: Curves.easeInOut),
        child: SizedBox(
          width: 360,
          height: 320,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: [color, color.withValues(alpha: 0)],
              ),
            ),
          ),
        ),
        builder: (context, child) {
          final t = Curves.easeInOut.transform(animation.value);
          return Transform.translate(
            offset: Offset(46 * t * direction, 26 * t),
            child: Transform.scale(scale: 1 + .15 * t, child: child),
          );
        },
      );

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: Stack(
        children: [
          Positioned(
            left: -120,
            top: -170,
            child: _blob(_left, _blue.withValues(alpha: .34), 1),
          ),
          Positioned(
            right: -120,
            top: -160,
            child: _blob(_right, _green.withValues(alpha: .42), -1),
          ),
        ],
      ),
    ),
  );
}

/// Three habits joined by two links, each shuffling.
class _LinkedTrio extends StatefulWidget {
  const _LinkedTrio();

  @override
  State<_LinkedTrio> createState() => _LinkedTrioState();
}

/// One timer for all three, changing one at a time to an emoji neither of the
/// others shows.
class _LinkedTrioState extends State<_LinkedTrio> {
  Timer? _timer;

  /// Which emoji of the pool each habit shows: middle, left, right.
  final List<int> _shown = [0, 1, 2];
  int _slot = 0;
  int _next = 3;
  int _pool = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    _timer = null;
    if (MediaQuery.disableAnimationsOf(context) ||
        // covered by another page
        !TickerMode.of(context)) {
      return;
    }
    _timer = Timer.periodic(ShufflingEmoji.interval ~/ 3, (_) => _turn());
  }

  void _turn() {
    if (_pool <= _shown.length) return;
    setState(() {
      while (_shown.contains(_next % _pool)) {
        _next++;
      }
      _shown[_slot] = _next++ % _pool;
      _slot = (_slot + 1) % _shown.length;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final pool = context.watch<InsightsProvider>().lockedPool();
    _pool = pool.length;

    Widget habit(int slot, double size) => DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: cp.bg,
          width: 4,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0D4FA3).withValues(alpha: .18),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      position: DecorationPosition.background,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: cp.habitIconBg,
          shape: BoxShape.circle,
        ),
        child: AnimatedSwitcher(
          duration:
              MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 400),
          transitionBuilder: BlurFade.transition,
          child: TextIcon(
            pool[_shown[slot] % pool.length],
            key: ValueKey(pool[_shown[slot] % pool.length]),
            size: size * .56,
          ),
        ),
      ),
    );

    Widget link() => Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _green,
        shape: BoxShape.circle,
        border: Border.all(color: cp.bg, width: 3),
      ),
      child: SvgPicture.asset(
        insightIcon('link'),
        width: 14,
        height: 14,
        colorFilter: const ColorFilter.mode(Color(0xFF0C0C0C), BlendMode.srcIn),
      ),
    );

    return ExcludeSemantics(
      child: SizedBox(
        width: 192,
        height: 72,
        child: Stack(
          children: [
            Positioned(left: 0, top: 10, child: habit(1, 56)),
            Positioned(right: 0, top: 10, child: habit(2, 56)),
            Positioned(left: 60, top: 0, child: habit(0, 72)),
            Positioned(left: 44, top: 25, child: link()),
            Positioned(right: 44, top: 25, child: link()),
          ],
        ),
      ),
    );
  }
}
