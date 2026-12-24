import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/pages/insights/connection_page.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/pages/insights/recap_page.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/connections_section.dart';
import 'package:habitt/widgets/insights/insights_calendar_card.dart';
import 'package:habitt/widgets/insights/insights_home_card.dart';

import '../../fixtures/insights_app.dart';

Widget _in(Widget child) => Scaffold(body: SingleChildScrollView(child: child));

void main() {
  group('Home card', () {
    const card = InsightsHomeCard();
    const recapTitle = 'Your November recap';
    const linkTitle = 'New connection';
    const chevron = ValueKey('home card chevron');

    testWidgets('recap first, then the connection, then nothing', (
      tester,
    ) async {
      final app = await InsightsApp.create();
      await app.pump(tester, _in(card));
      expect(find.text(recapTitle), findsOneWidget);
      expect(find.text(linkTitle), findsNothing);

      // no dismiss button: opening is what takes a card away
      expect(find.bySemanticsLabel('Dismiss'), findsNothing);
      await tester.tap(find.text(recapTitle));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(recapTitle), findsNothing);
      expect(find.text(linkTitle), findsOneWidget);

      await tester.tap(find.text(linkTitle));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(linkTitle), findsNothing);
    });

    testWidgets('opens the recap and is gone afterwards', (tester) async {
      final app = await InsightsApp.create();
      await app.pump(tester, _in(card));
      await tester.tap(find.text(recapTitle));
      await tester.pumpAndSettle();
      expect(find.byType(RecapPage), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(recapTitle), findsNothing);

      await tester.tap(find.text(linkTitle));
      await tester.pumpAndSettle();
      expect(find.byType(ConnectionPage), findsOneWidget);
    });

    testWidgets('stays in place while pressed', (tester) async {
      final app = await InsightsApp.create();
      await app.pump(tester, _in(card));
      final top = tester.getTopLeft(find.text(recapTitle)).dy;
      final height = tester.getSize(find.byType(InsightsHomeCard)).height;

      final press = await tester.startGesture(
        tester.getCenter(find.byKey(chevron)),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getTopLeft(find.text(recapTitle)).dy, top);
      expect(tester.getSize(find.byType(InsightsHomeCard)).height, height);

      await press.cancel();
      await tester.pumpAndSettle();
      expect(find.byType(RecapPage), findsNothing);
    });

    testWidgets('the chevron opens it', (tester) async {
      final app = await InsightsApp.create();
      await app.pump(tester, _in(card));
      await tester.tap(find.byKey(chevron));
      await tester.pumpAndSettle();
      expect(find.byType(RecapPage), findsOneWidget);
    });

    testWidgets('only while today is selected', (tester) async {
      final app = await InsightsApp.create();
      await app.pump(tester, _in(card));
      app.habits
        ..selectedDate = DateTime.now().subtract(const Duration(days: 1))
        ..changed();
      await tester.pumpAndSettle();
      expect(find.text(recapTitle), findsNothing);

      app.habits
        ..selectedDate = DateTime.now()
        ..changed();
      await tester.pumpAndSettle();
      expect(find.text(recapTitle), findsOneWidget);
    });

    testWidgets('waits for the habits to load', (tester) async {
      final app = await InsightsApp.create();
      app.habits.isInitialized = false;
      await app.pump(tester, _in(card));
      expect(app.insights.builds, 0);
      expect(find.text(recapTitle), findsNothing);

      app.habits
        ..isInitialized = true
        ..changed();
      await tester.pumpAndSettle();
      expect(find.text(recapTitle), findsOneWidget);
    });

    testWidgets('gone 14 days after it first showed', (tester) async {
      final app = await InsightsApp.create(
        today: DateTime(2026, 12, 15),
        prefsValues: {
          'insights_card_first_shown': ['recap:2026-11|2026-12-01'],
        },
      );
      final key = app.insights.latestRecap!.period.key;
      await app.prefs.setStringList('insights_card_first_shown', [
        'recap:$key|2026-12-01',
      ]);
      await app.pump(tester, _in(card));
      expect(find.text(recapTitle), findsNothing);
    });

    testWidgets('leaves the support banner schedule alone', (tester) async {
      final app = await InsightsApp.create();
      Map<String, Object?> support() => {
        for (final k in app.prefs.getKeys().where(
          (k) => !k.startsWith('insights_'),
        ))
          k: app.prefs.get(k),
      };
      final before = support();
      await app.pump(tester, _in(card));
      await tester.tap(find.text(recapTitle));
      await tester.pumpAndSettle();
      expect(support(), before);
    });

    testWidgets('without Plus: the recap headline, never a connection', (
      tester,
    ) async {
      final app = await InsightsApp.create(plus: false);
      await app.pump(tester, _in(card));
      expect(find.text(recapTitle), findsOneWidget);
      expect(find.textContaining('habits completed'), findsOneWidget);
      expect(find.textContaining('Habit of the month'), findsNothing);

      await tester.tap(find.text(recapTitle));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(linkTitle), findsNothing);
    });

    testWidgets('without Plus: hidden from people who donated', (tester) async {
      final app = await InsightsApp.create(plus: false);
      app.support.markDonated();
      await app.pump(tester, _in(card));
      expect(find.text(recapTitle), findsNothing);
    });
  });

  group('Calendar card', () {
    const card = InsightsCalendarCard();

    testWidgets('has the New tag until Insights was opened', (tester) async {
      final app = await InsightsApp.create();
      await app.pump(tester, _in(card));
      // on the recap, and on Insights for the connection
      expect(find.text('New'), findsNWidgets(2));

      // the habit is the headline, not a sentence about it
      expect(find.text('Habit of the month'), findsOneWidget);
      expect(find.text('Drink water'), findsOneWidget);

      // the recap opens itself, not Insights first
      await tester.tap(find.text('November recap'));
      await tester.pumpAndSettle();
      expect(find.byType(RecapPage), findsOneWidget);
      expect(find.byType(InsightsPage), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      // the connection is still unseen
      expect(find.text('New'), findsOneWidget);

      await tester.tap(find.text('Insights'));
      await tester.pumpAndSettle();
      expect(find.byType(InsightsPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('New'), findsNothing);
      expect(find.text('November recap'), findsOneWidget);
    });

    testWidgets('says when the first recap comes', (tester) async {
      final app = await InsightsApp.create(
        from: DateTime(2026, 12),
        today: DateTime(2026, 12, 13),
      );
      await app.pump(tester, _in(card));
      expect(find.text('Your first recap comes on January 1'), findsOneWidget);
      expect(find.text('New'), findsNothing);
    });

    testWidgets('says when the next one comes after a month away', (
      tester,
    ) async {
      final app = await InsightsApp.create(away: (d) => d.month == 11);
      await app.pump(tester, _in(card));
      expect(find.text('Your next recap comes on January 1'), findsOneWidget);
    });

    testWidgets('has no tag without Plus, and opens the recap', (tester) async {
      final app = await InsightsApp.create(plus: false);
      await app.pump(tester, _in(card));
      expect(find.text('Supporters'), findsNothing);
      expect(find.text('New'), findsNothing);
      expect(find.text('Habit of the month'), findsNothing);
      expect(find.text('Drink water'), findsNothing);

      await tester.tap(find.text('November recap'));
      await tester.pumpAndSettle();
      expect(find.byType(RecapPage), findsOneWidget);
    });
  });

  group('Habit details section', () {
    Future<InsightsApp> pump(
      WidgetTester tester,
      int id, {
      InsightsApp? app,
      bool plus = true,
    }) async {
      final a = app ?? await InsightsApp.create(plus: plus);
      await a.pump(tester, _in(ConnectionsSection(habitId: id)));
      return a;
    }

    testWidgets('found', (tester) async {
      await pump(tester, 2);
      expect(find.byType(ConnectionCard), findsOneWidget);
      await tester.tap(find.text('See all'));
      await tester.pumpAndSettle();
      expect(find.byType(InsightsPage), findsOneWidget);
    });

    testWidgets('nothing found', (tester) async {
      await pump(tester, 4);
      expect(find.text('No clear connections'), findsOneWidget);
    });

    testWidgets('any-day habit', (tester) async {
      await pump(tester, 6);
      expect(find.text('Works with fixed days'), findsOneWidget);
    });

    testWidgets('too few days', (tester) async {
      final app = await InsightsApp.create(
        from: DateTime(2026, 12),
        today: DateTime(2026, 12, 13),
      );
      await pump(tester, 1, app: app);
      expect(find.text('Not enough days yet'), findsOneWidget);
      expect(find.text('11 of 28 days'), findsOneWidget);
    });

    testWidgets('unknown habit takes no room', (tester) async {
      await pump(tester, 99);
      expect(find.text('Connections'), findsNothing);
    });

    testWidgets('without Plus: the count, never the other habit', (
      tester,
    ) async {
      await pump(tester, 2, plus: false);
      expect(find.text('1 connection found'), findsOneWidget);
      expect(find.text('Support'), findsOneWidget);
      expect(find.textContaining('Walk', findRichText: true), findsNothing);

      await pump(tester, 4, plus: false);
      expect(find.text('No clear connections'), findsOneWidget);
      expect(find.text('Support'), findsNothing);
    });
  });

  testWidgets('nothing shows where Plus cannot be bought', (tester) async {
    final app = await InsightsApp.create(plus: false, canBuyPlus: false);
    await app.pump(
      tester,
      _in(
        const Column(
          children: [
            InsightsHomeCard(),
            InsightsCalendarCard(),
            ConnectionsSection(habitId: 2),
          ],
        ),
      ),
    );
    expect(find.byType(Text), findsNothing);
  });
}
