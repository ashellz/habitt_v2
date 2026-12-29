import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_trends.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/default/answer_buttons.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

/// "sat" or "weekend", as the translated texts ask for it.
String _key(WeekdayPattern pattern) =>
    pattern.isWeekend
        ? 'weekend'
        : const [
          'mon',
          'tue',
          'wed',
          'thu',
          'fri',
          'sat',
          'sun',
        ][pattern.weekdays.single - 1];

String _letter(BuildContext context, int weekday) =>
    MaterialLocalizations.of(context).narrowWeekdays[weekday % 7];

/// A weekday, or the weekend, on which a habit clearly fails, with the offer
/// to make it optional or take it off.
class WeekdaySection extends StatelessWidget {
  const WeekdaySection({
    super.key,
    required this.pattern,
    this.showHabit = true,
  });

  final WeekdayPattern pattern;

  /// Not in the habit's own details.
  final bool showHabit;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final day = _key(pattern);
    String bold(double rate) => NamedSentence.marked('${percentOf(rate)}%');

    final sentence = NamedSentence(
      loc.weekdaySentence(bold(pattern.rate), bold(pattern.otherRate), day),
    );

    return InsightSection(
      title: loc.weekdayTitle(day),
      caption: loc.weekdaySince(text.month(pattern.since)),
      children: [
        InsightBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 18,
            children: [
              if (!showHabit)
                sentence
              else
                Row(
                  children: [
                    InsightCircle.emoji(
                      text.emoji(pattern.habitId),
                      color: cp.bg,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            text.habit(pattern.habitId),
                            style: TextStyle(
                              color: cp.text,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          sentence,
                        ],
                      ),
                    ),
                  ],
                ),
              _WeekdayBars(pattern: pattern),
              if (insights.dayOff case final done?
                  when done.pattern.habitId == pattern.habitId)
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(
                        done.optional
                            ? loc.weekdayOptionalDone(day)
                            : loc.weekdayOffDone(day),
                        style: TextStyle(
                          color: cp.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    NewDefaultButton.secondarySmall(
                      width: null,
                      onPressed: insights.undoDayOff,
                      label: loc.goalCheckInUndo,
                    ),
                  ],
                )
              else if (pattern.daysLeft != null)
                pattern.canBeOptional
                    ? AnswerButtons(
                      no: loc.weekdayTakeOff,
                      yes: loc.weekdayMakeOptional,
                      strong: true,
                      onNo: () => _askOff(context, insights),
                      onYes: () => _askOptional(context, insights),
                    )
                    : NewDefaultButton.secondary(
                      height: AnswerButtons.height,
                      label: loc.weekdayTakeOff,
                      onPressed: () => _askOff(context, insights),
                    ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _askOptional(BuildContext context, InsightsProvider insights) {
    final loc = AppLocalizations.of(context)!;

    return showDialogSheet(
      context: context,
      builder:
          (sheetContext) => NewDefaultDialog(
            title: loc.weekdayOptionalTitle(_key(pattern)),
            desc: loc.optionalHint,
            showCloseButton: true,
            secondaryButtonLabel: loc.cancel,
            primaryButtonLabel: loc.apply,
            onPrimaryButtonPressed: () {
              Navigator.of(sheetContext).pop();
              insights.makeDayOptional(pattern);
            },
          ),
    );
  }

  Future<void> _askOff(BuildContext context, InsightsProvider insights) {
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, insights);
    final left = pattern.daysLeft!;

    return showDialogSheet(
      context: context,
      builder:
          (sheetContext) => NewDefaultDialog(
            title: loc.weekdayOffTitle(_key(pattern)),
            desc: loc.weekdayOffText(text.habit(pattern.habitId), left.length),
            showCloseButton: true,
            secondaryButtonLabel: loc.cancel,
            primaryButtonLabel: loc.apply,
            onPrimaryButtonPressed: () {
              Navigator.of(sheetContext).pop();
              insights.takeDayOff(pattern);
            },
            child: _DaysLeft(left),
          ),
    );
  }
}

class _WeekdayBars extends StatelessWidget {
  const _WeekdayBars({required this.pattern});

  final WeekdayPattern pattern;

  static const double _height = 72;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    Widget column(int weekday) {
      final rate = pattern.rates[weekday - 1];
      final weak = pattern.weekdays.contains(weekday);
      final style = TextStyle(
        color: weak ? cp.text : insightGrey(cp),
        fontSize: 13,
        fontWeight: weak ? FontWeight.w500 : FontWeight.w400,
      );
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (rate != null)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${percentOf(rate)}%', style: style),
            ),
          const SizedBox(height: 6),
          Container(
            width: 34,
            // a day that never worked still shows
            height: rate == null ? 0 : (rate * _height).clamp(4, _height),
            decoration: BoxDecoration(
              color: weak ? cp.main : insightFaded(cp),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(height: 8),
          Text(_letter(context, weekday), style: style),
        ],
      );
    }

    // the sentence above has both numbers
    return ExcludeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 8,
        children: [for (var d = 1; d <= 7; d++) Expanded(child: column(d))],
      ),
    );
  }
}

class _DaysLeft extends StatelessWidget {
  const _DaysLeft(this.days);

  final List<int> days;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final names = MaterialLocalizations.of(context).narrowWeekdays;

    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var d = 1; d <= 7; d++)
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: days.contains(d) ? cp.main : null,
                border:
                    days.contains(d)
                        ? null
                        : Border.all(color: cp.border, width: 2),
                shape: BoxShape.circle,
              ),
              child: Text(
                names[d % 7],
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: days.contains(d) ? Colors.black : insightGrey(cp),
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
