import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/util/leave_and_focus.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/insights/carried_habit_row.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/driver_card.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

Future<void> openDriver(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => const DriverPage()));

/// The habits that are done clearly more often on days with the driver.
class DriverPage extends StatelessWidget {
  const DriverPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final driver = insights.driver.driver;
    // it can go while the page is open, when a past day is edited
    if (driver == null) {
      return InsightPage(title: loc.driverTitle, children: const []);
    }
    final name = text.habit(driver.habitId);
    final ratio =
        driver.withoutRate == 0 ? 0 : driver.withRate / driver.withoutRate;

    return InsightPage(
      title: loc.driverTitle,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            children: [
              InsightCircle.emoji(text.emoji(driver.habitId), size: 72),
              const SizedBox(height: 16),
              Text(
                loc.driverGoesWith(name),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: cp.text,
                  fontSize: 22,
                  height: 1.3,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                ratio >= 1.8 && ratio <= 2.3
                    ? loc.driverTwice
                    : loc.driverMore(
                      '${percentOf(driver.withRate)}%',
                      '${percentOf(driver.withoutRate)}%',
                    ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: insightGrey(cp),
                  fontSize: 16,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        InsightBox(
          child: RatePair(
            withLabel: loc.insightsWith(name),
            withoutLabel: loc.driverWithout,
            withRate: driver.withRate,
            withoutRate: driver.withoutRate,
          ),
        ),
        InsightSection(
          title: loc.driverBetterWith,
          caption: loc.driverBetterCaption(name),
          children: [
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                _Legend(color: insightFaded(cp), label: loc.driverEitherWay),
                _Legend(color: cp.main, label: loc.driverMoreWith(name)),
              ],
            ),
            InsightCard(
              fill: true,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              child: Column(
                children: [
                  for (final (i, e) in driver.carried.entries.indexed) ...[
                    if (i > 0) const InsightDivider(),
                    CarriedHabitRow(habitId: e.key, counts: e.value),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (insights.focus case final focus?
            when focus.habitId == driver.habitId)
          InsightCaption(
            loc.focusIsThis(insights.focusDay!, FocusAnalyzer.focusDays),
            textAlign: TextAlign.center,
          )
        else if (insights.canFocusDriver || insights.focus != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              NewDefaultButton.primary(
                label: loc.driverFocus,
                enabled: insights.canFocusDriver,
                onPressed:
                    () => leaveAndFocus(
                      context,
                      driver.habitId,
                      FocusReason.driver,
                    ),
              ),
              if (insights.focus case final other?)
                InsightCaption(
                  loc.focusUntil(
                    text.habit(other.habitId),
                    text.day(other.end),
                  ),
                  textAlign: TextAlign.center,
                ),
            ],
          ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      Flexible(child: InsightCaption(label)),
    ],
  );
}
