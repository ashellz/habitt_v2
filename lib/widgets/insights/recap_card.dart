import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/util/emoji_colors.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/linked_habits.dart';
import 'package:habitt/widgets/insights/raised_card.dart';
import 'package:provider/provider.dart';

/// Blue to green, where no habit gives its colours.
const List<Color> kRecapBrandColors = [
  Color(0xFF0D4FA3),
  Color(0xFF0374A8),
  Color(0xFF00B873),
];

/// Text and arrows on white, where no habit gives its colours.
const Color kRecapInk = Color(0xFF0B3F7A);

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
          emojis: [text.emoji(best.habitId)],
          title: title,
          headline: text.habit(best.habitId),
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
    if (!insights.hasPlus) {
      return HabitRecapCard(
        emojis: insights.recapTeaser(recap),
        title: title,
        headline: loc.insightsDoneCount(recap.completed),
        text: percent == null ? null : loc.insightsOfWhatPlanned(percent),
        tag: tag,
        locked: true,
        onTap: onTap,
      );
    }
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
              if (tag != null) LoudTag(tag!),
              if (onTap != null) ...[
                const SizedBox(width: 10),
                const RaisedArrow(color: Colors.white, iconColor: kRecapInk),
              ],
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

/// How a habit did before and now, on a [HabitRecapCard].
class RecapChange {
  const RecapChange({
    required this.values,
    required this.since,
    required this.label,
  });

  /// "21 → 26 days"
  final String values;

  /// "from October"
  final String since;

  /// For screen readers, in place of the arrow.
  final String label;
}

/// Reads the colours of [emojis] and builds again once they are there. Null
/// for one not read yet, or a grey one.
class EmojiColorsBuilder extends StatefulWidget {
  const EmojiColorsBuilder({
    super.key,
    required this.emojis,
    required this.builder,
  });

  final List<String> emojis;
  final Widget Function(BuildContext context, List<EmojiColors?> colors)
  builder;

  @override
  State<EmojiColorsBuilder> createState() => _EmojiColorsBuilderState();
}

class _EmojiColorsBuilderState extends State<EmojiColorsBuilder> {
  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(EmojiColorsBuilder old) {
    super.didUpdateWidget(old);
    _read();
  }

  Future<void> _read() async {
    final missing =
        widget.emojis
            .map(TextIcon.shown)
            .where((e) => !EmojiColors.isRead(e))
            .toList();
    if (missing.isEmpty) return;
    await Future.wait(missing.map(EmojiColors.read));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, [
    for (final e in widget.emojis) EmojiColors.cached(TextIcon.shown(e)),
  ]);
}

/// A habit in its own colours: the name large, its emoji larger, on a gradient
/// made from the emoji. Without Plus ([locked]) it is blue to green and several
/// emojis take turns, so it never tells which habit it is.
class HabitRecapCard extends StatelessWidget {
  const HabitRecapCard({
    super.key,
    required this.emojis,
    required this.title,
    required this.headline,
    this.text,
    this.change,
    this.tag,
    this.locked = false,
    this.placeholder = false,
    this.emojiSize = 96,
    this.onTap,
  });

  final List<String> emojis;
  final String title;
  final String headline;
  final String? text;
  final RecapChange? change;
  final String? tag;
  final bool locked;

  /// Bars in place of [headline] and [text].
  final bool placeholder;
  final double emojiSize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = EmojiColorsBuilder(
      emojis: locked ? const [] : emojis,
      builder: (context, colors) => _card(context, colors.firstOrNull),
    );
    if (onTap == null) return MergeSemantics(child: card);
    return MergeSemantics(
      child: EmojiColorsBuilder(
        emojis: locked ? const [] : emojis,
        builder: (context, found) {
          final c = found.firstOrNull;
          final colors =
              c == null ? kRecapBrandColors : [c.start, c.middle, c.end];
          return RaisedCard(
            edge: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                for (final color in colors)
                  Color.lerp(color, Colors.black, .35)!,
              ],
              stops: const [0, .65, 1],
            ),
            onTap: onTap!,
            child: card,
          );
        },
      ),
    );
  }

  Widget _card(BuildContext context, EmojiColors? colors) => LayoutBuilder(
    builder: (context, box) {
      final size = min(emojiSize, box.maxWidth * .3);
      return AnimatedContainer(
        duration:
            MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors:
                colors == null
                    ? kRecapBrandColors
                    : [colors.start, colors.middle, colors.end],
            stops: const [0, .65, 1],
          ),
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
              child: Transform.rotate(
                angle: .12,
                child: ShufflingEmoji(emojis, size: size),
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
                            title,
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                        if (tag != null)
                          LoudTag(tag!, locked: locked, color: colors?.ink),
                        if (onTap != null)
                          RaisedArrow(
                            color: Colors.white,
                            iconColor: colors?.ink ?? kRecapInk,
                          ),
                      ],
                    ),
                    // the arrow makes the title row taller
                    SizedBox(height: size * .42 - (onTap == null ? 0 : 10)),
                    Padding(
                      padding: EdgeInsets.only(right: size + 14),
                      child: placeholder ? _bars() : _texts(),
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

  Widget _texts() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        headline,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: switch (headline.length) {
            <= 14 => 32,
            <= 26 => 26,
            _ => 22,
          },
          height: 1.12,
          fontWeight: FontWeight.w500,
        ),
      ),
      if (text != null) ...[
        const SizedBox(height: 4),
        Text(text!, style: const TextStyle(fontSize: 14)),
      ],
      if (change != null) ...[const SizedBox(height: 10), _ChangeLine(change!)],
    ],
  );

  static Widget _bars() {
    Widget bar(double width, double height, double alpha) => Container(
      width: width,
      height: height,
      decoration: ShapeDecoration(
        color: Colors.white.withValues(alpha: alpha),
        shape: const StadiumBorder(),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [bar(130, 26, .5), bar(96, 12, .35)],
    );
  }
}

class _ChangeLine extends StatelessWidget {
  const _ChangeLine(this.change);

  final RecapChange change;

  @override
  Widget build(BuildContext context) => Semantics(
    label: change.label,
    excludeSemantics: true,
    child: Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(8, 4, 11, 4),
          decoration: const ShapeDecoration(
            color: Colors.white,
            shape: StadiumBorder(),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              SvgPicture.asset(insightIcon('increase'), width: 18, height: 18),
              Flexible(
                child: Text(
                  change.values,
                  style: const TextStyle(
                    color: Color(0xFF0C0C0C),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        Text(change.since, style: const TextStyle(fontSize: 14)),
      ],
    ),
  );
}
