import 'dart:io';

import 'package:awesome_notifications/awesome_notifications_method_channel.dart';
import 'package:awesome_notifications/awesome_notifications_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/hive/hive_adapters.dart';
import 'package:habitt/hive/hive_registrar.g.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/models/habit_notification_time.dart';
import 'package:habitt/services/miss_nudge.dart';
import 'package:habitt/services/notification_service.dart';
import 'package:habitt/util/date_key.dart';
import 'package:hive_ce/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime _normalize(DateTime date) => DateTime(date.year, date.month, date.day);

String _dayKey(DateTime date) =>
    _normalize(date).toIso8601String().split('T').first;

String _key(DateTime d) => _dayKey(d);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Box<Habit> habitBox;
  late Box<Day> daysBox;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('miss_nudge_habit_test');
    Hive.init(tempDir.path);
    Hive.registerAdapters();
    Hive.registerAdapter(ScheduleTypeAdapter());
    Hive.registerAdapter(PremadeHabitTypeAdapter());
    Hive.registerAdapter(HabitTrackingTypeAdapter());
    Hive.registerAdapter(HabitNotificationTimeAdapter());
    Hive.registerAdapter(LegacyHabitTrackingTypeAdapter());
    habitBox = await Hive.openBox<Habit>('habits');
    daysBox = await Hive.openBox<Day>('days');
  });

  setUp(() async {
    final today = _normalize(DateTime.now());
    SharedPreferences.setMockInitialValues({
      'lastNotificationSyncDate': _dayKey(today),
      'daySnapshotsSanitized_v1': true,
      'dateJoined': addCalendarDays(today, -400).toIso8601String(),
    });
    await habitBox.clear();
    await daysBox.clear();
  });

  tearDownAll(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  Future<HabitProvider> createInitializedProvider() async {
    final provider = HabitProvider();
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (!provider.isInitialized) {
      if (DateTime.now().isAfter(deadline)) {
        fail('HabitProvider.init did not complete');
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    return provider;
  }

  final today = _normalize(DateTime.now());

  Future<void> recordDay(DateTime date, Habit habit) async {
    await daysBox.put(
      _dayKey(date),
      Day(date: date, habits: [habit.copy()], timestamp: DateTime.now()),
    );
  }

  Habit habit({List<int> weekdays = const [], bool completed = false}) => Habit(
    id: 1,
    name: 'Run',
    iconPath: '',
    categoryId: 0,
    scheduleType: weekdays.isEmpty ? ScheduleType.daily : ScheduleType.weekly,
    selectedDaysAWeek: weekdays,
    completed: completed,
    createdAt: addCalendarDays(today, -100),
  );

  /// Every planned day done but the ones in [missed], as days ago.
  Future<void> history(Habit h, {Set<int> missed = const {}}) async {
    for (var i = 1; i <= 30; i++) {
      final day = addCalendarDays(today, -i);
      final days = h.selectedDaysAWeek;
      if (days.isNotEmpty && !days.contains(day.weekday)) continue;
      await recordDay(day, h.copy()..completed = !missed.contains(i));
    }
  }

  int weekdayAgo(int days) => addCalendarDays(today, -days).weekday;

  test('daily, missed yesterday: says yesterday, today', () async {
    final provider = await createInitializedProvider();
    await history(habit(), missed: {1});
    expect(provider.nextNudge(habit()), MissNudge(day: today, yesterday: true));
  });

  test('planned today and two days ago: says last time', () async {
    final provider = await createInitializedProvider();
    final h = habit(weekdays: [weekdayAgo(0), weekdayAgo(2)]);
    await history(h, missed: {2});
    expect(provider.nextNudge(h), MissNudge(day: today, yesterday: false));
  });

  test('not on a day it isn’t planned', () async {
    final provider = await createInitializedProvider();
    // planned the day before yesterday and in 5 days, not today
    final h = habit(weekdays: [weekdayAgo(2)]);
    await history(h, missed: {2});
    expect(
      provider.nextNudge(h),
      MissNudge(day: addCalendarDays(today, 5), yesterday: false),
    );
  });

  test('none after two misses, or for a paused habit', () async {
    final provider = await createInitializedProvider();
    await history(habit(), missed: {1, 2});
    expect(provider.nextNudge(habit()), isNull);
    await history(habit(), missed: {1});
    expect(provider.nextNudge(habit()..isPaused = true), isNull);
  });

  test('logging yesterday later takes the nudge back', () async {
    final provider = await createInitializedProvider();
    await history(habit(), missed: {1});
    await recordDay(addCalendarDays(today, -1), habit(completed: true));
    expect(
      provider.nextNudge(habit()),
      MissNudge(day: addCalendarDays(today, 1), yesterday: true),
    );
  });

  test('taking a weekday off leaves past days as they were', () async {
    final provider = await createInitializedProvider();
    final h = habit()..notificationsEnabled = false;
    await habitBox.put(1, h);
    provider.habits
      ..clear()
      ..add(h);
    await history(h, missed: {1, 8});
    final before = {
      for (final k in daysBox.keys) k: daysBox.get(k)!.toMap().toString(),
    };
    final stamp = h.timestamps['selectedDaysAWeek'];

    provider.updateHabit(
      h.copy()
        ..scheduleType = ScheduleType.weekly
        ..selectedDaysAWeek = [
          for (var d = 1; d <= 7; d++)
            if (d != weekdayAgo(1)) d,
        ],
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));

    for (final MapEntry(:key, :value) in before.entries) {
      if (key == _dayKey(today)) continue;
      expect(daysBox.get(key)!.toMap().toString(), value, reason: '$key');
    }
    final edited = provider.habits.single;
    expect(edited.selectedDaysAWeek, hasLength(6));
    // what backup and sync merge by
    expect(edited.timestamps['selectedDaysAWeek'], isNot(stamp));
  });

  test('a nudge changes only the text of that day’s first reminder', () async {
    const channel = MethodChannel('awesome_notifications');
    final real = AwesomeNotificationsPlatform.instance;
    AwesomeNotificationsPlatform.instance = MethodChannelAwesomeNotifications();
    addTearDown(() => AwesomeNotificationsPlatform.instance = real);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var created = <Map<Object?, Object?>>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'createNewNotification') {
        created.add(call.arguments as Map<Object?, Object?>);
      }
      return switch (call.method) {
        'listAllSchedules' => <Object?>[],
        _ => true,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final tomorrow = addCalendarDays(today, 1);
    final h =
        habit()
          ..notificationsEnabled = true
          ..notificationTimes = [
            HabitNotificationTime(id: 1, minutesOfDay: 20 * 60),
            HabitNotificationTime(id: 2, minutesOfDay: 8 * 60),
          ];
    Future<List<Map<Object?, Object?>>> schedule(MissNudge? nudge) async {
      created = [];
      NotificationService.missNudgeOf = (_) => nudge;
      await NotificationService.rescheduleHabitNotifications(
        habit: h,
        appearsOnDay: (_, _) => true,
      );
      return created;
    }

    Map<Object?, Object?> content(Map<Object?, Object?> n) =>
        n['content']! as Map<Object?, Object?>;
    final usual = await schedule(null);
    final nudged = await schedule(MissNudge(day: tomorrow, yesterday: true));
    NotificationService.missNudgeOf = null;

    expect(usual, isNotEmpty);
    expect(nudged, hasLength(usual.length));
    final different = <int>[];
    for (var i = 0; i < usual.length; i++) {
      expect(content(nudged[i])['id'], content(usual[i])['id']);
      expect('${nudged[i]['schedule']}', '${usual[i]['schedule']}');
      // the usual texts vary by themselves
      if ('${content(nudged[i])['body']}'.startsWith('You missed it')) {
        different.add(i);
      }
    }
    expect(different, hasLength(1));
    final changed = nudged[different.single];
    expect(content(changed)['body'], startsWith('You missed it yesterday.'));
    final at = changed['schedule']! as Map<Object?, Object?>;
    expect((at['day'], at['hour']), (tomorrow.day, 8));
  });
}
