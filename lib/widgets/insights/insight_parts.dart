import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/insight_tones.dart';
import 'package:habitt/widgets/insights/linked_habits.dart';
import 'package:habitt/widgets/insights/locked_sheet.dart';
import 'package:habitt/widgets/insights/tap_card.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:provider/provider.dart';

String insightIcon(String name) => 'assets/images/new-svg/$name.svg';

/// Page with a back button, a centred title and sections 32 apart.
class InsightPage extends StatelessWidget {
  const InsightPage({
    super.key,
    required this.title,
    required this.children,
    this.action,
    this.sheet,
  });

  final String title;
  final List<Widget> children;
  final Widget? action;

  /// Pinned to the bottom while the page scrolls behind it.
  final Widget? sheet;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Scaffold(
      backgroundColor: cp.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: [
                  _IconTap(
                    icon: 'back',
                    label: MaterialLocalizations.of(context).backButtonTooltip,
                    color: cp.text,
                    size: 20,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: cp.text,
                        fontSize: 19,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  SizedBox(width: 44, height: 44, child: action),
                ],
              ),
            ),
            Expanded(
              child:
                  sheet == null
                      ? _list(MediaQuery.paddingOf(context).bottom + 32)
                      : PinnedSheetLayout(sheet: sheet!, page: _list),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(double bottomPadding) => ListView(
    padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPadding),
    children: [
      for (final (i, child) in children.indexed) ...[
        if (i > 0) const SizedBox(height: 32),
        child,
      ],
    ],
  );
}

class _IconTap extends StatelessWidget {
  const _IconTap({
    required this.icon,
    required this.label,
    required this.color,
    required this.size,
    required this.onTap,
    this.flip = false,
  });

  final String icon;
  final String label;
  final Color color;
  final double size;
  final VoidCallback? onTap;
  final bool flip;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: 44,
        child: Center(
          child: RotatedBox(
            quarterTurns: flip ? 2 : 0,
            child: SvgPicture.asset(
              insightIcon(icon),
              width: size,
              height: size,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
          ),
        ),
      ),
    ),
  );
}

class InsightSection extends StatelessWidget {
  const InsightSection({
    super.key,
    required this.title,
    required this.children,
    this.caption,
    this.trailing,
    this.gap = 16,
  });

  final String title;
  final String? caption;
  final Widget? trailing;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: TextStyle(
                    color: cp.text,
                    fontSize: 22,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ],
        ),
        if (caption != null) ...[
          const SizedBox(height: 6),
          InsightCaption(caption!),
        ],
        SizedBox(height: gap),
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          child,
        ],
      ],
    );
  }
}

class InsightCaption extends StatelessWidget {
  const InsightCaption(this.text, {super.key, this.textAlign});

  final String text;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: textAlign,
    style: TextStyle(
      color: InsightTones.of(context).text,
      fontSize: 13,
      height: 1.35,
    ),
  );
}

/// The grey of filled cards. A step lighter in the dark, to stand out there too.
Color insightFill(ColorProvider cp) => cp.isDark ? cp.field : cp.habitBg;

/// Outlined card for what opens something or has a switch; [fill] for what the
/// app found out. The whole of it is tappable when [onTap] is set.
class InsightCard extends StatelessWidget {
  const InsightCard({
    super.key,
    required this.child,
    this.onTap,
    this.fill = false,
    this.color,
    this.tones,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool fill;

  /// In place of the grey, see [HabitTintCard].
  final Color? color;

  /// Go with [color].
  final InsightTones? tones;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final filled = color ?? (fill ? insightFill(cp) : null);
    final card = AnimatedContainer(
      duration:
          MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: filled ?? cp.bg,
        border: filled == null ? Border.all(color: cp.border) : null,
        borderRadius: BorderRadius.circular(24),
      ),
      child:
          filled == null
              ? child
              : InsightSurface(color: filled, tones: tones, child: child),
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: card,
      ),
    );
  }
}

/// Filled card for charts and notes.
class InsightBox extends StatelessWidget {
  const InsightBox({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => InsightCard(fill: true, child: child);
}

class InsightDivider extends StatelessWidget {
  const InsightDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    return Container(
      height: 1,
      color:
          InsightSurface.of(context) == null
              ? cp.border
              : InsightTones.of(context).line,
    );
  }
}

/// 42 circle with an icon, or with a habit's emoji.
class InsightCircle extends StatelessWidget {
  const InsightCircle.icon(
    String this.icon, {
    super.key,
    this.size = 42,
    this.color,
    this.iconColor,
    this.border = false,
    this.keepColors = false,
    this.iconSize = 20,
  }) : emoji = null;

  const InsightCircle.emoji(
    String this.emoji, {
    super.key,
    this.size = 42,
    this.color,
  }) : icon = null,
       iconColor = null,
       border = false,
       iconSize = 20,
       keepColors = false;

