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
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/insight_charts.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/linked_habits.dart';
import 'package:habitt/widgets/insights/locked_sheet.dart';
import 'package:habitt/widgets/insights/placeholder_bar.dart';
import 'package:habitt/widgets/insights/recap_card.dart';
import 'package:provider/provider.dart';

Future<void> openInsights(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => const InsightsPage()));

/// The latest recap, connections, forecast, bounce-back and past recaps.
/// Without Plus the recap's headline, the shape of the rest and a sheet with
/// what Plus adds.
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
      if (mounted) context.read<InsightsProvider>().markConnectionsSeen();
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
      sheet:
          insights.hasPlus
              ? null
              : LockedSheet(
                title: loc.insightsWholePicture,
                subtitle: loc.insightsLockedSubtitle,
                features: [
                  (icon: 'heatmap', label: loc.insightsLockedTogether),
                  (icon: 'increase', label: loc.insightsLockedForecast),
                  (icon: 'restore', label: loc.insightsLockedBounce),
                  (icon: 'sparkle-star', label: loc.insightsLockedRecaps),
                ],
                onUnlock: () => openPaywall(context, PaywallReason.insights),
              ),
      children: [
        recap == null
            ? const _NoRecapNote()
            : RecapCard(
              recap: recap,
              tag: insights.hasNewRecap ? loc.insightsNew : null,
              onTap: () => openRecap(context, recap.period),
            ),
        if (insights.hasPlus) ...[
          const _Connections(),
          if (insights.forecast != null || insights.milestone != null)
            _Forecast(month: insights.forecast, milestone: insights.milestone),
          if (insights.bounceBack case final b?) _AfterMiss(bounceBack: b),
          if (past.isNotEmpty) _PastRecaps(past: past),
        ] else ...const [
          _LockedConnections(),
          _LockedForecast(),
          _LockedAfterMiss(),
        ],
      ],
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
        else
          InsightNote(
            icon: 'heatmap',
            title: loc.insightsNoneTitle,
            text: loc.insightsNoneText,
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
      title: switch (month) {
        final m? => capitalized(loc.insightsSoFar(text.month(m.month))),
        null => loc.insightsForecast,
      },
      children: [
        if (month case final m?)
          InsightBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 18,
              children: [
                InsightRow(
                  leading: InsightCircle.emoji(
                    text.emoji(m.habitId),
                    color: cp.bg,
                  ),
                  title: text.habit(m.habitId),
                  text: loc.insightsHeadingFor(m.likely, m.planned),
                ),
                MonthForecastDots(forecast: m),
              ],
            ),
          ),
        if (milestone case final m?)
          InsightBox(
            child: InsightRow(
              leading: InsightCircle.icon(
                'streak',
                color: cp.bg,
                keepColors: true,
              ),
              title: loc.insightsStreakInSight(m.days),
              text: loc.insightsStreakOn(
                text.habit(m.habitId),
                text.day(m.date),
              ),
              highlight: text.habit(m.habitId),
            ),
          ),
        if (hasWeeks && month != null)
          InsightCaption(loc.insightsForecastBasis),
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

/// Two connections without Plus: shuffling habits, placeholder text and bars of
/// fixed lengths. Nothing to open, so no chevron.
class _LockedConnections extends StatelessWidget {
  const _LockedConnections();

