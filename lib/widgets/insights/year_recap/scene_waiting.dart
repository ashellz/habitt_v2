import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/insights/placeholder_bar.dart';
import 'package:habitt/widgets/insights/year_recap/story_clock.dart';
import 'package:habitt/widgets/insights/year_recap/story_parts.dart';
import 'package:habitt/widgets/insights/year_recap/story_sounds.dart';
import 'package:provider/provider.dart';

/// Something Plus adds to the yearly recap.
enum WaitingResult {
  up,
  down,
  together,
  most;

  /// Only what this user really gets to see.
  static List<WaitingResult> of(Recap recap, InsightsProvider insights) => [
    if (recap.changes.any((c) => c.points > 0)) up,
    if (recap.changes.any((c) => c.points < 0)) down,
    if (insights.connectionsAt(recap.period.to).connections.isNotEmpty)
      together,
    if (recap.top.length > 1) most,
  ];
}

/// Without Plus: what else there is, never what it says. The little pictures
/// are the same for everyone.
class WaitingScene extends StatelessWidget {
  const WaitingScene({
    super.key,
    required this.clock,
    required this.year,
    required this.results,
  });

  final StoryClock clock;
  final int year;
  final List<WaitingResult> results;

  static const double _gap = .15;

  static List<StoryCue> cues(int results) => [
    for (var i = 0; i < results; i++)
      StoryCue(.3 + i * _gap, StoryTap.light, StorySound.pop),
  ];

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return StoryFit(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StoryRise(
              clock: clock,
              child: Text(
                loc.recapStoryMore('$year'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: cp.text,
                  fontSize: 28,
                  height: 1.15,
                  letterSpacing: -.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            StoryRise(
              clock: clock,
              at: .1,
              child: StoryLine(loc.recapStoryMoreText, quiet: true),
            ),
            const SizedBox(height: 24),
            for (final (i, result) in results.indexed) ...[
              if (i > 0) const SizedBox(height: 12),
              StoryRise(
                clock: clock,
                at: .25 + i * _gap,
                child: _card(cp, loc, result, .5 + i * _gap),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _card(
    ColorProvider cp,
    AppLocalizations loc,
    WaitingResult result,
    double at,
  ) {
    final (title, width) = switch (result) {
      WaitingResult.up => (loc.recapStoryWentUp, .62),
      WaitingResult.down => (loc.recapStoryWentDown, .48),
      WaitingResult.together => (loc.insightsLockedTogether, .7),
      WaitingResult.most => (loc.recapStoryMost, .54),
    };
    return Container(
      height: 88,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: storyCircle(cp),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        spacing: 16,
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: cp.text,
                    fontSize: 17,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                LockedValue(
                  name: title,
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: width,
                    child: Container(
                      height: 9,
                      decoration: ShapeDecoration(
                        color: cp.text.withValues(alpha: .16),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ExcludeSemantics(child: _picture(cp, result, at)),
        ],
      ),
    );
  }

  Widget _picture(ColorProvider cp, WaitingResult result, double at) {
    Widget bars(List<double> heights, Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 6,
      children: [
        for (final (i, h) in heights.indexed)
          StoryPop(
            clock: clock,
            at: at + i * .07,
            child: Container(
              width: 12,
              height: h,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
      ],
    );

    return switch (result) {
      WaitingResult.up => bars(const [16, 24, 34, 46], cp.main),
      WaitingResult.down => bars(const [46, 36, 26, 18], cp.orange300),
      WaitingResult.most => bars(const [46, 38, 28], const Color(0xFF3F7BEF)),
      WaitingResult.together => StoryPop(
        clock: clock,
        at: at,
        child: SizedBox(
          width: 68,
          height: 42,
          child: Stack(
            children: [
              for (final (i, color)
                  in [cp.main, const Color(0xFF3F7BEF)].indexed)
                Positioned(
                  left: i * 26,
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .8),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    };
  }
}
