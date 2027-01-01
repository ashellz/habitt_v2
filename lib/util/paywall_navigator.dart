import 'package:flutter/material.dart';
import 'package:habitt/pages/other_pages/paywall_page.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/widgets/habitt_sync/offer_habitt_sync.dart';
import 'package:habitt/widgets/paywall/plus_devices_sheet.dart';
import 'package:provider/provider.dart';

/// Where the paywall was opened from. The feature the user tapped comes first
/// in the list of benefits.
enum PaywallReason { general, onboarding, sync, syncEnded, insights }

/// Opens the paywall unless Plus is active already. True when the feature can
/// be used afterwards.
///
/// After buying, the user is offered to sign in, for their other devices. With
/// [onOffer] the caller gets that offer to show when it suits.
Future<bool> openPaywall(
  BuildContext context, [
  PaywallReason reason = PaywallReason.general,
  void Function(VoidCallback offer)? onOffer,
]) async {
  if (!BillingService.plusLocked) return true;
  // the root navigator, so it also covers an open sheet
  final navigator = Navigator.of(context, rootNavigator: true);
  final sync = context.read<HabittSyncProvider?>();
  final hadAccount = sync?.account != null;
  await navigator.push<void>(
    MaterialPageRoute(builder: (_) => PaywallPage(reason: reason)),
  );
  final unlocked = !BillingService.plusLocked;
  // Habitt Sync leads to the login page by itself
  final signsInNext =
      reason == PaywallReason.sync || reason == PaywallReason.syncEnded;
  if (unlocked && !signsInNext && navigator.mounted) {
    // the paywall can log in as well, to get Plus from the other store
    final loggedInThere = !hadAccount && sync?.account != null;
    void offer() {
      if (!navigator.mounted) return;
      (loggedInThere ? offerHabittSync : showPlusDevicesSheet)(
            navigator.context,
          )
          .ignore();
    }

    onOffer == null ? offer() : onOffer(offer);
  }
  return unlocked;
}
