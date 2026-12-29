import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/widgets/default/answer_buttons.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/linked_habits.dart';
import 'package:habitt/widgets/insights/placeholder_bar.dart';
import 'package:provider/provider.dart';

/// The advice sections of Insights without Plus: their shapes, the same for
/// everyone, so they never hint at whether something slips.
class LockedAdvice extends StatelessWidget {
  const LockedAdvice({super.key});

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    // none of these may start on what it hides
    final answers = {
      if (insights.driver.driver case final d?) d.habitId,
      if (insights.weekdayPattern case final w?) w.habitId,
      for (final t in insights.trends.goingWell) t.habitId,
      for (final t in insights.trends.slipping) t.habitId,
    };
    final pool = insights.lockedPool(answers: answers);

    Widget habit(int i) => ExcludeSemantics(
      child: ShufflingCircle([
        for (var j = i; j < pool.length; j += 4) pool[j],
      ], color: cp.bg),
    );
    Widget row(Widget leading, double title, double text, {Widget? trailing}) =>
        Row(
          children: [
            leading,
            const SizedBox(width: 14),
            Expanded(
              child: LockedValue(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PlaceholderBar(title, height: 12, strong: true),
                    PlaceholderBar(text),
                  ],
                ),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing],
          ],
        );
    Widget button() => Expanded(
      child: Container(
        height: AnswerButtons.height,
        decoration: ShapeDecoration(
          color: PlaceholderBar.color(cp),
          shape: const StadiumBorder(),
        ),
      ),
    );
    final buttons = ExcludeSemantics(
      child: Row(spacing: 8, children: [button(), button()]),
    );
    Widget box(List<Widget> children) => InsightBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: children,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 32,
      children: [
        if (insights.focusEnabled)
          InsightSection(
            title: loc.focusThisWeek,
            children: [
              box([row(habit(0), .42, .84), buttons]),
            ],
          ),
        InsightSection(
          title: loc.trendsGoingWell,
          children: [
            box([
              row(habit(1), .42, .84),
              const InsightDivider(),
              row(habit(2), .42, .84),
            ]),
          ],
        ),
        InsightSection(
          title: loc.trendsSlipping,
          children: [
            box([
              row(
                habit(3),
                .4,
                .8,
                trailing: const ExcludeSemantics(
                  child: PlaceholderBar(38, height: 12, strong: true),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cp.bg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    const LockedValue(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PlaceholderBar(.7, height: 12, strong: true),
                          PlaceholderBar(.5),
                        ],
                      ),
                    ),
                    buttons,
                  ],
                ),
              ),
              if (insights.focusEnabled)
                row(
                  InsightCircle.icon('notifications', color: cp.bg),
                  .6,
                  .8,
                  trailing: ExcludeSemantics(
                    child: Container(
                      width: 56,
                      height: 32,
                      decoration: ShapeDecoration(
                        color: PlaceholderBar.color(cp),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                ),
            ]),
          ],
        ),
        InsightSection(
          title: loc.weekdaysYours,
          children: [
            box([row(habit(0), .42, .84), _bars(cp)]),
          ],
        ),
        InsightSection(
          title: loc.driverTitle,
          children: [
            box([
              row(habit(1), .42, .84),
              LockedValue(
                name: loc.driverTitle,
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [PlaceholderBar(1), PlaceholderBar(.6)],
                ),
              ),
            ]),
          ],
        ),
      ],
    );
  }

  Widget _bars(ColorProvider cp) => ExcludeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 8,
      children: [
        for (final height in const [58.0, 66.0, 50.0, 62.0, 54.0, 60.0, 48.0])
          Expanded(
            child: Center(
              heightFactor: 1,
              child: Container(
                width: 34,
                height: height,
                decoration: BoxDecoration(
                  color: PlaceholderBar.color(cp),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
