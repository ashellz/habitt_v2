import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations_en.dart';
import 'package:habitt/util/time_ago.dart';

void main() {
  final loc = AppLocalizationsEn();
  final now = DateTime(2026, 12, 14, 10);
  String ago(Duration d) => timeAgo(now.subtract(d), loc, now: now);

  test('from now to a date', () {
    expect(ago(const Duration(seconds: -30)), 'just now');
    expect(ago(const Duration(seconds: 59)), 'just now');
    expect(ago(const Duration(minutes: 59)), '59 min ago');
    expect(ago(const Duration(hours: 9)), '9 h ago');
    expect(ago(const Duration(hours: 11)), 'yesterday');
    expect(ago(const Duration(days: 3)), contains('11'));
  });
}
