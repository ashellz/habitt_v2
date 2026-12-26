import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/util/onboarding_draft.dart';
import 'package:habitt/widgets/default/multiple_option_selector.dart';
import 'package:habitt/widgets/habit_details/new/editable/schedule_time_field.dart';
import 'package:habitt/widgets/onboarding/setup_dialogs.dart';

import '../fixtures/onboarding_harness.dart';

void main() {
  final harness = OnboardingHarness();
  setUpAll(harness.setUpAll);
  tearDownAll(harness.tearDownAll);

  testWidgets('a part of the day and a clock time exclude each other', (
    tester,
  ) async {
    final draft = OnboardingDraft.custom(number: 1, name: 'Read', icon: '📖');
    await harness.pump(
      tester,
      Builder(
        builder:
            (context) => Scaffold(
              body: TextButton(
                onPressed: () => showOnboardingTimeDialog(context, draft),
                child: const Text('open'),
              ),
            ),
      ),
    );
    await tester.tap(find.text('open'));
    await harness.settle(tester);

    bool? selected() =>
        tester
            .widget<MultipleOptionSelector<bool>>(
              find.byType(MultipleOptionSelector<bool>),
            )
            .selectedValue;

    // any time to start with: nothing on the selector, no time field
    expect(selected(), isNull);
    expect(find.byType(ScheduleTimeField), findsNothing);

    // one tap is enough for a specific time, a second one keeps it
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Specific time'));
      await harness.settle(tester);
      expect(selected(), isFalse);
      expect(find.byType(ScheduleTimeField), findsOneWidget);
    }

    await tester.tap(find.text('Morning'));
    await harness.settle(tester);
    expect(selected(), isNull);
    expect(find.byType(ScheduleTimeField), findsNothing);
  });
}
