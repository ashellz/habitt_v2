import 'package:intl/intl.dart';

// Chinese orders dates year, month, day ("2027年1月", "1月1日周五"), so the
// hand-written patterns used for the other languages read wrong there.

bool _isChinese(String locale) => locale.startsWith('zh');

DateFormat monthYearFormat(String locale, {String pattern = 'MMMM yyyy'}) =>
    _isChinese(locale) ? DateFormat.yMMMM(locale) : DateFormat(pattern, locale);

DateFormat dayMonthFormat(String locale) =>
    _isChinese(locale) ? DateFormat.MMMd(locale) : DateFormat('d MMM', locale);

DateFormat weekdayDayMonthFormat(String locale) =>
    _isChinese(locale)
        ? DateFormat.MMMEd(locale)
        : DateFormat('EEE, d MMM', locale);
