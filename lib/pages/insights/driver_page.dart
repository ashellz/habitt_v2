import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_connections.dart'
    show PairCounts;
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/driver_card.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

Future<void> openDriver(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => const DriverPage()));

/// All other habits on days with the driver and on days without it.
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
        if (driver.pairs.isNotEmpty)
          InsightSection(
            title: loc.driverHabits,
            caption: loc.driverHabitsCaption(name),
            children: [
              InsightCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 2,
                ),
                child: Column(
                  children: [
                    for (final (i, e) in driver.pairs.entries.indexed) ...[
                      if (i > 0) const InsightDivider(),
                      _PairRow(habitId: e.key, counts: e.value),
                    ],
                  ],
                ),
              ),
            ],
          ),
        if (insights.canFocusDriver)
          NewDefaultButton.primary(
            label: loc.driverFocus,
            onPressed: () {
              insights.startFocus(driver.habitId, FocusReason.driver);
              Navigator.of(context).maybePop();
            },
          ),
      ],
    );
  }
}

class _PairRow extends StatelessWidget {
  const _PairRow({required this.habitId, required this.counts});

  final int habitId;
  final PairCounts counts;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final text = InsightText(context, context.watch<InsightsProvider>());

    Widget bar(double rate, {required bool strong}) => Row(
      spacing: 12,
      children: [
        Expanded(
          child: InsightBar(
            value: rate,
            color: strong ? cp.main : insightFaded(cp),
          ),
        ),
        SizedBox(
          width: 40,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              '${percentOf(rate)}%',
              style: TextStyle(
                color: strong ? cp.text : insightGrey(cp),
                fontSize: 14,
                fontWeight: strong ? FontWeight.w500 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ],
    );

    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            InsightCircle.emoji(text.emoji(habitId)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 4,
                children: [
                  Text(
                    text.habit(habitId),
                    style: TextStyle(
                      color: cp.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  bar(counts.withRate ?? 0, strong: true),
                  bar(counts.withoutRate ?? 0, strong: false),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
