import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/default/confetti_burst.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/year_recap/story_clock.dart';
import 'package:habitt/widgets/insights/year_recap/story_parts.dart';
import 'package:habitt/widgets/insights/year_recap/story_sounds.dart';
import 'package:provider/provider.dart';

/// The emojis run through ever more slowly and stop at the habit of the year,
/// or without Plus at a question mark.
class HabitScene extends StatefulWidget {
  const HabitScene({
    super.key,
    required this.clock,
    required this.recap,
    required this.emojis,
    this.locked = false,
  });

  final StoryClock clock;
  final Recap recap;
  final List<String> emojis;
  final bool locked;

  static const _reel = StorySlowdown(start: .3, length: 1.9, count: 16);
  static const double _end = .3 + 1.9;

  static final List<StoryCue> cues = [
    ..._reel.ticks(StorySound.tick),
    StoryCue(_reel.end, StoryTap.heavy, StorySound.chime),
  ];

  static final List<StoryCue> lockedCues = [
    ..._reel.ticks(StorySound.tick),
    StoryCue(_reel.end, StoryTap.heavy, StorySound.thud),
  ];

  @override
  State<HabitScene> createState() => _HabitSceneState();
}

class _HabitSceneState extends State<HabitScene> {
  final _circle = GlobalKey();
  // a question is nothing to celebrate
  late bool _burst = widget.locked || widget.clock.now >= HabitScene._reel.end;

  @override
  void initState() {
    super.initState();
    widget.clock.animation.addListener(_check);
  }

  @override
  void dispose() {
    widget.clock.animation.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (_burst || widget.clock.now < HabitScene._reel.end) return;
    _burst = true;
    final box = _circle.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    for (final direction in const [
      ConfettiDirection.topLeft,
      ConfettiDirection.topRight,
      ConfettiDirection.bottomLeft,
      ConfettiDirection.bottomRight,
    ]) {
      ConfettiBurst.show(
        context,
        origin: center,
        direction: direction,
        maxDistance: 210,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final best = widget.recap.habitOfPeriod!;
    final locked = widget.locked;
    final own = TextIcon.shown(text.emoji(best.habitId));
    final others =
        locked ? widget.emojis : widget.emojis.where((e) => e != own).toList();
    final clock = widget.clock;
    final title = locked ? loc.recapStoryWhichOne : text.habit(best.habitId);
    const reel = HabitScene._reel;

    return StoryFit(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StoryRise(
              clock: clock,
              child: StoryLine(
                loc.insightsHabitOfYear,
                align: TextAlign.center,
              ),
            ),
            const SizedBox(height: 44),
            StoryRise(
              clock: clock,
              at: .05,
              child: StoryRing(
                clock: clock,
                at: reel.end,
                radius: 122,
                child: AnimatedBuilder(
                  animation: clock.animation,
                  builder: (_, _) {
                    final step = reel.step(clock);
                    final there = step >= reel.count || others.isEmpty;
                    // a small jump when it stops
                    final landed = clock.part(reel.end, .5, Curves.easeOutBack);
                    return Transform.scale(
                      scale: .86 + .14 * landed,
                      child: Container(
                        key: _circle,
                        width: 200,
                        height: 200,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: storyCircle(cp),
                          shape: BoxShape.circle,
                        ),
                        child: ExcludeSemantics(
                          child:
                              there && locked
                                  ? Text(
                                    '?',
                                    textScaler: TextScaler.noScaling,
                                    style: TextStyle(
                                      color: cp.text,
                                      fontSize: 112,
                                      height: 1,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  )
                                  : TextIcon(
                                    there ? own : others[step % others.length],
                                    size: 112,
                                  ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 40),
            StoryRise(
              clock: clock,
              at: reel.end,
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: cp.text,
                  fontSize: switch (title.length) {
                    <= 12 => 48,
                    <= 24 => 36,
                    _ => 28,
                  },
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            StoryRise(
              clock: clock,
              at: reel.end + .25,
              child: StoryLine(
                locked
                    ? loc.recapStoryStrongest('${widget.recap.period.year}')
                    : loc.insightsOfWhatPlanned(best.percent),
                quiet: true,
                align: TextAlign.center,
              ),
            ),
            if (!locked) ...[
              const SizedBox(height: 18),
              StoryRise(
                clock: clock,
                at: reel.end + .4,
                child: _years(cp, best),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// How much of the plan was done, next to the year before when it was less.
  Widget _years(ColorProvider cp, HabitPeriodStats best) {
    final old = widget.recap.habitOfPeriodBefore;
    final year = widget.recap.period.year;
    final better = old != null && old.planned > 0 && old.percent < best.percent;
    const at = HabitScene._end + .55;

    Widget bar(int year, int percent, double at, {required bool now}) {
      final style = TextStyle(
        color: cp.text,
        fontSize: now ? 20 : 16,
        height: 1.2,
        fontWeight: now ? FontWeight.w700 : FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
      return Row(
        children: [
          SizedBox(
            width: 52,
            child: Text('$year', style: style.copyWith(fontSize: 16)),
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: widget.clock.animation,
              builder:
                  (_, _) => InsightBar(
                    value:
                        percent /
                        100 *
                        widget.clock.part(at, .9, Curves.easeOutCubic),
                    color: now ? cp.main : storyGrey(cp),
                  ),
            ),
          ),
          SizedBox(
            width: 64,
            child: Text(
              '$percent%',
              textAlign: TextAlign.end,
              maxLines: 1,
              style: style,
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: storyCircle(cp),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        spacing: 12,
        children: [
          if (better) bar(year - 1, old.percent, at, now: false),
          bar(year, best.percent, better ? at + .3 : at, now: true),
        ],
      ),
    );
  }
}
