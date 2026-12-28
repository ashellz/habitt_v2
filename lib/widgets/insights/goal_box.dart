import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/services/goal_check_in_analyzer.dart';
import 'package:habitt/services/goal_suggestions.dart';
import 'package:habitt/util/get_duration_string.dart';
import 'package:habitt/util/goal_value_format.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/default/answer_buttons.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:provider/provider.dart';

/// The weekly check-in's goal suggestion for a habit, where Insights lists it.
/// Nothing when there is none. Stays after the answer, so it can be undone.
class GoalBox extends StatefulWidget {
  const GoalBox({super.key, required this.habitId});

  final int habitId;

  @override
  State<GoalBox> createState() => _GoalBoxState();
}

class _GoalBoxState extends State<GoalBox> with AutomaticKeepAliveClientMixin {
  GoalCheckInItem? _item;
  GoalCardStatus _status = GoalCardStatus.open;
  bool _busy = false;

  @override
  bool get wantKeepAlive => _status != GoalCardStatus.open;

  Future<void> _answer(
    GoalCardStatus status,
    Future<void> Function() action,
  ) async {
    if (_busy) return;
    _busy = true;
    // before the action, which takes the suggestion off the open ones
    setState(() => _status = status);
    updateKeepAlive();
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final insights = context.watch<InsightsProvider>();
    if (_status == GoalCardStatus.open && !_busy) {
      _item = insights.goalFor(widget.habitId);
    }
    final item = _item;
    if (item == null) return const SizedBox.shrink();

    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final s = item.suggestion;
    final singulars = context.read<StateProvider?>()?.customSingulars;
    String fmt(int v) =>
        formatGoalValue(item.habit, v, loc, customSingulars: singulars);
    final lower = s.direction == GoalDirection.lower;
    final actions = insights.goalActions;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: InsightBox(
        child:
            _status == GoalCardStatus.open
                ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      lower
                          ? loc.goalTooMuch(fmt(s.currentValue))
                          : loc.goalTooLittle(fmt(s.currentValue)),
                      style: TextStyle(
                        color: cp.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    InsightCaption(
                      lower
                          ? loc.goalStopNear(fmt(s.typicalValue))
                          : loc.goalGetTo(fmt(s.typicalValue)),
                    ),
                    const SizedBox(height: 14),
                    AnswerButtons(
                      no: loc.goalCheckInNotNow,
                      yes:
                          lower
                              ? loc.goalCheckInLowerTo(
                                _short(item.habit, s.suggestedValue),
                              )
                              : loc.goalCheckInRaiseTo(
                                _short(item.habit, s.suggestedValue),
                              ),
                      onNo:
                          () => _answer(
                            GoalCardStatus.skipped,
                            () => actions.notNow(item),
                          ),
                      onYes:
                          () => _answer(
                            GoalCardStatus.applied,
                            () => actions.apply(item),
                          ),
                    ),
                  ],
                )
                : Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(
                        switch ((_status, lower)) {
                          (GoalCardStatus.skipped, _) => loc.goalCheckInSkipped,
                          (_, true) => loc.goalCheckInLoweredTo(
                            fmt(s.suggestedValue),
                          ),
                          (_, false) => loc.goalCheckInRaisedTo(
                            fmt(s.suggestedValue),
                          ),
                        },
                        style: TextStyle(
                          color: cp.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    UndoButton(
                      onPressed: () {
                        final from = _status;
                        _answer(
                          GoalCardStatus.open,
                          () => actions.undo(item, from),
                        );
                      },
                    ),
                  ],
                ),
      ),
    );
  }

  /// The question above has the unit, a button has no room for it.
  static String _short(Habit habit, int value) =>
      habit.trackingType == HabitTrackingType.duration &&
              (value >= 3600 || value % 60 != 0)
          ? getDurationString(value)
          : habit.trackingType == HabitTrackingType.duration
          ? '${value ~/ 60}'
          : '$value';
}

class UndoButton extends StatelessWidget {
  const UndoButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => NewDefaultButton.secondarySmall(
    width: null,
    onPressed: onPressed,
    label: AppLocalizations.of(context)!.goalCheckInUndo,
  );
}
