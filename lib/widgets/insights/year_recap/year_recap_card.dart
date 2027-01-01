import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/recap_card.dart';
import 'package:habitt/widgets/insights/tap_card.dart';
import 'package:habitt/widgets/insights/year_recap/year_digits.dart';
import 'package:provider/provider.dart';

/// The yearly recap on Home, Insights and its own page: the year itself in very
/// large digits, one up and one down, with a habit in each gap.
class YearRecapCard extends StatefulWidget {
  const YearRecapCard({
    super.key,
    required this.recap,
    required this.onTap,
    this.tag,
    this.locked = false,
    this.compact = false,
    this.plays = false,
  });

  final Recap recap;
  final VoidCallback onTap;
  final String? tag;
  final bool locked;

  /// For Home, above the habits.
  final bool compact;

  /// Plays the story again instead of opening the recap.
  final bool plays;

  @override
  State<YearRecapCard> createState() => _YearRecapCardState();
}

class _YearRecapCardState extends State<YearRecapCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _enter.value = 1;
    } else if (_enter.isDismissed) {
      _enter.forward();
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  double _in(double start, double end) =>
      Interval(start, end, curve: Curves.easeOutBack).transform(_enter.value);

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final recap = widget.recap;

    return MergeSemantics(
      child: TapCard(
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: kRecapBrandColors,
              stops: [0, .6, 1],
            ),
          ),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white, height: 1.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: Text(
                        capitalized(
                          loc.insightsRecapTitle(text.period(recap.period)),
                        ),
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                    if (widget.tag != null)
                      LoudTag(widget.tag!, locked: widget.locked),
                    widget.plays
                        ? _PlayPill(loc.recapStoryPlay)
                        : const CardChevron(color: Colors.white),
                  ],
                ),
                SizedBox(height: widget.compact ? 10 : 16),
                _year(insights.habitEmojis),
                // the page says it again, larger, right below
                if (!widget.plays) ...[
                  SizedBox(height: widget.compact ? 10 : 16),
                  Text(
                    insights.revealReady(recap)
                        ? loc.recapFullReady('${recap.period.year}')
                        : loc.insightsHabitsCompleted(recap.completed),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _year(List<String> emojis) => LayoutBuilder(
    builder: (context, box) {
      final digits = '${widget.recap.period.year}'.characters.toList();
      final size = (box.maxWidth / digits.length * 1.5).clamp(
        0.0,
        widget.compact ? 96.0 : 132.0,
      );
      final circle = size * .34;
      return ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _enter,
          builder:
              (_, _) => SizedBox(
                height: size * .8 + circle + 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final (i, digit) in digits.indexed)
                      _column(
                        i,
                        yearDigit(digit, size, Colors.white),
                        // a user with fewer habits has fewer circles
                        i < emojis.length ? emojis[i] : null,
                        circle,
                        size,
                      ),
                  ],
                ),
              ),
        ),
      );
    },
  );

  /// A digit at the top with its habit below it, or the other way round.
  Widget _column(
    int i,
    Widget digit,
    String? emoji,
    double circle,
    double size,
  ) {
    final up = i.isEven;
    final drop = _in(i * .1, .55 + i * .1);
    final pop = _in(.5 + i * .08, .76 + i * .08);
    return SizedBox(
      width: size * .64,
      child: Stack(
        alignment: up ? Alignment.topCenter : Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          Opacity(
            opacity: drop.clamp(0.0, 1.0),
            child: Transform.translate(
              // the line box is taller than the digit
              offset: Offset(0, (up ? -1 : 1) * (size * .1 + 40 * (1 - drop))),
              child: OverflowBox(
                fit: OverflowBoxFit.deferToChild,
                maxWidth: size,
                child: digit,
              ),
            ),
          ),
          if (emoji != null)
            Align(
              alignment: up ? Alignment.bottomCenter : Alignment.topCenter,
              child: Transform.scale(
                scale: pop,
                child: Container(
                  width: circle,
                  height: circle,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .18),
                    shape: BoxShape.circle,
                  ),
                  child: TextIcon(emoji, size: circle * .58),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PlayPill extends StatelessWidget {
  const _PlayPill(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    height: 36,
    padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
    decoration: const ShapeDecoration(
      color: Colors.white,
      shape: StadiumBorder(),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        SvgPicture.asset(
          insightIcon('start-timer'),
          width: 16,
          height: 16,
          colorFilter: const ColorFilter.mode(
            Color(0xFF0B3F7A),
            BlendMode.srcIn,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF0B3F7A),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}
