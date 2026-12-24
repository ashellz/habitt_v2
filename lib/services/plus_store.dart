import 'package:flutter/foundation.dart';
import 'package:habitt/models/plus_plan.dart';
import 'package:habitt/services/billing_service.dart';

/// What the paywall needs from [BillingService], apart from it so the page can
/// be tested without the store.
class PlusStore {
  const PlusStore();

  /// Turns true as soon as Plus is active, also when a pending payment goes
  /// through.
  ValueListenable<bool> get plus => BillingService.plus;

  Future<List<PlusPlan>> plans() => BillingService.plans();

  Future<PurchaseOutcome> purchase(PlusPlan plan) =>
      BillingService.purchase(plan);

  /// Throws when the store can't be reached.
  Future<bool> restore() => BillingService.restore();

  Future<void> identify(String uid) => BillingService.identify(uid);
}
