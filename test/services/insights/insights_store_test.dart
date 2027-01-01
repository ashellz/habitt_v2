import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/services/insights/insights_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late InsightsStore store;
  late SharedPreferences prefs;
  var now = DateTime(2026, 12, 1, 9);

  setUp(() async {
    now = DateTime(2026, 12, 1, 9);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = InsightsStore(prefs, clock: () => now);
  });

  test('seen flags survive a restart', () {
    store.markRecapSeen('2026-11');
    store.markConnectionsSeen(['1-2', '3-4']);
    final again = InsightsStore(prefs, clock: () => now);
    expect(again.recapSeen('2026-11'), isTrue);
    expect(again.recapSeen('2026-12'), isFalse);
    expect(again.connectionSeen('1-2'), isTrue);
    expect(again.connectionSeen('1-3'), isFalse);
  });

  test('a card shows for 14 days, then not again', () {
    expect(store.cardAllowed('recap:2026-11'), isTrue);
    store.noteCardShown('recap:2026-11');
    now = DateTime(2026, 12, 14, 23);
    store.noteCardShown('recap:2026-11'); // doesn't start over
    expect(store.cardAllowed('recap:2026-11'), isTrue);
    now = DateTime(2026, 12, 15);
    expect(store.cardAllowed('recap:2026-11'), isFalse);
    expect(store.cardAllowed('recap:2026-12'), isTrue);
  });

  test('a closed card stays closed after a restart', () {
    store.closeCard('recap:2026-11');
    expect(
      InsightsStore(prefs, clock: () => now).cardAllowed('recap:2026-11'),
      isFalse,
    );
  });

  test('a clock moved ahead and back starts the 14 days again', () {
    now = DateTime(2027, 6, 1);
    store.noteCardShown('recap:2026-11');
    now = DateTime(2026, 12, 1);
    expect(store.cardAllowed('recap:2026-11'), isTrue);
    store.noteCardShown('recap:2026-11');
    now = DateTime(2026, 12, 20);
    expect(store.cardAllowed('recap:2026-11'), isFalse);
  });

  test('a yearly story is remembered for its year only', () {
    expect(store.storySeen(2026), isFalse);
    store.markStorySeen(2026);
    final restarted = InsightsStore(prefs, clock: () => now);
    expect(restarted.storySeen(2026), isTrue);
    expect(restarted.storySeen(2027), isFalse);
    expect(restarted.storyRevealed(2026), isFalse);
    store.markStoryRevealed(2026);
    expect(restarted.storyRevealed(2026), isTrue);
    expect(restarted.storyRevealed(2027), isFalse);
  });
}
