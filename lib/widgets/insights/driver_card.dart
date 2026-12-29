import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/driver_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_driver.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/habit_tint_card.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/insight_tones.dart';
import 'package:habitt/widgets/insights/tap_card.dart';
import 'package:provider/provider.dart';

/// The habit that goes with clearly better days, or how long it takes to know.
/// Never says that it is the reason, see docs/advanced_stats.md.
class DriverSection extends StatelessWidget {
  const DriverSection({super.key, this.main = false});

  /// The first thing on the page, in the habit's colour.
  final bool main;

  /// Days with it and days without it.
  static const int neededDays = DriverAnalyzer.minSideDays * 2;

  static bool waiting(InsightsProvider insights) =>
      insights.driver.driver == null &&
      insights.driver.mostDays < neededDays &&
      _possible(insights);

  /// With only a few habits there is no "everything else" to compare with, and
  /// waiting would never end.
  static bool _possible(InsightsProvider insights) {
    if (insights.driverDays > 0) return true;
    final fixed = insights.history.habits.values.where(
      (h) => InsightHistory.scheduleOf(h) == InsightSchedule.fixed,
    );
    return fixed.length > DriverAnalyzer.minOthers &&
        !insights.connections.enoughDays;
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final report = insights.driver;
    final driver = report.driver;

    if (driver == null) {
      final days = insights.driverDays.clamp(0, neededDays);
      // drivers are worked out on the 1st
      final enough = days == neededDays;
      return InsightSection(
        title: loc.driverTitle,
        children: [
          InsightBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InsightRow(
                  leading: InsightCircle.icon(
                    'heatmap',
                    color: cp.bg,
                    border: true,
                  ),
                  title: loc.driverWaitTitle,
                  text:
                      enough
                          ? loc.insightsComparedOn(
                            text.day(monthStart(insights.history.today, 1)),
                          )
                          : loc.driverWaitText,
                ),
                if (!enough) ...[
                  const SizedBox(height: 14),
                  InsightBar(value: days / neededDays),
                  const SizedBox(height: 8),
                  InsightCaption(loc.driverWaitDays(days, neededDays)),
                ],
              ],
            ),
          ),
        ],
      );
    }

    final name = text.habit(driver.habitId);
    final content = Column(
      spacing: 16,
      children: [
        InsightRow(
          leading: InsightCircle.emoji(text.emoji(driver.habitId)),
          title: loc.driverGoesWith(name),
          trailing: CardChevron(color: cp.text),
        ),
        CarriedHabits(driver),
      ],
    );
    return InsightSection(
      title: loc.driverTitle,
      caption: text.compared(report.from, report.to),
      children: [
        if (main)
          HabitTintCard(
            emoji: text.emoji(driver.habitId),
            onTap: () => openDriver(context),
            child: content,
          )
        else
          InsightCard(onTap: () => openDriver(context), child: content),
      ],
    );
  }
}

/// The habits that are done more often on days with [driver], in one line.
class CarriedHabits extends StatelessWidget {
  const CarriedHabits(this.driver, {super.key});

  final Driver driver;

  @override
  Widget build(BuildContext context) {
    final text = InsightText(context, context.watch<InsightsProvider>());

    return Row(
      spacing: 12,
      children: [
        EmojiStack([
          for (final id in driver.carried.keys.take(4)) text.emoji(id),
        ]),
        Expanded(
          child: Text(
            AppLocalizations.of(
              context,
            )!.driverCardHabits(driver.carried.length),
            style: TextStyle(
              color: InsightTones.of(context).text,
              fontSize: 14,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

/// Overlapping circles, the first one on the left.
class EmojiStack extends StatelessWidget {
  const EmojiStack(this.emojis, {super.key});

  final List<String> emojis;

  static const double _size = 30;
  static const double _ring = 2;
  static const double _step = 24;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return SizedBox(
      width: _step * (emojis.length - 1) + _size + _ring * 2,
      height: _size + _ring * 2,
      child: Stack(
        children: [
          for (final (i, e) in emojis.indexed)
            PositionedDirectional(
              start: i * _step,
              child: Container(
                padding: const EdgeInsets.all(_ring),
                decoration: BoxDecoration(
                  color: InsightSurface.of(context) ?? cp.bg,
                  shape: BoxShape.circle,
                ),
                child: InsightCircle.emoji(e, size: _size),
              ),
            ),
        ],
      ),
    );
  }
}

/// Two labelled bars, the second one fainter.
class RatePair extends StatelessWidget {
  const RatePair({
    super.key,
    required this.withLabel,
    required this.withoutLabel,
    required this.withRate,
    required this.withoutRate,
  });

  final String withLabel;
  final String withoutLabel;
  final double withRate;
  final double withoutRate;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Column(
      spacing: 12,
      children: [
        RateBar(label: withLabel, rate: withRate, color: cp.main),
        RateBar(
          label: withoutLabel,
          rate: withoutRate,
          color: insightFaded(cp),
        ),
      ],
    );
  }
}
