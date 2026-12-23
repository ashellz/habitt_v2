import 'dart:math';

import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/util/emoji_colors.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

/// The headline of a recap on Calendar and Insights: its habit of the month,
/// or how much was completed when there is none or without Plus.
class RecapCard extends StatelessWidget {
  const RecapCard({super.key, required this.recap, this.tag, this.onTap});

  final Recap recap;

  /// Text of the tag in the corner.
  final String? tag;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final title = capitalized(
      loc.insightsRecapShort(text.period(recap.period)),
    );

    if (insights.hasPlus) {
      if (recap.habitOfPeriod case final best?) {
        return HabitRecapCard(
          emoji: text.emoji(best.habitId),
          title: title,
          habit: text.habit(best.habitId),
          text:
              recap.period.isYear
                  ? loc.insightsHabitOfYear
                  : loc.insightsHabitOfMonth,
          tag: tag,
          onTap: onTap,
        );
      }
    }

    final percent = recap.quiet ? null : recap.percent;
    return LoudCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 24,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 16)),
              ),
              if (tag != null) LoudTag(tag!, locked: !insights.hasPlus),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                loc.insightsHabitsCompleted(recap.completed),
                style: const TextStyle(
                  fontSize: 22,
                  height: 1.25,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (percent != null)
                Text(
                  loc.insightsOfWhatPlanned(percent),
                  style: const TextStyle(fontSize: 14),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A habit in its own colours: the name large, its emoji larger, on a gradient
/// made from the emoji. A grey emoji keeps the usual one.
class HabitRecapCard extends StatefulWidget {
  const HabitRecapCard({
    super.key,
    required this.emoji,
    required this.title,
    required this.habit,
    required this.text,
    this.tag,
    this.emojiSize = 96,
    this.onTap,
  });

  final String emoji;
  final String title;
  final String habit;
  final String text;
  final String? tag;
  final double emojiSize;
  final VoidCallback? onTap;

  @override
  State<HabitRecapCard> createState() => _HabitRecapCardState();
}

class _HabitRecapCardState extends State<HabitRecapCard> {
  @override
  void initState() {
    super.initState();
    _readColors();
  }

  @override
  void didUpdateWidget(HabitRecapCard old) {
    super.didUpdateWidget(old);
    if (old.emoji != widget.emoji) _readColors();
  }

  Future<void> _readColors() async {
    final emoji = TextIcon.shown(widget.emoji);
    if (EmojiColors.isRead(emoji)) return;
    await EmojiColors.read(emoji);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = EmojiColors.cached(TextIcon.shown(widget.emoji));
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors:
          colors == null
              ? const [Color(0xFF0D4FA3), Color(0xFF0374A8), Color(0xFF00B873)]
              : [colors.start, colors.middle, colors.end],
      stops: const [0, .65, 1],
    );

    final card = LayoutBuilder(
      builder: (context, box) {
        final size = min(widget.emojiSize, box.maxWidth * .3);
        return AnimatedContainer(
          duration:
              MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: gradient,
          ),
          child: Stack(
            children: [
              // circles behind the emoji, cut off at the edge
              for (final (scale, alpha) in const [(2.6, .08), (1.75, .12)])
                Positioned(
                  right: 18 + size / 2 - size * scale / 2,
                  bottom: 16 + size / 2 - size * scale / 2,
                  child: Container(
                    width: size * scale,
                    height: size * scale,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: alpha),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              Positioned(
                right: 18,
                bottom: 16,
                child: ExcludeSemantics(
                  child: Transform.rotate(
                    angle: .12,
                    child: TextIcon(widget.emoji, size: size),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: Colors.white, height: 1.35),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        spacing: 10,
                        children: [
                          Expanded(
                            child: Text(
                              widget.title,
                              style: const TextStyle(fontSize: 16),
                            ),
                          ),
                          if (widget.tag != null)
                            LoudTag(widget.tag!, color: colors?.ink),
                        ],
                      ),
                      SizedBox(height: size * .42),
                      Padding(
                        padding: EdgeInsets.only(right: size + 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Text(
                              widget.habit,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: switch (widget.habit.length) {
                                  <= 14 => 32,
                                  <= 26 => 26,
                                  _ => 22,
                                },
                                height: 1.12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              widget.text,
                              style: const TextStyle(fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    return MergeSemantics(
      child: Semantics(
        button: widget.onTap != null,
        child: GestureDetector(onTap: widget.onTap, child: card),
      ),
    );
  }
}
