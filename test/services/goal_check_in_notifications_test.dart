import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/services/goal_check_in_notifications.dart';
import 'package:habitt/services/lighter_day_policy.dart';

import '../fixtures/insights_factory.dart';

LighterDayOffer _offer(
  String name, {
  int? streak,
  bool perfect = false,
  bool save = false,
}) => LighterDayOffer(
  habit:
      insightHabit(1, name)
        ..trackingType = HabitTrackingType.duration
        ..duration = 1800,
  kind: save ? LighterDayKind.saveStreak : LighterDayKind.lighter,
  values: save ? const [] : const [300, 600, 900],
  progress: 0,
  usualGoal: 1800,
  isDuration: true,
  daysLeft: save ? 0 : 2,
  missedYesterday: true,
  order: 0,
  streakAtRisk: streak,
  perfectDaysAtRisk: perfect,
);

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  ({String title, String body}) text(List<LighterDayOffer> offers) =>
      GoalCheckInNotifications.textFor(offers, en);

  test('one habit keeps its own text', () {
    final t = text([_offer('Read')]);
    expect(t.title, contains('Read: '));
    expect(t.body, en.goalCheckInNotifBodyZero);
  });

  test('two and more habits by name, then a count', () {
    expect(text([_offer('Read'), _offer('Running')]), (
      title: 'A lighter evening?',
      body:
          "Read and Running aren't done yet. Lower today's goals where it helps.",
    ));
    expect(
      text([_offer('Read'), _offer('Running'), _offer('Journal')]).body,
      startsWith("Read, Running and 1 more aren't done yet."),
    );
    expect(
      text([for (final n in 'abcde'.split('')) _offer(n)]).body,
      startsWith("a, b and 3 more aren't done yet."),
    );
  });

  test('the longest own streak leads', () {
    expect(
      text([
        _offer('Read', streak: 4),
        _offer('Journal', streak: 12, save: true),
        _offer('Running'),
      ]),
      (
        title: 'Your 12-day streak ends tonight',
        body:
            'Even a little on Journal keeps it going. '
            '2 more habits can get a lighter goal.',
      ),
    );
  });

  test('habits out of lighter days are not counted as able to get one', () {
    expect(
      text([
        _offer('Journal', streak: 12, save: true),
        _offer('Read', streak: 4, save: true),
      ]).body,
      'Even a little on Journal keeps it going.',
    );
  });

  test('the perfect days need every habit, so none is named as enough', () {
    expect(
      text([
        _offer('Read', streak: 30, perfect: true),
        _offer('Running', streak: 30, perfect: true, save: true),
      ]),
      (
        title: 'Your 30-day streak ends tonight',
        body:
            "Read and Running aren't done yet. "
            "Lower today's goals where it helps.",
      ),
    );
  });

  test('every language fills in names and counts', () {
    for (final locale in AppLocalizations.supportedLocales) {
      final loc = lookupAppLocalizations(locale);
      for (final n in [2, 3, 4, 8]) {
        for (final streak in [null, 12]) {
          final t = GoalCheckInNotifications.textFor([
            for (var i = 0; i < n; i++) _offer('Habit$i', streak: streak),
          ], loc);
          expect(t.body, contains('Habit0'), reason: '$locale $n');
          expect('${t.title}${t.body}', isNot(contains('{')));
        }
      }
    }
  });
}
