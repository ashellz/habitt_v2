import 'package:flutter/material.dart' hide Focus;
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/focus_result_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/widgets/default/answer_buttons.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/focus_days.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/tap_card.dart';
import 'package:provider/provider.dart';

/// The one thing to work on: the running focus, a result that wasn't opened,
/// this week's idea, or that nothing needs work. Nothing when other findings
/// on the page speak for themselves.
class FocusSection extends StatelessWidget {
  const FocusSection({super.key});

  static bool _calm(InsightsProvider insights) =>
      insights.trends.comparable &&
      insights.trends.slipping.isEmpty &&
      insights.weekdayPattern == null &&
      !insights.trends.goingWell.any(
        (t) => insights.goalFor(t.habitId) != null,
      );

  /// Whether there is anything to show, so the page leaves no gap.
  static bool shows(InsightsProvider insights) =>
      insights.focus != null ||
      insights.newResult != null ||
      insights.focusSuggestion != null ||
      _calm(insights) ||
      (insights.focusEnabled && insights.trends.tooNew);

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();

    if (insights.focus case final focus?) return _Running(focus: focus);
    if (insights.newResult case final result?) {
      return InsightSection(
        title: loc.focusYours,
        children: [FocusResultCard(result: result, fresh: true)],
      );
    }
    final Widget card;
    if (insights.focusSuggestion case final idea?) {
      card = _Suggestion(idea: idea);
    } else if (_calm(insights)) {
      card = InsightNote(
        icon: 'check',
        title: loc.focusCalmTitle,
        text: loc.focusCalmText,
      );
    } else {
      card = InsightNote(
        icon: 'sparkle-star',
        title: loc.focusFirstTitle,
        text: loc.focusFirstText,
      );
    }
    return InsightSection(title: loc.focusThisWeek, children: [card]);
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({required this.idea});

  final FocusSuggestion idea;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);

    return InsightCard(
      child: Column(
        spacing: 16,
        children: [
          Row(
            children: [
              InsightCircle.emoji(text.emoji(idea.habitId), size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      loc.focusOn(text.habit(idea.habitId)),
                      style: TextStyle(
                        color: cp.text,
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      switch (idea.reason) {
                        FocusReason.driver => loc.focusReasonDriver(
                          idea.done,
                          idea.planned,
                        ),
                        FocusReason.slipping => loc.focusReasonSlipping(
                          idea.done,
                          idea.planned,
                        ),
                      },
                      style: TextStyle(
                        color: insightGrey(cp),
                        fontSize: 14,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          AnswerButtons(
            no: loc.goalCheckInNotNow,
            yes: loc.focusStart,
            strong: true,
            onNo: () => insights.focusNotNow(idea),
            onYes: () => insights.startFocus(idea.habitId, idea.reason),
          ),
        ],
      ),
    );
  }
}

class _Running extends StatelessWidget {
  const _Running({required this.focus});

  final Focus focus;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final n = insights.focusNumbers!;
    final passed = n.days.where((d) => d != FocusDay.ahead).length;
    final before = n.perWeekBefore, othersBefore = n.othersBefore;
    final othersNow = n.othersNow;

    Widget number(String label, String value, String? before) => MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          InsightCaption(label),
          Text(
            value,
            style: TextStyle(
              color: cp.text,
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (before != null) InsightCaption(before),
        ],
      ),
    );

    return InsightSection(
      title: loc.focusYours,
      trailing: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: insights.stopFocus,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              loc.focusStop,
              style: TextStyle(color: insightGrey(cp), fontSize: 14),
            ),
          ),
        ),
      ),
      children: [
        InsightCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              InsightRow(
                leading: InsightCircle.emoji(
                  text.emoji(focus.habitId),
                  size: 56,
                ),
                title: text.habit(focus.habitId),
                text: loc.focusDayOf(
                  (passed + 1).clamp(1, FocusAnalyzer.focusDays),
                  FocusAnalyzer.focusDays,
                ),
              ),
              FocusDays(n.days),
              if (n.planned > 0)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Expanded(
                      child: number(
                        loc.focusDaysDone,
                        loc.focusCountOf(n.done, n.planned),
                        before == null
                            ? null
                            : loc.focusBeforeDays(halves(before)),
                      ),
                    ),
                    if (othersNow != null)
                      Expanded(
                        child: number(
                          loc.focusEverythingElse,
                          '${percentOf(othersNow)}%',
                          othersBefore == null
                              ? null
                              : loc.focusBeforePercent(percentOf(othersBefore)),
                        ),
                      ),
                  ],
                ),
              InsightCaption(loc.focusResultComes(text.day(focus.end))),
            ],
          ),
        ),
      ],
    );
  }
}

/// Opens a result. Without numbers, those are on its page.
class FocusResultCard extends StatelessWidget {
  const FocusResultCard({super.key, required this.result, this.fresh = false});

  final FocusResult result;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());

    return InsightCard(
      onTap: () => openFocusResult(context, result),
      child: InsightRow(
        leading: InsightCircle.emoji(result.icon, size: fresh ? 56 : 42),
        title: focusHeadline(loc, result, text.resultName(result)),
        text: fresh ? loc.focusUp : text.days(result.start, result.end),
        trailing: CardChevron(color: cp.text),
      ),
    );
  }
}

/// Earlier results, the newest first.
class PastFocusResults extends StatelessWidget {
  const PastFocusResults({super.key, required this.results});

  final List<FocusResult> results;

  @override
  Widget build(BuildContext context) => InsightSection(
    title: AppLocalizations.of(context)!.focusPast,
    children: [for (final r in results) FocusResultCard(result: r)],
  );
}
