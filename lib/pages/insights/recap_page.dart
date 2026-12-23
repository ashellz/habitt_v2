import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/widgets/default/blur_fade.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/insight_charts.dart';
import 'package:habitt/widgets/insights/insight_locked.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/recap_card.dart';
import 'package:habitt/widgets/stats/stat_card.dart';
import 'package:provider/provider.dart';

Future<void> openRecap(BuildContext context, RecapPeriod period) =>
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => RecapPage(period: period)));

/// The recap of a month or a year. Previous and next stay on this page, so back
/// always returns to where it was opened from.
class RecapPage extends StatefulWidget {
  const RecapPage({super.key, required this.period});

  final RecapPeriod period;

  @override
  State<RecapPage> createState() => _RecapPageState();
}

class _RecapPageState extends State<RecapPage> {
  late RecapPeriod _period = widget.period;

  @override
  void initState() {
    super.initState();
    _markSeen();
  }

  void _markSeen() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) context.read<InsightsProvider>().markRecapSeen(_period);
  });

  void _show(RecapPeriod period) {
    setState(() => _period = period);
    _markSeen();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final recap = insights.recaps.recap(_period);
    // other recaps need Plus
    final previous =
        insights.hasPlus
            ? insights.recaps.neighbour(_period, forward: false)
            : null;
    final next =
        insights.hasPlus
            ? insights.recaps.neighbour(_period, forward: true)
            : null;

    final Widget body;
    if (recap == null) {
      // everything of this month was deleted or unmarked meanwhile
      body = InsightNote(
        icon: 'calendar',
        title: loc.insightsNoRecap(text.period(_period)),
        text: loc.insightsNothingLogged,
      );
    } else if (!insights.hasPlus) {
      body = _LockedRecap(recap: recap);
    } else if (recap.quiet) {
      body = _QuietRecap(recap: recap);
    } else {
      body = _FullRecap(recap: recap);
    }

    return InsightPage(
      title:
          _period.isYear ? loc.insightsYearlyRecap : loc.insightsMonthlyRecap,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            PeriodPill(
              label: capitalized(text.longPeriod(_period)),
              onPrevious: previous == null ? null : () => _show(previous),
              onNext: next == null ? null : () => _show(next),
            ),
            AnimatedSwitcher(
              duration:
                  MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 250),
              transitionBuilder: BlurFade.transition,
              layoutBuilder:
                  (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, if (current != null) current],
                  ),
              child: KeyedSubtree(
                key: ValueKey((_period, insights.hasPlus)),
                child: body,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _FullRecap extends StatelessWidget {
  const _FullRecap({required this.recap});

  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final r = recap;
    final isYear = r.period.isYear;
    final before = text.period(r.period.previous);
    final connections =
        insights.connectionsAt(r.period.to).connections.take(1).toList();
    final hasTrend = r.trend.where((t) => t.percent != null).length > 1;

    String completionCaption() {
      final change = r.percentChange;
      if (change == null) return loc.insightsOfPlanned;
      if (r.aboutTheSame) return loc.insightsSameAs(before);
      return change > 0
          ? loc.insightsUpFrom(r.previousPercent!, before)
          : loc.insightsDownFrom(r.previousPercent!, before);
    }

    final sections = <Widget>[
      Column(
        spacing: 16,
        children: [
          if (r.habitOfPeriod case final best?)
            _Hero(best: best, recap: r, before: before),
          InsightGrid(
            children: [
              if (r.mostDone case final most?)
                StatCard(
                  title: loc.insightsMostDone,
                  emoji: text.emoji(most.habitId),
                  value: loc.insightsTimes(most.completions),
                  subtitle: text.habit(most.habitId),
                ),
              if (r.longestStreakHabitId case final id?)
                StatCard(
                  title: loc.longestStreak,
                  iconPath: insightIcon('longest-streak'),
                  value: loc.insightsDays(r.longestStreak),
                  subtitle: text.habit(id),
                ),
              _completedCard(loc, text, r),
              StatCard(
                title: loc.insightsPerfectDays,
                iconPath: insightIcon('rate'),
                iconColor:
                    context.watch<ColorProvider>().isDark
                        ? const Color(0xFFFFB82E)
                        : const Color(0xFFE08A00),
                value: '${r.perfectDays}',
                subtitle: loc.insightsOfTotal(r.totalDays),
              ),
            ],
          ),
        ],
      ),
      if (r.percent case final percent?)
        InsightSection(
          title: loc.insightsCompletion,
          children: [
            InsightBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 20,
                children: [
                  _BigValue(
                    icon: 'completion-rate',
                    value: '$percent%',
                    caption: completionCaption(),
                  ),
                  if (hasTrend)
                    MonthTrendChart(
                      trend: r.trend,
                      highlight: isYear ? r.bestMonth : r.period.from,
                    ),
                  if (r.bestMonth case final best?)
                    InsightCaption(
                      loc.insightsBestMonth(capitalized(text.month(best))),
                    ),
                ],
              ),
            ),
          ],
        ),
      if (r.comparedHabits > 0)
        InsightSection(
          title: loc.insightsWhatChanged,
          gap: 12,
          children: [
            r.changes.isEmpty
                ? InsightCaption(loc.insightsAllSame)
                : _Changes(changes: r.changes),
          ],
        ),
      for (final HabitConnection c in connections)
        InsightSection(
          title: loc.insightsConnection,
          children: [ConnectionCard(connection: c)],
        ),
      if (isYear)
        InsightSection(
          title: loc.insightsYourYear,
          children: [
            RecapYearDays(year: r.period.year, rates: r.dayRates),
            if (r.unusedMonths.isNotEmpty)
              InsightCaption(
                loc.insightsUnusedMonths(
                  r.unusedMonths.map(text.month).join(', '),
                ),
              ),
          ],
        )
      else
        _DaysSection(recap: r),
    ];

    return Column(spacing: 32, children: sections);
  }
}

