import 'package:flutter/material.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/widgets/insights/driver_card.dart';
import 'package:habitt/widgets/insights/focus_section.dart';
import 'package:provider/provider.dart';

/// The top of Insights: the focus or this week's idea, and what drives the
/// days. When one takes the other's place it fades over and the page below
/// slides along.
class AdviceBlock extends StatelessWidget {
  const AdviceBlock({super.key});

  @override
  Widget build(BuildContext context) {
    final insights = context.watch<InsightsProvider>();
    final focus = FocusSection.of(insights);
    final hasDriver =
        insights.driver.driver != null && !insights.suggestsDriver;
    // the most useful thing on the page while there is nothing to start or finish
    final driverFirst =
        hasDriver &&
        insights.focus == null &&
        insights.newResult == null &&
        insights.focusSuggestion == null;
    final sections = [
      if (driverFirst) const DriverSection(main: true),
      if (focus != null) focus,
      if (hasDriver && !driverFirst) const DriverSection(),
    ];
    final duration =
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 400);

    return AnimatedSize(
      duration: duration,
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: duration,
        // one after the other, so two texts never overlap
        switchInCurve: const Interval(.4, 1, curve: Curves.easeOut),
        switchOutCurve: const Interval(.6, 1, curve: Curves.easeOut),
        layoutBuilder:
            (current, previous) => Stack(
              children: [
                for (final old in previous)
                  Positioned(
                    key: old.key,
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(child: ExcludeSemantics(child: old)),
                  ),
                if (current != null) current,
              ],
            ),
        child: Column(
          key: ValueKey((
            insights.focus?.habitId,
            insights.newResult?.key,
            insights.focusSuggestion?.habitId,
            hasDriver,
            sections.length,
          )),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final section in sections)
              Padding(
                padding: const EdgeInsets.only(bottom: 32),
                child: section,
              ),
          ],
        ),
      ),
    );
  }
}
