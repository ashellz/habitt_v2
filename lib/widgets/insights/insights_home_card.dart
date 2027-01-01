import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/focus_result_page.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/pages/insights/recap_page.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/providers/support_provider.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/linked_habits.dart';
import 'package:habitt/widgets/insights/tap_card.dart';
import 'package:habitt/widgets/insights/recap_card.dart';
import 'package:habitt/widgets/insights/year_recap/year_recap_card.dart';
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

/// Card above the habits for a new recap, focus result, idea or connection. Gone for good once
/// opened or 14 days old (InsightsStore).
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

    final card =
        news == null
            ? const SizedBox(width: double.infinity)
            : _Card(news: news, insights: insights);
    // AnimatedSize can't take a duration of zero
    if (MediaQuery.disableAnimationsOf(context)) return card;
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child: card,
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.news, required this.insights});

  final InsightNews news;
  final InsightsProvider insights;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, insights);

    if (news case RecapNews(:final recap) when recap.period.isYear) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: YearRecapCard(
          recap: recap,
          compact: true,
          onTap: () => openRecap(context, recap.period),
        ),
      );
    }

    // the card is a deep colour in both themes, so everything on it is white
    final background = Colors.white.withValues(alpha: .18);
    final String title, line;
    final Widget picture;
    // whose colours the card takes, none for the usual blue to green
    final List<String> emojis;
    switch (news) {
      case RecapNews(:final recap):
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
          final b => loc.insightsIsHabitOfMonth(text.habit(b.habitId)),
        };
      case FocusResultNews(:final result):
        emojis = [result.icon];
        picture = InsightCircle.emoji(result.icon, size: 54, color: background);
        title = loc.focusUp;
        line = loc.focusSeeResult(text.resultName(result));
      case FocusNews(:final suggestion):
        emojis = [text.emoji(suggestion.habitId)];
        picture = InsightCircle.emoji(
          emojis.first,
          size: 54,
          color: background,
        );
        title = loc.focusIdea;
        line = loc.focusOn(text.habit(suggestion.habitId));
      case ConnectionNews(connection: final c):
        final first = text.habit(c.withId), second = text.habit(c.habitId);
        // the habit it is about gives the colour, the other one if that is
        // grey
        emojis = [text.emoji(c.habitId), text.emoji(c.withId)];
        picture = LinkedHabits(
          left: [emojis.last],
          right: [emojis.first],
          size: 48,
          color: background,
          ringColor: Colors.transparent,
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
          // one habit's colours: two blended turn grey where they meet. Start
          // and middle are the shades white text can stand on.
          final c = found.nonNulls.firstOrNull;
          final gradient =
              c == null ? kRecapBrandColors.sublist(0, 2) : [c.start, c.middle];
          return TapCard(
            onTap: () {
              switch (news) {
                case RecapNews(:final recap):
                  openRecap(context, recap.period);
                case ConnectionNews(:final connection):
                  openConnection(context, connection);
                case FocusResultNews(:final result):
                  insights.openCard(news);
                  openFocusResult(context, result);
                case FocusNews():
                  insights.openCard(news);
                  openInsights(context);
              }
            },
            child: AnimatedContainer(
              duration:
                  MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: gradient,
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Stack(
                children: [
                  Container(
                    constraints: const BoxConstraints(minHeight: 94),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.fromLTRB(16, 16, 48, 16),
                    child: InsightRow(
                      leading: picture,
                      title: title,
                      text: line,
                      titleColor: Colors.white,
                      textColor: Colors.white.withValues(alpha: .92),
                    ),
                  ),
                  Positioned(
                    right: 16,
                    top: 0,
                    bottom: 0,
                    child: const IgnorePointer(
                      child: Center(
                        child: CardChevron(
                          key: ValueKey('home card chevron'),
                          color: Colors.white,
                        ),
                      ),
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
