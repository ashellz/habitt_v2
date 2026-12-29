import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/insights/focus_section.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

Future<void> openFocusIdeas(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => const FocusIdeasPage()));

/// Every habit worth a focus now, to pick another one than the suggested.
class FocusIdeasPage extends StatelessWidget {
  const FocusIdeasPage({super.key});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final ideas = insights.focusIdeas;

    return InsightPage(
      title: loc.focusOther,
      children: [
        if (ideas.isNotEmpty)
          InsightSection(
            title: loc.focusThisWeek,
            caption: loc.focusOtherCaption,
            children: [
              InsightCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 2,
                ),
                child: Column(
                  children: [
                    for (final (i, idea) in ideas.indexed) ...[
                      if (i > 0) const InsightDivider(),
                      _IdeaRow(
                        idea: idea,
                        onFocus: () {
                          insights.startFocus(idea.habitId, idea.reason);
                          Navigator.of(context).maybePop();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _IdeaRow extends StatelessWidget {
  const _IdeaRow({required this.idea, required this.onFocus});

  final FocusSuggestion idea;
  final VoidCallback onFocus;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: InsightRow(
        leading: InsightCircle.emoji(text.emoji(idea.habitId)),
        title: text.habit(idea.habitId),
        text: focusReason(loc, idea),
        trailing: Semantics(
          button: true,
          child: NewDefaultButton.secondarySmall(
            width: null,
            label: loc.focusStart,
            onPressed: onFocus,
          ),
        ),
      ),
    );
  }
}
