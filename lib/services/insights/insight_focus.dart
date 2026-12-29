import 'package:habitt/models/user_decisions.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/services/insights/insight_trends.dart';
import 'package:habitt/util/date_key.dart';

/// Why a habit is suggested. The names are stored.
enum FocusReason { driver, slipping }

/// A habit worth two weeks of attention.
class FocusSuggestion {
  const FocusSuggestion({
    required this.habitId,
    required this.reason,
    required this.done,
    required this.planned,
  });

  final int habitId;
  final FocusReason reason;

  /// In the last [TrendAnalyzer.periodDays] days.
  final int done;
  final int planned;
}

/// The habit the user picked and the day they did.
class Focus {
  const Focus({
    required this.habitId,
    required this.reason,
    required this.start,
    required this.decidedAt,
  });

  final int habitId;
  final FocusReason reason;
  final DateTime start;

  /// When it was picked. The later one counts on every device.
  final DateTime decidedAt;

  /// The first day after it.
  DateTime get end => addCalendarDays(start, FocusAnalyzer.focusDays);

  Map<String, dynamic> toJson() => {
    'habit': habitId,
    'reason': reason.name,
    'start': dateKey(start),
    'at': decidedAt.toUtc().toIso8601String(),
  };

  factory Focus.fromJson(Map<String, dynamic> j) => Focus(
    habitId: j['habit'] as int,
    reason: FocusReason.values.byName(j['reason'] as String),
    start: DateTime.parse(j['start'] as String),
    decidedAt: DateTime.parse(j['at'] as String),
  );
}

/// One of the 14 days. The names are stored.
enum FocusDay { done, partly, missed, off, ahead }

/// What the days so far look like, before and during a focus.
class FocusNumbers {
  const FocusNumbers({
    required this.days,
    required this.done,
    required this.planned,
    required this.loggedDays,
    required this.othersNow,
    required this.perWeekBefore,
    required this.othersBefore,
  });

  final List<FocusDay> days;

  /// Of the days so far; a partly done one isn't done.
  final int done;
  final int planned;
  final int loggedDays;

  /// Share of all other planned habits done, null if none was planned.
  final double? othersNow;

  /// The 4 weeks before, null when too little of them was logged.
  final double? perWeekBefore;
  final double? othersBefore;
}

enum FocusChange { up, same, down }

/// The numbers of a focus that is over. Saved, so a habit that is deleted
/// later leaves them alone.
class FocusResult {
  const FocusResult({
    required this.habitId,
    required this.name,
    required this.icon,
    required this.reason,
    required this.start,
    required this.decidedAt,
    required this.numbers,
    this.seen = false,
  });

  final int habitId;
  final String name;
  final String icon;
  final FocusReason reason;
  final DateTime start;
  final DateTime decidedAt;
  final FocusNumbers numbers;
  final bool seen;

  DateTime get end => addCalendarDays(start, FocusAnalyzer.focusDays);

  /// The same on every device.
  String get key => '${dateKey(start)}-$habitId';

  bool get tooFewDays => numbers.loggedDays < FocusAnalyzer.minLoggedDays;
  bool get comparable => !tooFewDays && numbers.perWeekBefore != null;

  double get perWeekNow => numbers.done * 7 / FocusAnalyzer.focusDays;

  FocusChange get habitChange => _change(
    perWeekNow - (numbers.perWeekBefore ?? perWeekNow),
    FocusAnalyzer.minDaysAWeek,
  );

  FocusChange get othersChange {
    final now = numbers.othersNow, before = numbers.othersBefore;
    if (now == null || before == null) return FocusChange.same;
    return _change(now - before, FocusAnalyzer.minOthers);
  }

  static FocusChange _change(double by, double least) =>
      by >= least - 1e-9
          ? FocusChange.up
          : by <= -least + 1e-9
          ? FocusChange.down
          : FocusChange.same;

  FocusResult asSeen() => FocusResult(
    habitId: habitId,
    name: name,
    icon: icon,
    reason: reason,
    start: start,
    decidedAt: decidedAt,
    numbers: numbers,
    seen: true,
  );

  Map<String, dynamic> toJson() => {
    'habit': habitId,
    'name': name,
    'icon': icon,
    'reason': reason.name,
    'start': dateKey(start),
    'at': decidedAt.toUtc().toIso8601String(),
    'days': [for (final d in numbers.days) d.name],
    'done': numbers.done,
    'planned': numbers.planned,
    'logged': numbers.loggedDays,
    'others': numbers.othersNow,
    'before': numbers.perWeekBefore,
    'othersBefore': numbers.othersBefore,
    'seen': seen,
  };

