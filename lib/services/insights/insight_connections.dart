import 'dart:math' as math;

import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/util/date_key.dart';

/// How often one habit was completed on days with and without another.
class PairCounts {
  const PairCounts(
    this.withDone,
    this.withTotal,
    this.withoutDone,
    this.withoutTotal,
  );

  final int withDone;
  final int withTotal;
  final int withoutDone;
  final int withoutTotal;

  int get total => withTotal + withoutTotal;

  double? get withRate => withTotal == 0 ? null : withDone / withTotal;
  double? get withoutRate =>
      withoutTotal == 0 ? null : withoutDone / withoutTotal;

  /// Null when one side has no days.
  double? get gap {
    final a = withRate, b = withoutRate;
    return a == null || b == null ? null : a - b;
  }

  PairCounts get swapped => PairCounts(
    withDone,
    withDone + withoutDone,
    withTotal - withDone,
    withTotal - withDone + withoutTotal - withoutDone,
  );
}

class ConnectionMonth {
  const ConnectionMonth(this.month, this.counts);

  final DateTime month;
  final PairCounts counts;
}

/// "On days with [withId], [habitId] is completed more (or less) often."
class HabitConnection {
  const HabitConnection({
    required this.withId,
    required this.habitId,
    required this.counts,
    required this.months,
  });

  final int withId;
  final int habitId;
  final PairCounts counts;

  /// Oldest first, one per calendar month of the window.
  final List<ConnectionMonth> months;

  double get gap => counts.gap!;
  bool get more => gap > 0;
  PairCounts get reverse => counts.swapped;
  bool involves(int id) => id == withId || id == habitId;

  /// The same for both directions.
  String get pairKey => pairKeyOf(withId, habitId);

  static String pairKeyOf(int a, int b) => a < b ? '$a-$b' : '$b-$a';
}

/// Why a habit has no connection, or that it has one.
enum ConnectionStatus { found, anyDay, tooFewDays, nothingFound }

class ConnectionReport {
  const ConnectionReport({
    required this.from,
    required this.to,
    required this.connections,
    required this.closestDays,
  });

  /// The days looked at, [to] not included.
  final DateTime from;
  final DateTime to;

  /// Largest gap first.
  final List<HabitConnection> connections;

  /// For each fixed-day habit, the most shared days it has with another one.
  final Map<int, int> closestDays;

  int get mostSharedDays => closestDays.values.fold(0, math.max);

  bool get enoughDays => mostSharedDays >= ConnectionAnalyzer.minSharedDays;

  List<HabitConnection> forHabit(int id) =>
      connections.where((c) => c.involves(id)).toList();
}

/// Finds habits that are completed together more or less often than apart. The
/// rules and the simulations behind them are in docs/advanced_stats.md.
class ConnectionAnalyzer {
  const ConnectionAnalyzer._();

  static const int windowDays = 180;
  static const int minSharedDays = 28;
  static const int minSideDays = 8;
  static const double minGap = 0.20;
  static const double chance = 0.01;
  static const double minStandOut = 0.20;
  // days needed on each side before a gap counts towards a habit's average
  static const int _minSideForAverage = 4;
  static const double _eps = 1e-9;

  /// Looks at the [windowDays] days before [end]. [end] is the first day of a
  /// month, so connections change once a month.
  static ConnectionReport analyze(InsightHistory history, DateTime end) {
    final from = addCalendarDays(end, -windowDays);
    final days = history.between(from, end).where((d) => d.logged).toList();
    final ids = [
      for (final id in history.habits.keys)
        if (days.any((d) => d.records[id]?.plannedFixed ?? false)) id,
    ];
    final n = ids.length;

    // per habit and day: -1 not planned, 0 not done, 1 done
    final state = [
      for (final id in ids)
        [
          for (final d in days)
            switch (d.records[id]) {
              final r? when r.plannedFixed => r.completed ? 1 : 0,
              _ => -1,
            },
        ],
    ];

    final counts = List.generate(n, (_) => List<PairCounts?>.filled(n, null));
    final closest = {for (final id in ids) id: 0};
    var compared = 0;
    for (var i = 0; i < n; i++) {
      for (var j = i + 1; j < n; j++) {
        final c = _count(state[i], state[j], 0, days.length);
        counts[i][j] = c;
        counts[j][i] = c.swapped;
        closest[ids[i]] = math.max(closest[ids[i]]!, c.total);
        closest[ids[j]] = math.max(closest[ids[j]]!, c.total);
        if (c.total >= minSharedDays) compared++;
      }
    }

    bool passes(int a, int b) {
      final c = counts[a][b]!;
      if (c.total < minSharedDays) return false;
      if (c.withTotal < minSideDays || c.withoutTotal < minSideDays) {
        return false;
      }
      final gap = c.gap!;
      if (gap.abs() < minGap - _eps) return false;
      if (!_sameInBothHalves(state[a], state[b], c.total, gap)) return false;
      if (fisherExact(c) > chance / compared) return false;

      final others = <double>[];
      for (var k = 0; k < n; k++) {
        if (k == a || k == b) continue;
        for (final other in [counts[a][k]!, counts[k][b]!]) {
          if (other.withTotal >= _minSideForAverage &&
              other.withoutTotal >= _minSideForAverage) {
            others.add(other.gap!);
          }
        }
      }
      final average =
          others.isEmpty ? 0.0 : others.reduce((x, y) => x + y) / others.length;
      final beyond = gap - average;
      return beyond.sign == gap.sign && beyond.abs() >= minStandOut - _eps;
    }

    final found = <HabitConnection>[];
    for (var i = 0; i < n; i++) {
      for (var j = i + 1; j < n; j++) {
        final forward = passes(i, j), back = passes(j, i);
        if (!forward && !back) continue;
        final useForward =
            forward &&
            (!back || counts[i][j]!.gap!.abs() >= counts[j][i]!.gap!.abs());
        final a = useForward ? i : j, b = useForward ? j : i;
        found.add(
          HabitConnection(
            withId: ids[a],
            habitId: ids[b],
            counts: counts[a][b]!,
            months: _months(days, state[a], state[b], from, end),
          ),
        );
      }
    }
    found.sort((x, y) {
      final byGap = y.gap.abs().compareTo(x.gap.abs());
      return byGap != 0 ? byGap : y.counts.total.compareTo(x.counts.total);
    });
    return ConnectionReport(
      from: from,
      to: end,
      connections: found,
      closestDays: closest,
    );
  }

