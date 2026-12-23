import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/linked_habits.dart';
import 'package:provider/provider.dart';

/// Opens the paywall. When it closes with Plus, InsightsProvider hears about it
/// and the page behind unlocks.
class UnlockButton extends StatelessWidget {
  const UnlockButton({super.key, this.secondary = false});

  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context)!.insightsUnlock;
    void open() => openPaywall(context, PaywallReason.insights);

    return secondary
        ? NewDefaultButton.secondary(
          height: 44,
          width: double.infinity,
          label: label,
          onPressed: open,
        )
        : NewDefaultButton.primary(
          width: double.infinity,
          label: label,
          onPressed: open,
        );
  }
}

/// What Plus adds, one row each: icon name, title, sentence. The connections
/// row ('heatmap') links the user's own habits.
class PlusRows extends StatelessWidget {
  const PlusRows({super.key, required this.rows});

  final List<(String, String, String)> rows;

  static const _coloured = {
    'sparkle-star',
    'longest-streak',
    'completed',
    'increase',
  };

  @override
  Widget build(BuildContext context) {
    final teaser = context.watch<InsightsProvider>().linkTeaser;
    final hasLink = teaser != null && rows.any((r) => r.$1 == 'heatmap');

    Widget leading(String icon) {
      final Widget child;
      if (icon == 'heatmap' && teaser != null) {
        child = LinkedHabits(left: teaser.left, right: teaser.right, size: 38);
      } else {
        child = InsightCircle.icon(
          icon,
          keepColors: _coloured.contains(icon),
          // drawn with a wide margin
          iconSize: icon == 'sparkle-star' ? 32 : 20,
        );
      }
      return hasLink ? SizedBox(width: 74, child: Center(child: child)) : child;
    }

    return InsightCard(
      padding: EdgeInsets.fromLTRB(hasLink ? 10 : 16, 2, 16, 2),
      child: Column(
        children: [
          for (final (i, (icon, title, text)) in rows.indexed) ...[
            if (i > 0) const InsightDivider(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: InsightRow(
                leading: leading(icon),
                title: title,
                text: text,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
