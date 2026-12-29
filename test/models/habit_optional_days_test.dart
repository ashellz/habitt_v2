import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/hive/hive_adapters.dart';
import 'package:habitt/hive/hive_registrar.g.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:hive_ce/hive.dart';

import '../fixtures/habit_factory.dart';

void main() {
  final saturday = DateTime(2026, 11, 28);
  final sunday = DateTime(2026, 11, 29);

  group('isOptionalOn', () {
    test('only on the picked days', () {
      final habit = buildTestHabit(optionalDays: [6]);
      expect(habit.isOptionalOn(saturday), isTrue);
      expect(habit.isOptionalOn(sunday), isFalse);
    });

    test('every day when wholly optional', () {
      expect(buildTestHabit(optional: true).isOptionalOn(sunday), isTrue);
    });

    test('nothing without fixed weekdays', () {
      // an older version changed the schedule and left the days behind
      final habit = buildTestHabit(
        scheduleType: ScheduleType.weekly,
        weeklyTarget: 3,
        optionalDays: [6],
      );
      expect(habit.isOptionalOn(saturday), isFalse);
    });
  });

  group('resolveOptional', () {
    ({bool optional, List<int> days}) resolve(
      List<int> days, {
      bool optional = false,
      ScheduleType type = ScheduleType.weekly,
      List<int> planned = const [1, 3, 6],
    }) => Habit.resolveOptional(
      optional: optional,
      days: days,
      scheduleType: type,
      selectedDaysAWeek: planned,
    );

    test('keeps only planned days, sorted', () {
      final r = resolve([7, 6, 1]);
      expect(
        [r.optional, r.days],
        [
          false,
          [1, 6],
        ],
      );
    });

    test('all planned days is the same as always', () {
      final r = resolve([1, 3, 6, 7]);
      expect([r.optional, r.days], [true, isEmpty]);
    });

    test('no fixed weekdays, no days', () {
      final r = resolve([6], planned: []);
      expect([r.optional, r.days], [false, isEmpty]);
      expect(resolve([6], type: ScheduleType.monthly).days, isEmpty);
    });
  });

  test('survives copy, forDay and toMap/fromMap', () {
    final habit = buildTestHabit(optionalDays: [6, 7]);
    expect(habit.copy().optionalDays, [6, 7]);
    expect(habit.forDay().optionalDays, [6, 7]);
    expect(Habit.fromMap(habit.toMap()).optionalDays, [6, 7]);
    expect(Habit.fromMap(habit.toMap(forDay: true)).optionalDays, [6, 7]);
  });

  test('a backup from before it has none', () {
    final map = buildTestHabit(optional: true).toMap()..remove('optionalDays');
    final habit = Habit.fromMap(map);
    expect(habit.optional, isTrue);
    expect(habit.optionalDays, isEmpty);
  });

  test('survives Hive', () async {
    final dir = await Directory.systemTemp.createTemp('optional_days');
    Hive
      ..init(dir.path)
      ..registerAdapters()
      ..registerAdapter(ScheduleTypeAdapter())
      ..registerAdapter(PremadeHabitTypeAdapter())
      ..registerAdapter(HabitTrackingTypeAdapter())
      ..registerAdapter(HabitNotificationTimeAdapter())
      ..registerAdapter(LegacyHabitTrackingTypeAdapter());
    var box = await Hive.openBox<Habit>('habits');
    await box.put(1, buildTestHabit(optionalDays: [2]));
    await box.close();
    box = await Hive.openBox<Habit>('habits');
    expect(box.get(1)!.optionalDays, [2]);
    await Hive.close();
    await dir.delete(recursive: true);
  });

  group('merge', () {
    final old = DateTime.utc(2026, 11, 1);
    Habit base() => buildTestHabit(
      timestamps: {'optional': old, 'optionalDays': old},
      optionalDays: [],
    );

    test('an edit reaches the other device, either way round', () {
      final edited = base();
      edited.updateHabit(edited.copy()..optionalDays = [6]);
      expect(base().merge(edited).optionalDays, [6]);
      expect(edited.merge(base()).optionalDays, [6]);
    });

    test('the newer choice wins as a whole', () async {
      final days = base();
      days.updateHabit(days.copy()..optionalDays = [6]);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final always = base();
      always.updateHabit(always.copy()..optional = true);
      for (final merged in [days.merge(always), always.merge(days)]) {
        expect([merged.optional, merged.optionalDays], [true, isEmpty]);
      }
    });

    test('an older app version passing it on does not clear it', () {
      final edited = base();
      edited.updateHabit(edited.copy()..optionalDays = [6]);
      // it keeps every timestamp but not the value it doesn't know
      final echo = Habit.fromMap(edited.toMap()..remove('optionalDays'));
      expect(edited.merge(echo).optionalDays, [6]);
      expect(echo.merge(edited).optionalDays, [6]);
    });
  });
}
