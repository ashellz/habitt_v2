import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/year_recap/story_clock.dart';
import 'package:habitt/widgets/insights/year_recap/story_parts.dart';
import 'package:habitt/widgets/insights/year_recap/story_sounds.dart';
import 'package:provider/provider.dart';

/// How many habits were completed, while they pile up below.
class CompletedScene extends StatelessWidget {
  const CompletedScene({
    super.key,
    required this.clock,
    required this.recap,
    required this.emojis,
  });

  final StoryClock clock;
  final Recap recap;
  final List<String> emojis;

  static const _counting = StorySlowdown(start: .2, length: 1.8, count: 18);

  static final List<StoryCue> cues = [
    ..._counting.ticks(StorySound.pop),
    StoryCue(_counting.end, StoryTap.medium, StorySound.chime),
  ];

  static const int _rows = 3;
  static const int _perRow = 5;

  /// Shifted from row to row, so that a habit is never below itself.
  String _emoji(int i) {
    final shift = (_perRow + 1) % emojis.length == 0 ? 2 : 1;
    return emojis[(i + i ~/ _perRow * shift) % emojis.length];
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final average = perDayText(loc, text, recap);
    // the last circle counts those that have none
    final hidden =
        emojis.length > _rows * _perRow
            ? emojis.length - _rows * _perRow + 1
            : 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 70, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StoryRise(
            clock: clock,
            child: StoryLine(loc.recapStoryCompleted('${recap.period.year}')),
          ),
          const SizedBox(height: 6),
          StoryRise(
            clock: clock,
            at: .15,
            child: Semantics(
              label: text.number(recap.completed),
              excludeSemantics: true,
              child: AnimatedBuilder(
                animation: clock.animation,
                builder: (_, _) {
                  final t = clock.part(
                    _counting.start,
                    _counting.length,
                    Curves.easeOutCubic,
                  );
                  return StoryNumber(
                    text.number((recap.completed * t).round()),
                  );
                },
              ),
            ),
          ),
          if (average != null) ...[
            const SizedBox(height: 6),
            StoryRise(
              clock: clock,
              at: 1.9,
              child: StoryLine(average, quiet: true),
            ),
          ],
          const Spacer(),
          if (emojis.isNotEmpty)
            Wrap(
              alignment: WrapAlignment.center,
              // the bottom row lands first
              verticalDirection: VerticalDirection.up,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _rows * _perRow; i++)
                  StoryRise(
                    clock: clock,
                    at: .25 + i * .11,
                    from: -420,
                    length: .7,
                    child:
                        hidden > 0 && i == _rows * _perRow - 1
                            ? _More(hidden)
                            : StoryEmoji(_emoji(i), size: 60),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _More extends StatelessWidget {
  const _More(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    return ExcludeSemantics(
      child: Container(
        width: 60,
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: storyCircle(cp),
          shape: BoxShape.circle,
        ),
        child: Text(
          '+$count',
          style: TextStyle(
            color: cp.text,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// "About 3 a day", null below one.
String? perDayText(AppLocalizations loc, InsightText text, Recap recap) {
  final perDay = halves(recap.perDay);
  return perDay < 1 ? null : loc.recapStoryPerDay(text.decimal(perDay));
}
