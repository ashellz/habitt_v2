import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/util/leave_and_focus.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/focus_section.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/insight_tones.dart';
import 'package:provider/provider.dart';

/// A habit to focus on: how often it is done, as a number and a bar, and where
/// it fell from.
class FocusIdeaRow extends StatelessWidget {
  const FocusIdeaRow({super.key, required this.idea});

  final FocusSuggestion idea;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final before = idea.before;
    final tones = InsightTones.of(context);
    final now = TextStyle(
      color: cp.text,
      fontSize: 16,
      fontWeight: FontWeight.w500,
    );
    final grey = TextStyle(color: tones.text, fontSize: 14);

    final numbers = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        if (before != null) ...[
          SvgPicture.asset(insightIcon('decrease'), width: 18, height: 18),
          Text('${percentOf(before)}%', style: grey),
          RotatedBox(
            quarterTurns: 2,
            child: SvgPicture.asset(
              insightIcon('arrow-left'),
              width: 12,
              height: 12,
              colorFilter: ColorFilter.mode(tones.text, BlendMode.srcIn),
            ),
          ),
        ],
        Text('${percentOf(idea.rate)}%', style: now),
        if (before == null)
          Text(loc.insightsDaysOf(idea.done, idea.planned), style: grey),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        spacing: 12,
        children: [
          Row(
            children: [
              InsightCircle.emoji(text.emoji(idea.habitId)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(text.habit(idea.habitId), style: now),
                    // the sentence says what the arrow and the bar show
                    Semantics(
                      label: focusReason(loc, idea),
                      excludeSemantics: true,
                      // one line, so before and now stay side by side
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: numbers,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Semantics(
                button: true,
                child: NewDefaultButton.secondarySmall(
                  width: null,
                  label: loc.focusStart,
                  color: tones.button,
                  onPressed:
                      () => leaveAndFocus(context, idea.habitId, idea.reason),
                ),
              ),
            ],
          ),
          ExcludeSemantics(child: _Bar(now: idea.rate, before: before)),
        ],
      ),
    );
  }
}

/// How often now, and faint what was lost.
class _Bar extends StatelessWidget {
  const _Bar({required this.now, required this.before});

  final double now;
  final double? before;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return LayoutBuilder(
      builder:
          (context, box) => Stack(
            children: [
              InsightBar(value: before ?? now, color: insightFaded(cp)),
              Container(
                width: now * box.maxWidth,
                height: 8,
                decoration: ShapeDecoration(
                  color: cp.main,
                  shape: const StadiumBorder(),
                ),
              ),
            ],
          ),
    );
  }
}
