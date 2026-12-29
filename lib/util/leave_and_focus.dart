import 'package:flutter/material.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:provider/provider.dart';

/// Closes the page and starts the focus once it is gone, so the card on the
/// page below is seen changing.
Future<void> leaveAndFocus(
  BuildContext context,
  int habitId,
  FocusReason reason,
) async {
  final insights = context.read<InsightsProvider>();
  final route = ModalRoute.of(context);
  if (route != null && await Navigator.of(context).maybePop()) {
    await route.completed;
  }
  insights.startFocus(habitId, reason);
}
