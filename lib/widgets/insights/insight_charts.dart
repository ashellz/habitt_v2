import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/services/insights/insight_forecast.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/stats/consistency_calendar.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// Completion per month, 0-100, with one month in the full accent. A month
/// without data has no bar.
class MonthTrendChart extends StatelessWidget {
  const MonthTrendChart({super.key, required this.trend, this.highlight});

  final List<TrendMonth> trend;
  final DateTime? highlight;

  static const double _height = 132;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final dense = trend.length > 8;
    final grey = insightGrey(cp);
    // opaque, so the grid lines don't show through the bars
    final faded = Color.alphaBlend(
      cp.main.withValues(alpha: cp.isDark ? .4 : .24),
      insightFill(cp),
    );

    return Semantics(
      label: [
        for (final t in trend)
          '${text.month(t.month)}: '
              '${t.percent == null ? loc.insightsNothingLogged : '${t.percent}%'}',
      ].join(', '),
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 40,
              height: _height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final step in const [0, 50, 100])
                    Positioned(
                      top: (100 - step) / 100 * _height - 9,
                      child: Text(
                        '$step%',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(color: grey, fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                spacing: 8,
                children: [
                  SizedBox(
                    height: _height,
                    child: Stack(
                      children: [
                        for (final y in const [0.0, .5, 1.0])
                          Align(
                            alignment: Alignment(0, y * 2 - 1),
                            child: Container(height: 1, color: cp.border),
                          ),
                        Positioned.fill(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (final t in trend)
                                Expanded(
                                  child: Center(
                                    heightFactor: 1,
                                    child: Container(
                                      width: dense ? 14 : 30,
                                      height: (t.percent ?? 0) / 100 * _height,
                                      decoration: BoxDecoration(
                                        color:
                                            t.month == highlight
                                                ? cp.main
                                                : faded,
                                        borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(dense ? 4 : 8),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      for (final t in trend)
                        Expanded(
                          child: _AxisLabel(
                            dense
                                ? text.shortMonth(t.month).characters.first
                                : text.shortMonth(t.month),
                            color: t.month == highlight ? cp.text : grey,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AxisLabel extends StatelessWidget {
  const _AxisLabel(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, style: TextStyle(color: color, fontSize: 13)),
  );
}

/// Both rates of a connection for each month.
class ConnectionMonthsChart extends StatelessWidget {
  const ConnectionMonthsChart({
    super.key,
    required this.months,
    required this.habit,
  });

  final List<ConnectionMonth> months;
  final String habit;

  static const double _height = 110;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());

    Widget bar(double? rate, Color color) => Container(
      width: 16,
      height: (rate ?? 0) * _height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
      ),
    );

    Widget legend(String label, Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        Flexible(child: InsightCaption(label)),
      ],
    );

    String spoken(double? rate) => rate == null ? '–' : '${percentOf(rate)}%';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: [
            for (final m in months)
              '${text.month(m.month)}: '
                  '${loc.insightsWith(habit)} ${spoken(m.counts.withRate)}, '
                  '${loc.insightsWithout(habit)} '
                  '${spoken(m.counts.withoutRate)}',
          ].join('; '),
          child: ExcludeSemantics(
            child: Column(
              spacing: 8,
              children: [
                Container(
                  height: _height + 1,
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: cp.border)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final m in months)
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            spacing: 4,
                            children: [
                              bar(m.counts.withRate, cp.main),
                              bar(m.counts.withoutRate, insightFaded(cp)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    for (final m in months)
                      Expanded(
                        child: _AxisLabel(
                          text.shortMonth(m.month),
                          color: insightGrey(cp),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        ExcludeSemantics(
          child: Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              legend(loc.insightsWith(habit), cp.main),
              legend(loc.insightsWithout(habit), insightFaded(cp)),
            ],
          ),
        ),
      ],
    );
  }
}

/// The days of one month, coloured like the consistency calendar.
class RecapMonthDays extends StatelessWidget {
  const RecapMonthDays({
    super.key,
    required this.month,
    required this.rates,
    this.scale,
  });

  /// In place of the accent's, for a locked calendar.
  final List<Color>? scale;

  final DateTime month;

  /// Days that are missing here don't count, such as those before the user
  /// started.
  final Map<DateTime, double> rates;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final locale = Localizations.localeOf(context).toString();
    final scale = this.scale ?? ConsistencyCalendar.progressScale(cp);
    final lead = month.weekday - 1;
    final count = DateTime(month.year, month.month + 1, 0).day;

    Widget day(int number) {
      if (number < 1 || number > count) return const SizedBox(height: 38);
      final rate = rates[DateTime(month.year, month.month, number)];
      final full = rate != null && rate >= 1;
      return Center(
        child: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color:
                rate == null
                    ? null
                    : ConsistencyCalendar.colorForProgress(rate, scale) ??
                        cp.habitBg,
          ),
          child: Text(
            '$number',
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.4),
            style: TextStyle(
              color:
                  full
                      ? const Color(0xFF0C0C0C)
                      : rate == null
                      ? cp.lightGreyText
                      : cp.text,
              fontSize: 15,
            ),
          ),
        ),
      );
    }

    return ExcludeSemantics(
      child: Column(
        spacing: 8,
        children: [
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _AxisLabel(
                    capitalized(
                      // 1 January 2024 was a Monday
                      DateFormat.E(locale).format(DateTime(2024, 1, 1 + i)),
                    ),
                    color: insightGrey(cp),
                  ),
                ),
            ],
          ),
          for (var week = 0; week * 7 < lead + count; week++)
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(child: day(week * 7 + i + 1 - lead)),
              ],
            ),
        ],
      ),
    );
  }
}

/// Twelve small months, three in a row.
class RecapYearDays extends StatelessWidget {
  const RecapYearDays({
    super.key,
    required this.year,
    required this.rates,
    this.scale,
  });

  /// In place of the accent's, for a locked calendar.
  final List<Color>? scale;

  final int year;
  final Map<DateTime, double> rates;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final text = InsightText(context, context.watch<InsightsProvider>());
    final scale = this.scale ?? ConsistencyCalendar.progressScale(cp);

    Widget month(int m) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        InsightCaption(text.shortMonth(DateTime(year, m))),
        AspectRatio(
          aspectRatio: 7 / 6,
          child: CustomPaint(
            painter: _MiniMonthPainter(
              month: DateTime(year, m),
              rates: rates,
              scale: scale,
              empty: cp.habitBg,
            ),
          ),
        ),
      ],
    );

    return ExcludeSemantics(
      child: Column(
        spacing: 16,
        children: [
          for (var row = 0; row < 4; row++)
            Row(
              spacing: 16,
              children: [
                for (var i = 1; i <= 3; i++)
                  Expanded(child: month(row * 3 + i)),
              ],
            ),
        ],
      ),
    );
  }
}

