import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/health_metric_type.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/dialogs/log_progress_dialog.dart';
import 'package:habitt/widgets/habit_widget/progress_inputs/duration_progress_input.dart';

import '../fixtures/habit_factory.dart';
import '../fixtures/onboarding_harness.dart';

void main() {
  final harness = OnboardingHarness();
  setUpAll(harness.setUpAll);
  tearDownAll(harness.tearDownAll);

  Habit water({
    int amountCompleted = 6,
    int dayGoal = 0,
    HealthMetricType? healthMetric,
    int amount = 10,
  }) {
    final habit = buildTestHabit(
      id: 1,
      trackingType: HabitTrackingType.amount,
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
    );
    habit
      ..name = 'Drink water'
      ..iconPath = '💧'
      ..amount = amount
      ..amountLabel = 'dl'
      ..amountCompleted = amountCompleted
      ..dayGoal = dayGoal
      ..healthMetric = healthMetric;
    return habit;
  }

  Future<void> open(WidgetTester tester, Habit habit) async {
    await harness.pump(
      tester,
      Builder(
        builder:
            (context) => Scaffold(
              body: TextButton(
                onPressed:
                    () => showDialogSheet(
                      context: context,
                      builder:
                          (_) => LogProgressDialog(
                            habit: habit,
                            progressType: ProgressType.amount,
                          ),
                    ),
                child: const Text('open'),
              ),
            ),
      ),
      existing: [habit],
    );
    await tester.tap(find.text('open'));
    await harness.settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await harness.settle(tester);
  }

  int logged() => harness.liveHabits.single.amountCompleted;

  testWidgets('shows the habit and logs what was stepped to', (tester) async {
    await open(tester, water());
    expect(find.text('Drink water'), findsOneWidget);
    expect(find.text('💧'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('of 10 dl'), findsOneWidget);

    await tap(tester, find.byKey(const Key('stepperPlus')));
    await tap(tester, find.byKey(const Key('stepperPlus')));
    await tap(tester, find.byKey(const Key('stepperMinus')));
    // nothing is saved before Log
    expect(logged(), 6);
    await tap(tester, find.text('Log'));

    expect(logged(), 7);
    expect(find.byType(LogProgressDialog), findsNothing);
  });

  testWidgets('tapping the number types it in', (tester) async {
    await open(tester, water());
    await tap(tester, find.byKey(const Key('stepperValue')));
    await tester.enterText(find.byKey(const Key('stepperField')), '9');
    await tap(tester, find.text('Log'));

    expect(logged(), 9);
  });

  testWidgets('Cancel leaves the habit alone', (tester) async {
    await open(tester, water());
    await tap(tester, find.byKey(const Key('stepperPlus')));
    await tap(tester, find.text('Cancel'));

    expect(logged(), 6);
  });

  testWidgets('holding plus keeps counting', (tester) async {
    await open(tester, water(amountCompleted: 0));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('stepperPlus'))),
    );
    await tester.pump(const Duration(milliseconds: 600));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    await gesture.up();
    await harness.settle(tester);
    await tap(tester, find.text('Log'));

    expect(logged(), greaterThan(2));
  });

  testWidgets('a lighter day shows today\'s goal', (tester) async {
    await open(tester, water(amountCompleted: 0, dayGoal: 5));
    expect(find.text('of 5 dl'), findsOneWidget);
  });

  testWidgets('a hand edit pauses Health sync', (tester) async {
    await open(tester, water(healthMetric: HealthMetricType.steps));
    await tap(tester, find.byKey(const Key('stepperPlus')));
    await tap(tester, find.text('Log'));

    expect(harness.liveHabits.single.healthManualOverride, isTrue);
  });

  testWidgets('sleep is still logged as a duration', (tester) async {
    await open(
      tester,
      water(amount: 480, healthMetric: HealthMetricType.sleep),
    );
    expect(find.byType(DurationProgressInput), findsOneWidget);
    expect(find.text('Drink water'), findsOneWidget);
    expect(find.text('Log'), findsOneWidget);
  });
}