  final String? icon;
  final String? emoji;
  final double size;
  final Color? color;
  final Color? iconColor;
  final bool border;
  final double iconSize;

  /// For icons that are drawn in their own colours.
  final bool keepColors;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color:
              color ??
              (InsightSurface.of(context) != null
                  ? cp.bg
                  : emoji != null
                  ? cp.habitIconBg
                  : cp.field),
          shape: BoxShape.circle,
          border: border ? Border.all(color: cp.border) : null,
        ),
        child:
            emoji != null
                ? TextIcon(emoji!, size: size * .56)
                : SvgPicture.asset(
                  insightIcon(icon!),
                  width: iconSize,
                  height: iconSize,
                  colorFilter:
                      keepColors
                          ? null
                          : ColorFilter.mode(
                            iconColor ?? cp.text,
                            BlendMode.srcIn,
                          ),
                ),
      ),
    );
  }
}

/// Icon, title and sentence in a row.
class InsightRow extends StatelessWidget {
  const InsightRow({
    super.key,
    required this.leading,
    required this.title,
    this.text,
    this.titleColor,
    this.textColor,
    this.highlight,
    this.trailing,
  });

  final Widget leading;
  final String title;
  final String? text;

  /// A part of [text] in the text colour, such as a habit's name.
  final String? highlight;
  final Color? titleColor;
  final Color? textColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Row(
      children: [
        leading,
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: titleColor ?? cp.text,
                  fontSize: 16,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (text != null)
                Text.rich(
                  _highlighted(text!, cp.text),
                  style: TextStyle(
                    color: textColor ?? InsightTones.of(context).text,
                    fontSize: 14,
                    height: 1.35,
                  ),
                ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }

  TextSpan _highlighted(String text, Color color) {
    final part = highlight;
    final start = part == null || part.isEmpty ? -1 : text.indexOf(part);
    if (start < 0) return TextSpan(text: text);
    final end = start + part!.length;
    return TextSpan(
      children: [
        TextSpan(text: text.substring(0, start)),
        TextSpan(text: part, style: TextStyle(color: color)),
        TextSpan(text: text.substring(end)),
      ],
    );
  }
}

/// Says why something isn't there yet, with progress when it can be counted.
class InsightNote extends StatelessWidget {
  const InsightNote({
    super.key,
    this.icon,
    this.leading,
    required this.title,
    required this.text,
    this.progress,
    this.goal,
  }) : assert(icon != null || leading != null);

  final String? icon;

  /// In place of [icon].
  final Widget? leading;
  final String title;
  final String text;
  final int? progress;
  final int? goal;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return InsightBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InsightRow(
            leading:
                leading ??
                InsightCircle.icon(icon!, color: cp.bg, border: true),
            title: title,
            text: text,
          ),
          if (goal != null) ...[
            const SizedBox(height: 14),
            InsightBar(value: (progress ?? 0) / goal!),
            const SizedBox(height: 8),
            InsightCaption(
              AppLocalizations.of(
                context,
              )!.insightsDaysOf(progress ?? 0, goal!),
            ),
          ],
        ],
      ),
    );
  }
}

/// A note on the way to the first comparison: the days so far, or, once there
/// are enough, when it comes.
class ConnectionWaitNote extends StatelessWidget {
  const ConnectionWaitNote({
    super.key,
    required this.title,
    required this.text,
    required this.days,
    this.habitId,
  });

  final String title;
  final String text;
  final int days;

  /// Stays on the left when the note is about one habit.
  final int? habitId;

  @override
  Widget build(BuildContext context) {
    const goal = ConnectionAnalyzer.minSharedDays;
    final enough = days >= goal;
    final insights = context.watch<InsightsProvider>();
    final teaser =
        habitId == null
            ? insights.linkTeaser
            : (
              left: [InsightText(context, insights).emoji(habitId!)],
              right: insights.partnerTeaser(habitId!),
            );
    return InsightNote(
      icon: 'heatmap',
      leading:
          teaser == null || teaser.right.isEmpty
              ? null
              : LinkedHabits(left: teaser.left, right: teaser.right),
      title: title,
      text:
          enough
              ? AppLocalizations.of(context)!.insightsComparedOn(
                InsightText(
                  context,
                  insights,
                ).day(monthStart(insights.history.today, 1)),
              )
              : text,
      progress: enough ? null : days,
      goal: enough ? null : goal,
    );
  }
}

/// A flat bar, filled from [start] to [value] (both 0-1).
class InsightBar extends StatelessWidget {
  const InsightBar({
    super.key,
    required this.value,
    this.start = 0,
    this.color,
  });

