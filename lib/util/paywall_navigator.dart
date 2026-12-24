import 'package:flutter/material.dart';
import 'package:habitt/pages/other_pages/paywall_page.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/widgets/paywall/plus_devices_sheet.dart';

/// Where the paywall was opened from. The feature the user tapped comes first
/// in the list of benefits.
enum PaywallReason {
  general,
  onboarding,
  sync,
  syncEnded,
  insights,
  themes,
  sounds,
}

/// Opens the paywall unless Plus is active already. True when the feature can
/// be used afterwards.
Future<bool> openPaywall(
  BuildContext context, [
  PaywallReason reason = PaywallReason.general,
]) async {
  if (!BillingService.plusLocked) return true;
  // the root navigator, so it also covers an open sheet
  final navigator = Navigator.of(context, rootNavigator: true);
  await navigator.push<void>(
    MaterialPageRoute(builder: (_) => PaywallPage(reason: reason)),
  );
  final unlocked = !BillingService.plusLocked;
  // Habitt Sync leads to the login page by itself
  final signsInNext =
      reason == PaywallReason.sync || reason == PaywallReason.syncEnded;
  if (unlocked && !signsInNext && navigator.mounted) {
    showPlusDevicesSheet(navigator.context).ignore();
  }
  return unlocked;
}
