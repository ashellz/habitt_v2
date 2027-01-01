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
import 'package:provider/provider.dart';

/// The longest streak of perfect days, drawn like the streak calendar: orange
/// days on a pale band, which shows alone where a day didn't count.
class PerfectScene extends StatelessWidget {
  const PerfectScene({super.key, required this.clock, required this.run});

  final StoryClock clock;
  final PerfectRun run;

  /// A shorter one is nothing to celebrate.
  static const int minDays = 3;

  static bool shows(Recap recap) => (recap.perfectRun?.count ?? 0) >= minDays;

  static const double _start = .6;

  /// Until the last day is there, however many there are.
  static const double _length = 1.4;

  static List<StoryCue> cues(PerfectRun run) {
    final count = math.min(run.days.length, 12);
    return [
      const StoryCue(.2, StoryTap.light),
      for (var i = 0; i < count; i++)
        StoryCue(
          _start + i * _gapOf(run.days.length) * run.days.length / count,
          StoryTap.tick,
          StorySound.pop,
        ),
      const StoryCue(_start + _length, StoryTap.heavy, StorySound.chime),
    ];
  }

  static double _gapOf(int days) => math.min(.1, (_length - .3) / days);

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());

    return StoryFit(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StoryRise(
              clock: clock,
              child: StoryLine(loc.recapPerfectStreak, align: TextAlign.center),
            ),
            const SizedBox(height: 4),
            StoryRise(
              clock: clock,
              at: .15,
              child: StoryNumber(
                loc.insightsDays(run.count),
                size: 84,
                alignment: Alignment.center,
              ),
            ),
            const SizedBox(height: 28),
            ExcludeSemantics(
              child: LayoutBuilder(
                builder: (context, box) {
                  final grid = PerfectGrid.of(run.days.length, box.maxWidth);
                  return CustomPaint(
                    size: grid.size,
                    painter: _RunPainter(
                      clock: clock,
                      days: run.days,
                      grid: grid,
                      color: cp.orange300,
                      band: cp.orange100,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            StoryRise(
              clock: clock,
              at: _start + _length,
              child: StoryLine(
                text.run(run.from, run.to),
                quiet: true,
                align: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The largest days that still fit, a week to a row while there is room.
class PerfectGrid {
  const PerfectGrid._(this.count, this.columns, this.cell, this.gap);

  factory PerfectGrid.of(int count, double width) {
    for (var cell = 45.0; ; cell--) {
      final gap = math.max(3.0, (cell * .16).roundToDouble());
      final columns = math.min(count, width ~/ cell);
      final grid = PerfectGrid._(count, columns, cell, gap);
      if (grid.size.height <= maxHeight || cell <= 3) return grid;
    }
  }

  static const double maxHeight = 180;

  /// On smaller ones it would be a smudge.
  static const double _minForCheck = 23;

  final int count;
  final int columns;
  final double cell;

  /// Between two rows; the days of a row touch.
  final double gap;

  bool get checks => cell >= _minForCheck;
  int get rows => (count / columns).ceil();
  Size get size => Size(columns * cell, rows * (cell + gap) - gap);
}

class _RunPainter extends CustomPainter {
  _RunPainter({
    required this.clock,
    required this.days,
    required this.grid,
    required this.color,
    required this.band,
  }) : super(repaint: clock.animation);

  final StoryClock clock;
  final List<bool> days;
  final PerfectGrid grid;
  final Color color;
  final Color band;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = grid.cell;
    final paint = Paint();
    final check =
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * .065
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
    final gap = PerfectScene._gapOf(days.length);

    for (var row = 0; row < grid.rows; row++) {
      final first = row * grid.columns;
      final count = math.min(grid.columns, days.length - first);
      final top = row * (cell + grid.gap);
      // the band grows along with its days
      final shown =
          count *
          clock.part(PerfectScene._start + first * gap, count * gap + .1);
      if (shown <= 0) continue;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, top, math.max(cell, shown * cell), cell),
          Radius.circular(cell / 2),
        ),
        paint..color = band,
      );
      for (var i = 0; i < count; i++) {
        if (!days[first + i]) continue;
        final v = clock.part(
          PerfectScene._start + (first + i) * gap,
          .3,
          Curves.easeOutBack,
        );
        if (v <= 0) continue;
        final center = Offset((i + .5) * cell, top + cell / 2);
        canvas.drawCircle(
          center,
          (cell / 2 -
                  (cell > 30
                      ? 2
                      : cell > 12
                      ? 1
                      : .5)) *
              v,
          paint..color = color,
        );
        if (!grid.checks) continue;
        final u = cell * .17 * v;
        canvas.drawPath(
          Path()
            ..moveTo(center.dx - u, center.dy + u * .1)
            ..relativeLineTo(u * .7, u * .7)
            ..relativeLineTo(u * 1.35, -u * 1.45),
          check,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RunPainter old) =>
      old.days != days ||
      old.grid.cell != grid.cell ||
      old.color != color ||
      old.band != band;
}
