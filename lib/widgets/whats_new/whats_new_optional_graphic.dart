import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/default/multiple_option_selector.dart';
import 'package:habitt/widgets/default/selectable_weekdays.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/whats_new/whats_new_graphic_frame.dart';
import 'package:habitt/widgets/whats_new/whats_new_scene.dart';
import 'package:provider/provider.dart';

/// A habit that becomes optional on Saturday, then on Sunday.
class WhatsNewOptionalGraphic extends StatelessWidget {
  const WhatsNewOptionalGraphic({super.key});

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return WhatsNewGraphicFrame(
      height: null,
      glows: [
        WhatsNewGlow(
          color: cp.main,
          alignment: const Alignment(-2.2, 3.4),
          size: 220,
          strength: .5,
        ),
        const WhatsNewGlow(
          color: Color(0xFF4DA8FF),
          alignment: Alignment(2.2, -3.4),
          size: 220,
          strength: .5,
        ),
      ],
      child: WhatsNewScene(
        builder:
            (context, play) => Center(
              child: WhatsNewSettle(
                play: play,
                from: 0,
                to: .3,
                child: _card(context, cp, play),
              ),
            ),
      ),
    );
  }

  Widget _card(BuildContext context, ColorProvider cp, Animation<double> play) {
    final loc = AppLocalizations.of(context)!;

    return Container(
      width: 290,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cp.graphicCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cp.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: cp.isDark ? .3 : .08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          // ─── Habit ────────────────────────────────────────
          Row(
            spacing: 10,
            children: [
              InsightCircle.emoji('🏃', size: 40, color: cp.graphicBg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loc.premadeHabitRunning,
                      style: TextStyle(
                        color: cp.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      loc.whatsNewOptionalWeekends,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: cp.greyText, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // ─── Never / some / every ─────────────────────────
          MultipleOptionSelector<int>(
            labels: [loc.never, loc.optionalSome, loc.optionalEvery],
            values: const [0, 1, 2],
            selectedValue: 1,
            bgColor: cp.graphicBg,
            onSelect: (_) {},
          ),
          // ─── Days ─────────────────────────────────────────
          AnimatedBuilder(
            animation: play,
            builder:
                (_, _) => SelectableWeekdays(
                  selectedDays: {
                    if (play.value >= .45) loc.sat,
                    if (play.value >= .65) loc.sun,
                  },
                  onDaySelected: (_) {},
                ),
          ),
        ],
      ),
    );
  }
}
