import 'package:flutter/material.dart' hide Focus;
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/driver_card.dart';
import 'package:habitt/widgets/insights/focus_days.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

Future<void> openFocus(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => const FocusPage()));

/// The running focus so far, next to the 4 weeks before.
class FocusPage extends StatelessWidget {
  const FocusPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final focus = insights.focus;
    // it can end while the page is open, also on another device
    if (focus == null) {
      return InsightPage(title: loc.focusYours, children: const []);
    }
    final n = insights.focusNumbers!;
    final day = insights.focusDay!;
    final now = n.rateNow, othersNow = n.othersNow;
    final compared = n.rateBefore != null || n.othersBefore != null;

    return InsightPage(
      title: loc.focusYours,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            children: [
              _DayRing(
                value: day / FocusAnalyzer.focusDays,
                child: InsightCircle.emoji(text.emoji(focus.habitId), size: 72),
              ),
              const SizedBox(height: 16),
              Text(
                text.habit(focus.habitId),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: cp.text,
                  fontSize: 22,
                  height: 1.3,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                loc.focusDayOf(day, FocusAnalyzer.focusDays),
                textAlign: TextAlign.center,
                style: TextStyle(color: insightGrey(cp), fontSize: 16),
              ),
            ],
          ),
        ),
        InsightSection(
          title: loc.focusYourDays,
          caption: loc.focusResultComes(text.day(focus.end)),
          children: [InsightCard(child: FocusDays(n.days))],
        ),
        if (now != null || othersNow != null)
          InsightSection(
            title: loc.focusSoFar,
            caption: compared ? loc.focusCompared : null,
            children: [
              if (now != null)
                _Compared(
                  header: InsightRow(
                    leading: InsightCircle.emoji(text.emoji(focus.habitId)),
                    title: text.habit(focus.habitId),
                    text: loc.focusDoneOn(n.done, n.planned),
                  ),
                  now: now,
                  before: n.rateBefore,
                ),
              if (othersNow != null)
                _Compared(
                  header: Row(
                    spacing: 12,
                    children: [
                      EmojiStack([
                        for (final h in _others(insights, focus).take(4))
                          text.emoji(h),
                      ]),
                      Expanded(
                        child: Text(
                          loc.focusEverythingElse,
                          style: TextStyle(
                            color: cp.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  now: othersNow,
                  before: n.othersBefore,
                ),
            ],
          ),
      ],
    );
  }

  /// The habits that count as everything else.
  static Iterable<int> _others(InsightsProvider insights, Focus focus) =>
      insights.history.habits.values
          .where(
            (h) =>
                h.id != focus.habitId &&
                h.isPaused != true &&
                InsightHistory.scheduleOf(h) == InsightSchedule.fixed,
          )
          .map((h) => h.id);
}

/// How far the two weeks are, around the habit's emoji.
class _DayRing extends StatelessWidget {
  const _DayRing({required this.value, required this.child});

  final double value;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    // the day below says the same
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 92,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: value,
                strokeWidth: 5,
                strokeCap: StrokeCap.round,
                color: cp.main,
                backgroundColor: cp.border,
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

/// Now above before, both as a share of the planned days.
class _Compared extends StatelessWidget {
  const _Compared({
    required this.header,
    required this.now,
    required this.before,
  });

  final Widget header;
  final double now;

  /// Null when too little was logged before.
  final double? before;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return InsightCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          header,
          if (before case final before?)
            RatePair(
              withLabel: loc.now,
              withoutLabel: loc.focusBefore,
              withRate: now,
              withoutRate: before,
            )
          else
            RateBar(label: loc.now, rate: now, color: cp.main),
        ],
      ),
    );
  }
}
