import 'package:flutter/material.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/util/emoji_colors.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_tones.dart';
import 'package:habitt/widgets/insights/recap_card.dart';
import 'package:provider/provider.dart';

/// The one card on a page that is about what to do now, in a light shade of
/// the habit's emoji, or of the accent for a grey one.
class HabitTintCard extends StatelessWidget {
  const HabitTintCard({
    super.key,
    required this.emoji,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
  });

  final String emoji;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return EmojiColorsBuilder(
      emojis: [emoji],
      builder: (context, colors) {
        final read = EmojiColors.isRead(TextIcon.shown(emoji));
        final tint = colors.single?.end ?? cp.main;
        final card = Color.alphaBlend(
          tint.withValues(alpha: cp.isDark ? .24 : .16),
          cp.bg,
        );
        return InsightCard(
          onTap: onTap,
          padding: padding,
          color: read ? card : insightFill(cp),
          tones:
              read
                  ? InsightTones.tinted(
                    card: card,
                    tint: tint,
                    isDark: cp.isDark,
                  )
                  : null,
          child: child,
        );
      },
    );
  }
}
