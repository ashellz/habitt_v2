import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/services/lighter_day_policy.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/goal_check_in/lighter_evening_card.dart';

/// The evening offers of several habits on one sheet, built like the weekly
/// GoalCheckInSheet. One habit alone gets LighterDaySheet. See
/// docs/goal_check_in.md.
class LighterEveningSheet extends StatefulWidget {
  const LighterEveningSheet({
    super.key,
    required this.offers,
    required this.onSetGoal,
    required this.onLogProgress,
  });

  final List<LighterDayOffer> offers;

  /// Sets the habit's goal for today, 0 takes it back (Undo).
  final Future<void> Function(LighterDayOffer offer, int goal) onSetGoal;

  /// Opens the log progress dialog over the sheet
  /// ([LighterDayKind.saveStreak]). Returns today's progress afterwards.
  final Future<int> Function(LighterDayOffer offer) onLogProgress;

  @override
  State<LighterEveningSheet> createState() => _LighterEveningSheetState();
}

class _LighterEveningSheetState extends State<LighterEveningSheet> {
  // tapping the picked goal clears it, which leaves the habit out of "Apply all"
  late final List<int?> _picked = [for (final o in widget.offers) o.suggested];
  late final List<bool> _handled = List.filled(widget.offers.length, false);
  late final List<int> _progress = [for (final o in widget.offers) o.progress];
  bool _busy = false;

  bool _canApply(int i) => !_handled[i] && _picked[i] != null;

  /// A goal can still be lowered. "Log progress" isn't part of "Apply all".
  bool get _anyToLower => [
    for (var i = 0; i < widget.offers.length; i++)
      !_handled[i] && widget.offers[i].kind == LighterDayKind.lighter,
  ].contains(true);

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  Future<void> _applyOne(int i) async {
    await widget.onSetGoal(widget.offers[i], _picked[i]!);
    if (mounted) setState(() => _handled[i] = true);
  }

  void _select(int i, int value) =>
      setState(() => _picked[i] = _picked[i] == value ? null : value);

  void _apply(int i) => _run(() async {
    if (_canApply(i)) await _applyOne(i);
  });

  void _applyAll() => _run(() async {
    for (var i = 0; i < widget.offers.length; i++) {
      if (_canApply(i)) await _applyOne(i);
    }
  });

  void _undo(int i) => _run(() async {
    await widget.onSetGoal(widget.offers[i], 0);
    if (mounted) setState(() => _handled[i] = false);
  });

  void _log(int i) => _run(() async {
    final progress = await widget.onLogProgress(widget.offers[i]);
    if (!mounted || progress <= 0) return;
    setState(() {
      _progress[i] = progress;
      _handled[i] = true;
    });
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final anyToLower = _anyToLower;

    return NewDefaultDialog(
      title: loc.lighterEveningTitle,
      desc: loc.lighterEveningDesc,
      showCloseButton: true,
      secondaryButtonLabel: loc.lighterDayClose,
      showSecondaryButton: anyToLower,
      primaryButtonLabel: anyToLower ? loc.goalCheckInApplyAll : loc.done,
      primaryButtonEnabled:
          !anyToLower ||
          [
            for (var i = 0; i < widget.offers.length; i++) _canApply(i),
          ].contains(true),
      onPrimaryButtonPressed:
          anyToLower ? _applyAll : () => Navigator.of(context).pop(),
      child: Column(
        spacing: 12,
        children: [
          for (var i = 0; i < widget.offers.length; i++)
            LighterEveningCard(
              offer: widget.offers[i],
              progress: _progress[i],
              selected: _picked[i],
              handled: _handled[i],
              onSelect: (v) => _select(i, v),
              onApply: () => _apply(i),
              onLogProgress: () => _log(i),
              onUndo: () => _undo(i),
            ),
        ],
      ),
    );
  }
}
