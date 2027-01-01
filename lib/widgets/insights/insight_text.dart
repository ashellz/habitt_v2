import 'package:habitt/util/date_patterns.dart';
import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/providers/language_provider.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/util/date_key.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// Names, dates and sentences shared by the Insights screens.
class InsightText {
  InsightText(BuildContext context, this._insights)
    : _loc = AppLocalizations.of(context)!,
      _locale = Localizations.localeOf(context).toString(),
      _language =
          context.read<LanguageProvider?>()?.locale?.languageCode ??
          Localizations.localeOf(context).languageCode;

  final InsightsProvider _insights;
  final AppLocalizations _loc;
  final String _locale;
  final String _language;

  /// Empty for a habit that isn't there any more.
  String habit(int id) =>
      _insights.history.habits[id]?.resolvedName(_language) ?? '';

  String emoji(int id) => _insights.history.habits[id]?.iconPath ?? '';

  String month(DateTime date) => DateFormat('LLLL', _locale).format(date);

  String shortMonth(DateTime date) =>
      capitalized(DateFormat('LLL', _locale).format(date));

  /// 1 is Monday. 1 January 2024 was one.
  String weekday(int weekday) =>
      DateFormat('cccc', _locale).format(DateTime(2024, 1, weekday));

  String day(DateTime date) => DateFormat.MMMMd(_locale).format(date);

  String number(int n) => NumberFormat.decimalPattern(_locale).format(n);

  /// With one decimal at most: "4.5".
  String decimal(double n) => NumberFormat('#,##0.#', _locale).format(n);

  /// "14h 20m", without seconds unless there is nothing else.
  String duration(int seconds) {
    if (seconds < 60) return '${seconds}s';
    final hours = seconds ~/ 3600, minutes = seconds % 3600 ~/ 60;
    return [
      if (hours > 0) '${number(hours)}h',
      if (minutes > 0) '${minutes}m',
    ].join(' ');
  }

  /// The habit's name today, or as it was when it's gone.
  String resultName(FocusResult r) {
    final now = habit(r.habitId);
    return now.isEmpty ? r.name : now;
  }

  /// "24 November to 7 December" for the days from [from] up to [to].
  String days(DateTime from, DateTime to) =>
      _loc.insightsRange(day(from), day(addCalendarDays(to, -1)));

  /// [days] with the years when it began in an earlier one.
  String run(DateTime from, DateTime to) {
    final last = addCalendarDays(to, -1);
    if (from.year == last.year) return days(from, to);
    final f = DateFormat.yMMMMd(_locale);
    return _loc.insightsRange(f.format(from), f.format(last));
  }

  /// The months compared: from the first day stored to the last month used.
  String compared(DateTime from, DateTime to) {
    final history = _insights.history;
    final start = history.start;
    final first = start != null && start.isAfter(from) ? start : from;
    var last = to;
    while (last.isAfter(first) &&
        history.loggedDays(monthStart(last, -1), last) == 0) {
      last = monthStart(last, -1);
    }
    return capitalized(range(first, last));
  }

  /// "November", with the year when it isn't clear which one.
  String period(RecapPeriod p) {
    if (p.isYear) return '${p.year}';
    final today = _insights.history.today;
    final recent = p.from.isAfter(DateTime(today.year - 1, today.month));
    final needsYear = p.year != today.year && !(recent && today.month <= 2);
    return needsYear ? longPeriod(p) : month(p.from);
  }

  String longPeriod(RecapPeriod p) =>
      p.isYear
          ? '${p.year}'
          : monthYearFormat(_locale, pattern: 'LLLL yyyy').format(p.from);

  /// "June to November" for the days from [from] up to [to].
  String range(DateTime from, DateTime to) {
    final last = addCalendarDays(to, -1);
    if (from.year == last.year && from.month == last.month) return month(from);
    if (from.year == last.year) {
      return _loc.insightsRange(month(from), month(last));
    }
    final f = monthYearFormat(_locale, pattern: 'LLLL yyyy');
    return _loc.insightsRange(f.format(from), f.format(last));
  }
}

/// Days a week are shown in halves, the smallest change that counts.
double halves(double value) => (value * 2).round() / 2;

/// Month names are lower case in many languages, titles aren't.
String capitalized(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Grey for text the user has to read.
Color insightGrey(ColorProvider cp) =>
    cp.isDark ? cp.lightGreyText : cp.greyText;

/// A translated sentence with the names in it set in bold. The sentence gets
/// the names from [marked], so it works in every word order.
class NamedSentence extends StatelessWidget {
  const NamedSentence(
    this.text, {
    super.key,
    this.size = 14,
    this.textAlign = TextAlign.start,
  });

  final String text;
  final double size;
  final TextAlign textAlign;

  static const _open = '\u2068', _close = '\u2069';

  /// Wraps a name (in invisible characters that also keep right-to-left names
  /// together) so [NamedSentence] finds it again.
  static String marked(String name) => '$_open$name$_close';

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final spans = <TextSpan>[];
    for (final (i, part) in text.split(_open).indexed) {
      final end = part.indexOf(_close);
      if (i == 0 || end < 0) {
        spans.add(TextSpan(text: part));
        continue;
      }
      spans
        ..add(
          TextSpan(
            text: part.substring(0, end),
            style: TextStyle(color: cp.text, fontWeight: FontWeight.w500),
          ),
        )
        ..add(TextSpan(text: part.substring(end + 1)));
    }
    return Text.rich(
      TextSpan(children: spans),
      textAlign: textAlign,
      style: TextStyle(fontSize: size, height: 1.35, color: insightGrey(cp)),
    );
  }
}