  // shapes, the same for everyone: the sentence, then with and without
  static const List<(double, double, double, double)> _cards = [
    (.9, .58, .78, .42),
    (.8, .7, .64, .3),
  ];

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final found = insights.connections.connections;
    final pool = insights.lockedPool(
      answers: {
        for (final c in found) ...[c.habitId, c.withId],
      },
    );
    // every circle has its own emojis, so no two ever show the same one
    List<String> circle(int i) => [
      for (var j = i; j < pool.length; j += 4) pool[j],
    ];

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
      title: loc.insightsConnections,
      children: [
        for (final (i, (first, second, withRate, withoutRate))
            in _cards.indexed)
          InsightCard(
            child: Column(
              spacing: 16,
              children: [
                Row(
                  children: [
                    LinkedHabits(
                      left: circle(i * 2),
                      right: circle(i * 2 + 1),
                      size: 38,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: LockedValue(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PlaceholderBar(first, height: 11, strong: true),
                            PlaceholderBar(second, height: 11),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                LockedValue(
                  name: loc.insightsConnections,
                  child: Column(
                    spacing: 12,
                    children: [
                      bar(92, withRate, strong: true),
                      bar(116, withoutRate),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The month so far without Plus: the shape of the forecast, none of it.
class _LockedForecast extends StatelessWidget {
  const _LockedForecast();

  // one split for everyone
  static const int _done = 11;
  static const int _likely = 15;
  static const int _days = 31;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final today = insights.history.today;
    final soft = PlaceholderBar.color(cp);

    Widget dot(double size, Color? color) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border:
            color == null ? Border.all(color: cp.disabled, width: 1.5) : null,
      ),
    );
    Widget key(Color color, double width) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 7,
      children: [dot(10, color), PlaceholderBar(width, height: 9)],
    );

    return InsightSection(
      title: capitalized(
        loc.insightsSoFar(text.month(DateTime(today.year, today.month))),
      ),
      children: [
        InsightBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 18,
            children: [
              Row(
                children: [
                  ExcludeSemantics(
                    child: ShufflingCircle(
                      insights.lockedIcons(
                        answers: {
                          if (insights.forecast case final f?) f.habitId,
                        },
                      ),
                      color: cp.bg,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: LockedValue(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PlaceholderBar(.3, height: 12, strong: true),
                          PlaceholderBar(.76),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              LockedValue(
                name: loc.insightsForecast,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    LayoutBuilder(
                      builder: (context, box) {
                        final size =
                            ((box.maxWidth - 5 * 15) / 16).floorToDouble();
                        return Wrap(
                          spacing: 5,
                          runSpacing: 5,
                          children: [
                            for (var i = 0; i < _days; i++)
                              dot(
                                size,
                                i < _done
                                    ? cp.disabled
                                    : i < _done + _likely
                                    ? soft
                                    : null,
                              ),
                          ],
                        );
                      },
                    ),
                    Wrap(
                      spacing: 16,
                      runSpacing: 6,
                      children: [key(cp.disabled, 44), key(soft, 78)],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        InsightBox(
          child: Row(
            children: [
              InsightCircle.icon('streak', color: cp.bg, keepColors: true),
              const SizedBox(width: 14),
              Expanded(
                child: LockedValue(
                  name: loc.insightsForecast,
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PlaceholderBar(.58, height: 12, strong: true),
                      PlaceholderBar(.82),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const LockedValue(child: PlaceholderBar(.62, height: 9)),
      ],
    );
  }
}

/// "After a miss" without Plus, with one bar for everyone.
class _LockedAfterMiss extends StatelessWidget {
  const _LockedAfterMiss();

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final colors = [cp.text, cp.text.withValues(alpha: .45), cp.disabled];
    final labels = [
      loc.insightsMissNext,
      loc.insightsMissTwo,
      loc.insightsMissLater,
    ];

    return InsightSection(
      title: loc.insightsAfterMiss,
      children: [
        InsightBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  InsightCircle.icon(
                    'restore',
                    size: 44,
                    color: cp.bg,
                    border: true,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: LockedValue(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PlaceholderBar(.3, height: 16, strong: true),
                          PlaceholderBar(.82),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(100),
                  child: Row(
                    spacing: 4,
                    children: [
                      for (final (i, flex) in const [50, 30, 20].indexed)
                        Expanded(
                          flex: flex,
                          child: Container(
                            height: 12,
                            decoration: BoxDecoration(
                              color: colors[i],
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
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              color: insightGrey(cp),
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const LockedValue(
                          child: PlaceholderBar(36, strong: true),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              const InsightDivider(),
              const SizedBox(height: 14),
              Row(
                children: [
                  ExcludeSemantics(
                    child: ShufflingCircle(
                      insights.lockedIcons(
                        answers: {
                          if (insights.bounceBack?.slowestId case final id?) id,
                        },
                        slot: 1,
                      ),
                      size: 34,
                      color: cp.bg,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: LockedValue(child: PlaceholderBar(.72)),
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
