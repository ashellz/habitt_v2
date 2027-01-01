import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/services/goal_check_in_analyzer.dart';
import 'package:habitt/services/goal_suggestions.dart';
import 'package:habitt/widgets/goal_check_in/goal_check_in_sheet.dart';
import 'package:habitt/widgets/goal_check_in/goal_days_chart.dart';
import 'package:provider/provider.dart';

import '../../fixtures/insights_app.dart';
import '../../fixtures/insights_factory.dart';

class _Log implements GoalCheckInActions {
  final calls = <String>[];
  @override
  Future<void> apply(GoalCheckInItem item) async =>
      calls.add('apply ${item.habit.name}');
  @override
  Future<void> notNow(GoalCheckInItem item) async =>
      calls.add('not now ${item.habit.name}');
  @override
  Future<void> undo(GoalCheckInItem item, GoalCardStatus from) async =>
      calls.add('undo ${item.habit.name}');
}

List<GoalCheckInItem> _items() => [
  GoalCheckInItem(
    habit:
        insightHabit(1, 'Read')
          ..trackingType = HabitTrackingType.duration
          ..duration = 1800,
    suggestion: GoalSuggestion(
      direction: GoalDirection.lower,
      currentValue: 1800,
      suggestedValue: 1200,
      daysUsed: 14,
      daysMet: 2,
      daysPastGoal: 0,
      typicalValue: 1200,
      values: [
        for (final m in [18, 22, 0, 30, 15, 20, 19, 0, 25, 21, 17, 30, 18, 22])
          m * 60,
      ],
    ),
  ),
  GoalCheckInItem(
    habit:
        insightHabit(2, 'Push-ups')
          ..trackingType = HabitTrackingType.amount
          ..amount = 20,
    suggestion: const GoalSuggestion(
      direction: GoalDirection.raise,
      currentValue: 20,
      suggestedValue: 25,
      daysUsed: 14,
      daysMet: 13,
      daysPastGoal: 10,
      typicalValue: 26,
      values: [22, 25, 26, 30, 20, 28, 27, 0, 26, 25, 24, 40, 26, 29],
    ),
  ),
];

void main() {
  Future<_Log> open(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    Size size = const Size(400, 1400),
    double textScale = 1,
  }) async {
    final log = _Log();
    final app = await InsightsApp.create();
    await app.pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => StateProvider(app.prefs),
        child: Scaffold(
          body: SingleChildScrollView(
            child: GoalCheckInSheet(items: _items(), actions: log),
          ),
        ),
      ),
      locale: locale,
      size: size,
      textScale: textScale,
      fontFamily: 'Satoshi',
    );
    return log;
  }

  testWidgets('lower, raise and undo, each with its chart', (tester) async {
    final log = await open(tester);
    expect(find.byType(GoalDaysChart), findsNWidgets(2));

    await tester.tap(find.text('Lower'));
    await tester.pumpAndSettle();
    expect(find.text('Lowered'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Lowered'), findsNothing);
    await tester.tap(find.text('Raise'));
    await tester.pumpAndSettle();
    expect(find.text('Raised'), findsOneWidget);
    expect(log.calls, ['apply Read', 'undo Read', 'apply Push-ups']);
  });

  testWidgets('Keep skips one, the other can still be applied', (tester) async {
    final log = await open(tester);
    await tester.tap(find.textContaining('Keep ').first);
    await tester.pumpAndSettle();
    expect(find.text('Lower'), findsNothing);
    expect(find.text('Raise'), findsOneWidget);
    expect(log.calls, ['not now Read']);
  });

  testWidgets('one value is left after an answer, both again after Undo', (
    tester,
  ) async {
    await open(tester);
    final chart = find.byType(GoalDaysChart).last;
    double shown(String text) => tester
        .widgetList<Opacity>(
          find.ancestor(
            of: find.descendant(of: chart, matching: find.text(text)),
            matching: find.byType(Opacity),
          ),
        )
        .fold(1.0, (o, w) => o * w.opacity);

    // Push-ups, 20 now and 25 suggested
    for (final (answer, gone, left) in [
      ('Raise', '20', '25'),
      ('Keep 20', '25', '20'),
    ]) {
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
      expect(shown(gone), closeTo(0, 1e-9));
      expect(shown(left), closeTo(1, 1e-9));
      expect(
        find.text('Raised'),
        answer == 'Raise' ? findsOneWidget : findsNothing,
      );

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(shown('20'), 1);
      expect(shown('25'), 1);
    }
  });

  testWidgets('Apply all answers every open one', (tester) async {
    final log = await open(tester);
    await tester.tap(find.text('Apply all'));
    await tester.pumpAndSettle();
    expect(log.calls, ['apply Read', 'apply Push-ups']);
    expect(find.text('All set for this week'), findsOneWidget);
  });

  for (final lang in ['bs', 'de', 'en', 'es', 'fr', 'it', 'pt', 'tr', 'zh', 'hi']) {
    testWidgets('fits a small phone with large text: $lang', (tester) async {
      await open(
        tester,
        locale: Locale(lang),
        size: const Size(320, 2000),
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