StatCard _completedCard(AppLocalizations loc, InsightText text, Recap r) =>
    StatCard(
      title: loc.completed,
      iconPath: insightIcon('completed'),
      value: text.number(r.completed),
      subtitle: loc.insightsHabitsUnit(r.completed),
    );

class _DaysSection extends StatelessWidget {
  const _DaysSection({required this.recap});

  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return InsightSection(
      title: loc.insightsYourDays,
      children: [
        RecapMonthDays(month: recap.period.from, rates: recap.dayRates),
        // a quiet month says it at the top
        if (!recap.quiet)
          InsightCaption(
            loc.insightsLoggedDays(recap.loggedDays, recap.totalDays),
          ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.best, required this.recap, required this.before});

  final HabitPeriodStats best;
  final Recap recap;
  final String before;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final isYear = recap.period.isYear;
    final old = recap.habitOfPeriodBefore;
    final improved =
        old != null && old.done < best.done && old.percent < best.percent;

    final RecapChange? change;
    if (!improved) {
      change = null;
    } else if (isYear) {
      change = RecapChange(
        values: '${old.percent}% → ${best.percent}%',
        since: loc.insightsSince(before),
        label: '${best.percent}%, ${loc.insightsUpFrom(old.percent, before)}',
      );
    } else {
      final now =
          best.anyDay
              ? loc.insightsTimes(best.done)
              : loc.insightsDays(best.done);
      change = RecapChange(
        values: '${old.done} → $now',
        since: loc.insightsSince(before),
        label: '$now, ${loc.insightsUpFromCount(old.done, before)}',
      );
    }

    return HabitRecapCard(
      emojis: [text.emoji(best.habitId)],
      emojiSize: 116,
      title: isYear ? loc.insightsHabitOfYear : loc.insightsHabitOfMonth,
      headline: text.habit(best.habitId),
      // a number of days says little about a whole year
      text:
          change != null
              ? null
              : isYear
              ? loc.insightsOfWhatPlanned(best.percent)
              : _doneOf(loc, best),
      change: change,
    );
  }
}

String _doneOf(AppLocalizations loc, HabitPeriodStats h) =>
    h.anyDay
        ? loc.insightsTimesOf(h.done, h.planned)
        : loc.insightsDaysOf(h.done, h.planned);

class _BigValue extends StatelessWidget {
  const _BigValue({
    required this.icon,
    required this.value,
    required this.caption,
  });

