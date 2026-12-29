import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/util/date_key.dart';

import 'insights_factory.dart';

/// Ready-made histories for simulations: [habits] daily habits with the ids 1
/// to [habits], a day for each from [from] up to [to].
InsightHistory simulatedHistory({
  required int habits,
  required DateTime from,
  required DateTime to,
  required List<bool> Function(DateTime date) done,
}) {
  InsightRecord record(bool done) => InsightRecord(
    schedule: InsightSchedule.fixed,
    planned: true,
    completed: done,
    hasProgress: done,
    optional: false,
    target: 0,
  );
  final days = <InsightDay>[];
  for (var d = from; d.isBefore(to); d = addCalendarDays(d, 1)) {
    final day = done(d);
    days.add(
      InsightDay(
        date: d,
        logged: day.contains(true),
        records: {for (var i = 0; i < habits; i++) i + 1: record(day[i])},
      ),
    );
  }
  return InsightHistory.of(days, [
    for (var i = 1; i <= habits; i++) insightHabit(i, 'H$i'),
  ], to);
}
