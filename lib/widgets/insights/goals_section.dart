import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/goal_suggestions.dart';
import 'package:habitt/widgets/goal_check_in/goal_suggestion_card.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:provider/provider.dart';

/// Every goal suggestion, on the same cards as the weekly check-in, also those
/// skipped there.
class GoalsSection extends StatelessWidget {
  const GoalsSection({super.key, required this.habits});

  final List<int> habits;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return InsightSection(
      title: loc.goalsTitle,
      caption: loc.goalCheckInSubtitle,
      children: [
        for (final id in habits) _GoalCard(key: ValueKey(id), habitId: id),
      ],
    );
  }
}

/// Stays after the answer, so it can be undone.
class _GoalCard extends StatefulWidget {
  const _GoalCard({super.key, required this.habitId});

  final int habitId;

  @override
  State<_GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends State<_GoalCard>
    with AutomaticKeepAliveClientMixin {
  GoalCheckInItem? _item;
  bool _skippedBefore = false;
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
      final offer = insights.goalOffer(widget.habitId);
      _item = offer?.item;
      _skippedBefore = offer?.skipped ?? false;
    }
    final item = _item;
    if (item == null) return const SizedBox.shrink();
    final actions = insights.goalActions;

    return GoalSuggestionCard(
      habit: item.habit,
      suggestion: item.suggestion,
      status: _status,
      onApply: () => _answer(GoalCardStatus.applied, () => actions.apply(item)),
      onNotNow:
          _skippedBefore
              ? null
              : () =>
                  _answer(GoalCardStatus.skipped, () => actions.notNow(item)),
      onUndo: () {
        final from = _status;
        _answer(GoalCardStatus.open, () => actions.undo(item, from));
      },
    );
  }
}
