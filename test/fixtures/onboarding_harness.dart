import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/hive/hive_adapters.dart';
import 'package:habitt/hive/hive_registrar.g.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/plus_plan.dart';
import 'package:habitt/providers/calendar_provider.dart';
import 'package:habitt/providers/category_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/habit_stats_provider.dart';
import 'package:habitt/providers/language_provider.dart';
import 'package:habitt/providers/notifications_provider.dart';
import 'package:habitt/providers/preferences_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/providers/stats_provider.dart';
import 'package:habitt/providers/sync_devices_provider.dart';
import 'package:habitt/providers/theme_provider.dart';
import 'package:habitt/providers/timer_provider.dart';
import 'package:habitt/util/date_key.dart';
import 'package:habitt/util/onboarding_draft.dart';
import 'package:habitt/util/onboarding_services.dart';
import 'package:hive_ce/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_plus_store.dart';

/// Stands in for the OS permissions, Health and the store.
class FakeOnboardingServices extends OnboardingServices {
  FakeOnboardingServices({
    this.allowNotifications = true,
    this.plans = const [],
  });

  /// Nothing by default, then there is no paywall.
  List<PlusPlan> plans;

  @override
  final FakePlusStore plusStore = FakePlusStore();

  @override
  Future<List<PlusPlan>> plusPlans() async => plans;

  bool allowNotifications;
  int reminderRequests = 0;
  int alarmRequests = 0;

  @override
  Future<bool> enableReminders(BuildContext context) async {
    reminderRequests++;
    return allowNotifications;
  }

  @override
  Future<bool> notificationsAllowed() async => allowNotifications;

  @override
  Future<void> requestAlarmPermissions() async => alarmRequests++;

  @override
  Future<void> openSystemSettings() async {}

  @override
  Future<void> loadHealth(BuildContext context) async {}

  @override
  bool canSync(BuildContext context, OnboardingDraft draft) =>
      draft.healthMetric != null;

  @override
  Future<bool> connectHealth(BuildContext context) async => true;

  @override
  void syncHealth(BuildContext context, List<Habit> habits) {}
}

/// The app's own font, so text takes the room it really does.
Future<void> loadAppFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final satoshi = FontLoader('Satoshi');
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    satoshi.addFont(rootBundle.load('assets/new-fonts/Satoshi-$weight.otf'));
  }
  await satoshi.load();
}

/// Hive boxes and the providers the onboarding screens and the log dialog read.
class OnboardingHarness {
  late Box<Habit> habitBox;
  late Box<Day> daysBox;
  late HabitProvider habits;
  late ColorProvider colors;
  late SharedPreferences prefs;

  Future<void> setUpAll() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // the plugins a completion or a new habit reaches for
    for (final channel in [
      'awesome_notifications',
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
      'home_widget',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(channel), (_) async => null);
    }
    await loadAppFonts();
    await initializeDateFormatting('en');
    Hive.registerAdapters();
    Hive.registerAdapter(ScheduleTypeAdapter());
    Hive.registerAdapter(PremadeHabitTypeAdapter());
    Hive.registerAdapter(HabitTrackingTypeAdapter());
    Hive.registerAdapter(HabitNotificationTimeAdapter());
    Hive.registerAdapter(LegacyHabitTrackingTypeAdapter());
    // in memory: file writes started inside a widget test never finish
    habitBox = await Hive.openBox<Habit>('habits', bytes: Uint8List(0));
    daysBox = await Hive.openBox<Day>('days', bytes: Uint8List(0));
  }

  Future<void> tearDownAll() async {
    await Hive.close();
  }

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    List<Habit> existing = const [],
    bool dark = false,
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    Widget Function(ColorProvider cp, Widget child)? builder,
  }) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);

    final today = dateKey(DateTime.now());
    SharedPreferences.setMockInitialValues({
      'lastNotificationSyncDate': today,
      'daySnapshotsSanitized_v1': true,
      'play_completion_sound': false,
      'color_mode': (dark ? ColorMode.dark : ColorMode.light).toString(),
    });

    late CategoryProvider categories;
    late HabitStatsProvider habitStats;
    await tester.runAsync(() async {
      prefs = await SharedPreferences.getInstance();
      await habitBox.clear();
      await daysBox.clear();
      for (final habit in existing) {
        await habitBox.put(habit.id, habit);
      }
      habits = HabitProvider();
      while (!habits.isInitialized) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      habitStats = HabitStatsProvider()..attachHabitProvider(habits);
      habits.attachHabitStatsProvider(habitStats);
      categories = CategoryProvider(habits);
    });
    colors = ColorProvider(prefs);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ColorProvider>.value(value: colors),
          ChangeNotifierProvider<HabitProvider>.value(value: habits),
          ChangeNotifierProvider<HabitStatsProvider>.value(value: habitStats),
          ChangeNotifierProvider<CategoryProvider>.value(value: categories),
          ChangeNotifierProvider(
            create: (_) => LanguageProvider(prefs, locale),
          ),
          ChangeNotifierProvider(create: (_) => CalendarProvider()),
          ChangeNotifierProvider(create: (_) => ThemeProvider(ThemeMode.light)),
          ChangeNotifierProvider(create: (_) => StateProvider(prefs)),
          ChangeNotifierProvider(create: (_) => StatsProvider(prefs: prefs)),
          ChangeNotifierProvider(create: (_) => NotificationsProvider(prefs)),
          ChangeNotifierProvider(create: (_) => PreferencesProvider(prefs)),
          ChangeNotifierProvider(create: (_) => SyncDevicesProvider()),
          ChangeNotifierProvider(create: (_) => TimerProvider(prefs)),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Satoshi'),
          builder:
              builder == null ? null : (_, child) => builder(colors, child!),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    );
    await settle(tester);
  }

  /// Animations plus the plugin replies in between.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      for (var frame = 0; frame < 12; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
  }

  List<Habit> get liveHabits =>
      habits.habits.where((h) => h.isDeleted != true).toList();
}
