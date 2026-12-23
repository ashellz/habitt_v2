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
import 'package:habitt/widgets/insights/linked_habits.dart';
import 'package:habitt/widgets/insights/raised_card.dart';
import 'package:habitt/widgets/insights/recap_card.dart';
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

    final background = cp.isDark ? cp.habitIconBg : cp.bg;
    final String title, line;
    final Widget picture;
    // whose colours the card takes, none for the usual blue to green
    final List<String> emojis;
    if (news.recap case final recap?) {
      final best = insights.hasPlus ? recap.habitOfPeriod : null;
      emojis = [if (best != null) text.emoji(best.habitId)];
      picture = ShufflingCircle(
        best != null ? emojis : insights.recapTeaser(recap),
        size: 54,
        color: background,
      );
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
      emojis = [text.emoji(c.withId), text.emoji(c.habitId)];
      picture = LinkedHabits(
        left: [emojis.first],
        right: [emojis.last],
        size: 48,
        color: background,
        ringColor: background,
      );
      title = loc.insightsConnectionNew;
      line =
          c.more
              ? loc.insightsGoTogether(first, second)
              : loc.insightsLessOften(first, second);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: EmojiColorsBuilder(
        emojis: emojis,
        builder: (context, found) {
          final colors = found.nonNulls.toList();
          final (left, right) = switch (colors) {
            [] => (kRecapBrandColors[1], kRecapBrandColors[2]),
            [final c] => (c.middle, c.end),
            _ => (colors.first.end, colors.last.end),
          };
          Gradient tint(double strength) => LinearGradient(
            colors: [
              for (final c in [left, right])
                Color.lerp(cp.bg, c, strength) ?? cp.bg,
            ],
          );
          return RaisedCard(
            edge: tint(cp.isDark ? .6 : .45),
            onTap: () {
              if (news.recap case final recap?) {
                openRecap(context, recap.period);
              } else {
                openConnection(context, news.connection!);
              }
            },
            corner: InsightDismiss(onTap: () => insights.dismissCard(news)),
            child: AnimatedContainer(
              duration:
                  MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                gradient: tint(cp.isDark ? .32 : .22),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Stack(
                children: [
                  Container(
                    constraints: const BoxConstraints(minHeight: 94),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.fromLTRB(16, 16, 56, 16),
                    child: InsightRow(
                      leading: picture,
                      title: title,
                      text: line,
                      // grey is too light on a colour
                      textColor: Color.lerp(insightGrey(cp), cp.text, .4),
                    ),
                  ),
                  Positioned(
                    right: 14,
                    bottom: 12,
                    child: RaisedArrow(
                      key: const ValueKey('home card arrow'),
                      color: cp.text,
                      iconColor: cp.bg,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

