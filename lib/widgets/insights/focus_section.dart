import 'package:flutter/material.dart' hide Focus;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/driver_page.dart';
import 'package:habitt/pages/insights/focus_ideas_page.dart';
import 'package:habitt/pages/insights/focus_page.dart';
import 'package:habitt/pages/insights/focus_result_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/widgets/default/answer_buttons.dart';
import 'package:habitt/services/insights/insight_driver.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/insights/habit_tint_card.dart';
import 'package:habitt/widgets/insights/driver_card.dart';
import 'package:habitt/widgets/insights/focus_days.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/insight_tones.dart';
import 'package:habitt/widgets/insights/tap_card.dart';
import 'package:provider/provider.dart';

/// The one thing to work on: the running focus, a result that wasn't opened,
/// this week's idea, or that nothing needs work. Nothing when other findings
/// on the page speak for themselves.
class FocusSection {
  const FocusSection._();

  static bool _calm(InsightsProvider insights) =>
      insights.trends.comparable &&
      insights.trends.slipping.isEmpty &&
      insights.nothingToFocusOn &&
      insights.weekdayPattern == null &&
      !insights.goalHabits.any((id) => insights.goalFor(id) != null);

  /// What to show now. The cards keep what they were built with, so one can
  /// still fade out after its focus has ended.
  static Widget? of(InsightsProvider insights) {
    if (insights.focus case final focus?) {
      return _Running(
        focus: focus,
        day: insights.focusDay!,
        numbers: insights.focusNumbers!,
      );
    }
    if (insights.newResult case final result?) return _Result(result);
    if (insights.focusSuggestion case final idea?) {
      return _Suggestion(
        idea: idea,
        driver:
            idea.reason == FocusReason.driver ? insights.driver.driver : null,
        more: insights.focusIdeas.length > 1,
      );
    }
    if (_calm(insights)) return const _Note(calm: true);
    if (insights.focusEnabled && insights.trends.tooNew) {
      return const _Note(calm: false);
    }
    return null;
  }
}

class _Result extends StatelessWidget {
  const _Result(this.result);

  final FocusResult result;

  @override
  Widget build(BuildContext context) => InsightSection(
    title: AppLocalizations.of(context)!.focusYours,
    children: [FocusResultCard(result: result, fresh: true)],
  );
}

/// Nothing needs work, or there are too few days to tell.
class _Note extends StatelessWidget {
  const _Note({required this.calm});

  final bool calm;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return InsightSection(
      title: loc.focusThisWeek,
      children: [
        if (calm)
          InsightNote(
            // a circle of its own
            leading: ExcludeSemantics(
              child: SvgPicture.asset(
                insightIcon('completed'),
                width: 42,
                height: 42,
              ),
            ),
            title: loc.focusCalmTitle,
            text: loc.focusCalmText,
          )
        else
          InsightNote(
            icon: 'sparkle-star',
            title: loc.focusFirstTitle,
            text: loc.focusFirstText,
          ),
      ],
    );
  }
}

/// Why [idea] is worth two weeks, in numbers.
String focusReason(AppLocalizations loc, FocusSuggestion idea) => switch (idea
    .reason) {
  FocusReason.driver => loc.focusReasonDriver(idea.done, idea.planned),
  FocusReason.slipping => loc.focusReasonSlipping(idea.done, idea.planned),
  FocusReason.low => loc.focusReasonLow(idea.done, idea.planned),
};

class _Suggestion extends StatelessWidget {
  const _Suggestion({
    required this.idea,
    required this.driver,
    required this.more,
  });

  final FocusSuggestion idea;

  /// When the idea is the habit that goes with better days.
  final Driver? driver;

  /// Whether there are other ideas.
  final bool more;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final driver = this.driver;

    final habit = Row(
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
              Builder(
                builder:
                    (context) => Text(
                      // its numbers are on the driver's page
                      driver == null
                          ? focusReason(loc, idea)
                          : loc.focusDriverShort,
                      style: TextStyle(
                        color: InsightTones.of(context).text,
                        fontSize: 14,
                        height: 1.35,
                      ),
                    ),
              ),
            ],
          ),
        ),
        if (driver != null) ...[
          const SizedBox(width: 12),
          CardChevron(color: cp.text),
        ],
      ],
    );

    final card = HabitTintCard(
      emoji: text.emoji(idea.habitId),
      child: Column(
        spacing: 16,
        children: [
          if (driver == null)
            habit
          else
            TapCard(
              onTap: () => openDriver(context),
              child: Column(
                spacing: 16,
                children: [
                  habit,
                  const InsightDivider(),
                  CarriedHabits(driver),
                ],
              ),
            ),
          Builder(
            builder:
                (context) => AnswerButtons(
                  no: loc.goalCheckInNotNow,
                  yes: loc.focusStart,
                  strong: true,
                  noColor: InsightTones.of(context).button,
                  onNo: () => insights.focusNotNow(idea),
                  onYes: () => insights.startFocus(idea.habitId, idea.reason),
                ),
          ),
        ],
      ),
    );

    return InsightSection(
      title: driver == null ? loc.focusThisWeek : loc.driverTitle,
      trailing:
          more
              ? Semantics(
                button: true,
                child: NewDefaultButton.secondarySmall(
                  width: null,
                  label: loc.focusOther,
                  onPressed: () => openFocusIdeas(context),
                ),
              )
              : null,
      children: [card],
    );
  }
}

/// The two weeks at a glance. How they compare is on [FocusPage].
class _Running extends StatelessWidget {
  const _Running({
    required this.focus,
    required this.day,
    required this.numbers,
  });

  final Focus focus;
  final int day;
  final FocusNumbers numbers;

  Future<void> _stop(BuildContext context) {
    final cp = context.read<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.read<InsightsProvider>();

    return showDialogSheet(
      context: context,
      builder:
          (sheetContext) => NewDefaultDialog(
            title: loc.focusStopTitle,
            desc: loc.focusStopText,
            secondaryButtonLabel: loc.cancel,
            primaryButtonLabel: loc.focusStop,
            primaryButtonColor: cp.fail,
            onPrimaryButtonPressed: () {
              Navigator.of(sheetContext).pop();
              insights.stopFocus();
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final n = numbers;

    return InsightSection(
      title: loc.focusYours,
      trailing: Semantics(
        button: true,
        child: NewDefaultButton.secondarySmall(
          label: loc.focusStop,
          onPressed: () => _stop(context),
        ),
      ),
      children: [
        HabitTintCard(
          emoji: text.emoji(focus.habitId),
          onTap: () => openFocus(context),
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
                text: loc.focusDayOf(day, FocusAnalyzer.focusDays),
                trailing: CardChevron(color: cp.text),
              ),
              Semantics(
                label:
                    n.planned > 0 ? loc.focusDoneOn(n.done, n.planned) : null,
                child: FocusDays(n.days),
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

    final row = InsightRow(
      leading: InsightCircle.emoji(result.icon, size: fresh ? 56 : 42),
      title: focusHeadline(loc, result, text.resultName(result)),
      text: fresh ? loc.focusUp : text.days(result.start, result.end),
      trailing: CardChevron(color: cp.text),
    );
    void open() => openFocusResult(context, result);
    return fresh
        ? HabitTintCard(emoji: result.icon, onTap: open, child: row)
        : InsightCard(onTap: open, child: row);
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
