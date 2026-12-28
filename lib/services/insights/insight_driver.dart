import 'dart:math' as math;

import 'package:habitt/services/insights/insight_connections.dart'
    show PairCounts;
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/util/date_key.dart';

/// The habit that goes with clearly better days for all the others. That isn't
/// a cause: see docs/advanced_stats.md for how it may be worded.
class Driver {
  const Driver({
    required this.habitId,
    required this.withRate,
    required this.withoutRate,
    required this.pairs,
  });

  final int habitId;

  /// Average share of the other planned habits done on days with it and on
  /// days without it.
  final double withRate;
  final double withoutRate;

  /// Each other habit on days with and without it, in the app's order.
  final Map<int, PairCounts> pairs;

  double get gap => withRate - withoutRate;
}

class DriverReport {
  const DriverReport({
    required this.from,
    required this.to,
    required this.driver,
    required this.mostDays,
  });

  /// The days looked at, [to] not included.
  final DateTime from;
  final DateTime to;
  final Driver? driver;

  /// The most days any habit could be compared on.
  final int mostDays;
}

/// Compares each habit with all others at once, not pair by pair: a habit that
/// lifts everything raises the average every pair has to stand out from, and
/// hides itself. Rules and simulations in docs/advanced_stats.md.
class DriverAnalyzer {
  const DriverAnalyzer._();

  static const int windowDays = 180;
  static const int minOthers = 3;
  static const int minSideDays = 15;
  static const double minGap = 0.20;
  static const double minErrors = 3;
  static const double minStandOut = 0.15;
  // days needed on each side before a gap counts towards the average
  static const int _minSideForAverage = 4;
  static const double _eps = 1e-9;

  /// Looks at the [windowDays] days before [end], the first day of a month.
  static DriverReport analyze(InsightHistory history, DateTime end) {
    final from = addCalendarDays(end, -windowDays);
    final days = history.between(from, end).where((d) => d.logged).toList();

    final sides = <int, _Sides>{};
    var mostDays = 0;
    for (final id in history.habits.keys) {
      final s = _Sides.of(id, days);
      mostDays = math.max(mostDays, s.all.length);
      if (s.withIt.length >= _minSideForAverage &&
          s.without.length >= _minSideForAverage) {
        sides[id] = s;
      }
    }

    int? best;
    for (final entry in sides.entries) {
      final s = entry.value;
      if (s.withIt.length < minSideDays || s.without.length < minSideDays) {
        continue;
      }
      if (s.gap < minGap - _eps || s.gap < minErrors * s.error) continue;
      if (!s.betterInBothHalves) continue;
      final others = [
        for (final o in sides.entries)
          if (o.key != entry.key) o.value.together,
      ];
      // what the average habit's link would look like for one done this often
      final average = others.isEmpty ? 0.0 : _mean(others) / s.spread;
      if (s.gap - average < minStandOut - _eps) continue;
      if (best == null || s.gap > sides[best]!.gap) best = entry.key;
    }

    return DriverReport(
      from: from,
      to: end,
      mostDays: mostDays,
      driver:
          best == null
              ? null
              : Driver(
                habitId: best,
                withRate: _mean(sides[best]!.withIt),
                withoutRate: _mean(sides[best]!.without),
                pairs: _pairs(history, days, best),
              ),
    );
  }

  /// The most days before [end] any habit could be compared on, for how far a
  /// new user is.
  static int daysSoFar(InsightHistory history, DateTime end) {
    final days =
        history
            .between(addCalendarDays(end, -windowDays), end)
            .where((d) => d.logged)
            .toList();
    return history.habits.keys
        .map((id) => _Sides.of(id, days).all.length)
        .fold(0, math.max);
  }

  static Map<int, PairCounts> _pairs(
    InsightHistory history,
    List<InsightDay> days,
    int driver,
  ) {
    final pairs = <int, PairCounts>{};
    for (final id in history.habits.keys) {
      if (id == driver) continue;
      var both = 0, withIt = 0, only = 0, without = 0;
      for (final d in days) {
        final a = d.records[driver], b = d.records[id];
        if (a == null || b == null || !a.plannedFixed || !b.plannedFixed) {
          continue;
        }
        if (a.completed) {
          withIt++;
          if (b.completed) both++;
        } else {
          without++;
          if (b.completed) only++;
        }
      }
      final counts = PairCounts(both, withIt, only, without);
      if (withIt >= _minSideForAverage && without >= _minSideForAverage) {
        pairs[id] = counts;
      }
    }
    return pairs;
  }
}

double _mean(List<double> v) => v.reduce((a, b) => a + b) / v.length;

/// The other habits' completion on days with and without one habit.
class _Sides {
  _Sides(this.all)
    : withIt = [
        for (final d in all)
          if (d.done) d.share,
      ],
      without = [
        for (final d in all)
          if (!d.done) d.share,
      ];

  factory _Sides.of(int id, List<InsightDay> days) {
    final all = <({bool done, double share})>[];
    for (final day in days) {
      final own = day.records[id];
      if (own == null || !own.plannedFixed) continue;
      var planned = 0, done = 0;
      for (final e in day.records.entries) {
        if (e.key == id || !e.value.plannedFixed) continue;
        planned++;
        if (e.value.completed) done++;
      }
      if (planned < DriverAnalyzer.minOthers) continue;
      all.add((done: own.completed, share: done / planned));
    }
    return _Sides(all);
  }

  final List<({bool done, double share})> all;
  final List<double> withIt;
  final List<double> without;

  late final double gap = _mean(withIt) - _mean(without);

  /// Largest for a habit done on half of its days.
  late final double spread =
      withIt.length * without.length / (all.length * all.length);

  /// How much the habit and the rest move together. Unlike [gap] it isn't
  /// larger just because a habit is done on nearly all days.
  late final double together = gap * spread;

  /// Standard error of [gap].
  late final double error = math.sqrt(
    _variance(withIt) / withIt.length + _variance(without) / without.length,
  );

  bool get betterInBothHalves {
    final middle = all.length ~/ 2;
    return [all.sublist(0, middle), all.sublist(middle)].every((half) {
      final s = _Sides(half);
      return s.withIt.isNotEmpty && s.without.isNotEmpty && s.gap > 0;
    });
  }

  static double _variance(List<double> v) {
    if (v.length < 2) return 0;
    final mean = _mean(v);
    return v.map((x) => (x - mean) * (x - mean)).reduce((a, b) => a + b) /
        (v.length - 1);
  }
}