  final String icon;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Row(
      children: [
        InsightCircle.icon(icon, size: 44, border: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: cp.text,
                  fontSize: 22,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                caption,
                style: TextStyle(color: insightGrey(cp), fontSize: 14),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Changes extends StatelessWidget {
  const _Changes({required this.changes});

  final List<HabitChange> changes;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());

    Widget row(HabitChange c) {
      final up = c.points > 0;
      return MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              InsightCircle.emoji(text.emoji(c.after.habitId)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      text.habit(c.after.habitId),
                      style: TextStyle(
                        color: cp.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    InsightCaption(_doneOf(loc, c.after)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 104),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 2,
                  children: [
                    Text(
                      '${c.after.percent}%',
                      style: TextStyle(
                        color: cp.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    InsightCaption(
                      loc.insightsFromPercent(c.before.percent),
                      textAlign: TextAlign.end,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SvgPicture.asset(
                insightIcon(up ? 'increase' : 'decrease'),
                width: 24,
                height: 24,
                colorFilter: ColorFilter.mode(
                  up ? cp.main : insightGrey(cp),
                  BlendMode.srcIn,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return InsightCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Column(
        children: [
          for (final (i, c) in changes.indexed) ...[
            if (i > 0) const InsightDivider(),
            row(c),
          ],
        ],
      ),
    );
  }
}

class _QuietRecap extends StatelessWidget {
  const _QuietRecap({required this.recap});

  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());

    return Column(
      spacing: 32,
      children: [
        Column(
          spacing: 16,
          children: [
            InsightNote(
              icon: 'calendar',
              title: loc.insightsQuietTitle,
              text: loc.insightsQuietText(recap.loggedDays, recap.totalDays),
            ),
            InsightGrid(
              children: [
                if (recap.mostDone case final most?)
                  StatCard(
                    title: loc.insightsMostDone,
                    emoji: text.emoji(most.habitId),
                    value: loc.insightsTimes(most.completions),
                    subtitle: text.habit(most.habitId),
                  ),
                _completedCard(loc, text, recap),
              ],
            ),
          ],
        ),
        _DaysSection(recap: recap),
      ],
    );
  }
}

/// Without Plus: the real headline, then the page as Plus shows it, without any
/// result and fading away, and what is on it.
class _LockedRecap extends StatelessWidget {
  const _LockedRecap({required this.recap});

  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final r = recap;
    final isYear = r.period.isYear;

    // only what this recap really has
    final more = [
      if (r.habitOfPeriod != null)
        (
          'sparkle-star',
          isYear ? loc.insightsHabitOfYear : loc.insightsHabitOfMonth,
          loc.insightsBestText,
        ),
      if (r.mostDone != null)
        ('completed', loc.insightsMostDone, loc.insightsMostDoneText),
      if (r.longestStreak > 0)
        ('longest-streak', loc.longestStreak, loc.insightsStreakText),
      if (r.comparedHabits > 0)
        ('increase', loc.insightsWhatChanged, loc.insightsChangedText),
      if (insights.connectionsAt(r.period.to).connections.isNotEmpty)
        ('heatmap', loc.insightsConnections, loc.insightsFoundText),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InsightGrid(
          children: [
            _completedCard(loc, text, r),
            if (!r.quiet && r.percent != null)
              StatCard(
                title: loc.insightsCompletion,
                iconPath: insightIcon('completion-rate'),
                iconColor: context.watch<ColorProvider>().text,
                value: '${r.percent}%',
                subtitle: loc.insightsOfPlanned,
              ),
          ],
        ),
        if (more.isEmpty)
          const SizedBox(height: 32)
        else ...[
          const SizedBox(height: 16),
          _RecapPlaceholder(recap: r),
          const SizedBox(height: 4),
        ],
        InsightSection(
          title: loc.insightsMoreFrom(text.period(r.period)),
          trailing: const PlusTag(),
          gap: 12,
          children: [
            if (more.isNotEmpty) PlusRows(rows: more),
            const UnlockButton(),
          ],
        ),
      ],
    );
  }
}

/// Bars where the results would be, never a number: more blurred and closer to
/// the background the further down.
class _RecapPlaceholder extends StatelessWidget {
  const _RecapPlaceholder({required this.recap});

  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();

    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: ShapeDecoration(
        color: cp.disabled,
        shape: const StadiumBorder(),
      ),
    );
    Widget blurred(double sigma, Widget child) => ImageFiltered(
      imageFilter: ImageFilter.blur(
        sigmaX: sigma,
        sigmaY: sigma,
        tileMode: TileMode.decal,
      ),
      child: child,
    );
    Widget card(double width) => InsightCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        spacing: 12,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: cp.habitIconBg,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 7,
              children: [
                bar(width, 9),
                bar(width - 10, 12),
                bar(width - 24, 9),
              ],
            ),
          ),
        ],
      ),
    );
    Widget pair(double a, double b) => Row(
      spacing: 10,
      children: [Expanded(child: card(a)), Expanded(child: card(b))],
    );

    return ExcludeSemantics(
      child: IgnorePointer(
        child: Stack(
          children: [
            Column(
              spacing: 16,
              children: [
                if (recap.habitOfPeriod != null)
                  blurred(
                    1.2,
                    HabitRecapCard(
                      emojis: insights.recapTeaser(recap),
                      title:
                          recap.period.isYear
                              ? loc.insightsHabitOfYear
                              : loc.insightsHabitOfMonth,
                      headline: '',
                      locked: true,
                      placeholder: true,
                    ),
                  ),
                blurred(2.4, pair(62, 54)),
                blurred(4, pair(48, 66)),
              ],
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      for (final a in const [0.0, .3, .8, 1.0])
                        cp.bg.withValues(alpha: a),
                    ],
                    stops: const [.3, .55, .82, 1],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
