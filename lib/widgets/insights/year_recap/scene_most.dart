import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/recap_card.dart';
import 'package:habitt/widgets/insights/year_recap/story_clock.dart';
import 'package:habitt/widgets/insights/year_recap/story_parts.dart';
import 'package:habitt/widgets/insights/year_recap/story_sounds.dart';
import 'package:provider/provider.dart';

/// The three habits completed most often, each bar in the colours of its emoji.
class MostScene extends StatelessWidget {
  const MostScene({super.key, required this.clock, required this.top});

  final StoryClock clock;
  final List<HabitPeriodStats> top;

  static const int count = 3;
  static const double _gap = .45;

  static const List<StoryCue> cues = [
    StoryCue(.3, StoryTap.light, StorySound.thud),
    StoryCue(.3 + _gap, StoryTap.light, StorySound.thud),
    StoryCue(.3 + _gap * 2, StoryTap.medium, StorySound.thud),
  ];

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final shown = top.take(count).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: EmojiColorsBuilder(
        emojis: [for (final h in shown) text.emoji(h.habitId)],
        builder:
            (context, colors) => Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StoryRise(clock: clock, child: StoryLine(loc.recapStoryMost)),
                const SizedBox(height: 24),
                for (final (i, h) in shown.indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  StoryRise(
                    clock: clock,
                    at: .2 + i * _gap,
                    child: _Bar(
                      clock: clock,
                      at: .2 + i * _gap,
                      // never too short for its text
                      share:
                          .66 + .34 * h.completions / shown.first.completions,
                      colors: switch (colors[i]) {
                        final c? => [c.start, c.middle],
                        null => kRecapBrandColors.sublist(0, 2),
                      },
                      emoji: text.emoji(h.habitId),
                      name: text.habit(h.habitId),
                      value: loc.insightsTimes(h.completions),
                    ),
                  ),
                ],
              ],
            ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.clock,
    required this.at,
    required this.share,
    required this.colors,
    required this.emoji,
    required this.name,
    required this.value,
  });

  final StoryClock clock;
  final double at;
  final double share;
  final List<Color> colors;
  final String emoji;
  final String name;
  final String value;

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: Colors.white, height: 1.25);
    final width = (kStoryCanvas.width - 48) * share;

    return MergeSemantics(
      child: SizedBox(
        height: 108,
        child: Stack(
          children: [
            AnimatedBuilder(
              animation: clock.animation,
              builder:
                  (_, _) => Container(
                    width: width * clock.part(at, .9, Curves.easeOutCubic),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: LinearGradient(colors: colors),
                    ),
                  ),
            ),
            StoryRise(
              clock: clock,
              at: at + .3,
              from: 0,
              child: SizedBox(
                width: width,
                height: 108,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    spacing: 14,
                    children: [
                      ExcludeSemantics(child: TextIcon(emoji, size: 46)),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: white.copyWith(fontSize: 16),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                value,
                                style: white.copyWith(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
