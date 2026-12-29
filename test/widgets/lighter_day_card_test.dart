import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/preferences_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/providers/stats_provider.dart';
import 'package:habitt/services/goal_check_in_store.dart';
import 'package:habitt/widgets/goal_check_in/lighter_day_sheet.dart';
import 'package:habitt/widgets/habit_details/lighter_day_card.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:hive_ce/hive.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/insights_app.dart';
import '../fixtures/insights_factory.dart';

/// Today's habits after a day on which none was done.
class _Habits extends FakeHabitProvider {
  _Habits(super.habits, this.today);

  final DateTime today;

  @override
  List<Habit> get todaysHabits => habits;

  int? lowered;

  @override
  Future<bool> setTodayGoal(
    int habitId,
    int goal, {
    BuildContext? context,
  }) async {
    lowered = habitId;
    return true;
  }

  @override
  StatsProvider? get statsProvider => null;

  @override
  int consecutiveMissesFor(int habitId) => habits.first.streak > 0 ? 2 : 0;

  @override
  Box<Day> get daysBox => FakeDaysBox(
    insightDays(today.subtract(const Duration(days: 1)), today, {
      for (final h in habits) h: (_) => false,
    }),
  );
}

void main() {
  final evening = DateTime(2026, 12, 1, 20, 30);

  Habit read(int id, String name) =>
      insightHabit(id, name)
        ..trackingType = HabitTrackingType.duration
        ..duration = 30 * 60;

  Future<_Habits> open(
    WidgetTester tester, {
    DateTime? now,
    Habit? habit,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 900);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final habits = _Habits([
      habit ?? read(1, 'Read'),
      read(2, 'Meditate'),
    ], DateTime(2026, 12));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ColorProvider(prefs)),
          ChangeNotifierProvider(create: (_) => PreferencesProvider(prefs)),
          ChangeNotifierProvider(create: (_) => StateProvider(prefs)),
          ChangeNotifierProvider<HabitProvider>.value(value: habits),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: LighterDayCard(habitId: 1, now: now ?? evening)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return habits;
  }

  testWidgets('offers a smaller goal for its habit in the evening', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('A short one today?'), findsOneWidget);
    expect(find.textContaining('You missed Read yesterday'), findsOneWidget);
    expect(find.text('Lower'), findsOneWidget);
  });

  testWidgets('opens the same sheet, which then counts as shown', (
    tester,
  ) async {
    final habits = await open(tester);
    await tester.tap(find.text('Lower'));
    await tester.pumpAndSettle();
    expect(find.byType(LighterDaySheet), findsOneWidget);
    expect((await GoalCheckInStore.load()).lighterShownToday(1), isTrue);

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.byType(LighterDaySheet), findsNothing);
    expect(habits.lowered, 1);
  });

  testWidgets('its icon says what is going on', (tester) async {
    String? icon() =>
        tester.widget<InsightCircle>(find.byType(InsightCircle)).icon;
    await open(tester);
    expect(icon(), 'moon');

    await open(tester, habit: read(1, 'Read')..durationCompleted = 20 * 60);
    expect(find.text('Not a 30m day?'), findsOneWidget);
    expect(icon(), 'decrease');

    await open(tester, habit: read(1, 'Read')..streak = 12);
    expect(find.text('Your 12-day streak ends tonight'), findsOneWidget);
    expect(icon(), 'ice-left');
  });

  testWidgets('nothing before 20:25', (tester) async {
    await open(tester, now: DateTime(2026, 12, 1, 20, 24));
    expect(find.text('Lower'), findsNothing);
  });

  testWidgets('nothing once it is done', (tester) async {
    await open(tester, habit: read(1, 'Read')..completed = true);
    expect(find.text('Lower'), findsNothing);
  });
}
