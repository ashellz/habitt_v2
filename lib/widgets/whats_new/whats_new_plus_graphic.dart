import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_hero.dart';
import 'package:habitt/widgets/insights/driver_card.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_tones.dart';
import 'package:habitt/widgets/insights/linked_habits.dart';
import 'package:habitt/widgets/insights/tap_card.dart';
import 'package:habitt/widgets/whats_new/whats_new_scene.dart';
import 'package:provider/provider.dart';

/// What Habitt Plus adds: Insights, connections, a weekday that slips and
/// Habitt Sync, on the Habitt Sync gradient.
class WhatsNewPlusGraphic extends StatelessWidget {
  const WhatsNewPlusGraphic({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: habittSyncGradient,
        borderRadius: BorderRadius.circular(24),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: habittSyncShade),
        child: WhatsNewScene(builder: _scene),
      ),
    );
  }

  Widget _scene(BuildContext context, Animation<double> play) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    const dot = Color(0x88FFFFFF);
    const spark = Color(0xFFFFE27A);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // ─── Behind ─────────────────────────────────────────
        const _Ring(diameter: 300, top: 92, alpha: .15),
        const _Ring(diameter: 440, top: 22, alpha: .1),
        const _Dot(left: 22, top: 150, size: 6, color: dot),
        const _Dot(left: 300, top: 18, size: 6, color: dot),
        const _Dot(left: 36, top: 16, size: 5, color: spark),
        const _Dot(left: 306, top: 168, size: 5, color: spark),

        // ─── A weekday, cut off below its letters ───────────
        Positioned(
          left: 24,
          top: 166,
          child: WhatsNewSettle(
            play: play,
            from: .15,
            to: .5,
            angle: 2.5 * pi / 180,
            child: _WeekdayCard(play: play),
          ),
        ),

        // ─── What drives your days ──────────────────────────
        Positioned(
          left: 22,
          top: 22,
          width: 282,
          height: 136,
          child: WhatsNewSettle(
            play: play,
            from: 0,
            to: .35,
            angle: -1.5 * pi / 180,
            // long languages get smaller instead of covering the rest
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(width: 282, child: _DriverCard()),
            ),
          ),
        ),

        // ─── Connection, above Habitt Sync ──────────────────
        Positioned(
          right: 52,
          top: 164,
          child: WhatsNewSettle(
            play: play,
            from: .3,
            to: .65,
            angle: 4 * pi / 180,
            child: _Pill(
              padding: const EdgeInsets.all(5),
              child: LinkedHabits(
                left: const ['📖'],
                right: const ['💧'],
                size: 36,
                color: cp.habitIconBg,
                ringColor: cp.bg,
              ),
            ),
          ),
        ),

        // ─── Habitt Sync ────────────────────────────────────
        Positioned(
          right: 16,
          top: 216,
          child: WhatsNewSettle(
            play: play,
            from: .4,
            to: .75,
            angle: -3 * pi / 180,
            child: _Pill(
              padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 7,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      gradient: habittSyncGradient,
                      shape: BoxShape.circle,
                    ),
                    child: RotationTransition(
                      turns: CurvedAnimation(
                        parent: play,
                        curve: const Interval(
                          .5,
                          1,
                          curve: Curves.easeInOutCubic,
                        ),
                      ),
                      child: SvgPicture.asset(
                        insightIcon('habitt-sync'),
                        width: 24,
                        height: 24,
                        colorFilter: const ColorFilter.mode(
                          Colors.white,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    loc.habittSyncTitle,
                    style: TextStyle(
                      color: cp.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

const List<BoxShadow> _shadow = [
  BoxShadow(color: Color(0x55033282), blurRadius: 22, offset: Offset(0, 9)),
];

// ─── Cards ──────────────────────────────────────────────────

class _DriverCard extends StatelessWidget {
  const _DriverCard();

  /// Fixed, unlike in the app: the emoji's own gold is dull on the gradient.
  static const Color _tint = Color(0xFFA182F2);

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final card = Color.alphaBlend(
      _tint.withValues(alpha: cp.isDark ? .24 : .16),
      cp.bg,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: _shadow,
      ),
      child: InsightCard(
        color: card,
        tones: InsightTones.tinted(card: card, tint: _tint, isDark: cp.isDark),
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            Row(
              spacing: 10,
              children: [
                const InsightCircle.emoji('🧘', size: 40),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InsightCaption(loc.driverTitle),
                      Text(
                        loc.driverGoesWith(loc.whatsNewMeditation),
                        style: TextStyle(
                          color: cp.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                CardChevron(color: cp.text),
              ],
            ),
            Row(
              spacing: 10,
              children: [
                const EmojiStack(['📖', '💧', '🏃']),
                Expanded(child: InsightCaption(loc.driverCardHabits(3))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekdayCard extends StatelessWidget {
  const _WeekdayCard({required this.play});

  final Animation<double> play;

  /// From Monday; Saturday is the one that slips.
  static const List<double> _bars = [34, 31, 36, 33, 30, 10, 28];
  static const double _highest = 36;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final letters = MaterialLocalizations.of(context).narrowWeekdays;

    return Container(
      width: 146,
      height: 150,
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 0),
      decoration: BoxDecoration(
        color: cp.bg,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _line('🏃 ${loc.premadeHabitRunning}', cp.greyText, 12),
          _line(loc.weekdayTitle('sat'), cp.text, 15),
          const SizedBox(height: 5),
          AnimatedBuilder(
            animation: play,
            builder: (_, _) {
              final t = const Interval(
                .4,
                .85,
                curve: Curves.easeOutCubic,
              ).transform(play.value);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 5,
                children: [
                  for (final (i, height) in _bars.indexed)
                    Expanded(
                      child: Column(
                        spacing: 3,
                        children: [
                          SizedBox(
                            height: _highest,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                height: height * t,
                                decoration: BoxDecoration(
                                  color: i == 5 ? cp.main : insightFaded(cp),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                            ),
                          ),
                          Text(
                            letters[(i + 1) % 7],
                            style: TextStyle(
                              color: cp.greyText,
                              fontSize: 10,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _line(String text, Color color, double size) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      maxLines: 1,
      style: TextStyle(
        color: color,
        fontSize: size,
        fontWeight: size > 12 ? FontWeight.w500 : null,
      ),
    ),
  );
}

// ─── Small parts ────────────────────────────────────────────

class _Pill extends StatelessWidget {
  const _Pill({required this.padding, required this.child});

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: context.watch<ColorProvider>().bg,
      borderRadius: BorderRadius.circular(100),
      boxShadow: _shadow,
    ),
    child: child,
  );
}

class _Ring extends StatelessWidget {
  const _Ring({required this.diameter, required this.top, required this.alpha});

  final double diameter;
  final double top;
  final double alpha;

  @override
  Widget build(BuildContext context) => Positioned(
    left: (WhatsNewScene.size.width - diameter) / 2,
    top: top,
    width: diameter,
    height: diameter,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: alpha),
          width: 1.5,
        ),
      ),
    ),
  );
}

class _Dot extends StatelessWidget {
  const _Dot({
    required this.left,
    required this.top,
    required this.size,
    required this.color,
  });

  final double left;
  final double top;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Positioned(
    left: left,
    top: top,
    width: size,
    height: size,
    child: DecoratedBox(
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  );
}
