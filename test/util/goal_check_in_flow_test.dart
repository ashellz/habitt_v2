import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/notifications_provider.dart';
import 'package:habitt/providers/preferences_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/providers/stats_provider.dart';
import 'package:habitt/services/goal_check_in_store.dart';
import 'package:habitt/util/goal_check_in_flow.dart';
import 'package:habitt/widgets/goal_check_in/lighter_day_sheet.dart';
import 'package:habitt/widgets/goal_check_in/lighter_evening_sheet.dart';
import 'package:hive_ce/hive.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/insights_app.dart';
import '../fixtures/insights_factory.dart';

class _Backup extends ChangeNotifier implements BackupProvider {
  @override
  bool get isInitialized => true;
  @override
  SyncState get syncState => SyncState.idle;
  @override
  bool get isOpeningSyncPending => false;
  @override
  DateTime get openedAt => DateTime(2020);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Notifications extends ChangeNotifier implements NotificationsProvider {
  @override
  bool get isGoalCheckInEnabled => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Habits that were all missed yesterday.
class _Habits extends FakeHabitProvider {
  _Habits(super.habits, this.today);

  final DateTime today;

  @override
  List<Habit> get todaysHabits => habits;
  @override
  StatsProvider? get statsProvider => null;
  @override
  int consecutiveMissesFor(int habitId) => 0;
  @override
  Box<Day> get daysBox => FakeDaysBox(
    insightDays(DateTime(today.year, today.month, today.day - 1), today, {
      for (final h in habits) h: (_) => false,
    }),
  );
}

void main() {
  // the store keeps what was shown under the real date
  final real = DateTime.now();
  final today = DateTime(real.year, real.month, real.day);

  // optional today only: a skipped optional day would be no missed one
  Habit habit(int id, {bool optional = false}) =>
      insightHabit(id, 'Habit $id')
        ..trackingType = HabitTrackingType.duration
        ..duration = 30 * 60
        ..optionalDays = optional ? [today.weekday] : [];

  Future<GoalCheckInStore> evaluate(
    WidgetTester tester,
    List<Habit> habits, {
    int hour = 21,
    Set<int> shown = const {},
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = GoalCheckInStore(prefs)..markShown();
    for (final id in shown) {
      await store.markLighterShown(id);
    }
    late BuildContext context;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ColorProvider(prefs)),
          ChangeNotifierProvider(create: (_) => PreferencesProvider(prefs)),
          ChangeNotifierProvider(create: (_) => StateProvider(prefs)),
          ChangeNotifierProvider<BackupProvider>(create: (_) => _Backup()),
          ChangeNotifierProvider<NotificationsProvider>(
            create: (_) => _Notifications(),
          ),
          ChangeNotifierProvider<HabitProvider>(
            create: (_) => _Habits(habits, today),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (c) {
              context = c;
              return const Scaffold();
            },
          ),
        ),
      ),
    );
    final flow = GoalCheckInFlow(
      clock: () => DateTime(today.year, today.month, today.day, hour),
    );
    addTearDown(flow.dispose);
    flow.scheduleEvaluation(context, isActive: () => true, immediate: true);
    await tester.pumpAndSettle();
    return store;
  }

  testWidgets('several habits share one sheet and all count as shown', (
    tester,
  ) async {
    final store = await evaluate(tester, [
      habit(1),
      habit(2),
      habit(3, optional: true),
    ]);
    expect(find.byType(LighterEveningSheet), findsOneWidget);
    expect(find.text('Optional'), findsOneWidget);
    for (final id in [1, 2, 3]) {
      expect(store.lighterShownToday(id), isTrue);
    }
  });

  testWidgets('a tapped notification opens the combined sheet, also again', (
    tester,
  ) async {
    GoalCheckInFlow.requestLighterDay(1);
    await evaluate(tester, [habit(1), habit(2)], shown: {1, 2});
    expect(find.byType(LighterEveningSheet), findsOneWidget);
    expect(GoalCheckInFlow.requestedHabit.value, isNull);
  });

  testWidgets('a tapped notification opens the one habit it is about', (
    tester,
  ) async {
    GoalCheckInFlow.requestLighterDay(1);
    await evaluate(tester, [habit(1), habit(2, optional: true)], shown: {1});
    expect(find.byType(LighterDaySheet), findsOneWidget);
  });

  testWidgets('what was shown today does not open by itself again', (
    tester,
  ) async {
    await evaluate(tester, [habit(1), habit(2)], shown: {1, 2});
    expect(find.byType(LighterEveningSheet), findsNothing);
    expect(find.byType(LighterDaySheet), findsNothing);
  });

  testWidgets('one habit keeps its own sheet', (tester) async {
    final store = await evaluate(tester, [habit(1), habit(2, optional: true)]);
    expect(find.byType(LighterDaySheet), findsOneWidget);
    expect(store.lighterShownToday(1), isTrue);
    expect(store.lighterShownToday(2), isFalse);
  });

  testWidgets('optional habits alone, or an earlier hour, open nothing', (
    tester,
  ) async {
    await evaluate(tester, [
      habit(1, optional: true),
      habit(2, optional: true),
    ]);
    expect(find.byType(LighterEveningSheet), findsNothing);
    expect(find.byType(LighterDaySheet), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await evaluate(tester, [habit(1), habit(2)], hour: 19);
    expect(find.byType(LighterEveningSheet), findsNothing);
  });
}
