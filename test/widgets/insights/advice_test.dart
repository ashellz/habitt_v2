import 'dart:convert';

import 'package:flutter/material.dart' hide Focus;
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/pages/insights/driver_page.dart';
import 'package:habitt/pages/insights/focus_result_page.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/pages/insights/recap_page.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/util/date_key.dart';
import 'package:habitt/widgets/default/new_default_switch.dart';
import 'package:habitt/widgets/insights/count_up.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insights_home_card.dart';

import '../../fixtures/insights_app.dart';
import '../../fixtures/insights_factory.dart';

final _monday = DateTime(2026, 12, 7);

/// A focus on Push-ups that started [daysAgo] days ago.
Map<String, Object> _running(int daysAgo) => {
  'insights_focus': jsonEncode(
    Focus(
      habitId: 1,
      reason: FocusReason.driver,
      start: addCalendarDays(_monday, -daysAgo),
      decidedAt: addCalendarDays(_monday, -daysAgo),
    ).toJson(),
  ),
};

// until the results are calculated again
Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.pump(InsightsProvider.settleTime * 2);
  await tester.pumpAndSettle();
}

void main() {
  Future<InsightsApp> open(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
    bool focus = true,
    bool plus = true,
  }) async {
    final app = await InsightsApp.advice(
      prefsValues: prefs,
      focus: focus,
      plus: plus,
    );
    await app.pump(tester, const InsightsPage(), still: !plus);
    return app;
  }

  group('The week', () {
    testWidgets('suggests one habit, and starts it', (tester) async {
      final app = await open(tester);
      expect(find.text('Focus on Push-ups'), findsOneWidget);
      expect(find.textContaining('on 16 of the last 28 days'), findsOneWidget);

      await tester.tap(find.text('Focus'));
      await tester.pumpAndSettle();
      expect(find.text('Your focus'), findsOneWidget);
      expect(find.text('Day 1 of 14'), findsOneWidget);
      expect(find.text('Your result comes on December 21.'), findsOneWidget);
      expect(find.text('This week'), findsNothing);
      expect(app.insights.canFocusDriver, isFalse);

      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      expect(find.text('Focus on Push-ups'), findsOneWidget);
    });

    testWidgets('"Not now" moves on, and Meditate has its own button', (
      tester,
    ) async {
      final app = await open(tester);
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(InsightSection, 'This week'),
          matching: find.text('Not now'),
        ),
      );
      await tester.pumpAndSettle();
      expect(app.insights.focusSuggestion, isNull);
      expect(find.text('This week'), findsNothing);
      // something is slipping, so this would be wrong
      expect(find.text('Nothing needs work this week'), findsNothing);
    });

    testWidgets('a running focus shows its days and the 4 weeks before', (
      tester,
    ) async {
      await open(tester, prefs: _running(5));
      expect(find.text('Day 6 of 14'), findsOneWidget);
      expect(find.text('Days done'), findsOneWidget);
      expect(find.textContaining(' of 5'), findsOneWidget);
      expect(find.textContaining('days a week'), findsOneWidget);
      expect(find.text('Everything else'), findsOneWidget);
    });

    testWidgets('nothing of it while it is switched off', (tester) async {
      final app = await open(tester, focus: false, prefs: _running(5));
      expect(find.text('This week'), findsNothing);
      expect(find.text('Your focus'), findsNothing);
      expect(find.text('Remind me after a miss'), findsNothing);
      expect(find.text('Slipping'), findsOneWidget);
      // and nothing is thrown away
      expect(app.insights.store.focus, isNotNull);
    });
  });

  group('Two weeks later', () {
    testWidgets('the result waits on Insights until it is opened', (
      tester,
    ) async {
      final app = await open(tester, prefs: _running(14));
      expect(app.insights.focus, isNull);
      expect(app.insights.hasNews, isTrue);
      expect(find.text('Your two weeks are up'), findsOneWidget);

      await tester.tap(find.text('Your two weeks are up'));
      await tester.pumpAndSettle();
      expect(find.byType(FocusResultPage), findsOneWidget);
      expect(find.text('November 23 to December 6'), findsOneWidget);
      expect(find.text('Your 14 days'), findsOneWidget);
      expect(
        find.textContaining('Compared with the 4 weeks before.'),
        findsOneWidget,
      );
      await tester.tap(find.textContaining(RegExp(r'^(Great|Got it)$')));
      await tester.pumpAndSettle();
      expect(find.text('Your two weeks are up'), findsNothing);
      expect(find.text('Past results'), findsOneWidget);
    });

    testWidgets('a deleted habit ends its focus without a result', (
      tester,
    ) async {
      final app = await InsightsApp.advice(prefsValues: _running(5));
      app.habits.habits.first.isDeleted = true;
      await app.pump(tester, const InsightsPage());
      expect(app.insights.store.focus, isNull);
      expect(app.insights.focusResults, isEmpty);
    });

    testWidgets('a clock set back keeps the focus on its first day', (
      tester,
    ) async {
      final app = await open(tester, prefs: _running(-3));
      expect(tester.takeException(), isNull);
      expect(app.insights.focus, isNotNull);
      expect(find.text('Day 1 of 14'), findsOneWidget);
    });

    testWidgets('a paused habit', (tester) async {
      final app = await InsightsApp.advice(prefsValues: _running(5));
      app.habits.habits.first.isPaused = true;
      await app.pump(tester, const InsightsPage());
      expect(app.insights.store.focus, isNull);
      expect(app.insights.focusResults, isEmpty);
    });
  });

  group('Home', () {
    const card = InsightsHomeCard();
    testWidgets('offers the idea after the recap, and opens Insights', (
      tester,
    ) async {
      final app = await InsightsApp.advice();
      await app.pump(
        tester,
        const Scaffold(body: SingleChildScrollView(child: card)),
      );
      app.insights.dismissCard(app.insights.homeNews(freeCardAllowed: true)!);
      await tester.pumpAndSettle();
      expect(app.insights.homeNews(freeCardAllowed: true), isA<FocusNews>());
      expect(find.text('One idea for this week'), findsOneWidget);
      await tester.tap(find.text('One idea for this week'));
      await tester.pumpAndSettle();
      expect(find.byType(InsightsPage), findsOneWidget);
      expect(
        app.insights.homeNews(freeCardAllowed: true),
        isNot(isA<FocusNews>()),
      );
    });

    testWidgets('a result comes before the next idea', (tester) async {
      final app = await InsightsApp.advice(prefsValues: _running(14));
      await app.pump(
        tester,
        const Scaffold(body: SingleChildScrollView(child: card)),
      );
      app.insights.dismissCard(app.insights.homeNews(freeCardAllowed: true)!);
      await tester.pumpAndSettle();
      expect(find.text('See what changed with Push-ups'), findsOneWidget);
      await tester.tap(find.text('See what changed with Push-ups'));
      await tester.pumpAndSettle();
      expect(find.byType(FocusResultPage), findsOneWidget);
      expect(app.insights.newResult, isNull);
    });
  });

  group('What slips', () {
    testWidgets('its goal is lowered there, and undone', (tester) async {
      final app = await open(tester);
      int goal() => app.habits.habits.firstWhere((h) => h.id == 2).duration;
      expect(find.text('Is 20m too much right now?'), findsOneWidget);
      expect(find.text('You usually stop near 10m.'), findsOneWidget);

      await tester.tap(find.text('Lower to 10'));
      await tester.pumpAndSettle();
      expect(goal(), 10 * 60);
      await _settle(tester);
      expect(find.text('Lowered to 10m'), findsOneWidget);
      // the weekly check-in doesn't ask again
      expect(app.insights.goalFor(2), isNull);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(goal(), 20 * 60);
      expect(find.text('Lower to 10'), findsOneWidget);
      await _settle(tester);
      expect(find.text('Lower to 10'), findsOneWidget);
    });

    testWidgets('a reminder is offered where a miss becomes a break', (
      tester,
    ) async {
      // off for 4 days out of every 12
      final app = await InsightsApp.create(
        done: {
          insightHabit(1, 'Run'):
              (d) => calendarDaysBetween(DateTime(2020), d) % 12 < 8,
          insightHabit(2, 'Read'): (_) => true,
        },
      );
      await app.pump(tester, const InsightsPage());
      expect(find.text('Remind me after a miss'), findsOneWidget);
      expect(
        find.textContaining('breaks lasted 3 days or more'),
        findsOneWidget,
      );
      await tester.tap(find.byType(NewDefaultSwitch));
      await tester.pumpAndSettle();
      expect(app.insights.nudgeOn(1), isTrue);
      expect(app.habits.nudgeRefreshes, 1);
      expect(app.insights.nudgeOffered(2), isFalse);
    });
  });

  group('A weak weekday', () {
    testWidgets('both numbers, and it can be taken off and undone', (
      tester,
    ) async {
      final app = await open(tester);
      List<int> days() =>
          app.habits.habits.firstWhere((h) => h.id == 3).selectedDaysAWeek;
      expect(find.text('Your Saturdays'), findsOneWidget);
      expect(
        find.textContaining(
          RegExp(r'^You do it on \d+% of Saturdays and \d+% of other days\.$'),
          findRichText: true,
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Saturdays off'));
      await tester.pumpAndSettle();
      expect(find.text('Take Saturdays off?'), findsOneWidget);
      expect(
        find.text('Read will be planned on 6 days a week from now on.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(days(), [1, 2, 3, 4, 5, 7]);
      await _settle(tester);
      expect(find.text('Saturdays are off now'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Saturdays off'), findsOneWidget);
      await _settle(tester);
      expect(find.text('Saturdays off'), findsOneWidget);
    });
  });

  group('What drives the days', () {
    testWidgets('its page lists every other habit and can start it', (
      tester,
    ) async {
      final app = await open(tester);
      await tester.tap(find.text('Better days go with Push-ups'));
      await tester.pumpAndSettle();
      expect(find.byType(DriverPage), findsOneWidget);
      expect(find.text('Habit by habit'), findsOneWidget);
      for (final name in ['Meditate', 'Read', 'Drink water', 'Stretch']) {
        expect(find.text(name), findsOneWidget);
      }
      await tester.tap(find.text('Make it my focus'));
      await tester.pumpAndSettle();
      expect(find.byType(DriverPage), findsNothing);
      expect(app.insights.focus!.habitId, 1);
    });

    testWidgets('its connections are not told twice', (tester) async {
      final app = await open(tester);
      expect(app.insights.driver.driver!.habitId, 1);
      expect(
        app.insights.shownConnections.where((c) => c.involves(1)),
        isEmpty,
      );
    });
  });

  testWidgets('without Plus nothing gives away what was found', (tester) async {
    await open(tester, plus: false);
    for (final t in ['Push-ups', 'Meditate', 'Read', 'Stretch', 'Saturday']) {
      expect(find.textContaining(t, findRichText: true), findsNothing);
    }
    expect(find.text('One thing to work on each week'), findsOneWidget);
    expect(find.byType(NewDefaultSwitch), findsNothing);
  });

  group('Recap', () {
    const november = RecapPage(period: RecapPeriod.month(2026, 11));

    testWidgets('adds up amounts and times, and names the streak', (
      tester,
    ) async {
      final app = await InsightsApp.advice();
      await app.pump(tester, november);
      expect(find.text('What it adds up to'), findsOneWidget);
      expect(
        find.textContaining(' push-ups', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining(' in October'), findsAtLeastNWidgets(2));
      expect(find.text('Brush teeth, still going'), findsOneWidget);
    });

    testWidgets('counts up, but not with reduced motion', (tester) async {
      Future<String> first({required bool still}) async {
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: const Size(400, 800),
              disableAnimations: still,
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: CountUp(
                key: ValueKey(still),
                value: 1000,
                builder: (_, v) => Text('$v'),
              ),
            ),
          ),
        );
        return tester.widget<Text>(find.byType(Text)).data!;
      }

      expect(await first(still: true), '1000');
      expect(await first(still: false), '0');
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 300));
      final middle = int.parse(tester.widget<Text>(find.byType(Text)).data!);
      expect(middle, inExclusiveRange(0, 1000));
      await tester.pumpAndSettle();
      expect(find.text('1000'), findsOneWidget);
    });
  });
}
