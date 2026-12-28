import 'package:flutter/foundation.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/util/date_key.dart';

/// How a past day of a habit went, for [MissNudge.plan].
enum NudgeDay {
  /// Not planned that day.
  off,

  /// Completed, or at least started.
  done,
  missed,

  /// Paused or not created yet: what was before doesn't count.
  inactive,
}

/// The planned day after a single missed one, when a reminder may say so. See
/// docs/advanced_stats.md.
@immutable
class MissNudge {
  const MissNudge({required this.day, required this.yesterday});

  final DateTime day;

  /// The missed day was the day before [day].
  final bool yesterday;

  /// How far reminders are scheduled ahead.
  static const int horizonDays = 7;

  // two occurrences of a habit planned once a month, on the 31st
  static const int _lookBackDays = 130;

  /// The next nudge of a habit, assuming that nothing more gets done from now
  /// on: finishing the habit schedules its reminders again. So it also comes
  /// when the app isn't opened after the miss.
  ///
  /// [planned] is the schedule itself. A habit that shows again every day
  /// until it is done ([carriesOver]) is planned on those days too.
  static MissNudge? plan({
    required DateTime today,
    required NudgeDay Function(DateTime day) past,
    required bool doneToday,
    required bool Function(DateTime day) planned,
    bool carriesOver = false,
  }) {
    // misses in a row, null before the habit was done once
    int? misses;
    DateTime? lastMiss;
    void miss(DateTime day) {
      if (misses != null) misses = misses! + 1;
      lastMiss = day;
    }

    bool carried() => carriesOver && (misses ?? 0) > 0;

    for (var i = _lookBackDays; i > 0; i--) {
      final day = addCalendarDays(today, -i);
      switch (past(day)) {
        case NudgeDay.done:
          misses = 0;
        case NudgeDay.missed:
          miss(day);
        case NudgeDay.off:
          if (carried()) miss(day);
        case NudgeDay.inactive:
          misses = null;
      }
    }
    for (var i = 0; i < horizonDays; i++) {
      final day = addCalendarDays(today, i);
      if (i == 0 && doneToday) {
        misses = 0;
        continue;
      }
      if (!planned(day) && !carried()) continue;
      if (misses == 1) {
        return MissNudge(
          day: day,
          yesterday: calendarDaysBetween(lastMiss!, day) == 1,
        );
      }
      miss(day);
    }
    return null;
  }

  /// The reminder's text. [own] for a notification of its own later that day.
  String text(AppLocalizations loc, {bool own = false}) =>
      own
          ? (yesterday ? loc.missNudgeYesterdayOwn : loc.missNudgeLastTimeOwn)
          : (yesterday ? loc.missNudgeYesterday : loc.missNudgeLastTime);

  /// When a nudge without a reminder comes, by the habit's time of day.
  static int hourFor(int categoryId) => switch (categoryId) {
    morningCategory => 12,
    afternoonCategory => 16,
    _ => 18,
  };

  static const int morningCategory = 2;
  static const int afternoonCategory = 3;

  @override
  bool operator ==(Object other) =>
      other is MissNudge && other.day == day && other.yesterday == yesterday;

  @override
  int get hashCode => Object.hash(day, yesterday);

  @override
  String toString() => '${dateKey(day)}${yesterday ? 'y' : 'l'}';
}
