import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/services/goal_check_in_analyzer.dart';
import 'package:habitt/services/goal_check_in_store.dart';

/// Where a goal suggestion stands.
enum GoalCardStatus { open, applied, skipped }

/// A habit and its goal suggestion.
class GoalCheckInItem {
  const GoalCheckInItem({required this.habit, required this.suggestion});

  final Habit habit;
  final GoalSuggestion suggestion;
}

/// What the buttons of a suggestion do. Undo gets the status it is leaving.
abstract class GoalCheckInActions {
  Future<void> apply(GoalCheckInItem item);
  Future<void> notNow(GoalCheckInItem item);
  Future<void> undo(GoalCheckInItem item, GoalCardStatus from);
}

/// The goal suggestions and their answers, the same for the weekly sheet and
/// Insights: goal changes go through [HabitProvider.updateHabit], cooldowns
/// through [GoalCheckInStore]. See docs/goal_check_in.md.
class GoalSuggestions implements GoalCheckInActions {
  GoalSuggestions(this._hp, this._store);

  final HabitProvider _hp;
  final GoalCheckInStore _store;
  final Map<int, int> _previousGoal = {};

  /// Every active habit's goal suggestion, in app order.
  static List<GoalCheckInItem> items({
    required Iterable<Habit> habits,
    required Iterable<Day> days,
    required bool Function(int habitId, DateTime day) inactiveOnDay,
    required Set<GoalDirection> Function(int habitId) blocked,
    required DateTime now,
  }) {
    final all = days.toList();
    final items = <GoalCheckInItem>[];
    for (final habit in habits) {
      if (habit.isDeleted == true || habit.isPaused == true) continue;
      if (!GoalCheckInAnalyzer.supports(habit)) continue;
      final isDuration = habit.trackingType == HabitTrackingType.duration;
      final suggestion = GoalCheckInAnalyzer.analyze(
        currentGoal: isDuration ? habit.duration : habit.amount,
        isDuration: isDuration,
        days: GoalCheckInAnalyzer.collect(
          days: all,
          habitId: habit.id,
          today: now,
          isInactiveOnDay: (d) => inactiveOnDay(habit.id, d),
        ),
        blocked: blocked(habit.id),
      );
      if (suggestion != null) {
        items.add(GoalCheckInItem(habit: habit, suggestion: suggestion));
      }
    }
    return items;
  }

  Habit? _live(int id) {
    for (final h in _hp.habits) {
      if (h.id == id) return h;
    }
    return null;
  }

  void _setGoal(Habit live, int value) {
    final edited = live.copy();
    if (edited.trackingType == HabitTrackingType.duration) {
      edited.duration = value;
    } else {
      edited.amount = value;
    }
    _hp.updateHabit(edited);
  }

  @override
  Future<void> apply(GoalCheckInItem item) async {
    final live = _live(item.habit.id);
    if (live == null) return;
    _previousGoal[live.id] =
        live.trackingType == HabitTrackingType.duration
            ? live.duration
            : live.amount;
    _setGoal(live, item.suggestion.suggestedValue);
    await _store.startCooldown(live.id, GoalDirection.values);
  }

  @override
  Future<void> notNow(GoalCheckInItem item) =>
      _store.startCooldown(item.habit.id, [item.suggestion.direction]);

  @override
  Future<void> undo(GoalCheckInItem item, GoalCardStatus from) async {
    if (from == GoalCardStatus.applied) {
      final live = _live(item.habit.id);
      final previous = _previousGoal.remove(item.habit.id);
      if (live != null && previous != null) _setGoal(live, previous);
      await _store.clearCooldown(item.habit.id, GoalDirection.values);
    } else if (from == GoalCardStatus.skipped) {
      await _store.clearCooldown(item.habit.id, [item.suggestion.direction]);
    }
  }
}
