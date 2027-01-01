import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/pages/insights/connection_page.dart';
import 'package:habitt/pages/insights/driver_page.dart';
import 'package:habitt/pages/insights/focus_ideas_page.dart';
import 'package:habitt/pages/insights/focus_result_page.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/pages/insights/recap_page.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/widgets/insights/insight_charts.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/locked_sheet.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/recap_card.dart';
import 'package:habitt/widgets/insights/linked_habits.dart';
import 'package:habitt/widgets/insights/tap_card.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';

import '../../fixtures/insights_app.dart';
import '../../fixtures/insights_factory.dart';

const _november = RecapPeriod.month(2026, 11);

bool _august(DateTime d) => d.year == 2026 && d.month == 8;

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;

void main() {
  group('Recap', () {
    testWidgets('a full month shows every part', (tester) async {
      final app = await InsightsApp.create(away: _august);
      await app.pump(tester, const RecapPage(period: _november));

      for (final t in [
        'Monthly recap',
        'November 2026',
        'Habit of the month',
        'Most done',
        'Longest streak',
        'Perfect days',
        'Completion',
        'What changed',
        'Connection',
        'Your days',
      ]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.byType(ConnectionCard), findsOneWidget);
    });

    testWidgets('a month without a connection has no such part', (
      tester,
    ) async {
      final app = await InsightsApp.create(
        done: {insightHabit(1, 'Read'): chanceOf(.8, 1)},
      );
      await app.pump(tester, const RecapPage(period: _november));

      expect(find.text('Habit of the month'), findsOneWidget);
      expect(find.text('Connection'), findsNothing);
    });

    testWidgets('no habit of the month when nothing reaches half', (
      tester,
    ) async {
      final app = await InsightsApp.create(
        done: {insightHabit(1, 'Read'): everyTen(3)},
      );
      await app.pump(tester, const RecapPage(period: _november));

      expect(find.text('Habit of the month'), findsNothing);
      expect(find.text('Most done'), findsOneWidget);
      expect(find.text('Your days'), findsOneWidget);
    });

    testWidgets('a quiet month shows no rate, change or habit of the month', (
      tester,
    ) async {
      final app = await InsightsApp.create(
        away: (d) => d.month == 11 && d.day > 6,
      );
      await app.pump(tester, const RecapPage(period: _november));

      expect(find.text('A quiet month'), findsOneWidget);
      expect(find.text('Most done'), findsOneWidget);
      expect(find.text('Your days'), findsOneWidget);
      expect(find.text('Habit of the month'), findsNothing);
      expect(find.text('Completion'), findsNothing);
      expect(find.text('What changed'), findsNothing);
      expect(find.text('Connection'), findsNothing);
      expect(find.textContaining('%'), findsNothing);
    });

    testWidgets('a year says which month was not used', (tester) async {
      final app = await InsightsApp.create(
        from: DateTime(2025, 6),
        today: DateTime(2027, 1, 3),
        away: _august,
      );
      await app.pump(tester, const RecapPage(period: RecapPeriod.year(2026)));

      expect(find.text('Yearly recap'), findsOneWidget);
      expect(find.text('Habit of the year'), findsOneWidget);
      expect(find.text('Your year'), findsOneWidget);
      expect(
        find.text("Nothing logged in August, so it isn't counted against you"),
        findsOneWidget,
      );
    });

    testWidgets('previous skips an unused month and back leaves the page', (
      tester,
    ) async {
      final app = await InsightsApp.create(away: _august);
      await app.pump(
        tester,
        Builder(
          builder:
              (context) => TextButton(
                onPressed:
                    () => openRecap(context, const RecapPeriod.month(2026, 9)),
                child: const Text('open'),
              ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Previous page'));
      await tester.pumpAndSettle();
      expect(find.text('July 2026'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Next page'));
      await tester.pumpAndSettle();
      expect(find.text('September 2026'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('opening the latest one marks it as seen', (tester) async {
      final app = await InsightsApp.create();
      app.insights.warmUp();
      expect(app.insights.homeNews(freeCardAllowed: true), isA<RecapNews>());
      await app.pump(tester, const RecapPage(period: _november));
      expect(
        app.insights.homeNews(freeCardAllowed: true),
        isNot(isA<RecapNews>()),
      );
    });
  });

  group('Insights', () {
    testWidgets('has its parts in order', (tester) async {
      final app = await InsightsApp.create(away: _august);
      await app.pump(tester, const InsightsPage());

      final tops = [
        'November recap',
        'Going well',
        'December so far',
        'Recaps',
      ].map((t) => _top(tester, t));
      expect(tops, orderedEquals([...tops]..sort()));
      expect(find.text('June to November'), findsOneWidget);
      expect(app.insights.hasNewConnections, isFalse);
      expect(app.insights.hasNewRecap, isTrue);
    });

    testWidgets('an unused month does not open, a used one does', (
      tester,
    ) async {
      final app = await InsightsApp.create(away: _august);
      await app.pump(tester, const InsightsPage());

      expect(find.text('Nothing logged'), findsOneWidget);
      await tester.tap(find.text('August'));
      await tester.pumpAndSettle();
      expect(find.text('Recaps'), findsOneWidget);

      await tester.tap(find.text('July'));
      await tester.pumpAndSettle();
      expect(find.text('July 2026'), findsOneWidget);
    });

    testWidgets('long lists of past recaps open on a tap', (tester) async {
      final app = await InsightsApp.create(from: DateTime(2025, 1));
      await app.pump(tester, const InsightsPage());

      final more = find.text('More');
      expect(find.textContaining('habits completed'), findsNWidgets(11));
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(more, findsNothing);
      expect(
        find.textContaining('habits completed').evaluate().length,
        greaterThan(11),
      );
    });

    testWidgets('first weeks: date of the first recap and days so far', (
      tester,
    ) async {
      final app = await InsightsApp.create(
        from: DateTime(2026, 12),
        today: DateTime(2026, 12, 13),
      );
      await app.pump(tester, const InsightsPage());

      expect(find.text('Your first recap comes on January 1'), findsOneWidget);
      expect(find.text('Your first idea is on its way'), findsOneWidget);
      expect(find.text('Comparing your weeks'), findsOneWidget);
      expect(find.text('12 of 56 days'), findsOneWidget);
      expect(find.text('Looking for what goes together'), findsOneWidget);
      expect(find.text('11 of at least 30 days'), findsOneWidget);
      // one note about waiting for this is enough
      expect(find.text('Finding out what goes together'), findsNothing);
      expect(find.text('Slipping'), findsNothing);
    });

    testWidgets('enough days before the 1st: says when they are compared', (
      tester,
    ) async {
      final app = await InsightsApp.create(
        from: DateTime(2026, 11, 20),
        today: DateTime(2026, 12, 28),
      );
      await app.pump(tester, const InsightsPage());

      expect(
        find.text(
          'There are enough days now. Habitt compares your habits on '
          'January 1.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('at least'), findsNothing);
    });

    testWidgets('a month away: no recap, the older ones stay', (tester) async {
      final app = await InsightsApp.create(away: (d) => d.month == 11);
      await app.pump(tester, const InsightsPage());

      expect(find.text('No recap for November'), findsOneWidget);
      expect(find.text('Recaps'), findsOneWidget);
      expect(find.text('October'), findsOneWidget);
    });

    testWidgets('nothing found says so and promises nothing', (tester) async {
      final app = await InsightsApp.create(
        done: {
          insightHabit(1, 'Read'): (_) => true,
          insightHabit(2, 'Walk'): (_) => true,
        },
      );
      await app.pump(tester, const InsightsPage());

      expect(find.text('No clear connections'), findsOneWidget);
      expect(find.byType(ConnectionCard), findsNothing);
      expect(find.textContaining('Based on'), findsNothing);
      // two habits are too few to look for one that drives the rest
      expect(find.text('What drives your days'), findsNothing);
    });

    testWidgets('no forecast without a fixed-day habit', (tester) async {
      final yoga = sampleHabits().entries.last;
      final app = await InsightsApp.create(done: {yoga.key: yoga.value});
      await app.pump(tester, const InsightsPage());

      expect(find.text('Forecast'), findsNothing);
      expect(find.textContaining('so far'), findsNothing);
      expect(find.byType(MonthForecastDots), findsNothing);
    });
  });

  group('Connection', () {
    testWidgets('shows both rates, the months, the other way and the note', (
      tester,
    ) async {
      final app = await InsightsApp.create(away: _august);
      final c = app.insights.connections.connections.first;
      await app.pump(tester, ConnectionPage(connection: c));

      expect(find.text('Month by month'), findsOneWidget);
      // the unused month keeps its place
      expect(find.text('Aug'), findsOneWidget);
      expect(find.text('The other way round'), findsOneWidget);
      expect(find.textContaining('not why'), findsOneWidget);
      expect(app.insights.store.connectionSeen(c.pairKey), isTrue);
    });

    testWidgets('a negative one says less often', (tester) async {
      final run = chanceOf(.5, 3);
      final app = await InsightsApp.create(
        done: {
          insightHabit(1, 'Run'): run,
          insightHabit(2, 'Swim'): (d) => run(d) ? d.day % 5 == 0 : true,
        },
      );
      final c = app.insights.connections.connections.single;
      expect(c.more, isFalse);
      await app.pump(tester, ConnectionPage(connection: c));

      expect(
        find.textContaining('less often', findRichText: true),
        findsNWidgets(2),
      );
      expect(
        find.textContaining('more often', findRichText: true),
        findsNothing,
      );
    });
  });

  group('Without Plus', () {
    testWidgets('Insights shows the real headline and the locked sheet', (
      tester,
    ) async {
      final app = await InsightsApp.create(plus: false);
      await app.pump(tester, const InsightsPage(), still: true);

      final recap = app.insights.latestRecap!;
      expect(find.text('${recap.completed} done'), findsOneWidget);
      expect(
        find.text('${recap.percent}% of what you planned'),
        findsOneWidget,
      );
      expect(find.text('See the whole picture'), findsOneWidget);
      expect(find.text('Unlock with Plus'), findsOneWidget);
      expect(find.text('Not now'), findsNothing);
      for (final title in [
        'This week',
        'Going well',
        'Slipping',
        'Your weekdays',
        'What drives your days',
        'December so far',
      ]) {
        expect(find.widgetWithText(InsightSection, title), findsOneWidget);
      }
      for (final name in ['Walk', 'Read', 'Drink water']) {
        expect(find.textContaining(name, findRichText: true), findsNothing);
      }
      // two placeholder connections, with nothing to open
      expect(find.text('Connections'), findsOneWidget);
      expect(find.byType(LinkedHabits), findsNWidgets(2));
      expect(
        find.ancestor(
          of: find.byType(LinkedHabits),
          matching: find.byType(TapCard),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.widgetWithText(InsightSection, 'Connections'),
          matching: find.byType(CardChevron),
        ),
        findsNothing,
      );
      expect(find.text('Recaps'), findsNothing);
      // nothing else on the page is a number
      final numbers = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .where((t) => t.contains(RegExp(r'\d')));
      expect(numbers.toSet(), {
        '${recap.completed} done',
        '${recap.percent}% of what you planned',
      });
    });

    testWidgets('every section stands there before it has a result', (
      tester,
    ) async {
      final app = await InsightsApp.create(
        plus: false,
        done: {insightHabit(1, 'Read'): everyTen(3)},
      );
      await app.pump(
        tester,
        const RecapPage(period: _november),
        still: true,
        size: const Size(400, 3000),
      );
      for (final title in [
        'Habit of the month',
        'Most done',
        'What changed',
        'Connection',
        'Your days',
      ]) {
        expect(find.text(title), findsWidgets, reason: title);
      }
    });

    testWidgets('the page behind the lock has no result on it', (tester) async {
      final app = await InsightsApp.create(plus: false);
      await app.pump(
        tester,
        const RecapPage(period: _november),
        still: true,
        size: const Size(400, 3000),
      );

      final card = tester.widget<HabitRecapCard>(find.byType(HabitRecapCard));
      expect(card.placeholder, isTrue);
      expect(card.locked, isTrue);
      // the real completed count and rate are the only numbers, apart from
      // the dates in the calendar
      final recap = app.insights.latestRecap!;
      final dates =
          tester
              .widgetList<Text>(
                find.descendant(
                  of: find.byType(RecapMonthDays),
                  matching: find.byType(Text),
                ),
              )
              .toSet();
      final numbers =
          tester
              .widgetList<Text>(find.byType(Text))
              .where((t) => !dates.contains(t))
              .map((t) => t.data ?? '')
              .where((t) => t.contains(RegExp(r'\d')))
              .toSet();
      expect(numbers, {
        '${recap.completed}',
        '${recap.percent}%',
        'November 2026',
      });
    });

    testWidgets('screen readers hear the hidden values as locked', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final app = await InsightsApp.create(plus: false);
      await app.pump(
        tester,
        const RecapPage(period: _november),
        still: true,
        size: const Size(400, 3000),
      );
      expect(
        find.bySemanticsLabel(RegExp('Hidden until you unlock Plus')),
        findsAtLeastNWidgets(8),
      );
      semantics.dispose();
    });

    testWidgets('the recap card opens the locked recap', (tester) async {
      final app = await InsightsApp.create(plus: false);
      await app.pump(tester, const InsightsPage(), still: true);
      await tester.tap(find.byType(HabitRecapCard));
      await tester.pumpAndSettle();
      expect(find.text('More from November'), findsOneWidget);
    });

    testWidgets('the end of the page can be scrolled above the sheet', (
      tester,
    ) async {
      final app = await InsightsApp.create(plus: false);
      await app.pump(
        tester,
        const RecapPage(period: _november),
        still: true,
        size: const Size(390, 844),
      );
      // from above the sheet
      await tester.dragFrom(const Offset(195, 200), const Offset(0, -5000));
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.byType(RecapMonthDays)).dy,
        lessThan(tester.getTopLeft(find.byType(LockedSheet)).dy),
      );
    });

    testWidgets('three emojis to shuffle, whatever the habits', (tester) async {
      for (final names in [
        <String>[],
        ['Read'],
        ['Read', 'Walk'],
      ]) {
        final app = await InsightsApp.create(
          plus: false,
          done: {
            for (final (n, name) in names.indexed)
              insightHabit(n + 1, name): everyTen(3),
          },
        );
        for (var slot = 0; slot < 3; slot++) {
          final icons = app.insights.lockedIcons(slot: slot);
          expect(icons.toSet(), hasLength(3), reason: '$names');
        }
        if (names.isNotEmpty) {
          // the hidden habit is never the one that shows without motion
          final answer = app.insights.history.habits[1]!.iconPath;
          for (var slot = 0; slot < 3; slot++) {
            final icons = app.insights.lockedIcons(answers: {1}, slot: slot);
            expect(icons.first, isNot(answer));
            expect(icons, contains(answer));
          }
        }
      }
    });

    testWidgets('habits that shuffle never show the same emoji', (
      tester,
    ) async {
      for (final names in [
        <String>[],
        ['Read', 'Walk'],
      ]) {
        final app = await InsightsApp.create(
          plus: false,
          done: {
            for (final (n, name) in names.indexed)
              insightHabit(n + 1, name): everyTen(3),
          },
        );
        await app.pump(tester, const SizedBox(), still: true);
        final pool = app.insights.lockedPool();
        expect(pool.toSet(), hasLength(8), reason: '$names');
      }

      // the three on the sheet, over many turns. The glow never settles, so the
      // page is pushed and pumped by hand.
      final app = await InsightsApp.create(plus: false);
      await app.pump(
        tester,
        Builder(
          builder:
              (context) => TextButton(
                onPressed: () => openInsights(context),
                child: const Text('open'),
              ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      // past the page transition
      await tester.pump(const Duration(seconds: 1));
      final switchers = find.descendant(
        of: find.byType(LockedSheet),
        matching: find.byType(AnimatedSwitcher),
      );
      expect(switchers, findsNWidgets(3));
      final seen = <String>{};
      for (var turn = 0; turn < 30; turn++) {
        await tester.pump(const Duration(seconds: 1));
        // what each habit shows now, not the one still fading out
        final shown = [
          for (var i = 0; i < 3; i++)
            tester
                .widgetList<TextIcon>(
                  find.descendant(
                    of: switchers.at(i),
                    matching: find.byType(TextIcon),
                  ),
                )
                .last
                .text,
        ];
        expect(shown, hasLength(3));
        expect(shown.toSet(), hasLength(3), reason: 'turn $turn');
        seen.addAll(shown);
      }
      expect(seen.length, greaterThan(3));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the sheet moves only with animations on', (tester) async {
      final app = await InsightsApp.create(plus: false);
      await app.pump(tester, const InsightsPage(), still: true);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('shuffled emojis never start on the answer', (tester) async {
      final app = await InsightsApp.create(plus: false);
      final i = app.insights;
      final recap = i.latestRecap!;
      String emoji(int id) => i.history.habits[id]!.iconPath;

      expect(
        i.recapTeaser(recap).first,
        isNot(emoji(recap.habitOfPeriod!.habitId)),
      );
      final c = i.connections.connections.first;
      final teaser = i.linkTeaser!;
      expect({
        teaser.left.first,
        teaser.right.first,
      }, isNot({emoji(c.withId), emoji(c.habitId)}));
      final partners = i.partnerTeaser(c.habitId);
      expect(partners, isNot(contains(emoji(c.habitId))));
      expect(partners.first, isNot(emoji(c.withId)));
    });

    testWidgets('the recap page unlocks as soon as Plus starts', (
      tester,
    ) async {
      final app = await InsightsApp.create(plus: false);
      await app.pump(tester, const RecapPage(period: _november), still: true);
      expect(find.text('Unlock with Plus'), findsOneWidget);
      expect(find.textContaining('Drink water'), findsNothing);

      app.plus = true;
      await tester.pumpAndSettle();
      expect(find.text('Unlock with Plus'), findsNothing);
      expect(find.text('Your days'), findsOneWidget);
    });
  });

  group('Fits', () {
    setUpAll(() async {
      final loader = FontLoader('Satoshi');
      for (final w in ['Regular', 'Medium']) {
        final bytes = File('assets/new-fonts/Satoshi-$w.otf').readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    });

    for (final lang in ['bs', 'de', 'en', 'es', 'fr', 'it', 'pt', 'tr', 'zh', 'hi']) {
      testWidgets('all advice, 320 px, large text: $lang', (tester) async {
        for (final page in <Widget Function(InsightsApp)>[
          (_) => const InsightsPage(),
          (_) => const DriverPage(),
          (_) => const FocusIdeasPage(),
          (_) => const RecapPage(period: _november),
          (a) => FocusResultPage(result: a.insights.focusResults.first),
        ]) {
          final app = await InsightsApp.advice(
            prefsValues: {
              'insights_focus':
                  '{"habit":1,"reason":"driver","start":"2026-11-20",'
                  '"at":"2026-11-20T08:00:00.000Z"}',
            },
          );
          await app.pump(
            tester,
            page(app),
            size: const Size(320, 9000),
            locale: Locale(lang),
            textScale: 1.3,
            fontFamily: 'Satoshi',
          );
          expect(tester.takeException(), isNull);
        }
      });
    }

    final pages = <String, Widget Function(InsightsApp)>{
      'Insights': (_) => const InsightsPage(),
      'recap': (_) => const RecapPage(period: _november),
      'connection':
          (a) => ConnectionPage(
            connection: a.insights.connections.connections.first,
          ),
    };
    testWidgets('long habit names', (tester) async {
      final done = sampleHabits();
      for (final h in done.keys) {
        h.name = '${h.name} for at least twenty minutes before breakfast';
      }
      for (final page in pages.values) {
        final app = await InsightsApp.create(done: done);
        await app.pump(tester, page(app), size: const Size(320, 7000));
        expect(tester.takeException(), isNull);
      }
    });

    for (final lang in ['bs', 'de', 'en', 'es', 'fr', 'it', 'pt', 'tr', 'zh', 'hi']) {
      testWidgets('320 px, large text: $lang', (tester) async {
        for (final plus in [true, false]) {
          for (final page in pages.values) {
            final app = await InsightsApp.create(plus: plus);
            await app.pump(
              tester,
              page(app),
              size: const Size(320, 7000),
              locale: Locale(lang),
              textScale: 1.3,
              still: !plus,
              fontFamily: 'Satoshi',
            );
            // an overflow fails here
            expect(tester.takeException(), isNull);
          }
        }
      });
    }
  });
}
