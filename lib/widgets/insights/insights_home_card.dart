import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/recap_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/providers/support_provider.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

/// What the Home card would show right now, or null: only while today is
/// selected, and without Plus only when the support asks may show too.
InsightNews? watchHomeNews(BuildContext context) {
  final insights = context.watch<InsightsProvider?>();
  if (insights == null) return null;
  final selected = context.select<HabitProvider, DateTime?>(
    (hp) => hp.selectedDate,
  );
  final now = DateTime.now();
  if (selected != null && !DateUtils.isSameDay(selected, now)) return null;
  final support = context.watch<SupportProvider>();
  return insights.homeNews(
    freeCardAllowed: !support.asksHidden && support.mainBannerAllowed,
  );
}

/// Dismissible card above the habits for a new recap or connection. Gone for
/// good once opened, dismissed or 14 days old (InsightsStore).
class InsightsHomeCard extends StatefulWidget {
  const InsightsHomeCard({super.key});

  @override
  State<InsightsHomeCard> createState() => _InsightsHomeCardState();
}

class _InsightsHomeCardState extends State<InsightsHomeCard> {
  String? _noted;

  @override
  Widget build(BuildContext context) {
    final insights = context.watch<InsightsProvider?>();
    if (insights == null) return const SizedBox.shrink();

    if (!insights.isWarm) {
      // rebuild when the habits are there, they load after the first frame
      context.select<HabitProvider, bool>((hp) => hp.isInitialized);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) insights.warmUp();
      });
    }
    final news = watchHomeNews(context);
    if (news != null && news.id != _noted) {
      _noted = news.id;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => insights.noteCardShown(news),
      );
    }

    return AnimatedSize(
      duration:
          MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child:
          news == null
              ? const SizedBox(width: double.infinity)
              : _Card(news: news, insights: insights),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.news, required this.insights});

  final InsightNews news;
  final InsightsProvider insights;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, insights);

    final String title, line;
    String? emoji;
    if (news.recap case final recap?) {
      final best = insights.hasPlus ? recap.habitOfPeriod : null;
      if (best != null) emoji = text.emoji(best.habitId);
      title = capitalized(loc.insightsRecapTitle(text.period(recap.period)));
      line = switch (best) {
        null => loc.insightsHabitsCompleted(recap.completed),
        final b when recap.period.isYear => loc.insightsIsHabitOfYear(
          text.habit(b.habitId),
        ),
        final b => loc.insightsIsHabitOfMonth(text.habit(b.habitId)),
      };
    } else {
      final c = news.connection!;
      final first = text.habit(c.withId), second = text.habit(c.habitId);
      title = loc.insightsConnectionNew;
      line =
          c.more
              ? loc.insightsGoTogether(first, second)
              : loc.insightsLessOften(first, second);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        decoration: BoxDecoration(
          color: cp.widget,
          border: Border.all(color: cp.border),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (news.recap case final recap?) {
                      openRecap(context, recap.period);
                    } else {
                      openConnection(context, news.connection!);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 4, 14),
                    child: InsightRow(
                      leading:
                          emoji != null
                              ? InsightCircle.emoji(emoji)
                              : InsightCircle.icon(
                                news.recap != null ? 'stats' : 'heatmap',
                                color: cp.mainTint,
                                iconColor: cp.main,
                              ),
                      title: title,
                      text: line,
                    ),
                  ),
                ),
              ),
            ),
            InsightDismiss(onTap: () => insights.dismissCard(news)),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}