  /// For each fixed-day habit, the most days before [end] it was planned on
  /// together with another one.
  static Map<int, int> sharedDays(InsightHistory history, DateTime end) {
    final days =
        history
            .between(addCalendarDays(end, -windowDays), end)
            .where((d) => d.logged)
            .toList();
    final ids = history.habits.keys.toList();
    final most = {for (final id in ids) id: 0};
    for (var i = 0; i < ids.length; i++) {
      for (var j = i + 1; j < ids.length; j++) {
        final a = ids[i], b = ids[j];
        final shared =
            days
                .where(
                  (d) =>
                      (d.records[a]?.plannedFixed ?? false) &&
                      (d.records[b]?.plannedFixed ?? false),
                )
                .length;
        most[a] = math.max(most[a]!, shared);
        most[b] = math.max(most[b]!, shared);
      }
    }
    return most;
  }

  static PairCounts _count(List<int> a, List<int> b, int from, int to) {
    var both = 0, withA = 0, bOnly = 0, withoutA = 0;
    for (var i = from; i < to; i++) {
      if (a[i] < 0 || b[i] < 0) continue;
      if (a[i] == 1) {
        withA++;
        both += b[i];
      } else {
        withoutA++;
        bOnly += b[i];
      }
    }
    return PairCounts(both, withA, bOnly, withoutA);
  }

  /// Splits the shared days in two and checks the gap points the same way.
  static bool _sameInBothHalves(
    List<int> a,
    List<int> b,
    int shared,
    double gap,
  ) {
    var seen = 0, split = a.length;
    for (var i = 0; i < a.length; i++) {
      if (a[i] < 0 || b[i] < 0) continue;
      if (seen == shared ~/ 2) {
        split = i;
        break;
      }
      seen++;
    }
    final first = _count(a, b, 0, split).gap;
    final second = _count(a, b, split, a.length).gap;
    return first?.sign == gap.sign && second?.sign == gap.sign;
  }

  static List<ConnectionMonth> _months(
    List<InsightDay> days,
    List<int> a,
    List<int> b,
    DateTime from,
    DateTime end,
  ) {
    final months = <ConnectionMonth>[];
    var i = 0;
    for (var m = monthStart(from); m.isBefore(end); m = monthStart(m, 1)) {
      final next = monthStart(m, 1);
      final start = i;
      while (i < days.length && days[i].date.isBefore(next)) {
        i++;
      }
      months.add(ConnectionMonth(m, _count(a, b, start, i)));
    }
    // the window can start on the last days of a month, too few to show
    if (months.length > 6) months.removeRange(0, months.length - 6);
    return months;
  }

  /// Two-sided Fisher exact test: how likely a gap at least this unusual is if
  /// the two habits had nothing to do with each other.
  static double fisherExact(PairCounts c) {
    final r1 = c.withTotal, r2 = c.withoutTotal;
    final k = c.withDone + c.withoutDone, n = r1 + r2;
    double log(int x) =>
        _logChoose(r1, x) + _logChoose(r2, k - x) - _logChoose(n, k);
    final observed = math.exp(log(c.withDone));
    var p = 0.0;
    for (var x = math.max(0, k - r2); x <= math.min(r1, k); x++) {
      final v = math.exp(log(x));
      if (v <= observed * (1 + 1e-7)) p += v;
    }
    return math.min(1, p);
  }

  static final List<double> _logFactorial = [0];

  static double logFactorial(int n) {
    while (_logFactorial.length <= n) {
      _logFactorial.add(_logFactorial.last + math.log(_logFactorial.length));
    }
    return _logFactorial[n];
  }

  static double _logChoose(int n, int k) =>
      logFactorial(n) - logFactorial(k) - logFactorial(n - k);
}
