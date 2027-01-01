import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/year_recap/story_clock.dart';
import 'package:habitt/widgets/insights/year_recap/story_parts.dart';
import 'package:habitt/widgets/insights/year_recap/story_sounds.dart';
import 'package:habitt/widgets/stats/consistency_calendar.dart';
import 'package:provider/provider.dart';

/// Every day of the year as a square in its month, filling in from January to December.
class DaysScene extends StatelessWidget {
  const DaysScene({super.key, required this.clock, required this.recap});

  final StoryClock clock;
  final Recap recap;

  static const double _start = .5;
  static const double _month = .13;

  static final List<StoryCue> cues = [
    for (var m = 0; m < 12; m++)
      StoryCue(_start + m * _month, StoryTap.tick, StorySound.tick),
    StoryCue(_start + 12 * _month + .2, StoryTap.medium, StorySound.chime),
  ];

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StoryRise(clock: clock, child: StoryLine(loc.recapStoryDays)),
          StoryRise(
            clock: clock,
            at: .1,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              spacing: 10,
              children: [
                StoryNumber('${recap.loggedDays}', size: 72),
                Flexible(
                  child: StoryLine(
                    loc.insightsOfTotal(recap.totalDays),
                    quiet: true,
                  ),
                ),
              ],
            ),
          ),
          if (recap.perfectDays > 0)
            StoryRise(
              clock: clock,
              at: .3,
              child: StoryLine(
                loc.recapStoryPerfectDays(recap.perfectDays),
                quiet: true,
              ),
            ),
          const SizedBox(height: 14),
          Expanded(
            child: StoryRise(
              clock: clock,
              at: .3,
              child: ExcludeSemantics(
                child: Column(
                  spacing: 8,
                  children: [
                    for (var row = 0; row < 4; row++)
                      Expanded(
                        child: Row(
                          spacing: 20,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var m = row * 3 + 1; m <= row * 3 + 3; m++)
                              Expanded(child: _monthOf(cp, text, m)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _monthOf(ColorProvider cp, InsightText text, int m) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 4,
    children: [
      Text(
        text.shortMonth(DateTime(recap.period.year, m)),
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: TextStyle(color: storyGrey(cp), fontSize: 12, height: 1.2),
      ),
      Expanded(
        child: CustomPaint(
          size: Size.infinite,
          painter: _MonthPainter(
            clock: clock,
            month: DateTime(recap.period.year, m),
            rates: recap.dayRates,
            scale: ConsistencyCalendar.progressScale(cp),
            empty: cp.text.withValues(alpha: .1),
          ),
        ),
      ),
    ],
  );
}

/// A month with Monday first, like the calendars of the recap page.
class _MonthPainter extends CustomPainter {
  _MonthPainter({
    required this.clock,
    required this.month,
    required this.rates,
    required this.scale,
    required this.empty,
  }) : super(repaint: clock.animation);

  final StoryClock clock;
  final DateTime month;
  final Map<DateTime, double> rates;
  final List<Color> scale;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 2.0;
    final cell = math.min(
      (size.width - 6 * gap) / 7,
      (size.height - 5 * gap) / 6,
    );
    final lead = month.weekday - 1;
    final count = DateTime(month.year, month.month + 1, 0).day;
    final paint = Paint();
    void square(Offset center, double side, Color color) => canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: side, height: side),
        const Radius.circular(3),
      ),
      paint..color = color,
    );
    for (var d = 0; d < count; d++) {
      final at = lead + d;
      final center = Offset(
        at % 7 * (cell + gap) + cell / 2,
        at ~/ 7 * (cell + gap) + cell / 2,
      );
      square(center, cell, empty);
      final color = ConsistencyCalendar.colorForProgress(
        rates[DateTime(month.year, month.month, d + 1)] ?? 0,
        scale,
      );
      if (color == null) continue;
      final v = clock.part(
        DaysScene._start + (month.month - 1) * DaysScene._month + d * .012,
        .35,
        Curves.easeOutBack,
      );
      if (v > 0) square(center, cell * v, color);
    }
  }

  @override
  bool shouldRepaint(_MonthPainter old) =>
      old.month != month ||
      old.rates != rates ||
      old.scale != scale ||
      old.empty != empty;
}
