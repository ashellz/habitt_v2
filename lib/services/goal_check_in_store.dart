import 'package:habitt/models/user_decisions.dart';
import 'package:habitt/services/decision_store.dart';
import 'package:habitt/services/goal_check_in_analyzer.dart';
import 'package:habitt/util/date_key.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the goal check-in remembers: when the weekly sheet last showed and the
/// answers per habit and direction, both kept in [DecisionStore] and shared
/// with the user's other devices, and which habits already got the lighter-day
/// sheet today, on this device only. See docs/goal_check_in.md.
class GoalCheckInStore {
  GoalCheckInStore(this._prefs, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final SharedPreferences _prefs;
  final DateTime Function() _clock;
  late final DecisionStore _decisions = DecisionStore.of(_prefs);

  static const String _lighterShownPrefix = 'lighter_day_shown';

  static const Duration cadence = Duration(days: 7);
  static const Duration cooldown = Duration(days: 14);

  static Future<GoalCheckInStore> load() async =>
      GoalCheckInStore(await SharedPreferences.getInstance());

  static String _key(int habitId, GoalDirection direction) =>
      '$habitId|${direction.name}';

  DateTime? get lastShown => _decisions.value.goalSheetShown;

  /// The weekly sheet may show: never shown, or shown [cadence] ago or more.
  bool get weeklyDue {
    final last = lastShown;
    return last == null || !_clock().isBefore(last.add(cadence));
  }

  void markShown() => _decisions.update(
    (now) => now.copyWith(
      goalSheetShown: DecisionStore.stamp(_clock(), now.goalSheetShown),
    ),
  );

  /// Directions in cooldown for [habitId]. Both while it is the focus: a new
  /// goal halfway would make its two weeks impossible to compare.
  Set<GoalDirection> blocked(int habitId) {
    if (_isFocus(habitId)) return GoalDirection.values.toSet();
    final goals = _decisions.value.goals;
    return {
      for (final d in GoalDirection.values)
        if (goals[_key(habitId, d)] case (
          on: true,
          :final at,
        ) when at.add(cooldown).isAfter(_clock()))
          d,
    };
  }

  bool _isFocus(int habitId) {
    final focus = _decisions.value.running;
    if (focus == null || focus.habitId != habitId) return false;
    final day = calendarDaysBetween(focus.start, _clock());
    // one that is over has no result yet until Insights works it out
    return day >= 0 && day < UserDecisions.focusDays;
  }

  void startCooldown(int habitId, Iterable<GoalDirection> directions) =>
      _answer(habitId, directions, true);

  /// Undo. Saved like an answer, so it reaches the other devices.
  void clearCooldown(int habitId, Iterable<GoalDirection> directions) =>
      _answer(habitId, directions, false);

  void _answer(int habitId, Iterable<GoalDirection> directions, bool on) =>
      _decisions.update(
        (now) => now.copyWith(
          goals: {
            ...now.goals,
            for (final d in directions)
              _key(habitId, d): (
                on: on,
                at: DecisionStore.stamp(
                  _clock(),
                  now.goals[_key(habitId, d)]?.at,
                ),
              ),
          },
        ),
      );

  String _lighterKey(int habitId) =>
      '${_lighterShownPrefix}_${habitId}_${dateKey(_clock())}';

  bool lighterShownToday(int habitId) =>
      _prefs.getBool(_lighterKey(habitId)) ?? false;

  Future<void> markLighterShown(int habitId) =>
      _prefs.setBool(_lighterKey(habitId), true);
}
