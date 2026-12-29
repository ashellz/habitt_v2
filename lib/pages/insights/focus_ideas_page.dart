import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/widgets/insights/focus_idea_row.dart';
import 'package:habitt/widgets/insights/habit_tint_card.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

Future<void> openFocusIdeas(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => const FocusIdeasPage()));

/// Every habit worth a focus now, to pick another one than the suggested.
/// Grouped by why, so only the title has to be read.
class FocusIdeasPage extends StatelessWidget {
  const FocusIdeasPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final ideas = insights.focusIdeas;
    List<FocusSuggestion> of(FocusReason reason, {bool far = false}) => [
      for (final i in ideas)
        if (i.reason == reason && i.fellFar == far) i,
    ];
    const padding = EdgeInsets.symmetric(horizontal: 16, vertical: 2);

    Widget rows(List<FocusSuggestion> group) => Column(
      children: [
        for (final (i, idea) in group.indexed) ...[
          if (i > 0) const InsightDivider(),
          FocusIdeaRow(idea: idea),
        ],
      ],
    );

    return InsightPage(
      title: loc.focusOther,
      children: [
        if (ideas.isNotEmpty)
          Text(
            loc.focusOtherCaption,
            textAlign: TextAlign.center,
            style: TextStyle(color: insightGrey(cp), fontSize: 16),
          ),
        for (final idea in of(FocusReason.driver))
          InsightSection(
            title: loc.driverTitle,
            caption: loc.trendsLastWeeks,
            children: [
              HabitTintCard(
                emoji: text.emoji(idea.habitId),
                padding: padding,
                child: FocusIdeaRow(idea: idea),
              ),
            ],
          ),
        for (final (title, caption, group) in [
          (
            loc.ideasFallingMost,
            loc.focusCompared,
            of(FocusReason.slipping, far: true),
          ),
          (loc.ideasFallingLittle, loc.focusCompared, of(FocusReason.slipping)),
          (loc.ideasMissed, loc.trendsLastWeeks, of(FocusReason.low)),
        ])
          if (group.isNotEmpty)
            InsightSection(
              title: title,
              caption: caption,
              children: [
                InsightCard(fill: true, padding: padding, child: rows(group)),
              ],
            ),
      ],
    );
  }
}
