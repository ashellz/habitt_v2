import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/recap_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_bounce_back.dart';
import 'package:habitt/services/insights/insight_forecast.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/util/date_key.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/insight_locked.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

Future<void> openInsights(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => const InsightsPage()));

/// The latest recap, connections, forecast, bounce-back and past recaps.
/// Without Plus the recap's headline and what Plus adds.
class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});

  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<InsightsProvider>().markAllSeen();
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final recap = insights.latestRecap;
    final past = insights.recaps.past();

    return InsightPage(
      title: loc.insightsTitle,
      children: [
        recap == null ? const _NoRecapNote() : _RecapCard(recap: recap),
        if (insights.hasPlus) ...[
          const _Connections(),
          if (insights.forecast != null || insights.milestone != null)
            _Forecast(month: insights.forecast, milestone: insights.milestone),
          if (insights.bounceBack case final b?) _AfterMiss(bounceBack: b),
          if (past.isNotEmpty) _PastRecaps(past: past),
        ] else
          const _WholePicture(),
      ],
    );
  }
}

class _RecapCard extends StatelessWidget {
  const _RecapCard({required this.recap});

  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final best = insights.hasPlus ? recap.habitOfPeriod : null;
    final percent = recap.quiet ? null : recap.percent;

    return LoudCard(
      onTap: () => openRecap(context, recap.period),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 24,
        children: [
          Text(
            capitalized(loc.insightsRecapShort(text.period(recap.period))),
            style: const TextStyle(fontSize: 14),
          ),
          Row(
            children: [
              if (best != null) ...[
                InsightCircle.emoji(
                  text.emoji(best.habitId),
                  size: 56,
                  color: const Color(0x38FFFFFF),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      best != null
                          ? text.habit(best.habitId)
                          : loc.insightsHabitsCompleted(recap.completed),
                      style: const TextStyle(
                        fontSize: 22,
                        height: 1.25,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (best != null)
                      Text(
                        recap.period.isYear
                            ? loc.insightsHabitOfYear
                            : loc.insightsHabitOfMonth,
                        style: const TextStyle(fontSize: 14),
                      )
                    else if (percent != null)
                      Text(
                        loc.insightsOfWhatPlanned(percent),
                        style: const TextStyle(fontSize: 14),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Why there is no recap to show, and when the next one comes.
class _NoRecapNote extends StatelessWidget {
  const _NoRecapNote();

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final today = insights.history.today;
    final thisMonth = RecapPeriod.month(today.year, today.month);
    final nextDate = text.day(thisMonth.to);

    if (insights.recaps.lastMonthUnused) {
      return InsightNote(
        icon: 'stats',
        title: loc.insightsNoRecap(text.period(thisMonth.previous)),
        text: loc.insightsNoRecapText(nextDate),
      );
    }
    return InsightNote(
      icon: 'stats',
      title: loc.insightsFirstRecap(nextDate),
      text: loc.insightsFirstRecapText(text.period(thisMonth)),
    );
  }
}

class _Connections extends StatelessWidget {
  const _Connections();

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final report = insights.connections;
    final found =
        report.connections.take(InsightsProvider.maxShownConnections).toList();
    final start = insights.history.start;

    // the days compared, from the first one stored to the last one used
    String based() {
      final from =
          start != null && start.isAfter(report.from) ? start : report.from;
      var to = report.to;
      while (to.isAfter(from) &&
          insights.history.loggedDays(monthStart(to, -1), to) == 0) {
        to = monthStart(to, -1);
      }
      return loc.insightsBasedOn(text.range(from, to));
    }

    return InsightSection(
      title: loc.insightsConnections,
      caption: found.isEmpty ? null : based(),
      children: [
        if (found.isNotEmpty)
          for (final c in found) ConnectionCard(connection: c)
        else if (!report.enoughDays)
          ConnectionWaitNote(
            title: loc.insightsFindingTitle,
            text: loc.insightsFindingText,
            days: insights.sharedDays(),
          )
        else if (!insights.hasHiddenConnections)
          InsightNote(
            icon: 'heatmap',
            title: loc.insightsNoneTitle,
            text: loc.insightsNoneText,
          ),
        if (insights.hasHiddenConnections)
          NewDefaultButton.secondary(
            height: 44,
            label: loc.insightsShowHidden,
            onPressed: insights.showHiddenConnections,
          ),
      ],
    );
  }
}

class _Forecast extends StatelessWidget {
  const _Forecast({required this.month, required this.milestone});

  final MonthForecast? month;
  final MilestoneForecast? milestone;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final start = insights.history.start;
    // someone newer than that has no "last 8 weeks" yet
    final hasWeeks =
        start != null &&
        calendarDaysBetween(start, insights.history.today) >= 56;

    return InsightSection(
      title: loc.insightsForecast,
      caption: hasWeeks ? loc.insightsForecastBasis : null,
      children: [
        InsightBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              if (month case final m?) ...[
                InsightRow(
                  leading: InsightCircle.emoji(
                    text.emoji(m.habitId),
                    color: cp.bg,
                  ),
                  title: text.habit(m.habitId),
                  text:
                      m.low == m.high
                          ? loc.insightsForecastExact(
                            m.low,
                            m.planned,
                            text.month(m.month),
                          )
                          : loc.insightsForecastRange(
                            m.low,
                            m.high,
                            m.planned,
                            text.month(m.month),
                          ),
                ),
                ExcludeSemantics(
                  child: Column(
                    spacing: 8,
                    children: [
                      InsightBar(
                        // an exact number still needs something to see
                        start:
                            (m.low == m.high ? m.low - .5 : m.low) / m.planned,
                        value: m.high / m.planned,
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: InsightCaption(loc.insightsDays(0))),
                          Flexible(
                            child: InsightCaption(loc.insightsDays(m.planned)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              if (month != null && milestone != null) const InsightDivider(),
              if (milestone case final m?)
                Row(
                  children: [
                    SvgPicture.asset(insightIcon('streak'), width: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: NamedSentence(
                        loc.insightsMilestone(
                          NamedSentence.marked(text.habit(m.habitId)),
                          m.days,
                          text.day(m.date),
                        ),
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
}

class _AfterMiss extends StatelessWidget {
  const _AfterMiss({required this.bounceBack});

  final BounceBack bounceBack;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final percents = bounceBack.percents;
    final labels = [
      loc.insightsMissNext,
      loc.insightsMissTwo,
      loc.insightsMissLater,
    ];
    const strengths = [1.0, .45, .2];

    return InsightSection(
      title: loc.insightsAfterMiss,
      children: [
        InsightBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MergeSemantics(
                child: Row(
                  children: [
                    InsightCircle.icon(
                      'restore',
                      size: 44,
                      color: cp.bg,
                      border: true,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${percents.first}%',
                            style: TextStyle(
                              color: cp.text,
                              fontSize: 22,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            loc.insightsBackNext,
                            style: TextStyle(
                              color: insightGrey(cp),
                              fontSize: 14,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(100),
                  child: Row(
                    spacing: 4,
                    children: [
                      for (final (i, p) in percents.indexed)
                        if (p > 0)
                          Expanded(
                            flex: p,
                            child: Container(
                              height: 12,
                              decoration: BoxDecoration(
                                color: cp.main.withValues(alpha: strengths[i]),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              for (final (i, label) in labels.indexed)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                  child: MergeSemantics(
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: cp.main.withValues(alpha: strengths[i]),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              color: insightGrey(cp),
                              fontSize: 14,
                            ),
                          ),
                        ),
                        Text(
                          '${percents[i]}%',
                          style: TextStyle(
                            color: cp.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (bounceBack.slowestId case final id?) ...[
                const SizedBox(height: 14),
                const InsightDivider(),
                const SizedBox(height: 14),
                Row(
                  children: [
                    InsightCircle.emoji(text.emoji(id), size: 34, color: cp.bg),
                    const SizedBox(width: 12),
                    Expanded(
                      child: NamedSentence(
                        loc.insightsSlowest(
                          NamedSentence.marked(text.habit(id)),
                          bounceBack.slowestAverage!.round(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PastRecaps extends StatefulWidget {
  const _PastRecaps({required this.past});

  final List<PastPeriod> past;

  @override
  State<_PastRecaps> createState() => _PastRecapsState();
}

class _PastRecapsState extends State<_PastRecaps> {
  // about a year, the rest on a tap
  static const int _firstRows = 12;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());

    Widget row(PastPeriod p) {
      final content = ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    capitalized(text.period(p.period)),
                    style: TextStyle(
                      color: p.used ? cp.text : insightGrey(cp),
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  InsightCaption(
                    !p.used
                        ? loc.insightsNothingLogged
                        : p.period.isYear
                        ? loc.insightsYourYear
                        : loc.insightsHabitsCompleted(p.completed),
                  ),
                ],
              ),
            ),
            if (p.used)
              RotatedBox(
                quarterTurns: 2,
                child: SvgPicture.asset(
                  insightIcon('back'),
                  width: 18,
                  height: 18,
                  colorFilter: ColorFilter.mode(
                    insightGrey(cp),
                    BlendMode.srcIn,
                  ),
                ),
              ),
          ],
        ),
      );
      if (!p.used) return MergeSemantics(child: content);
      return Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openRecap(context, p.period),
          child: content,
        ),
      );
    }

    return InsightSection(
      title: loc.insightsPastRecaps,
      gap: 12,
      children: [
        InsightCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              for (final (i, p)
                  in widget.past
                      .take(_all ? widget.past.length : _firstRows)
                      .indexed) ...[if (i > 0) const InsightDivider(), row(p)],
            ],
          ),
        ),
        if (!_all && widget.past.length > _firstRows)
          NewDefaultButton.secondary(
            height: 44,
            label: loc.more,
            onPressed: () => setState(() => _all = true),
          ),
      ],
    );
  }
}

/// What Plus adds. Says how many connections there are only if there are any.
class _WholePicture extends StatelessWidget {
  const _WholePicture();

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final found =
        context
            .watch<InsightsProvider>()
            .connections
            .connections
            .take(InsightsProvider.maxShownConnections)
            .length;

    final rows = [
      found > 0
          ? ('heatmap', loc.insightsFoundCount(found), loc.insightsFoundText)
          : ('heatmap', loc.insightsConnections, loc.insightsConnectionsText),
      ('stats', loc.insightsFullRecaps, loc.insightsFullRecapsText),
      ('calendar', loc.insightsForecast, loc.insightsForecastText),
    ];

    return InsightSection(
      title: loc.insightsWholePicture,
      trailing: const PlusTag(),
      gap: 12,
      children: [
        InsightCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Column(
            children: [
              for (final (i, (icon, title, text)) in rows.indexed) ...[
                if (i > 0) const InsightDivider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: InsightRow(
                    leading: InsightCircle.icon(icon),
                    title: title,
                    text: text,
                  ),
                ),
              ],
            ],
          ),
        ),
        const UnlockButton(),
        InsightCaption(loc.insightsStaysFree, textAlign: TextAlign.center),
      ],
    );
  }
}
