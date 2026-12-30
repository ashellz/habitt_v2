import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/health_metric_type.dart';
import 'package:habitt/models/plus_plan.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/pages/onboarding/onboarding_pages.dart';
import 'package:habitt/pages/other_pages/paywall_page.dart';
import 'package:habitt/util/whats_new.dart';
import 'package:habitt/widgets/main_page/habits/habit_widget/new_habit_progress.dart';
import 'package:habitt/widgets/main_page/habits/habit_widget/new_habit_widget.dart';

import '../fixtures/fake_plus_store.dart';
import '../fixtures/onboarding_harness.dart';

void main() {
  final harness = OnboardingHarness();
  setUpAll(harness.setUpAll);
  tearDownAll(harness.tearDownAll);

  late FakeOnboardingServices services;
  late int finished;

  Future<void> start(
    WidgetTester tester, {
    bool allow = true,
    List<PlusPlan> plans = const [],
  }) async {
    services = FakeOnboardingServices(allowNotifications: allow, plans: plans);
    finished = 0;
    await harness.pump(
      tester,
      OnboardingPages(services: services, onFinished: () => finished++),
    );
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.first);
    await tester.pump();
    await tester.tap(finder.first);
    await harness.settle(tester);
  }

  Future<void> text(WidgetTester tester, String label) =>
      tap(tester, find.text(label));

  Future<void> toPick(WidgetTester tester) async {
    await text(tester, 'Next');
    await text(tester, 'Get started');
    expect(find.text('Pick your habits'), findsOneWidget);
  }

  Future<void> toQuestion(WidgetTester tester) async {
    await toPick(tester);
    await text(tester, 'Drink water');
    await text(tester, 'Read');
    await text(tester, 'Next');
    await text(tester, 'Next');
    await text(tester, 'Remind me');
  }

  testWidgets('the welcome cards can be tried, and nothing is saved', (
    tester,
  ) async {
    await start(tester);
    await text(tester, 'Next');
    final controls = find.byType(NewHabitProgress);
    Habit demo(int i) => tester.widget<NewHabitProgress>(controls.at(i)).habit;

    // complete and take back
    await tester.longPress(controls.at(2));
    await harness.settle(tester);
    expect(demo(2).completed, isTrue);
    expect(find.text('3'), findsOneWidget, reason: 'the streak counts today');
    await tester.longPress(controls.at(2));
    await harness.settle(tester);
    expect(demo(2).completed, isFalse);
    expect(find.text('2'), findsOneWidget);

    // log progress
    await tap(tester, controls.at(1));
    await tap(tester, find.byKey(const Key('stepperValue')));
    await tester.enterText(find.byType(EditableText), '10');
    await text(tester, 'Log');
    expect(demo(1).amountCompleted, 10);
    expect(demo(1).completed, isTrue);
    expect(harness.habitBox.values, isEmpty);
  });

  testWidgets('the steps slide while the progress bar stays put', (
    tester,
  ) async {
    await start(tester);
    await toPick(tester);
    await text(tester, 'Drink water');
    final title = tester.getTopLeft(find.text('Pick your habits'));
    final bar = tester.getRect(find.byType(LinearProgressIndicator));

    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    final moving = tester.getTopLeft(find.text('Pick your habits'));
    expect(moving.dx, lessThan(title.dx));
    expect(moving.dy, title.dy);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.getRect(find.byType(LinearProgressIndicator)), bar);
    final value =
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value!;
    expect(value, inExclusiveRange(0.2, 0.4));
    await harness.settle(tester);
  });

  testWidgets('the system back goes one step back', (tester) async {
    await start(tester);
    await toPick(tester);

    await tester.binding.handlePopRoute();
    await harness.settle(tester);
    expect(find.text('Pick your habits'), findsNothing);
    expect(find.text('Get started'), findsOneWidget);
  });

  testWidgets('"Just exploring" finishes with no habits', (tester) async {
    await start(tester);
    await toPick(tester);
    await text(tester, 'Just exploring');
    await text(tester, 'Skip');

    expect(finished, 1);
    expect(harness.liveHabits, isEmpty);
    expect(harness.prefs.getBool('didOnboard'), isTrue);
    expect(harness.prefs.getString('last_seen_version'), kWhatsNewVersion);
    expect(services.reminderRequests, 0);
  });

  testWidgets('Habitt Plus comes once at the end and can be skipped', (
    tester,
  ) async {
    await start(tester, plans: allPlans);
    await toPick(tester);
    await text(tester, 'Just exploring');
    await text(tester, 'Skip');

    expect(find.byType(PaywallPage), findsOneWidget);
    expect(finished, 0);
    // closing the app here must not start onboarding again
    expect(harness.prefs.getBool('didOnboard'), isTrue);
    expect(harness.prefs.getString('last_seen_version'), kWhatsNewVersion);
    expect(find.text('Already subscribed? Log in'), findsNothing);

    await text(tester, 'Not now');
    expect(finished, 1);
  });

  testWidgets('the system back skips Habitt Plus too', (tester) async {
    await start(tester, plans: allPlans);
    await toPick(tester);
    await text(tester, 'Just exploring');
    await text(tester, 'Skip');
    await tester.binding.handlePopRoute();
    await harness.settle(tester);
    expect(finished, 1);
  });

  testWidgets('buying Habitt Plus opens the app', (tester) async {
    await start(tester, plans: allPlans);
    await toPick(tester);
    await text(tester, 'Just exploring');
    await text(tester, 'Skip');
    await text(tester, 'Try for free');
    expect(services.plusStore.bought, [yearlyPlan]);
    // the thank-you first, then the app
    expect(finished, 0);
    await text(tester, 'Got it');
    expect(finished, 1);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('picking, setting up and logging the first habit', (
    tester,
  ) async {
    await start(tester);
    await toPick(tester);
    await text(tester, 'Drink water');
    await text(tester, 'Read');
    expect(find.text('2 selected'), findsOneWidget);
    await text(tester, 'Next');

    // prefilled, and editable in place
    expect(find.text('10 dl'), findsOneWidget);
    expect(find.text('5 pages'), findsOneWidget);
    expect(find.text('Daily'), findsNWidgets(2));
    await tap(tester, find.byKey(const Key('goal-drinkWater')));
    await tap(tester, find.byKey(const Key('stepperPlus')));
    await text(tester, 'Done');
    expect(find.text('11 dl'), findsOneWidget);
    await tap(tester, find.byKey(const Key('time-read')));
    await text(tester, 'Morning');
    await text(tester, 'Done');
    expect(find.text('Morning'), findsOneWidget);
    await text(tester, 'Next');

    // nothing is asked until "Remind me"
    expect(services.reminderRequests, 0);
    await text(tester, 'Remind me');
    expect(services.reminderRequests, 1);

    await text(tester, 'Forgetting');
    await text(tester, 'Next');
    expect(find.text('Ring until you act'), findsOneWidget);
    await tap(tester, find.byKey(const Key('alarm-read')));
    expect(services.alarmRequests, 1);
    expect(harness.liveHabits, isEmpty);
    await text(tester, 'Next');

    expect(find.text('Do the first one now'), findsOneWidget);
    final water = harness.liveHabits.firstWhere((h) => h.iconPath == '💧');
    final read = harness.liveHabits.firstWhere((h) => h.iconPath == '📖');
    expect(water.amount, 11);
    expect(water.notificationsEnabled, isTrue);
    expect(water.isAlarm, isFalse);
    expect(read.isAlarm, isTrue);
    expect(read.categoryId, 2);
    expect(read.timeIntervalEnabled, isFalse);
    expect(harness.prefs.getBool('didOnboard'), isTrue);
    expect(harness.prefs.getString('last_seen_version'), kWhatsNewVersion);

    // holding the circle completes at once
    await tester.longPress(
      find.descendant(
        of: find.widgetWithText(NewHabitWidget, 'Drink water'),
        matching: find.byType(NewHabitProgress),
      ),
    );
    await harness.settle(tester);
    expect(water.completed, isTrue);

    expect(find.text('First one done!'), findsOneWidget);
    expect(find.text('Day 1 of your Drink water streak.'), findsOneWidget);
    await text(tester, 'Start');
    expect(find.text('What should we call you?'), findsOneWidget);
    expect(finished, 0);
    await tester.enterText(find.byType(TextFormField), '  Amra ');
    await harness.settle(tester);
    await text(tester, 'Next');
    expect(harness.prefs.getString('name'), 'Amra');
    expect(finished, 1);
  });

  testWidgets('going back from the first completion takes the habits back', (
    tester,
  ) async {
    await start(tester);
    await toQuestion(tester);
    await text(tester, 'None of these');
    expect(harness.liveHabits, hasLength(2));

    await tap(tester, find.byKey(const Key('onboardingBack')));
    expect(find.text('What usually breaks your streak?'), findsOneWidget);
    expect(harness.habits.habits, isEmpty);
    expect(harness.habitBox.values, isEmpty);
    expect(harness.prefs.getBool('didOnboard'), isFalse);

    await text(tester, 'None of these');
    expect(harness.liveHabits, hasLength(2));
    await text(tester, 'Not yet');
    // left empty, the app calls the user "Guest"
    await text(tester, 'Next');
    expect(harness.prefs.getString('name'), isNull);
    expect(finished, 1);
  });

  testWidgets('a refused permission is explained and the flow goes on', (
    tester,
  ) async {
    await start(tester, allow: false);
    await toQuestion(tester);
    expect(find.text('Notifications are off'), findsOneWidget);
    await text(tester, 'Next');

    await text(tester, 'Forgetting');
    await text(tester, 'Next');
    expect(find.text('Alarms need notifications'), findsOneWidget);
    await text(tester, 'Not now');
    expect(harness.liveHabits.every((h) => !h.notificationsEnabled), isTrue);
  });

  testWidgets('every picked reason gets its answer, in order', (tester) async {
    await start(tester);
    await toQuestion(tester);
    expect(find.text('Next'), findsNothing);
    await text(tester, 'One missed day becomes a week');
    await text(tester, 'Forgetting');
    await text(tester, 'Low energy or a busy day');
    await text(tester, 'Low energy or a busy day');
    await text(tester, 'Next');

    expect(find.text('Ring until you act'), findsOneWidget);
    await text(tester, 'Next');
    expect(find.byKey(const Key('checkInSwitch')), findsOneWidget);
    expect(harness.liveHabits, isEmpty);
    await text(tester, 'Next');
    expect(find.text('Do the first one now'), findsOneWidget);
    expect(harness.liveHabits, hasLength(2));
  });

  testWidgets('the plan answer turns the plan view on', (tester) async {
    await start(tester);
    await toQuestion(tester);
    await text(tester, 'No plan for the day');
    await text(tester, 'Next');
    await text(tester, 'Use plan view');

    expect(harness.prefs.getBool('show_plan_view'), isTrue);
    expect(find.text('Do the first one now'), findsOneWidget);
  });

  testWidgets('your own habit, a Health habit and removing', (tester) async {
    await start(tester);
    await toPick(tester);
    await text(tester, 'Add your own');
    await tester.enterText(find.byType(TextFormField), 'Stretch');
    await tester.pump();
    await text(tester, 'Add');
    expect(find.text('Your own'), findsOneWidget);
    await text(tester, 'Steps');
    await text(tester, 'Workout');
    await text(tester, 'Next');

    expect(find.text('1 Time'), findsOneWidget);
    expect(find.text('6000 steps'), findsOneWidget);
    expect(find.text('3 days'), findsOneWidget);
    await tap(tester, find.byKey(const Key('health-steps')));
    expect(find.textContaining('Fills in from'), findsOneWidget);
    await tap(tester, find.byKey(const Key('remove-workoutCombined')));
    expect(find.text('3 days'), findsNothing);
    await text(tester, 'Next');
    await text(tester, 'Not now');
    await text(tester, 'None of these');

    final stretch = harness.liveHabits.firstWhere((h) => h.name == 'Stretch');
    expect(stretch.trackingType, isNull);
    expect(stretch.scheduleType, ScheduleType.daily);
    final steps = harness.liveHabits.firstWhere((h) => h.name == 'Steps');
    expect(steps.healthMetric, HealthMetricType.steps);
    expect(steps.trackingType, HabitTrackingType.amount);
    expect(steps.amount, 6000);
    expect(harness.liveHabits, hasLength(2));
  });
}
