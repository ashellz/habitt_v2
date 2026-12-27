import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/pages/insights/connection_page.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/pages/insights/recap_page.dart';
import 'package:habitt/widgets/insights/insight_charts.dart';
import 'package:habitt/widgets/insights/locked_sheet.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/recap_card.dart';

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
      expect(app.insights.homeNews(freeCardAllowed: true)?.recap, isNotNull);
      await app.pump(tester, const RecapPage(period: _november));
      expect(app.insights.homeNews(freeCardAllowed: true)?.recap, isNull);
    });
  });

  group('Insights', () {
    testWidgets('has its parts in order', (tester) async {
      final app = await InsightsApp.create(away: _august);
      await app.pump(tester, const InsightsPage());

      final tops = [
        'November recap',
        'Connections',
        'December so far',
        'After a miss',
        'Past recaps',
      ].map((t) => _top(tester, t));
      expect(tops, orderedEquals([...tops]..sort()));
      expect(find.text('Based on June to November'), findsOneWidget);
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
      expect(find.text('Past recaps'), findsOneWidget);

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
      expect(find.text('Finding out what goes together'), findsOneWidget);
      expect(find.text('11 of 28 days'), findsOneWidget);
      expect(find.textContaining('last 8 weeks'), findsNothing);
      expect(find.text('Past recaps'), findsNothing);
      expect(find.text('After a miss'), findsNothing);
    });

    testWidgets('enough days before the 1st: says when they are compared', (
      tester,
    ) async {
      final app = await InsightsApp.create(
        from: DateTime(2026, 11, 20),
        today: DateTime(2026, 12, 23),
      );
      await app.pump(tester, const InsightsPage());

      expect(
        find.text(
          'There are enough days now. Habitt compares your habits on '
          'January 1.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('of 28 days'), findsNothing);
    });

    testWidgets('a month away: no recap, the older ones stay', (tester) async {
      final app = await InsightsApp.create(away: (d) => d.month == 11);
      await app.pump(tester, const InsightsPage());

      expect(find.text('No recap for November'), findsOneWidget);
      expect(find.text('Past recaps'), findsOneWidget);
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
      // never missed, so there is nothing to come back from
      expect(find.text('After a miss'), findsNothing);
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

    testWidgets('the button hides it and leaves the page', (tester) async {
      final app = await InsightsApp.create();
      final c = app.insights.connections.connections.first;
      await app.pump(
        tester,
        Builder(
          builder:
              (context) => TextButton(
                onPressed: () => openConnection(context, c),
                child: const Text('open'),
              ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hide connection'));
      await tester.pumpAndSettle();
      expect(find.byType(ConnectionPage), findsNothing);
      expect(app.insights.hasHiddenConnections, isTrue);
    });

    testWidgets('hiding takes it out everywhere until shown again', (
      tester,
    ) async {
      final app = await InsightsApp.create();
      final c = app.insights.connections.connections.first;
      app.insights.hideConnection(c);
      await app.pump(tester, const InsightsPage());

      expect(find.byType(ConnectionCard), findsNothing);
      // hidden isn't the same as not found
      expect(find.text('No clear connections'), findsNothing);
      expect(
        app.insights
            .connectionsAt(monthStart(DateTime(2026, 12)))
            .connections
            .any((x) => x.pairKey == c.pairKey),
        isFalse,
      );
      expect(app.insights.statusFor(c.habitId), isNot(ConnectionStatus.found));

      await tester.tap(find.text('Show hidden'));
      await tester.pumpAndSettle();
      expect(find.byType(ConnectionCard), findsOneWidget);
      expect(find.text('Show hidden'), findsNothing);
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
      expect(find.text('Not now'), findsOneWidget);
      expect(find.text('After a miss'), findsOneWidget);
      for (final name in ['Walk', 'Read', 'Drink water']) {
        expect(find.textContaining(name, findRichText: true), findsNothing);
      }
      expect(find.text('Connections'), findsNothing);
      expect(find.text('Past recaps'), findsNothing);
      // nothing else on the page is a number
      final numbers = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .where((t) => t.contains(RegExp(r'\d')));
      expect(numbers.toSet(), {
        '${recap.completed} done',
        '${recap.percent}% of what you planned',
        'After 2 planned days',
        'After 3 or more',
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

    testWidgets('Not now goes back', (tester) async {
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
        still: true,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.byType(InsightsPage), findsNothing);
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

    for (final lang in ['bs', 'de', 'en', 'es', 'fr', 'it', 'pt', 'tr']) {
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
