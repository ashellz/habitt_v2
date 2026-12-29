import 'dart:convert';

import 'package:flutter/material.dart' hide Focus;
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/pages/insights/driver_page.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/services/goal_check_in_analyzer.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/goal_check_in/goal_suggestion_card.dart';
import 'package:habitt/widgets/habit_details/habit_weekday_section.dart';
import 'package:habitt/pages/insights/focus_ideas_page.dart';
import 'package:habitt/pages/insights/focus_page.dart';
import 'package:habitt/pages/insights/focus_result_page.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/pages/insights/recap_page.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/util/date_key.dart';
import 'package:habitt/widgets/default/new_default_switch.dart';
import 'package:habitt/widgets/insights/count_up.dart';
import 'package:habitt/widgets/insights/focus_idea_row.dart';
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
      // the driver's numbers are on its page
      expect(find.text('Your better days go with it.'), findsOneWidget);
      expect(find.textContaining('of the last 28 days'), findsNothing);

      await tester.tap(find.text('Focus'));
      await tester.pumpAndSettle();
      expect(find.text('Your focus'), findsOneWidget);
      expect(find.text('Day 1 of 14'), findsOneWidget);
      expect(find.text('Your result comes on December 21.'), findsOneWidget);
      expect(find.text('This week'), findsNothing);
      expect(app.insights.canFocusDriver, isFalse);

      // asks first
      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      expect(find.text('Stop this focus?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(app.insights.focus, isNotNull);

      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stop').last);
      await tester.pumpAndSettle();
      expect(app.insights.focus, isNull);
      expect(find.text('Focus on Push-ups'), findsOneWidget);
    });

    testWidgets('the idea and the focus fade into each other', (tester) async {
      final app = await open(tester);
      double opacity(String text) => tester
          .widgetList<FadeTransition>(
            find.ancestor(
              of: find.text(text),
              matching: find.byType(FadeTransition),
            ),
          )
          .map((f) => f.opacity.value)
          .reduce((a, b) => a * b);

      app.insights.startFocus(1, FocusReason.driver);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(opacity('Focus on Push-ups'), inExclusiveRange(0, 1));
      expect(opacity('Day 1 of 14'), 0);
      await tester.pump(const Duration(milliseconds: 220));
      expect(opacity('Focus on Push-ups'), 0);
      expect(opacity('Day 1 of 14'), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(find.text('Focus on Push-ups'), findsNothing);

      // the old card outlives its focus
      app.insights.stopFocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(tester.takeException(), isNull);
      expect(find.text('Day 1 of 14'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Day 1 of 14'), findsNothing);
    });

    testWidgets('"Not now" moves on, and Meditate has its own button', (
      tester,
    ) async {
      final app = await open(tester);
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(InsightSection, 'What drives your days'),
          matching: find.text('Not now'),
        ),
      );
      await tester.pumpAndSettle();
      expect(app.insights.focusSuggestion, isNull);
      // the driver itself stays, on its own card
      expect(find.text('Better days go with Push-ups'), findsOneWidget);
      expect(find.text('This week'), findsNothing);
      // something is slipping, so this would be wrong
      expect(find.text('Nothing needs work this week'), findsNothing);
    });

    testWidgets('"Other ideas" only has habits to focus on', (tester) async {
      final app = await open(tester);
      await tester.tap(find.text('Other ideas'));
      await tester.pumpAndSettle();
      expect(find.byType(FocusIdeasPage), findsOneWidget);
      expect(find.text('Push-ups'), findsOneWidget);
      expect(find.text('Lower'), findsNothing);
      // by why, the numbers without a sentence
      expect(
        find.descendant(
          of: find.widgetWithText(InsightSection, 'What drives your days'),
          matching: find.text('Push-ups'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.widgetWithText(InsightSection, 'Falling the most'),
          matching: find.text('Meditate'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('of the last 28 days'), findsNothing);

      // also one with a goal suggestion, whose goal then rests
      expect(app.insights.goalFor(2), isNotNull);
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(FocusIdeaRow, 'Meditate'),
          matching: find.text('Focus'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FocusIdeasPage), findsNothing);
      expect(app.insights.focus!.habitId, 2);
      expect(app.insights.goalOffer(2), isNull);
    });

    testWidgets('a running focus opens the 4 weeks before', (tester) async {
      final app = await open(tester, prefs: _running(5));
      expect(find.text('Day 6 of 14'), findsOneWidget);
      expect(find.text('So far'), findsNothing);
      expect(find.text('Everything else'), findsNothing);

      await tester.tap(find.text('Day 6 of 14'));
      await tester.pumpAndSettle();
      expect(find.byType(FocusPage), findsOneWidget);
      expect(find.text('Day 6 of 14'), findsOneWidget);
      expect(find.textContaining(' of 5 days'), findsOneWidget);
      // both in percent, for the habit and the rest
      expect(find.text('Now'), findsNWidgets(2));
      expect(find.text('Before'), findsNWidgets(2));
      expect(find.textContaining('days a week'), findsNothing);
      expect(find.text('Everything else'), findsOneWidget);

      // stopped on another device
      app.insights.stopFocus();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('So far'), findsNothing);
    });

    testWidgets('a long title goes on a second line, next to its button', (
      tester,
    ) async {
      final app = await InsightsApp.advice();
      for (final (locale, scale) in [('de', 1.0), ('es', 1.0), ('en', 1.5)]) {
        await app.pump(
          tester,
          const InsightsPage(),
          size: const Size(320, 9000),
          locale: Locale(locale),
          textScale: scale,
        );
        expect(tester.takeException(), isNull, reason: locale);
        final loc = lookupAppLocalizations(Locale(locale));
        final button = tester.getRect(find.text(loc.focusOther));
        final title = tester.getRect(find.text(loc.driverTitle));
        expect(button.right, lessThan(320));
        expect(title.right, lessThan(button.left));
        expect(title.height, greaterThan(40));
      }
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
      // the weekly sheet's card, once and not in the slipping row
      expect(find.byType(GoalSuggestionCard), findsOneWidget);

      await tester.tap(find.text('Lower'));
      await tester.pumpAndSettle();
      expect(goal(), 10 * 60);
      await _settle(tester);
      expect(find.text('Lowered'), findsOneWidget);
      // the weekly check-in doesn't ask again
      expect(app.insights.goalFor(2), isNull);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(goal(), 20 * 60);
      expect(find.text('Lower'), findsOneWidget);
      await _settle(tester);
      expect(find.text('Lower'), findsOneWidget);
    });

    testWidgets('a goal turned down can still be changed later', (
      tester,
    ) async {
      final app = await open(tester);
      app.insights.store.goals.startCooldown(2, [GoalDirection.lower]);
      await app.pump(tester, const InsightsPage());
      expect(app.insights.goalFor(2), isNull);
      final box = find.byType(GoalSuggestionCard);
      expect(
        find.descendant(of: box, matching: find.textContaining('Keep')),
        findsNothing,
      );
      final button = find.widgetWithText(NewDefaultButton, 'Lower');
      expect(
        tester.getSize(button).width,
        greaterThan(tester.getSize(box).width * .8),
      );
      await tester.tap(find.text('Lower'));
      await tester.pumpAndSettle();
      expect(app.habits.habits.firstWhere((h) => h.id == 2).duration, 10 * 60);
      await _settle(tester);
    });

    testWidgets('a goal shows also for a habit that isn\'t slipping', (
      tester,
    ) async {
      final done = everyTen(2);
      final app = await InsightsApp.create(
        done: {
          insightHabit(1, 'Run')
                ..trackingType = HabitTrackingType.duration
                ..duration = 20 * 60:
              done,
          insightHabit(2, 'Read'): (_) => true,
        },
        logged:
            (h, d) =>
                h.id == 1 ? (done(d) ? 20 * 60 : (8 + d.day % 5) * 60) : null,
      );
      await app.pump(tester, const InsightsPage());
      expect(app.insights.trends.slipping, isEmpty);
      expect(find.text('Goals to adjust'), findsOneWidget);

      await tester.tap(find.text('Lower'));
      await tester.pumpAndSettle();
      await _settle(tester);
      // stays for the undo, until the page is left
      expect(find.text('Goals to adjust'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
      app.insights.forgetAnswers();
      expect(app.insights.goalHabits, isEmpty);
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

      await tester.tap(find.text('Take off'));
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
      expect(find.text('Take off'), findsOneWidget);
      await _settle(tester);
      expect(find.text('Take off'), findsOneWidget);
    });
  });

  group('A weak weekday in the habit\'s details', () {
    Widget section(int id) => Scaffold(
      body: SingleChildScrollView(child: HabitWeekdaySection(habitId: id)),
    );

    testWidgets('taken off and undone there, until the page is left', (
      tester,
    ) async {
      final app = await InsightsApp.advice();
      await app.pump(tester, section(3));
      expect(find.text('Your Saturdays'), findsOneWidget);
      // the page already names it
      expect(find.text('Read'), findsNothing);

      Future<void> takeOff() async {
        await tester.tap(find.text('Take off'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apply'));
        await _settle(tester);
      }

      await takeOff();
      expect(find.text('Saturdays are off now'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await _settle(tester);
      expect(find.text('Take off'), findsOneWidget);

      await takeOff();
      await app.pump(tester, const Scaffold());
      expect(app.insights.dayOff, isNull);
      expect(app.insights.weekdayFor(3), isNull);
    });

    testWidgets('made optional and undone, still planned', (tester) async {
      final app = await InsightsApp.advice();
      await app.pump(tester, section(3));
      Habit habit() => app.habits.habits.firstWhere((h) => h.id == 3);
      await tester.tap(find.text('Make optional'));
      await tester.pumpAndSettle();
      expect(find.text('Make Saturdays optional?'), findsOneWidget);
      await tester.tap(find.text('Apply'));
      await _settle(tester);
      expect(find.text('Saturdays are optional now'), findsOneWidget);
      expect(habit().optionalDays, [6]);
      expect(habit().optional, isFalse);
      expect(habit().scheduleType, ScheduleType.daily);

      await tester.tap(find.text('Undo'));
      await _settle(tester);
      expect(habit().optionalDays, isEmpty);
      expect(find.text('Make optional'), findsOneWidget);
    });

    testWidgets('a page above it leaves its undo alone', (tester) async {
      final app = await InsightsApp.advice();
      await app.pump(tester, section(3));
      app.insights.takeDayOff(app.insights.weekdayFor(3)!);
      await _settle(tester);
      final context = tester.element(find.byType(HabitWeekdaySection));
      openInsights(context);
      await tester.pumpAndSettle();
      Navigator.of(context).pop();
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsOneWidget);
      expect(app.insights.dayOff, isNotNull);
    });

    testWidgets('no room without a pattern or without Plus', (tester) async {
      final app = await InsightsApp.advice();
      await app.pump(tester, section(4));
      expect(find.byType(Text), findsNothing);

      final free = await InsightsApp.advice(plus: false);
      await free.pump(tester, section(3));
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('a weekend, in every language', (tester) async {
      for (final locale in AppLocalizations.supportedLocales) {
        final app = await InsightsApp.create(
          done: {
            insightHabit(1, 'Run'): (d) => d.weekday < 6,
            insightHabit(2, 'Read'): (_) => true,
          },
        );
        await app.pump(tester, section(1), locale: locale);
        expect(tester.takeException(), isNull);
        final loc = lookupAppLocalizations(locale);
        expect(find.text(loc.weekdayTitle('weekend')), findsOneWidget);
        expect(loc.weekdayTitle('weekend'), isNot(loc.weekdayTitle('sun')));
        await tester.tap(find.text(loc.weekdayTakeOff));
        await tester.pumpAndSettle();
        expect(find.text(loc.weekdayOffTitle('weekend')), findsOneWidget);
        await tester.tap(find.text(loc.apply));
        await _settle(tester);
        expect(app.habits.habits.first.selectedDaysAWeek, [1, 2, 3, 4, 5]);
        expect(find.text(loc.weekdayOffDone('weekend')), findsOneWidget);
      }
    });
  });

  group('What drives the days', () {
    testWidgets('its page lists every other habit and can start it', (
      tester,
    ) async {
      final app = await open(tester);
      // the week's idea and the driver are one card
      expect(find.text('What drives your days'), findsOneWidget);
      expect(find.text('Better days go with Push-ups'), findsNothing);
      await tester.tap(find.text('Focus on Push-ups'));
      await tester.pumpAndSettle();
      expect(find.byType(DriverPage), findsOneWidget);
      expect(find.text('Goes better with it'), findsOneWidget);
      expect(find.text('More with Push-ups'), findsOneWidget);
      expect(find.textContaining(' of 10 days'), findsWidgets);
      for (final name in ['Meditate', 'Read', 'Drink water', 'Stretch']) {
        expect(find.text(name), findsOneWidget);
      }
      await tester.tap(find.text('Make it my focus'));
      await tester.pumpAndSettle();
      expect(find.byType(DriverPage), findsNothing);
      expect(app.insights.focus!.habitId, 1);
    });

    testWidgets('its page says so while it is the focus', (tester) async {
      final app = await InsightsApp.advice(prefsValues: _running(4));
      await app.pump(tester, const DriverPage());
      expect(find.text('This is your focus, day 5 of 14.'), findsOneWidget);
      expect(find.text('Make it my focus'), findsNothing);
    });

    testWidgets('another focus keeps it from being picked', (tester) async {
      final app = await open(tester);
      app.insights.startFocus(3, FocusReason.low);
      await tester.pumpAndSettle();
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Your focus'), lessThan(top('What drives your days')));
      expect(top('What drives your days'), lessThan(top('Goals to adjust')));

      await tester.tap(find.text('Better days go with Push-ups'));
      await tester.pumpAndSettle();
      expect(
        find.text('Read is your focus until December 21.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Make it my focus'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(DriverPage), findsOneWidget);
      expect(app.insights.focus!.habitId, 3);
    });

    testWidgets('first on the page when there is nothing to start', (
      tester,
    ) async {
      final app = await open(tester, focus: false);
      expect(app.insights.focusSuggestion, isNull);
      expect(
        tester.getTopLeft(find.text('What drives your days')).dy,
        lessThan(tester.getTopLeft(find.text('Slipping')).dy),
      );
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
