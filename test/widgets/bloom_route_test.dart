import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/widgets/habitt_sync/bloom_route.dart';

void main() {
  final seen = <double>[];

  Widget page(BuildContext context, {bool signUp = false}) {
    final intro = BloomRoute.introOf(context);
    intro.addListener(() => seen.add(intro.value));
    return Scaffold(
      body: Column(
        children: bloomStagger(intro, [
          const Text('title'),
          const SizedBox(height: 10),
          if (signUp) const TextField(key: ValueKey('name')),
          const TextField(key: ValueKey('email')),
        ]),
      ),
    );
  }

  Future<NavigatorState> pumpHome(WidgetTester tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: key, home: const Text('home')),
    );
    return key.currentState!;
  }

  setUp(seen.clear);

  test('the bloom curves start empty and land at rest', () {
    expect(Bloom.background(0), 0);
    expect(Bloom.glowOpacity(0), 0);
    expect(Bloom.card(0), 0);
    expect(Bloom.element(0, 0), 0);
    // the glows wash over the screen before they settle
    expect(Bloom.glowScale(0.5), greaterThan(1.5));
    expect(Bloom.background(1), 1);
    expect(Bloom.glowOpacity(1), 1);
    expect(Bloom.glowScale(1), 1);
    expect(Bloom.card(1), 1);
    for (var i = 0; i < 20; i++) {
      expect(Bloom.element(1, i), 1);
    }
  });

  testWidgets('plays the intro once, holds it at 1 and never plays it back', (
    tester,
  ) async {
    final nav = await pumpHome(tester);
    nav.push(BloomRoute<void>(builder: page));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(seen, isNotEmpty);
    expect(seen.last, inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(seen.last, 1);
    expect(seen, orderedEquals([...seen]..sort()));

    final countAtRest = seen.length;
    nav.pop();
    await tester.pumpAndSettle();
    expect(seen.length, countAtRest);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('with reduced motion the page is at rest right away', (
    tester,
  ) async {
    late ValueListenable<double> intro;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Builder(
            builder:
                (context) => TextButton(
                  onPressed:
                      () => Navigator.of(context).push(
                        BloomRoute<void>(
                          builder: (context) {
                            intro = BloomRoute.introOf(context);
                            return const Text('page');
                          },
                        ),
                      ),
                  child: const Text('open'),
                ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(intro.value, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('a keyed field keeps its state when elements are added above', (
    tester,
  ) async {
    final signUp = ValueNotifier(false);
    final nav = await pumpHome(tester);
    nav.push(
      BloomRoute<void>(
        builder:
            (context) => ValueListenableBuilder(
              valueListenable: signUp,
              builder: (context, s, _) => page(context, signUp: s),
            ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('email')), 'a@b.c');
    final before = tester.state(find.byKey(const ValueKey('email')));
    signUp.value = true;
    await tester.pump();
    expect(tester.state(find.byKey(const ValueKey('email'))), same(before));
    expect(find.text('a@b.c'), findsOneWidget);
  });
}