class _MiniMonthPainter extends CustomPainter {
  const _MiniMonthPainter({
    required this.month,
    required this.rates,
    required this.scale,
    required this.empty,
  });

  final DateTime month;
  final Map<DateTime, double> rates;
  final List<Color> scale;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 2.0;
    final cell = (size.width - 6 * gap) / 7;
    final lead = month.weekday - 1;
    final count = DateTime(month.year, month.month + 1, 0).day;
    for (var d = 0; d < count; d++) {
      final at = lead + d;
      final rate = rates[DateTime(month.year, month.month, d + 1)] ?? 0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            at % 7 * (cell + gap),
            at ~/ 7 * (cell + gap),
            cell,
            cell,
          ),
          const Radius.circular(3),
        ),
        Paint()
          ..color = ConsistencyCalendar.colorForProgress(rate, scale) ?? empty,
      );
    }
  }

  @override
  bool shouldRepaint(_MiniMonthPainter old) =>
      old.month != month ||
      old.rates != rates ||
      old.scale.last != scale.last ||
      old.empty != empty;
}

/// One dot for each planned day of the month: done, likely, and the rest.
class MonthForecastDots extends StatelessWidget {
  const MonthForecastDots({super.key, required this.forecast});

  final MonthForecast forecast;

  static const int _perRow = 16;
  static const double _gap = 5;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final f = forecast;
    final more = f.likely - f.done;
    final soft = cp.main.withValues(alpha: cp.isDark ? .34 : .28);

    Widget dot(double size, Color? color) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border:
            color == null ? Border.all(color: cp.disabled, width: 1.5) : null,
      ),
    );
    Widget key(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 7,
      children: [dot(10, color), Flexible(child: InsightCaption(label))],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        ExcludeSemantics(
          child: LayoutBuilder(
            builder: (context, box) {
              // rounded down, or the last one of a row could wrap
              final size =
                  ((box.maxWidth - _gap * (_perRow - 1)) / _perRow)
                      .floorToDouble();
              return Wrap(
                spacing: _gap,
                runSpacing: _gap,
                children: [
                  for (var i = 0; i < f.planned; i++)
                    dot(
                      size,
                      i < f.done
                          ? cp.main
                          : i < f.likely
                          ? soft
                          : null,
                    ),
                ],
              );
            },
          ),
        ),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            if (f.done > 0) key(cp.main, loc.insightsDoneCount(f.done)),
            if (more > 0) key(soft, loc.insightsAboutMore(more)),
          ],
        ),
      ],
    );
  }
}
