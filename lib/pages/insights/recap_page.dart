import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/year_story_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/widgets/default/blur_fade.dart';
import 'package:habitt/widgets/habitt_sync/bloom_route.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/insight_charts.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/linked_habits.dart';
import 'package:habitt/widgets/insights/locked_sheet.dart';
import 'package:habitt/widgets/insights/placeholder_bar.dart';
import 'package:habitt/widgets/insights/recap_card.dart';
import 'package:habitt/widgets/insights/totals_section.dart';
import 'package:habitt/widgets/insights/year_recap/fade_in_route.dart';
import 'package:habitt/widgets/insights/year_recap/year_overview.dart';
import 'package:habitt/widgets/insights/year_recap/year_recap_card.dart';
import 'package:habitt/widgets/stats/stat_card.dart';
import 'package:provider/provider.dart';

/// A year plays its story the first time, then opens its page. Watched without
/// Plus, it plays once more with what was missing.
Future<void> openRecap(BuildContext context, RecapPeriod period) {
  final insights = context.read<InsightsProvider>();
  final recap = insights.recaps.recap(period);
  final navigator = Navigator.of(context);
  final reveal = recap != null && insights.revealReady(recap);
  if (!period.isYear ||
      recap == null ||
      (insights.storySeen(period.year) && !reveal)) {
    return navigator.push(
      MaterialPageRoute(builder: (_) => RecapPage(period: period)),
    );
  }
  return navigator.push(
    BloomRoute(
      builder:
          (_) => YearStoryPage(
            recap: recap,
            reveal: reveal,
            onDone:
                (context) => Navigator.of(context).pushReplacement(
                  FadeInRoute(builder: (_) => RecapPage(period: period)),
                ),
          ),
    ),
  );
}

/// Over the page, and back to it.
void _replay(
  BuildContext context,
  Recap recap, {
  bool reveal = false,
  VoidCallback? afterwards,
}) => Navigator.of(context).push(
  BloomRoute(
    builder:
        (_) => YearStoryPage(
          recap: recap,
          reveal: reveal,
          afterwards: afterwards,
          onDone: (context) => Navigator.of(context).pop(),
        ),
  ),
);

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

  /// A year then shows what its story left out, over the page that opens up.
  Future<void> _unlock(Recap recap) async {
    VoidCallback? afterwards;
    final unlocked = await openPaywall(
      context,
      PaywallReason.insights,
      (offer) => afterwards = offer,
    );
    if (!unlocked) return;
    if (mounted && context.read<InsightsProvider>().revealReady(recap)) {
      _replay(context, recap, reveal: true, afterwards: afterwards);
    } else {
      afterwards?.call();
    }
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
      sheet:
          recap == null || insights.hasPlus
              ? null
              : LockedSheet(
                title: loc.insightsMoreFrom(text.period(_period)),
                subtitle:
                    _period.isYear
                        ? loc.insightsLockedYearSubtitle
                        : loc.insightsLockedMonthSubtitle,
                features: [
                  (
                    icon: 'sparkle-star',
                    label:
                        _period.isYear
                            ? loc.insightsHabitOfYear
                            : loc.insightsHabitOfMonth,
                  ),
                  (icon: 'increase', label: loc.insightsLockedChanges),
                  (icon: 'heatmap', label: loc.insightsLockedTogether),
                ],
                onUnlock: () => _unlock(recap),
              ),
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

    final streak = _streakCard(loc, text, r);
    final perfectDays = _perfectDaysCard(context, loc, r);

    final sections = <Widget>[
      if (!isYear)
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
                if (streak != null) streak,
                _completedCard(loc, text, r),
                perfectDays,
              ],
            ),
          ],
        ),
      if (isYear)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            YearRecapCard(
              recap: r,
              plays: true,
              onTap: () => _replay(context, r),
            ),
            YearTotal(recap: r),
            if (r.habitOfPeriod != null) YearHabitCard(recap: r),
            InsightGrid(
              children: [
                ..._yearCards(context, r),
                if (r.bestWeekday case final best?)
                  StatCard(
                    title: loc.recapBestWeekday,
                    iconPath: insightIcon('increase'),
                    value: capitalized(text.weekday(best.weekday)),
                    subtitle: loc.insightsOfWhatPlanned(best.percent),
                  ),
              ],
            ),
          ],
        ),
      if (isYear && r.top.length > 1) YearTopHabits(top: r.top),
      if (r.totals.isNotEmpty) TotalsSection(recap: r),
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
      if (isYear) _YearDaysSection(recap: r) else _DaysSection(recap: r),
    ];

    return Column(spacing: 32, children: sections);
  }
}

