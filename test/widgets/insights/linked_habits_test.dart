import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/widgets/insights/linked_habits.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    List<String> emojis, {
    bool still = false,
  }) => tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: ShufflingEmoji(emojis, size: 40)),
      ),
    ),
  );

  Future<void> wait(WidgetTester tester) async {
    await tester.pump(ShufflingEmoji.interval);
    await tester.pumpAndSettle();
  }

  testWidgets('takes turns and starts again', (tester) async {
    await pump(tester, ['a', 'b']);
    expect(find.text('a'), findsOneWidget);
    await wait(tester);
    expect(find.text('b'), findsOneWidget);
    expect(find.text('a'), findsNothing);
    await wait(tester);
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('stays on the first with reduced motion', (tester) async {
    await pump(tester, ['a', 'b'], still: true);
    await wait(tester);
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('a single one never changes', (tester) async {
    await pump(tester, ['a']);
    await wait(tester);
    expect(find.text('a'), findsOneWidget);
  });
}
