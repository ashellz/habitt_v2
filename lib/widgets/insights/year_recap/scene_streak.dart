import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/year_recap/story_clock.dart';
import 'package:habitt/widgets/insights/year_recap/story_parts.dart';
import 'package:habitt/widgets/insights/year_recap/story_sounds.dart';
import 'package:provider/provider.dart';

/// The longest streak of the year.
class StreakScene extends StatelessWidget {
  const StreakScene({super.key, required this.clock, required this.recap});

  final StoryClock clock;
  final Recap recap;

  /// A shorter one is nothing to celebrate.
  static const int minDays = 7;

  static bool shows(Recap recap) =>
      recap.longestStreakHabitId != null && recap.longestStreak >= minDays;

  static const _counting = StorySlowdown(start: .4, length: 1.1, count: 10);

  static final List<StoryCue> cues = [
    const StoryCue(.15, StoryTap.light, StorySound.pop),
    ..._counting.ticks(StorySound.tick),
    StoryCue(_counting.end, StoryTap.heavy, StorySound.chime),
  ];

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final id = recap.longestStreakHabitId!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          StoryPop(
            clock: clock,
            child: SvgPicture.asset(
              insightIcon('longest-streak'),
              width: 150,
              height: 150,
            ),
          ),
          const SizedBox(height: 20),
          StoryRise(
            clock: clock,
            at: .2,
            child: StoryLine(loc.longestStreak, align: TextAlign.center),
          ),
          StoryRise(
            clock: clock,
            at: .35,
            child: Semantics(
              label: loc.insightsDays(recap.longestStreak),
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
                    loc.insightsDays((recap.longestStreak * t).round()),
                    size: 84,
                    alignment: Alignment.center,
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 20),
          StoryRise(
            clock: clock,
            at: 1.2,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
              decoration: ShapeDecoration(
                color: storyCircle(cp),
                shape: const StadiumBorder(),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  ExcludeSemantics(child: TextIcon(text.emoji(id), size: 24)),
                  Flexible(
                    child: Text(
                      recap.streakStillGoing
                          ? loc.recapStillGoing(text.habit(id))
                          : text.habit(id),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: cp.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