/// What happened in a year, the same with and without Plus.
List<Widget> _yearCards(BuildContext context, Recap r) {
  final loc = AppLocalizations.of(context)!;
  final text = InsightText(context, context.watch<InsightsProvider>());
  return [
    StatCard(
      title: loc.recapStoryDays,
      iconPath: insightIcon('calendar'),
      value: text.number(r.loggedDays),
      subtitle: loc.insightsOfTotal(r.totalDays),
    ),
    _perfectDaysCard(context, loc, r),
    if (_streakCard(loc, text, r) case final streak?) streak,
    if (r.perfectRun case final run?)
      StatCard(
        title: loc.recapPerfectStreak,
        iconPath: insightIcon('streak'),
        value: loc.insightsDays(run.count),
        subtitle: text.run(run.from, run.to),
      ),
  ];
}

StatCard? _streakCard(AppLocalizations loc, InsightText text, Recap r) =>
    switch (r.longestStreakHabitId) {
      null => null,
      final id => StatCard(
        title: loc.longestStreak,
        iconPath: insightIcon('longest-streak'),
        value: loc.insightsDays(r.longestStreak),
        subtitle:
            r.streakStillGoing
                ? loc.recapStillGoing(text.habit(id))
                : text.habit(id),
      ),
    };

StatCard _perfectDaysCard(
  BuildContext context,
  AppLocalizations loc,
  Recap r,
) => StatCard(
  title: loc.insightsPerfectDays,
  iconPath: insightIcon('rate'),
  iconColor:
      context.watch<ColorProvider>().isDark
          ? const Color(0xFFFFB82E)
          : const Color(0xFFE08A00),
  value: '${r.perfectDays}',
  subtitle: loc.insightsOfTotal(r.totalDays),
);

StatCard _completedCard(AppLocalizations loc, InsightText text, Recap r) =>
    StatCard(
      title: loc.completed,
      iconPath: insightIcon('completed'),
      value: text.number(r.completed),
      subtitle: loc.insightsHabitsUnit(r.completed),
    );