  final double value;
  final double start;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return LayoutBuilder(
      builder:
          (context, box) => Container(
            height: 8,
            alignment: Alignment.centerLeft,
            decoration: ShapeDecoration(
              color: InsightTones.of(context).line,
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: EdgeInsets.only(
                left: start.clamp(0.0, 1.0) * box.maxWidth,
              ),
              child: Container(
                width: (value - start).clamp(0.0, 1.0) * box.maxWidth,
                decoration: ShapeDecoration(
                  color: color ?? cp.main,
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ),
    );
  }
}

/// The fainter of two compared values.
Color insightFaded(ColorProvider cp) =>
    cp.main.withValues(alpha: cp.isDark ? .5 : .4);

class PlusTag extends StatelessWidget {
  const PlusTag({super.key});

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return _Tag(
      color: cp.field,
      textColor: cp.text,
      text: AppLocalizations.of(context)!.insightsPlus,
      locked: true,
    );
  }
}

/// "New", in the accent colour, on a plain card.
class NewTag extends StatelessWidget {
  const NewTag({super.key});

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    return _Tag(
      color: cp.main,
      textColor: cp.isDark ? Colors.black : Colors.white,
      text: AppLocalizations.of(context)!.insightsNew,
      locked: false,
    );
  }
}

/// White tag on a [LoudCard].
class LoudTag extends StatelessWidget {
  const LoudTag(this.text, {super.key, this.locked = false, this.color});

  final String text;
  final bool locked;
  final Color? color;

  @override
  Widget build(BuildContext context) => _Tag(
    color: Colors.white,
    textColor: color ?? const Color(0xFF0B3F7A),
    text: text,
    locked: locked,
  );
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.color,
    required this.textColor,
    required this.text,
    required this.locked,
  });

  final Color color;
  final Color textColor;
  final String text;
  final bool locked;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (locked)
          Icon(Icons.lock_outline_rounded, size: 14, color: textColor),
        Text(
          text,
          style: TextStyle(
            color: textColor,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

/// The one loud surface of a screen, in the Plus and Habitt Sync gradient.
class LoudCard extends StatelessWidget {
  const LoudCard({
    super.key,
    required this.child,
    this.icon = 'stats',
    this.iconSize = 130,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  final Widget child;
  final String icon;
  final double iconSize;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment(-1.22, -1.22),
          end: Alignment(1.36, 1.36),
          colors: [Color(0xFF1473E1), Color(0xFF0184C0), Color(0xFF00B873)],
          stops: [0, .4, 1],
        ),
      ),
      child: Stack(
        children: [
          // white text needs a darker left side
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0x6B04265C),
                    Color(0x3D04265C),
                    Color(0x1F04265C),
                  ],
                  stops: [0, .72, 1],
                ),
              ),
            ),
          ),
          Positioned(
            right: -34,
            bottom: -40,
            child: ExcludeSemantics(
              child: SvgPicture.asset(
                insightIcon(icon),
                width: iconSize,
                height: iconSize,
                colorFilter: const ColorFilter.mode(
                  Color(0x33FFFFFF),
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
          Padding(
            padding: padding,
            child: SizedBox(
              width: double.infinity,
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white, height: 1.3),
                child: child,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return TapCard(onTap: onTap!, child: card);
  }
}

/// Previous and next around a month or year, null callbacks are disabled.
class PeriodPill extends StatelessWidget {
  const PeriodPill({
    super.key,
    required this.label,
    this.onPrevious,
    this.onNext,
  });

  final String label;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final material = MaterialLocalizations.of(context);
    Color color(VoidCallback? tap) =>
        tap != null ? cp.text : cp.lightGreyText.withValues(alpha: .4);

    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      decoration: BoxDecoration(
        color: cp.field,
        border: Border.all(color: cp.border),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          _IconTap(
            icon: 'back',
            label: material.previousPageTooltip,
            color: color(onPrevious),
            size: 18,
            onTap: onPrevious,
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(color: insightGrey(cp), fontSize: 16),
            ),
          ),
          _IconTap(
            icon: 'back',
            label: material.nextPageTooltip,
            color: color(onNext),
            size: 18,
            onTap: onNext,
            flip: true,
          ),
        ],
      ),
    );
  }
}

/// Cards two by two, each pair equally high.
class InsightGrid extends StatelessWidget {
  const InsightGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // labels would break in the middle of a word in two columns
      final textWidth =
          constraints.maxWidth / MediaQuery.textScalerOf(context).scale(1);
      if (textWidth < 320) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: children,
        );
      }
      return _pairs();
    },
  );

  Widget _pairs() => Column(
    spacing: 10,
    children: [
      for (var i = 0; i < children.length; i += 2)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Expanded(child: children[i]),
              if (i + 1 < children.length) Expanded(child: children[i + 1]),
            ],
          ),
        ),
    ],
  );
}
