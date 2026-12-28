import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/providers/preferences_provider.dart';
import 'package:habitt/providers/support_provider.dart';
import 'package:habitt/services/insights/insights_store.dart';
import 'package:hive_ce/hive.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'insights_factory.dart';

class FakeHabitProvider extends ChangeNotifier implements HabitProvider {
  FakeHabitProvider(this.habits);

  @override
  List<Habit> habits;

  @override
  bool isInitialized = true;

  @override
  DateTime? selectedDate;

  void changed() => notifyListeners();

  @override
  bool inactiveOnPastDay(int habitId, DateTime day) => false;

  @override
  void updateHabit(Habit habit) {
    habits = [for (final h in habits) h.id == habit.id ? habit : h];
    notifyListeners();
  }

  /// How often the reminders after a miss were planned again.
  int nudgeRefreshes = 0;

  @override
  void refreshNudges() => nudgeRefreshes++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeDaysBox implements Box<Day> {
  FakeDaysBox(this.values);

  @override
  List<Day> values;

  @override
  Stream<BoxEvent> watch({dynamic key}) => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// An app around one Insights screen, with a fixed today and no storage.
class InsightsApp {
  InsightsApp._(
    this.prefs,
    this.habits,
    this.insights,
    this.support,
    this._plus,
  );

  static Future<InsightsApp> create({
    Map<Habit, bool Function(DateTime)>? done,
    DateTime? from,
    DateTime? today,
    bool Function(DateTime)? away,
    int? Function(Habit habit, DateTime day)? logged,
    bool plus = true,
    bool canBuyPlus = true,
    bool focus = true,
    Map<String, Object> prefsValues = const {},
  }) async {
    SharedPreferences.setMockInitialValues({
      'support_first_seen_ms': DateTime(2020).millisecondsSinceEpoch,
      kTotalCompletionsKey: 500,
      ...prefsValues,
    });
    final prefs = await SharedPreferences.getInstance();
    final day = today ?? DateTime(2026, 12, 1);
    final sample = done ?? sampleHabits();
    final habits = FakeHabitProvider(sample.keys.toList());
    final access = ValueNotifier(plus);
    final insights = InsightsProvider(
      store: InsightsStore(prefs, clock: () => day),
      readHasPlus: () => access.value,
      canBuyPlus: canBuyPlus,
      focusEnabled: focus,
      accessChanges: access,
      daysBox: FakeDaysBox(
        insightDays(
          from ?? DateTime(2026, 1),
          day,
          sample,
          away: away,
          logged: logged,
        ),
      ),
      clock: () => day,
    )..attachHabitProvider(habits);
    final support = SupportProvider(
      prefs,
      readSupporter: () => false,
      checkSupporter: () async => false,
      platformSupportsAsks: true,
      clock: () => day,
    );
    return InsightsApp._(prefs, habits, insights, support, access);
  }

  /// [adviceHabits] on Monday 7 December 2026.
  static Future<InsightsApp> advice({
    DateTime? today,
    bool plus = true,
    bool focus = true,
    Map<String, Object> prefsValues = const {},
  }) {
    final habits = adviceHabits();
    return create(
      done: habits.done,
      logged: habits.logged,
      from: DateTime(2026, 6),
      today: today ?? DateTime(2026, 12, 7),
      plus: plus,
      focus: focus,
      prefsValues: prefsValues,
    );
  }

  final SharedPreferences prefs;
  final FakeHabitProvider habits;
  final InsightsProvider insights;
  final SupportProvider support;
  final ValueNotifier<bool> _plus;

  set plus(bool value) => _plus.value = value;

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(390, 6000),
    Locale locale = const Locale('en'),
    double textScale = 1,
    // for locked screens, whose glow never settles
    bool still = false,
    Brightness brightness = Brightness.light,
    void Function(ColorProvider)? colors,
    String? fontFamily,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) {
              final cp = ColorProvider(prefs);
              colors?.call(cp);
              return cp;
            },
          ),
          ChangeNotifierProvider(create: (_) => PreferencesProvider(prefs)),
          ChangeNotifierProvider<HabitProvider>.value(value: habits),
          ChangeNotifierProvider<InsightsProvider>.value(value: insights),
          ChangeNotifierProvider<SupportProvider>.value(value: support),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: brightness,
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamily == null ? null : const ['Emoji'],
          ),
          locale: locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder:
              (context, app) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(textScale),
                  // the glow on locked screens never settles
                  disableAnimations: still,
                ),
                child: app!,
              ),
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}
