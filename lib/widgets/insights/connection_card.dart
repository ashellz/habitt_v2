import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/connection_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/linked_habits.dart';
import 'package:habitt/widgets/insights/tap_card.dart';
import 'package:provider/provider.dart';

int percentOf(double rate) => (rate * 100).round();

/// "On days with Walk, you complete Read more often", names bold.
String connectionSentence(
  AppLocalizations loc,
  String first,
  String second, {
  required bool more,
}) {
  final a = NamedSentence.marked(first), b = NamedSentence.marked(second);
  return more ? loc.insightsMoreOften(a, b) : loc.insightsLessOften(a, b);
}

/// The two habits, overlapping and joined by a link.
class ConnectionPair extends StatelessWidget {
  const ConnectionPair({super.key, required this.connection, this.size = 38});

  final HabitConnection connection;
  final double size;

  @override
  Widget build(BuildContext context) {
    final text = InsightText(context, context.watch<InsightsProvider>());

    return LinkedHabits(
      left: [text.emoji(connection.withId)],
      right: [text.emoji(connection.habitId)],
      size: size,
    );
  }
}

/// A rate as a bar, with its label and the number above.
class RateBar extends StatelessWidget {
  const RateBar({
    super.key,
    required this.label,
    required this.rate,
    required this.color,
    this.days,
  });

  final String label;

  /// "81 of 115 days", on a line of its own.
  final String? days;
  final double rate;
  final Color color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Row(
          children: [
            Expanded(
              child:
                  days == null
                      ? InsightCaption(label)
                      : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            label,
                            style: TextStyle(
                              color: context.watch<ColorProvider>().text,
                              fontSize: 15,
                            ),
                          ),
                          InsightCaption(days!),
                        ],
                      ),
            ),
            const SizedBox(width: 12),
            Text(
              '${percentOf(rate)}%',
              style: TextStyle(
                color: context.watch<ColorProvider>().text,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        InsightBar(value: rate, color: color),
      ],
    ),
  );
}

/// How often a habit is done on days with and without [habit].
class WithWithoutBars extends StatelessWidget {
  const WithWithoutBars({
    super.key,
    required this.habit,
    required this.counts,
    this.showDays = false,
  });

  final String habit;
  final PairCounts counts;
  final bool showDays;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    Widget bar(String label, double rate, int done, int total, Color color) =>
        RateBar(
          label: label,
          days: showDays ? loc.insightsDaysOf(done, total) : null,
          rate: rate,
          color: color,
        );

    return Column(
      spacing: showDays ? 20 : 12,
      children: [
        bar(
          loc.insightsWith(habit),
          counts.withRate ?? 0,
          counts.withDone,
          counts.withTotal,
          cp.main,
        ),
        bar(
          loc.insightsWithout(habit),
          counts.withoutRate ?? 0,
          counts.withoutDone,
          counts.withoutTotal,
          insightFaded(cp),
        ),
      ],
    );
  }
}

/// A connection in a list. Opens its page.
class ConnectionCard extends StatelessWidget {
  const ConnectionCard({super.key, required this.connection});

  final HabitConnection connection;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final first = text.habit(connection.withId);

    return InsightCard(
      onTap: () => openConnection(context, connection),
      child: Column(
        spacing: 16,
        children: [
          Row(
            children: [
              ConnectionPair(connection: connection),
              const SizedBox(width: 12),
              Expanded(
                child: NamedSentence(
                  connectionSentence(
                    loc,
                    first,
                    text.habit(connection.habitId),
                    more: connection.more,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              CardChevron(color: cp.text),
            ],
          ),
          WithWithoutBars(habit: first, counts: connection.counts),
        ],
      ),
    );
  }
}

Future<void> openConnection(BuildContext context, HabitConnection connection) =>
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ConnectionPage(connection: connection)),
    );
