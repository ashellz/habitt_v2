import 'dart:convert';

import 'package:habitt/models/backup_data.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/util/day_merge.dart';

// Pure functions over whole sets of habits and days, for the first sync of a
// device. Nothing here touches Hive.

/// What one side holds, for "Which data do you want to keep?".
class DataSummary {
  const DataSummary({required this.habitCount, this.lastChange});

  final int habitCount;
  final DateTime? lastChange;
}

DataSummary summarize(BackupData data) {
  DateTime? last;
  void see(DateTime? time) {
    if (time != null && (last == null || time.isAfter(last!))) last = time;
  }

  for (final habit in data.habits) {
    see(habit.createdAt);
    habit.timestamps.values.forEach(see);
  }
  for (final day in data.days) {
    for (final habit in day.habits) {
      habit.timestamps.values.forEach(see);
    }
  }
  return DataSummary(
    habitCount: data.habits.where((h) => h.isDeleted != true).length,
    lastChange: last,
  );
}

bool isEmptyData(BackupData data) =>
    data.habits.isEmpty && data.days.every((d) => d.habits.isEmpty);

/// [base] with [deltas] (oldest first) merged in, as detached copies.
BackupData combineData(BackupData base, List<BackupData> deltas) {
  final habits = {for (final h in base.habits) h.id: h};
  final days = {for (final d in base.days) _dayKey(d): d};
  var dateJoined = base.dateJoined;
  var devices = base.devices;
  var profile = base.profile;
  var decisions = base.decisions;

  for (final delta in deltas) {
    for (final incoming in delta.habits) {
      final existing = habits[incoming.id];
      habits[incoming.id] =
          existing == null ? incoming : existing.merge(incoming);
    }
    for (final incoming in delta.days) {
      final key = _dayKey(incoming);
      final merged = mergeDaySnapshot(
        local: days[key],
        incoming: incoming,
        // needs the full habit list; applied when this is written to Hive
        countingForDay: (habits) => habits,
      );
      if (merged != null) days[key] = merged;
    }
    if (delta.dateJoined.isBefore(dateJoined)) dateJoined = delta.dateJoined;
    final theirs = delta.devices;
    if (theirs != null) devices = devices?.mergedWith(theirs) ?? theirs;
    final theirProfile = delta.profile;
    if (theirProfile != null) {
      profile = profile?.merge(theirProfile) ?? theirProfile;
    }
    final theirDecisions = delta.decisions;
    if (theirDecisions != null) {
      decisions = decisions?.merge(theirDecisions) ?? theirDecisions;
    }
  }

  return BackupData(
    version: base.version,
    metadata: base.metadata,
    habits: habits.values.toList(),
    days: days.values.toList(),
    dateJoined: dateJoined,
    devices: devices,
    profile: profile,
    decisions: decisions,
  );
}

/// Whether both hold the same habits and the same history, so there is nothing
/// to ask. Days without any progress are left out: every device fills those in
/// on its own. The devices, the user's name and photo and their decisions
/// don't count.
bool sameData(BackupData a, BackupData b) => _content(a) == _content(b);

// Change times and streaks are worked out per device, and a habit's progress
// is compared through its days.
const _ignoredHabitFields = {
  'timestamps',
  'streak',
  'longestStreak',
  'completed',
  'skipped',
  'amountCompleted',
  'durationCompleted',
  'timesCompletedThisWeek',
  'timesCompletedThisMonth',
  'lastCustomUpdate',
  'insightPopstonedUntil',
  'healthSessions',
  'healthManualOverride',
  'dayGoal',
};

String _content(BackupData data) {
  final habits = [
    for (final h in data.habits)
      if (h.isDeleted != true)
        {
          for (final e in h.toMap().entries)
            if (!_ignoredHabitFields.contains(e.key)) e.key: e.value,
          // without their ids, which each device makes up itself
          'notificationTimes': [
            for (final time in h.toMap()['notificationTimes'] as List? ?? [])
              {...time as Map}..remove('id'),
          ],
        },
  ]..sort((x, y) => (x['id'] as int).compareTo(y['id'] as int));

  final days = <String, List<Object>>{};
  for (final day in data.days) {
    final progress = [
      for (final h in day.habits)
        if (_hasProgress(h))
          [
            h.id,
            h.completed,
            h.skipped,
            h.amountCompleted,
            h.durationCompleted,
          ],
    ]..sort((x, y) => (x.first as int).compareTo(y.first as int));
    if (progress.isNotEmpty) days[_dayKey(day)] = progress;
  }
  return jsonEncode([
    habits,
    for (final key in days.keys.toList()..sort()) [key, days[key]],
  ]);
}

bool _hasProgress(Habit h) =>
    h.completed ||
    h.skipped ||
    h.amountCompleted > 0 ||
    h.durationCompleted > 0;

String _dayKey(Day day) =>
    DateTime(
      day.date.year,
      day.date.month,
      day.date.day,
    ).toIso8601String().split('T').first;
