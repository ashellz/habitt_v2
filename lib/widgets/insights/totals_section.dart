import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/util/resolve_amount_label_for_value.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/insights/count_up.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

/// Everything logged with an amount or a time, added up. In the app's habit
/// order: steps and push-ups can't be ranked.
class TotalsSection extends StatefulWidget {
  const TotalsSection({super.key, required this.recap});

  final Recap recap;

  @override
  State<TotalsSection> createState() => _TotalsSectionState();
}

class _TotalsSectionState extends State<TotalsSection> {
  static const int _firstRows = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final totals = widget.recap.totals;
    final shown = _all ? totals : totals.take(_firstRows).toList();

    return InsightSection(
      title: loc.recapAddsUp,
      gap: 12,
      children: [
        InsightCard(
          fill: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Column(
            children: [
              for (final (i, t) in shown.indexed) ...[
                if (i > 0) const InsightDivider(),
                _TotalRow(total: t, before: widget.recap.period.previous),
              ],
            ],
          ),
        ),
        if (shown.length < totals.length)
          NewDefaultButton.secondary(
            height: 44,
            label: loc.more,
            onPressed: () => setState(() => _all = true),
          ),
      ],
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.total, required this.before});

  final HabitTotal total;
  final RecapPeriod before;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final name = text.habit(total.habitId);
    final label = insights.history.habits[total.habitId]?.amountLabel ?? '';
    // a time says nothing about what it was spent on
    final unit =
        total.isTime
            ? name
            : resolveAmountLabelForValue(
              label.isEmpty ? loc.times : label,
              total.value,
              loc,
              customSingulars: context.read<StateProvider?>()?.customSingulars,
            );
    String amount(int v) => total.isTime ? text.duration(v) : text.number(v);
    final old = total.before;
    final oldText =
        old == null ? null : loc.recapCountIn(amount(old), text.period(before));

    Widget line(int value) => Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: amount(value),
            style: TextStyle(
              color: cp.text,
              fontSize: 22,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          TextSpan(text: ' $unit'),
        ],
      ),
      style: TextStyle(color: insightGrey(cp), fontSize: 16, height: 1.3),
    );

    return Semantics(
      container: true,
      label: [
        if (!total.isTime) name,
        '${amount(total.value)} $unit',
        if (oldText != null) oldText,
      ].join(', '),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            InsightCircle.emoji(text.emoji(total.habitId)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CountUp(
                    value: total.value,
                    builder: (_, value) => line(value),
                  ),
                  if (oldText != null) InsightCaption(oldText),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