class _YearDaysSection extends StatelessWidget {
  const _YearDaysSection({required this.recap});

  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());

    return InsightSection(
      title: loc.insightsYourYear,
      children: [
        RecapYearDays(year: recap.period.year, rates: recap.dayRates),
        if (recap.unusedMonths.isNotEmpty)
          InsightCaption(
            loc.insightsUnusedMonths(
              recap.unusedMonths.map(text.month).join(', '),
            ),
          ),
      ],
    );
  }
}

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
    final old = recap.habitOfPeriodBefore;
    final improved =
        old != null && old.done < best.done && old.percent < best.percent;

    final RecapChange? change;
    if (!improved) {
      change = null;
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
      title: loc.insightsHabitOfMonth,
      headline: text.habit(best.habitId),
      text: change != null ? null : _doneOf(loc, best),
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
                  up ? cp.main : cp.error,
                  BlendMode.srcIn,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return InsightCard(
      fill: true,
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

/// Without Plus: the page as Plus shows it. How much was completed stays, and
/// of a year everything its story shows for free. Every other result is a
/// placeholder of a fixed shape.
class _LockedRecap extends StatelessWidget {
  const _LockedRecap({required this.recap});

  final Recap recap;

  // shapes, the same for everyone
  static const List<double> _bars = [74, 92, 58, 84, 70, 102];

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final r = recap;
    final isYear = r.period.isYear;
    final percent = r.quiet ? null : r.percent;

    Widget habit(Set<int> answers, int slot, {double size = 42}) =>
        ExcludeSemantics(
          child: ShufflingCircle(
            insights.lockedIcons(answers: answers, slot: slot),
            size: size,
          ),
        );

    Widget tile(String title, String icon, {Widget? leading, Color? color}) =>
        MergeSemantics(
          child: StatCard(
            title: title,
            value: '',
            iconPath: insightIcon(icon),
            iconColor: color,
            leading: leading,
            placeholder: const LockedValue(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PlaceholderBar(.62, height: 12, strong: true),
                  PlaceholderBar(.44, height: 9),
                ],
              ),
            ),
          ),
        );

    final most = {if (r.mostDone case final m?) m.habitId};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 32,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            if (isYear) ...[
              YearRecapCard(
                recap: r,
                plays: true,
                onTap: () => _replay(context, r),
              ),
              YearTotal(recap: r),
              InsightGrid(children: _yearCards(context, r)),
            ] else
              HabitRecapCard(
                emojis: insights.lockedIcons(
                  answers: {if (r.habitOfPeriod case final b?) b.habitId},
                ),
                emojiSize: 116,
                title: loc.insightsHabitOfMonth,
                headline: '',
                locked: true,
                placeholder: true,
              ),
            InsightGrid(
              children: [
                if (isYear)
                  tile(
                    loc.insightsHabitOfYear,
                    'sparkle-star',
                    leading: habit(
                      {if (r.habitOfPeriod case final b?) b.habitId},
                      0,
                      size: 34,
                    ),
                  ),
                tile(
                  loc.insightsMostDone,
                  'completed',
                  leading: habit(most, 2, size: 34),
                ),
                if (!isYear) ...[
                  tile(loc.longestStreak, 'longest-streak'),
                  _completedCard(loc, text, r),
                  tile(
                    loc.insightsPerfectDays,
                    'rate',
                    color:
                        cp.isDark
                            ? const Color(0xFFFFB82E)
                            : const Color(0xFFE08A00),
                  ),
                ],
              ],
            ),
          ],
        ),
        InsightSection(
          title: loc.recapAddsUp,
          gap: 12,
          children: [
            InsightCard(
              fill: true,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              child: Column(
                children: [
                  for (final (i, width) in const [.56, .44, .5].indexed) ...[
                    if (i > 0) const InsightDivider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          habit({for (final t in r.totals) t.habitId}, i),
                          const SizedBox(width: 14),
                          Expanded(
                            child: LockedValue(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  PlaceholderBar(
                                    width,
                                    height: 15,
                                    strong: true,
                                  ),
                                  const PlaceholderBar(.34, height: 9),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        InsightSection(
          title: loc.insightsCompletion,
          children: [
            InsightBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 20,
                children: [
                  if (percent != null)
                    _BigValue(
                      icon: 'completion-rate',
                      value: '$percent%',
                      caption: loc.insightsOfPlanned,
                    )
                  else
                    Row(
                      children: [
                        InsightCircle.icon(
                          'completion-rate',
                          size: 44,
                          border: true,
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: LockedValue(
                            child: PlaceholderBar(64, height: 16, strong: true),
                          ),
                        ),
                      ],
                    ),
                  LockedValue(
                    name: loc.insightsCompletion,
                    child: _chart(context),
                  ),
                ],
              ),
            ),
          ],
        ),
        InsightSection(
          title: loc.insightsWhatChanged,
          gap: 12,
          children: [
            InsightCard(
              fill: true,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              child: Column(
                children: [
                  for (final (i, width) in const [58.0, 82.0].indexed) ...[
                    if (i > 0) const InsightDivider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          habit({
                            if (i < r.changes.length)
                              r.changes[i].after.habitId,
                          }, i),
                          const SizedBox(width: 12),
                          Expanded(
                            child: LockedValue(
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        PlaceholderBar(
                                          width,
                                          height: 13,
                                          strong: true,
                                        ),
                                        const PlaceholderBar(84, height: 9),
                                      ],
                                    ),
                                  ),
                                  const Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      PlaceholderBar(
                                        38,
                                        height: 13,
                                        strong: true,
                                      ),
                                      PlaceholderBar(54, height: 9),
                                    ],
                                  ),
                                  const SizedBox(width: 12),
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: PlaceholderBar.color(cp),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        _connection(context, habit),
        if (isYear)
          _YearDaysSection(recap: r)
        else
          InsightSection(
            title: loc.insightsYourDays,
            children: [
              LockedValue(
                name: loc.insightsYourDays,
                // made up, the same pattern for everyone
                child: RecapMonthDays(
                  month: r.period.from,
                  rates: {
                    for (var d = 1; d <= r.totalDays; d++)
                      DateTime(
                        r.period.from.year,
                        r.period.from.month,
                        d,
                      ): _shade(d),
                  },
                  scale: _greys(cp),
                ),
              ),
              const LockedValue(
                child: Center(child: PlaceholderBar(220, height: 9)),
              ),
            ],
          ),
      ],
    );
  }

  /// A made-up rate for day [d] of a locked calendar.
  static double _shade(int d) =>
      const [.6, 1.0, .3, .8, 0.0, 1.0, .45, .8, .15, .6, 1.0][d * 7 % 11];

  /// [ConsistencyCalendar.progressScale] without the accent.
  static List<Color> _greys(ColorProvider cp) => [
    for (final a in const [.06, .11, .17, .24, .32])
      cp.text.withValues(alpha: a),
  ];

  /// The months before and the one recapped under bars of fixed heights.
  Widget _chart(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final text = InsightText(context, context.watch<InsightsProvider>());
    final from = recap.period.from;
    final isYear = recap.period.isYear;
    final count = isYear ? 12 : 6;
    final months = [
      for (var i = 0; i < count; i++)
        DateTime(from.year, isYear ? i + 1 : from.month - (count - 1 - i)),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(
          width: 40,
          child: Column(
            spacing: 34,
            children: [
              PlaceholderBar(28, height: 8),
              PlaceholderBar(22, height: 8),
              PlaceholderBar(16, height: 8),
            ],
          ),
        ),
        Expanded(
          child: Column(
            spacing: 8,
            children: [
              SizedBox(
                height: 132,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < count; i++)
                      Expanded(
                        child: Center(
                          heightFactor: 1,
                          child: Container(
                            width: isYear ? 14 : 30,
                            height: _bars[i % _bars.length],
                            decoration: BoxDecoration(
                              color: PlaceholderBar.color(
                                cp,
                                strong: i == count - 1,
                              ),
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(isYear ? 4 : 8),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                children: [
                  for (final m in months)
                    Expanded(
                      child: Text(
                        isYear
                            ? text.shortMonth(m).characters.first
                            : text.shortMonth(m),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(color: insightGrey(cp), fontSize: 13),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _connection(
    BuildContext context,
    Widget Function(Set<int>, int, {double size}) habit,
  ) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final found = insights.connectionsAt(recap.period.to).connections;
    final pair = {
      if (found.isNotEmpty) ...[found.first.habitId, found.first.withId],
    };

    Widget bar(double label, double share, {bool strong = false}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            PlaceholderBar(label, height: 9),
            const PlaceholderBar(34, height: 13, strong: true),
          ],
        ),
        InsightBar(
          value: share,
          color: PlaceholderBar.color(cp, strong: strong),
        ),
      ],
    );

    return InsightSection(
      title: loc.insightsConnection,
      children: [
        InsightCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Row(
                children: [
                  habit(pair, 1, size: 38),
                  const SizedBox(width: 4),
                  habit(pair, 2, size: 38),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: LockedValue(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PlaceholderBar(.9, height: 11, strong: true),
                          PlaceholderBar(.62, height: 11),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              LockedValue(
                child: Column(
                  spacing: 12,
                  children: [bar(62, .7, strong: true), bar(80, .5)],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
