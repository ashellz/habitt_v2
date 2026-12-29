import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_connections.dart'
    show PairCounts;
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

/// How often a habit is done on days with the driver, as ten dots: pale for
/// what is done without it too, bright for what comes on top.
class CarriedHabitRow extends StatelessWidget {
  const CarriedHabitRow({
    super.key,
    required this.habitId,
    required this.counts,
  });

  final int habitId;
  final PairCounts counts;

  static int _ofTen(double? rate) => ((rate ?? 0) * 10).round();

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final withIt = _ofTen(counts.withRate);
    final without = _ofTen(counts.withoutRate);

    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            InsightCircle.emoji(text.emoji(habitId)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                spacing: 6,
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Text(
                          text.habit(habitId),
                          style: TextStyle(
                            color: cp.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Text(
                        loc.driverOfTen(withIt),
                        style: TextStyle(
                          color: cp.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        // smaller dots next to a long or large text
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Row(
                            spacing: 5,
                            children: [
                              for (var i = 0; i < 10; i++)
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color:
                                        i < without
                                            ? insightFaded(cp)
                                            : i < withIt
                                            ? cp.main
                                            : cp.disabled.withValues(alpha: .6),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      InsightCaption(loc.driverOfTenWithout(without)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