  factory FocusResult.fromJson(Map<String, dynamic> j) => FocusResult(
    habitId: j['habit'] as int,
    name: j['name'] as String,
    icon: j['icon'] as String,
    reason: FocusReason.values.byName(j['reason'] as String),
    start: DateTime.parse(j['start'] as String),
    decidedAt: DateTime.parse(j['at'] as String),
    numbers: FocusNumbers(
      days: [
        for (final d in j['days'] as List) FocusDay.values.byName(d as String),
      ],
      done: j['done'] as int,
      planned: j['planned'] as int,
      loggedDays: j['logged'] as int,
      othersNow: (j['others'] as num?)?.toDouble(),
      perWeekBefore: (j['before'] as num?)?.toDouble(),
      othersBefore: (j['othersBefore'] as num?)?.toDouble(),
    ),
    seen: j['seen'] as bool? ?? false,
  );
}

/// Which habit to suggest and how a focus went. Rules in
/// docs/advanced_stats.md.
class FocusAnalyzer {
  const FocusAnalyzer._();

  static const int focusDays = UserDecisions.focusDays;
  static const int baselineDays = 28;
  static const int minBaselineLogged = 10;

  /// Logged days of the 14 below which nothing is compared.
  static const int minLoggedDays = 8;
  static const double minDaysAWeek = 0.5;
  static const double minOthers = 0.05;

  /// A driver done this often has no room to grow.
  static const double enough = 0.85;

  /// The one suggestion for the week that starts on [week]. [directFix] says
  /// which slipping habits have a button of their own, [hidden] what the user
  /// doesn't want to hear about now.
  static FocusSuggestion? suggest({
    required InsightHistory history,
    required DateTime week,
    required int? driverId,
    required List<HabitTrend> slipping,
    required bool Function(int habitId) directFix,
    required bool Function(int habitId, FocusReason reason) hidden,
  }) {
    final driver = history.habits[driverId];
    if (driver != null &&
        driver.isPaused != true &&
        InsightHistory.scheduleOf(driver) == InsightSchedule.fixed &&
        !hidden(driver.id, FocusReason.driver)) {
      final n = TrendAnalyzer.count(
        driver.id,
        history.usedDays(
          addCalendarDays(week, -TrendAnalyzer.periodDays),
          week,
        ),
      );
      if (n.planned > 0 && n.done / n.planned < enough) {
        return FocusSuggestion(
          habitId: driver.id,
          reason: FocusReason.driver,
          done: n.done,
          planned: n.planned,
        );
      }
    }
    for (final t in slipping) {
      if (directFix(t.habitId) || hidden(t.habitId, FocusReason.slipping)) {
        continue;
      }
      return FocusSuggestion(
        habitId: t.habitId,
        reason: FocusReason.slipping,
        done: t.done,
        planned: t.planned,
      );
    }
    return null;
  }

  /// The numbers up to yesterday, or up to the end of a focus that is over.
  static FocusNumbers numbers(InsightHistory history, Focus focus) {
    final id = focus.habitId;
    final so = {
      for (final d in history.between(focus.start, focus.end)) d.date: d,
    };
    final days = <FocusDay>[];
    var done = 0, planned = 0;
    for (var i = 0; i < focusDays; i++) {
      final date = addCalendarDays(focus.start, i);
      if (!date.isBefore(history.today)) {
        days.add(FocusDay.ahead);
        continue;
      }
      final r = so[date]?.records[id];
      if (r?.completed ?? false) {
        done++;
        planned++;
        days.add(FocusDay.done);
      } else if (r?.plannedFixed ?? false) {
        planned++;
        days.add(r!.hasProgress ? FocusDay.partly : FocusDay.missed);
      } else {
        days.add(FocusDay.off);
      }
    }

    final from = addCalendarDays(focus.start, -baselineDays);
    final before = history.usedDays(from, focus.start);
    final compared = history.loggedDays(from, focus.start) >= minBaselineLogged;
    // a habit younger than 4 weeks is only measured since it exists
    final own = [
      for (final d in before)
        if (d.records.containsKey(id)) d,
    ];
    final span =
        own.isEmpty
            ? 0
            : before.where((d) => !d.date.isBefore(own.first.date)).length;
    final ownDone = own.where((d) => d.records[id]!.completed).length;

    return FocusNumbers(
      days: days,
      done: done,
      planned: planned,
      loggedDays: so.values.where((d) => d.logged).length,
      othersNow: _others(id, so.values),
      perWeekBefore: compared && span >= 7 ? ownDone * 7 / span : null,
      othersBefore: compared ? _others(id, before) : null,
    );
  }

  static double? _others(int id, Iterable<InsightDay> days) {
    var done = 0, planned = 0;
    for (final d in days) {
      for (final e in d.records.entries) {
        if (e.key == id || !e.value.plannedFixed) continue;
        planned++;
        if (e.value.completed) done++;
      }
    }
    return planned == 0 ? null : done / planned;
  }
}
