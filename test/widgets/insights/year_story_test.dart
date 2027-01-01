import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/pages/insights/recap_page.dart';
import 'package:habitt/pages/insights/year_story_page.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/widgets/insights/insights_home_card.dart';
import 'package:habitt/widgets/insights/year_recap/scene_perfect.dart';
import 'package:habitt/widgets/insights/year_recap/story_sounds.dart';
import 'package:habitt/widgets/insights/year_recap/year_recap_card.dart';

import '../../fixtures/insights_app.dart';

const _year = RecapPeriod.year(2026);

Future<InsightsApp> _app({bool plus = true}) => InsightsApp.create(
  from: DateTime(2025, 6),
  today: DateTime(2027, 1, 1),
  plus: plus,
);

Widget _opener() => Scaffold(
  body: Builder(
    builder:
        (context) => TextButton(
          onPressed: () => openRecap(context, _year),
          child: const Text('open'),
        ),
  ),
);

/// Opens the recap and waits for the glow.
Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 2200));
}

Future<void> _next(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('next')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1200));
}

void main() {
  testWidgets('plays once, then the recap opens its page', (tester) async {
    final app = await _app();
    await app.pump(tester, _opener(), size: const Size(390, 844));
    await _open(tester);
    expect(find.byType(YearStoryPage), findsOneWidget);
    expect(app.insights.storySeen(2026), isTrue);

    final seen = <String>[];
    while (find.text('See recap').evaluate().isEmpty) {
      await _next(tester);
      for (final t in [
        'Habits you completed in 2026',
        'Days you showed up',
        'What you did most',
        'Longest streak',
        'Longest perfect day streak',
        'Habit of the year',
        'That was your year',
      ]) {
        if (find.text(t).evaluate().isNotEmpty) seen.add(t);
      }
    }
    expect(seen, [
      'Habits you completed in 2026',
      'Days you showed up',
      'What you did most',
      'Longest streak',
      'Longest perfect day streak',
      'Habit of the year',
      'That was your year',
    ]);
    await tester.tap(find.text('See recap'));
    await tester.pumpAndSettle();
    expect(find.byType(YearStoryPage), findsNothing);
    expect(find.text('Yearly recap'), findsOneWidget);

    // back leads to where it was opened from
    Navigator.of(tester.element(find.byType(RecapPage))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(YearStoryPage), findsNothing);
    expect(find.byType(RecapPage), findsOneWidget);
  });

  testWidgets('Play on the page shows it again and returns', (tester) async {
    final app = await _app();
    await app.pump(tester, const RecapPage(period: _year));
    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2200));
    expect(find.byType(YearStoryPage), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(YearStoryPage), findsNothing);
    expect(find.byType(RecapPage), findsOneWidget);
  });

  testWidgets('without Plus it keeps the answers and waits', (tester) async {
    final app = await _app(plus: false);
    await app.pump(tester, _opener(), size: const Size(390, 844));
    await _open(tester);
    final best = app.insights.recaps.recap(_year)!.habitOfPeriod!;
    final name = app.insights.history.habits[best.habitId]!.name;
    final seen = <String>[];
    while (find.byKey(const ValueKey('open')).evaluate().isEmpty) {
      await _next(tester);
      for (final t in [
        'Habits you completed in 2026',
        'Days you showed up',
        'What you did most',
        'Longest streak',
        'Longest perfect day streak',
        'Which one is it?',
        'There’s more to your 2026',
        'That was your year',
      ]) {
        if (find.text(t).evaluate().isNotEmpty) seen.add(t);
      }
      if (find.byKey(const ValueKey('unlock')).evaluate().isEmpty) continue;
      // neither names it, and neither moves on by itself
      expect(find.text(name), findsNothing);
      final shown = seen.last;
      await tester.pump(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text(
          shown == 'What you did most' ? 'There’s more to your 2026' : shown,
        ),
        findsOneWidget,
      );
    }
    expect(seen, [
      'Habits you completed in 2026',
      'Days you showed up',
      'Longest streak',
      'Longest perfect day streak',
      'Which one is it?',
      // one of the things that wait
      'What you did most',
      'There’s more to your 2026',
      'That was your year',
    ]);
    expect(app.insights.revealReady(app.insights.recaps.recap(_year)!), false);
  });

  testWidgets('after buying it goes on with the answer', (tester) async {
    final app = await _app(plus: false);
    await app.pump(tester, _opener(), size: const Size(390, 844));
    final recap = app.insights.recaps.recap(_year)!;
    final name =
        app.insights.history.habits[recap.habitOfPeriod!.habitId]!.name;
    var buys = false;
    var offered = 0;
    var finished = 0;
    await app.pump(
      tester,
      YearStoryPage(
        recap: recap,
        onDone: (_) => finished++,
        unlock: (_, [reason = PaywallReason.general, onOffer]) async {
          if (!buys) return false;
          app.plus = true;
          onOffer!(() => offered++);
          return true;
        },
      ),
      size: const Size(390, 844),
      still: true,
    );
    while (find.text('Get Plus to find out').evaluate().isEmpty) {
      await tester.tap(find.byKey(const ValueKey('next')));
      await tester.pumpAndSettle();
    }
    // closing the paywall changes nothing
    await tester.tap(find.byKey(const ValueKey('unlock')));
    await tester.pumpAndSettle();
    expect(find.text('Which one is it?'), findsOneWidget);

    buys = true;
    await tester.tap(find.byKey(const ValueKey('unlock')));
    await tester.pumpAndSettle();
    expect(find.text('Which one is it?'), findsNothing);
    expect(find.text(name), findsOneWidget);
    expect(offered, 0);
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pumpAndSettle();
    expect(find.text('What you did most'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    expect(finished, 1);
    // the sign-in for other devices didn't get in between
    expect(offered, 1);
    expect(app.insights.revealReady(recap), isFalse);
  });

  testWidgets('getting Plus elsewhere: the card says so, and it plays once', (
    tester,
  ) async {
    final app = await _app(plus: false);
    app.insights.markStorySeen(2026);
    app.insights.markRecapSeen(_year);
    app.plus = true;
    const home = Scaffold(
      body: SingleChildScrollView(child: InsightsHomeCard()),
    );
    await app.pump(tester, home, still: true);
    expect(find.text('Your full 2026 is ready'), findsOneWidget);

    await tester.tap(find.byType(YearRecapCard));
    await tester.pumpAndSettle();
    expect(find.byType(YearStoryPage), findsOneWidget);
    expect(find.text('Habit of the year'), findsOneWidget);
    expect(find.text('Let’s look back'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(RecapPage), findsOneWidget);

    Navigator.of(tester.element(find.byType(RecapPage))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(YearRecapCard), findsNothing);
  });

  testWidgets('the reveal plays after the glow', (tester) async {
    final app = await _app(plus: false);
    app.insights.markStorySeen(2026);
    app.plus = true;
    await app.pump(tester, _opener(), size: const Size(390, 844));
    await _open(tester);
    expect(find.text('Habit of the year'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('What you did most'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('That was your year'), findsOneWidget);
  });

  testWidgets('the yearly page shows what the free story showed', (
    tester,
  ) async {
    final app = await _app(plus: false);
    final recap = app.insights.recaps.recap(_year)!;
    await app.pump(tester, const RecapPage(period: _year), still: true);
    for (final title in [
      'Days you showed up',
      'Perfect days',
      'Longest streak',
      'Longest perfect day streak',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('${recap.loggedDays}'), findsOneWidget);
    expect(find.text('${recap.longestStreak} days'), findsWidgets);
    final name =
        app.insights.history.habits[recap.habitOfPeriod!.habitId]!.name;
    if (recap.habitOfPeriod!.habitId != recap.longestStreakHabitId) {
      expect(find.text(name), findsNothing);
    }
  });

  testWidgets('silent until the speaker is tapped', (tester) async {
    final sounds = _FakeSounds();
    var made = 0;
    StorySounds.create = () {
      made++;
      return sounds;
    };
    addTearDown(() => StorySounds.create = StorySounds.new);
    final app = await _app();
    await app.pump(tester, _opener(), size: const Size(390, 844));
    await _open(tester);
    expect(made, 0);

    await tester.tap(find.bySemanticsLabel('Sound'));
    await tester.pump();
    expect(made, 1);
    expect(sounds.musicOn, isTrue);

    // holding the story holds the music
    final hold = await tester.startGesture(const Offset(200, 400));
    await tester.pump(const Duration(seconds: 1));
    expect(sounds.musicOn, isFalse);
    await hold.up();
    await tester.pump();
    expect(sounds.musicOn, isTrue);
    await _next(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(sounds.played.length, greaterThan(2));
    await tester.tap(find.bySemanticsLabel('Sound'));
    await tester.pump();
    expect(sounds.musicOn, isFalse);
    final count = sounds.played.length;
    await _next(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(sounds.played.length, count);
    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.pumpAndSettle();
    expect(sounds.gone, isTrue);
  });

  test('every number of perfect days fits', () {
    for (var n = 1; n <= 1500; n++) {
      final grid = PerfectGrid.of(n, 342);
      expect(grid.size.width, lessThanOrEqualTo(342));
      expect(grid.size.height, lessThanOrEqualTo(PerfectGrid.maxHeight));
      expect(grid.rows * grid.columns, greaterThanOrEqualTo(n));
    }
    expect(PerfectGrid.of(12, 342).columns, 7);
  });

  testWidgets('moves on by itself, taps go on and back, holding pauses', (
    tester,
  ) async {
    final app = await _app();
    await app.pump(tester, _opener(), size: const Size(390, 844));
    await _open(tester);
    const total = 'Habits you completed in 2026';
    expect(find.text(total), findsNothing);

    final hold = await tester.startGesture(const Offset(300, 400));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 20));
    expect(find.text(total), findsNothing);
    await hold.up();
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(total), findsOneWidget);

    await tester.tapAt(const Offset(300, 400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Days you showed up'), findsOneWidget);
    await tester.tapAt(const Offset(40, 400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(total), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion waits for Next and never vibrates', (
    tester,
  ) async {
    final taps = _haptics(tester);
    final app = await _app();
    await app.pump(tester, _opener(), size: const Size(390, 844), still: true);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Let’s look back'), findsOneWidget);
    expect(taps, isEmpty);
  });

  testWidgets('vibrates with the glow and every digit', (tester) async {
    final taps = _haptics(tester);
    final app = await _app();
    await app.pump(tester, _opener(), size: const Size(390, 844));
    await tester.tap(find.text('open'));
    await tester.pump();
    for (var i = 0; i < 180; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(taps.take(8), [
      'light', 'light', 'medium', 'heavy', // the glow
      'medium', 'medium', 'medium', 'medium', // 2 0 2 6
    ]);
    expect(taps.skip(8), List.filled(6, 'selection')); // the habits
    await tester.pumpAndSettle();
  });

  testWidgets('a year has its own card on Home and Insights', (tester) async {
    for (final plus in [true, false]) {
      for (final page in const [
        InsightsPage(),
        Scaffold(body: SingleChildScrollView(child: InsightsHomeCard())),
      ]) {
        final app = await _app(plus: plus);
        await app.pump(
          tester,
          KeyedSubtree(key: UniqueKey(), child: page),
          still: !plus && page is InsightsPage,
        );
        expect(find.byType(YearRecapCard), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(YearRecapCard),
            matching: find.textContaining(RegExp(r'^1,\d{3} habits completed')),
          ),
          findsOneWidget,
        );
      }
    }
  });

  testWidgets('a month keeps its card and page', (tester) async {
    final app = await InsightsApp.create();
    await app.pump(tester, const InsightsPage());
    expect(find.byType(YearRecapCard), findsNothing);
    await app.pump(
      tester,
      const RecapPage(period: RecapPeriod.month(2026, 11)),
    );
    expect(find.byType(YearRecapCard), findsNothing);
    expect(find.text('What you did most'), findsNothing);
  });

  group('Fits 320 px with large text', () {
    setUpAll(() async {
      final loader = FontLoader('Satoshi');
      for (final w in ['Regular', 'Medium', 'Black']) {
        final bytes = File('assets/new-fonts/Satoshi-$w.otf').readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    });

    for (final lang in ['bs', 'de', 'en', 'es', 'fr', 'hi', 'it', 'pt', 'tr', 'zh']) {
      testWidgets(lang, (tester) async {
        for (final plus in [true, false]) {
          // no routes of the round before
          await tester.pumpWidget(const SizedBox());
          final app = await _app(plus: plus);
          Future<void> show(Widget page, Size size) => app.pump(
            tester,
            KeyedSubtree(key: UniqueKey(), child: page),
            size: size,
            locale: Locale(lang),
            textScale: 1.3,
            still: true,
            fontFamily: 'Satoshi',
          );
          await show(const RecapPage(period: _year), const Size(320, 7000));
          expect(tester.takeException(), isNull);

          await show(_opener(), const Size(320, 568));
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          while (find.byKey(const ValueKey('next')).evaluate().isNotEmpty) {
            await tester.tap(find.byKey(const ValueKey('next')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
          expect(find.byKey(const ValueKey('open')), findsOneWidget);
        }
      });
    }
  });
}

class _FakeSounds extends StorySounds {
  final List<StorySound> played = [];
  bool gone = false;
  bool musicOn = false;

  @override
  void prepare() {}

  @override
  Future<void> music(bool on) async => musicOn = on;

  @override
  Future<void> play(StorySound sound) async => played.add(sound);

  @override
  Future<void> dispose() async => gone = true;
}

List<String> _haptics(WidgetTester tester) {
  final taps = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') {
      taps.add(
        (call.arguments as String)
            .replaceFirst('HapticFeedbackType.', '')
            .replaceFirst('Impact', '')
            .replaceFirst('Click', ''),
      );
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return taps;
}
