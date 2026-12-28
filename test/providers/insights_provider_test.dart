import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/hive/hive_adapters.dart';
import 'package:habitt/hive/hive_registrar.g.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/user_decisions.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/services/insights/insights_store.dart';
import 'package:habitt/util/date_key.dart';
import 'package:hive_ce/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/habit_factory.dart';
import '../fixtures/insights_factory.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late Box<Habit> habitBox;
  late Box<Day> daysBox;
  late SharedPreferences prefs;
  late HabitProvider habits;
  var hasPlus = true;
  var canBuy = true;

  // the real clock: HabitProvider fills in days up to it
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('insights_provider_test');
    Hive.init(dir.path);
    Hive.registerAdapters();
    Hive.registerAdapter(ScheduleTypeAdapter());
    Hive.registerAdapter(PremadeHabitTypeAdapter());
    Hive.registerAdapter(HabitTrackingTypeAdapter());
    Hive.registerAdapter(HabitNotificationTimeAdapter());
    Hive.registerAdapter(LegacyHabitTrackingTypeAdapter());
    habitBox = await Hive.openBox<Habit>('habits');
    daysBox = await Hive.openBox<Day>('days');
  });

  tearDownAll(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Future<void> settle() => Future<void>.delayed(
    InsightsProvider.settleTime + const Duration(milliseconds: 100),
  );

  Future<InsightsProvider> boot({
    Map<Habit, bool Function(DateTime)>? done,
  }) async {
    hasPlus = true;
    canBuy = true;
    SharedPreferences.setMockInitialValues({
      'lastNotificationSyncDate': dateKey(today),
      'daySnapshotsSanitized_v1': true,
      'daySnapshotsSlimmed_v1': true,
      'dateJoined': addCalendarDays(today, -240).toIso8601String(),
      'play_completion_sound': false,
    });
    prefs = await SharedPreferences.getInstance();
    await habitBox.clear();
    await daysBox.clear();
    final sample = done ?? sampleHabits();
    for (final h in sample.keys) {
      await habitBox.put(h.id, h);
    }
    for (final d in insightDays(addCalendarDays(today, -240), today, sample)) {
      await daysBox.put(dateKey(d.date), d);
    }
    habits = HabitProvider();
    await habits.firstLoadDone;
    final p = InsightsProvider(
      store: InsightsStore(prefs),
      readHasPlus: () => hasPlus,
      canBuyPlus: canBuy,
      focusEnabled: true,
    )..attachHabitProvider(habits);
    addTearDown(p.dispose);
    return p;
  }

  test('nothing is calculated until a screen asks', () async {
    final p = await boot();
    expect(p.homeNews(freeCardAllowed: true), isNull);
    expect(p.builds, 0);
    p.warmUp();
    expect(p.builds, 1);
    p.latestRecap;
    p.connections;
    p.forecast;
    p.breaks;
    p.driver;
    p.trends;
    p.weekdayPattern;
    expect(p.builds, 1);
  });

  test('editing a past day gives new results, today changes nothing', () async {
    final p = await boot();
    final before = p.latestRecap!.completed;
    var notified = 0;
    p.addListener(() => notified++);

    final yesterday = daysBox.get(dateKey(today))!;
    await daysBox.put(dateKey(today), yesterday);
    await settle();
    expect(notified, 0);
    expect(p.builds, 1);

    final key = daysBox.keys.lastWhere(
      (k) =>
          DateTime.parse(k as String).isBefore(DateTime(now.year, now.month)) &&
          daysBox.get(k)!.habits.any((h) => !h.completed),
    );
    final day = daysBox.get(key)!;
    day.habits.firstWhere((h) => !h.completed).completed = true;
    await daysBox.put(
      key,
      Day(date: day.date, habits: day.habits, timestamp: DateTime.now()),
    );
    await settle();
    expect(notified, 1);
    expect(p.latestRecap!.completed, before + 1);
    expect(p.builds, 2);
  });

  group('a focus from another device', () {
    UserDecisions pick(int habit) => UserDecisions(
      focus: FocusPick(
        habitId: habit,
        reason: 'driver',
        start: today,
        at: DateTime.now().toUtc(),
      ),
    );

    test('shows at once', () async {
      final p = await boot();
      p.warmUp();
      expect(p.focus, isNull);
      var notified = 0;
      p.addListener(() => notified++);
      p.store.decisions.merge(pick(1), full: false);
      expect(notified, greaterThan(0));
      expect(p.focus?.habitId, 1);
    });

    test('waits for a habit that comes later', () async {
      final p = await boot();
      p.warmUp();
      p.store.decisions.merge(pick(99), full: false);
      expect(p.focus, isNull);
      expect(p.store.focus?.habitId, 99, reason: 'hidden, not stopped');

      final other = habits.habits.first;
      await habitBox.put(
        99,
        buildTestHabit(id: 99, name: 'late', createdAt: other.createdAt),
      );
      await habits.init();
      await settle();
      expect(p.focus?.habitId, 99);
    });

    for (final (what, change) in <(String, void Function(Habit))>[
      ('deleted', (h) => h.isDeleted = true),
      ('paused', (h) => h.isPaused = true),
    ]) {
      test('ends for a $what habit', () async {
        final p = await boot();
        p.warmUp();
        p.store.decisions.merge(pick(1), full: false);
        change(habits.habits.firstWhere((h) => h.id == 1));
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        habits.notifyListeners();
        await settle();
        expect(p.focus, isNull);
        expect(p.store.focus, isNull);
      });
    }
  });

  test('deleting a habit drops its connections', () async {
    final p = await boot();
    expect(p.connections.connections.map((c) => c.pairKey), contains('1-2'));
    expect(p.statusFor(1), ConnectionStatus.found);
    expect(p.statusFor(6), ConnectionStatus.anyDay);
    habits.habits.firstWhere((h) => h.id == 1).isDeleted = true;
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    habits.notifyListeners();
    await settle();
    expect(p.connections.connections.where((c) => c.involves(1)), isEmpty);
    expect(p.statusFor(1), isNull);
  });

  group('Home card', () {
    test('recap first, then a connection, then nothing', () async {
      final p = await boot();
      p.warmUp();
      final recap = p.homeNews(freeCardAllowed: true)!;
      expect(recap, isA<RecapNews>());
      p.dismissCard(recap);
      final connection = p.homeNews(freeCardAllowed: true)!;
      expect(connection, isA<ConnectionNews>());
      // dismissing is not reading: the Calendar still calls it new
      expect(p.hasNews, isTrue);
      p.markConnectionsSeen();
      expect(p.homeNews(freeCardAllowed: true), isNull);
      // visiting Insights doesn't open the recap
      expect(p.hasNewRecap, isTrue);
      expect(p.hasNewConnections, isFalse);
      p.markRecapSeen((recap as RecapNews).recap.period);
      expect(p.hasNews, isFalse);
    });

    test('without Plus: the recap only, and only when asks may show', () async {
      final p = await boot();
      p.warmUp();
      hasPlus = false;
      expect(p.hasNews, isFalse);
      expect(p.homeNews(freeCardAllowed: false), isNull);
      final card = p.homeNews(freeCardAllowed: true)!;
      expect(card, isA<RecapNews>());
      p.dismissCard(card);
      expect(p.homeNews(freeCardAllowed: true), isNull);
    });
  });

  test('buying Plus redraws once', () async {
    final p = await boot();
    hasPlus = false;
    p.refreshAccess();
    var notified = 0;
    p.addListener(() => notified++);
    p.refreshAccess();
    expect(notified, 0);
    hasPlus = true;
    p.refreshAccess();
    expect(notified, 1);
  });

  test('a new user: no recap, no connections, honest progress', () async {
    final p = await boot(
      done: {insightHabit(1, 'Read', createdAt: today): (_) => false},
    );
    expect(p.latestRecap, isNull);
    expect(p.connections.enoughDays, isFalse);
    expect(p.statusFor(1), ConnectionStatus.tooFewDays);
    expect(p.forecast, isNull);
    expect(p.breaks.values.any((b) => b.comesBackLate), isFalse);
    expect(p.driver.driver, isNull);
    expect(p.trends.comparable, isFalse);
    expect(p.weekdayPattern, isNull);
  });
}
