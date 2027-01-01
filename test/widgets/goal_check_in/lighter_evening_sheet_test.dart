import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/services/lighter_day_policy.dart';
import 'package:habitt/widgets/goal_check_in/lighter_evening_sheet.dart';
import 'package:provider/provider.dart';

import '../../fixtures/insights_app.dart';
import '../../fixtures/insights_factory.dart';

LighterDayOffer _offer(
  int id,
  String name, {
  required int goalMin,
  int doneMin = 0,
  bool optional = false,
  int? risk,
  LighterDayKind kind = LighterDayKind.lighter,
}) {
  final habit =
      insightHabit(id, name)
        ..trackingType = HabitTrackingType.duration
        ..duration = goalMin * 60;
  return LighterDayOffer(
    habit: habit,
    kind: kind,
    values:
        kind == LighterDayKind.saveStreak
            ? const []
            : LighterDayPolicy.offeredValues(
              progress: doneMin * 60,
              goal: goalMin * 60,
              isDuration: true,
            ),
    progress: doneMin * 60,
    usualGoal: goalMin * 60,
    isDuration: true,
    daysLeft: kind == LighterDayKind.saveStreak ? 0 : 2,
    missedYesterday: true,
    order: id,
    streakAtRisk: risk,
    optionalToday: optional,
  );
}

List<LighterDayOffer> _offers() => [
  _offer(
    1,
    'Journal',
    goalMin: 20,
    risk: 12,
    kind: LighterDayKind.saveStreak,
  ),
  _offer(2, 'Read', goalMin: 30, doneMin: 18),
  _offer(3, 'Running', goalMin: 40),
  _offer(4, 'Meditation', goalMin: 20, optional: true),
];

void main() {
  Future<List<String>> open(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    Size size = const Size(400, 1600),
    double textScale = 1,
    bool logs = true,
  }) async {
    final calls = <String>[];
    final app = await InsightsApp.create();
    await app.pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => StateProvider(app.prefs),
        child: Scaffold(
          body: SingleChildScrollView(
            child: LighterEveningSheet(
              offers: _offers(),
              onSetGoal:
                  (o, goal) async => calls.add('${o.habit.name} ${goal ~/ 60}'),
              onLogProgress: (o) async {
                calls.add('log ${o.habit.name}');
                return logs ? 5 * 60 : 0;
              },
            ),
          ),
        ),
      ),
      locale: locale,
      size: size,
      textScale: textScale,
      fontFamily: 'Satoshi',
    );
    return calls;
  }

  testWidgets('lists every habit with its progress', (tester) async {
    await open(tester);
    expect(find.text('A lighter evening?'), findsOneWidget);
    expect(find.text('18m / 30m'), findsOneWidget);
    expect(find.text('0m / 40m'), findsOneWidget);
    // only once a goal is lowered
    expect(find.textContaining('Usual goal'), findsNothing);
    expect(find.text('Optional'), findsOneWidget);
    expect(find.textContaining('12-day streak'), findsOneWidget);
    expect(find.text('Log progress'), findsOneWidget);
  });

  testWidgets('apply all applies the goals picked in advance', (tester) async {
    final calls = await open(tester);
    await tester.tap(find.text('Apply all'));
    await tester.pumpAndSettle();
    expect(calls, ['Read 18', 'Running 15', 'Meditation 10']);
    expect(find.text("Today's goal: 18m"), findsOneWidget);
    // reached: only what was done, otherwise against the lighter goal
    expect(find.text('18m'), findsOneWidget);
    expect(find.text('Usual goal 30m'), findsOneWidget);
    expect(find.text('0m / 15m'), findsOneWidget);
    expect(find.text('Usual goal 40m'), findsOneWidget);
    expect(find.text('0m / 10m'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('a card applies its picked goal, undo takes it back', (
    tester,
  ) async {
    final calls = await open(tester);
    await tester.tap(find.text('20m').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply').first);
    await tester.pumpAndSettle();
    expect(calls, ['Running 20']);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(calls, ['Running 20', 'Running 0']);
    expect(find.text('Undo'), findsNothing);
    expect(find.text('0m / 40m'), findsOneWidget);
    expect(find.textContaining('Usual goal'), findsNothing);
  });

  testWidgets('clearing a pick leaves the habit out of apply all', (
    tester,
  ) async {
    final calls = await open(tester);
    await tester.tap(find.text('15m'));
    await tester.pumpAndSettle();
    // Running's own button does nothing without a pick
    await tester.tap(find.text('Apply').first, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.text('Apply all'));
    await tester.pumpAndSettle();
    expect(calls, ['Read 18', 'Meditation 10']);
  });

  testWidgets('the save streak card changes only once something is logged', (
    tester,
  ) async {
    var calls = await open(tester, logs: false);
    await tester.tap(find.text('Log progress'));
    await tester.pumpAndSettle();
    expect(calls, ['log Journal']);
    expect(find.text('Log progress'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    calls = await open(tester);
    await tester.tap(find.text('Log progress'));
    await tester.pumpAndSettle();
    expect(find.text('Log progress'), findsNothing);
    expect(find.text('Logged for today'), findsOneWidget);
    expect(find.text('5m / 20m'), findsOneWidget);
    expect(find.textContaining('Usual goal'), findsNothing);
  });

  testWidgets('an amount goal names its unit once', (tester) async {
    final app = await InsightsApp.create();
    final habit =
        insightHabit(1, 'Water')
          ..trackingType = HabitTrackingType.amount
          ..amount = 8
          ..amountLabel = 'glasses';
    await app.pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => StateProvider(app.prefs),
        child: Scaffold(
          body: SingleChildScrollView(
            child: LighterEveningSheet(
              offers: [
                LighterDayOffer(
                  habit: habit,
                  kind: LighterDayKind.lighter,
                  values: const [2, 4],
                  progress: 2,
                  usualGoal: 8,
                  isDuration: false,
                  daysLeft: 2,
                  missedYesterday: true,
                  order: 1,
                ),
              ],
              onSetGoal: (_, _) async {},
              onLogProgress: (_) async => 0,
            ),
          ),
        ),
      ),
      size: const Size(400, 1600),
    );
    expect(find.text('2 / 8 glasses'), findsOneWidget);
  });

  for (final code in ['en', 'bs', 'de', 'es', 'fr', 'it', 'pt', 'tr', 'zh', 'hi']) {
    testWidgets('fits a narrow screen with large text in $code', (
      tester,
    ) async {
      await open(
        tester,
        locale: Locale(code),
        size: const Size(320, 3000),
        textScale: 1.5,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
