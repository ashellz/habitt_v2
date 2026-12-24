import 'package:flutter/foundation.dart';
import 'package:habitt/services/billing_service.dart';

/// Whether this device may use Habitt Sync, which is part of Habitt Plus. The
/// server has the last word (`hasSyncAccess` in firestore.rules); this is what
/// the app knows from the store.
class SyncAccess {
  const SyncAccess();

  /// Surely without Plus. False while that isn't known, and on platforms
  /// without a store, where only the server can tell.
  bool get isLocked => BillingService.plusKnownLocked;

  bool get hasPlus => BillingService.hasPlus;

  /// Fires when Plus starts or ends.
  Listenable get changes => BillingService.plus;

  /// Ties the subscription to the account that syncs.
  Future<void> identify(String uid) => BillingService.identify(uid);

  /// Tells the server about a subscription it may not have heard of yet.
  Future<void> refreshServer() => BillingService.refreshServerAccess();
}
