import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/util/format_backup_date.dart';

/// "just now", "5 min ago", "3 h ago", "yesterday", then the date.
String timeAgo(DateTime time, AppLocalizations loc, {DateTime? now}) {
  final local = time.toLocal();
  final today = (now ?? DateTime.now()).toLocal();
  final passed = today.difference(local);
  if (passed < const Duration(minutes: 1)) return loc.timeAgoNow;
  if (passed < const Duration(hours: 1)) {
    return loc.timeAgoMinutes(passed.inMinutes);
  }
  final days =
      DateTime.utc(
        today.year,
        today.month,
        today.day,
      ).difference(DateTime.utc(local.year, local.month, local.day)).inDays;
  if (days == 0) return loc.timeAgoHours(passed.inHours);
  if (days == 1) return loc.timeAgoYesterday;
  return formatBackupDate(local, loc);
}
