import 'package:cupertino_native_better/style/sf_symbol.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/widgets/default/default_popup_menu.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/insight_charts.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

/// Everything about one connection: both rates, the months, the other
/// direction, and what it doesn't mean.
class ConnectionPage extends StatefulWidget {
  const ConnectionPage({super.key, required this.connection});

  final HabitConnection connection;

  @override
  State<ConnectionPage> createState() => _ConnectionPageState();
}

class _ConnectionPageState extends State<ConnectionPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<InsightsProvider>().markConnectionSeen(widget.connection);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final c = widget.connection;
    final first = text.habit(c.withId), second = text.habit(c.habitId);
    final reverse = c.reverse;

    return InsightPage(
      title: loc.insightsConnection,
      action: DefaultPopupMenu(
        buttonIcon: const CNSymbol('ellipsis', size: 14),
        items: [
          DefaultPopupMenuItem(
            label: loc.insightsHide,
            svgPath: insightIcon('eye-shut'),
            cnIcon: const CNSymbol('eye.slash', size: 16),
            onTap: () {
              insights.hideConnection(c);
              Navigator.of(context).pop();
            },
          ),
        ],
        child: Semantics(
          button: true,
          label: loc.more,
          child: Center(
            child: SvgPicture.asset(
              insightIcon('more'),
              width: 20,
              height: 20,
              colorFilter: ColorFilter.mode(cp.text, BlendMode.srcIn),
            ),
          ),
        ),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            spacing: 20,
            children: [
              ConnectionPair(connection: c, size: 64),
              NamedSentence(
                connectionSentence(loc, first, second, more: c.more),
                size: 22,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        InsightBox(
          child: WithWithoutBars(
            habit: first,
            counts: c.counts,
            showDays: true,
          ),
        ),
        // a single month only repeats the bars above
        if (c.months.length > 1)
          InsightSection(
            title: loc.insightsMonthByMonth,
            children: [
              InsightBox(
                child: ConnectionMonthsChart(months: c.months, habit: first),
              ),
            ],
          ),
        if (reverse.gap != null)
          InsightSection(
            title: loc.insightsOtherWay,
            children: [
              InsightBox(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    NamedSentence(
                      connectionSentence(loc, second, first, more: c.more),
                    ),
                    WithWithoutBars(habit: second, counts: reverse),
                  ],
                ),
              ),
            ],
          ),
        Text(
          loc.insightsConnectionNote(
            c.counts.total,
            text.range(
              c.months.first.month,
              DateTime(c.months.last.month.year, c.months.last.month.month + 1),
            ),
          ),
          style: TextStyle(color: insightGrey(cp), fontSize: 14, height: 1.35),
        ),
      ],
    );
  }
}
