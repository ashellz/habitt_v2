import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:habitt/config/app_secrets.dart';
import 'package:habitt/config/feature_flags.dart';
import 'package:habitt/models/plus_plan.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

enum PurchaseOutcome {
  /// Habitt Plus is active.
  unlocked,

  cancelled,

  /// Paid or waiting for approval, but the store or RevenueCat hasn't
  /// confirmed it yet. Plus unlocks by itself once it does.
  pending,

  failed,
}

/// Habitt Plus: what the user has, what they can buy, and buying it.
/// Purchases go through RevenueCat, see docs/habitt_plus.md.
class BillingService {
  /// The RevenueCat entitlement of Habitt Plus. Any other active entitlement
  /// counts too: supporters from before Plus have the old one ("Habitt Pro").
  static const plusEntitlement = 'plus';

  static final ValueNotifier<bool> plus = ValueNotifier(false);

  static bool get hasPlus => kPreviewPlus || plus.value;

  /// Whether this platform's store can sell Plus. Elsewhere nothing local is
  /// locked, since there would be no way to unlock it.
  static bool get canBuyPlus =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  /// Tapping a Plus feature should open the paywall.
  static bool get plusLocked => canBuyPlus && !hasPlus;

  static bool _configured = false;
  static bool _known = false;

  /// Whether the store account was really read, or [plus] is only a guess.
  static bool get statusKnown => _known;

  /// [plusLocked], but only once the store account was really read. Habitt
  /// Sync stops on this, and a subscriber who is offline must not lose it; the
  /// server decides in the meantime.
  static bool get plusKnownLocked => _known && plusLocked;

  /// Changes when [plusKnownLocked] does after the store account was read.
  /// [plus] alone stays silent when a cold start finds that Plus has ended.
  static final ValueNotifier<bool> knownLocked = ValueNotifier(false);

  // ─── Status ───────────────────────────────────────────────

  static Future<void> init() async {
    if (!canBuyPlus) return;
    final apiKey =
        defaultTargetPlatform == TargetPlatform.iOS
            ? AppSecrets.revenueCatIosApiKey
            : AppSecrets.revenueCatAndroidApiKey;
    if (apiKey.isEmpty) {
      throw StateError('RevenueCat API key missing for this platform.');
    }
    if (kDebugMode) await Purchases.setLogLevel(LogLevel.debug);
    await Purchases.configure(PurchasesConfiguration(apiKey));
    _configured = true;
    // restores, renewals and purchases on other devices
    Purchases.addCustomerInfoUpdateListener(_read);
    await refresh();
  }

  static void _read(CustomerInfo info) {
    _known = true;
    plus.value = entitlementOf(info) != null;
    knownLocked.value = plusKnownLocked;
  }

  static EntitlementInfo? entitlementOf(CustomerInfo info) =>
      info.entitlements.active[plusEntitlement] ??
      info.entitlements.active.values.firstOrNull;

  /// Reads the status again. Keeps the last one when that fails.
  static Future<bool> refresh() async {
    if (_configured) {
      try {
        _read(await Purchases.getCustomerInfo());
      } catch (e) {
        debugPrint('[BILLING] reading the status failed: ${e.runtimeType}');
      }
    }
    return hasPlus;
  }

  /// What the profile card shows about an active plan.
  static Future<ActivePlus?> activePlus() async {
    if (!_configured) return null;
    try {
      final info = await Purchases.getCustomerInfo();
      _read(info);
      final entitlement = entitlementOf(info);
      return entitlement == null
          ? null
          : ActivePlus.from(entitlement, managementUrl: info.managementURL);
    } catch (e) {
      debugPrint('[BILLING] reading the plan failed: ${e.runtimeType}');
      return null;
    }
  }

  // ─── Account ──────────────────────────────────────────────

  static StreamSubscription<User?>? _accounts;
  static final Map<String, Future<void>> _identifying = {};

  /// Log-ins and log-outs run one after the other, so a quick switch of
  /// accounts can't be undone by the one before it.
  static Future<void> _accountChange = Future.value();

  static Future<void> _inTurn(Future<void> Function() change) =>
      _accountChange = _accountChange.then((_) => change());

  /// Ties purchases to whoever is signed in (Habitt Sync or Google Drive
  /// backup), so Plus follows the account to every device, and leaves it
  /// when they log out.
  static void followAccount(Stream<User?> users) {
    if (!_configured) return;
    _accounts?.cancel();
    _accounts = users.listen((user) {
      if (user == null) {
        forgetAccount().ignore();
      } else if (HabittAuthService.isConfirmed(user)) {
        identify(user.uid).ignore();
      }
    });
  }

  /// Ties purchases to the Habitt account, so Plus also works on the user's
  /// devices from the other store and the server knows who has it. Turning
  /// Habitt Sync off keeps it, only logging out ends it ([forgetAccount]).
  static Future<void> identify(String uid) async {
    if (!_configured) return;
    // sign-in and the start of Habitt Sync both ask for it
    return shareRunning(uid, () => _inTurn(() => _identify(uid)));
  }

  /// One [run] per [uid] at a time: a second caller gets the running one.
  @visibleForTesting
  static Future<void> shareRunning(String uid, Future<void> Function() run) {
    // A block, not an arrow: remove() returns the future itself, and
    // whenComplete would wait for it forever.
    return _identifying[uid] ??= run().whenComplete(() {
      _identifying.remove(uid);
    });
  }

  /// Logged out: the account's Plus goes with the account, or one purchase
  /// could be logged in and out of any number of phones. Whoever bought it
  /// with this phone's store account gets it back with "Restore purchases".
  static Future<void> forgetAccount() async {
    if (!_configured) return;
    return _inTurn(_forget);
  }

  static Future<void> _forget() async {
    try {
      if (await Purchases.isAnonymous) return;
      // before the call: without a connection it can fail after the switch
      plus.value = false;
      _read(await Purchases.logOut().timeout(const Duration(seconds: 10)));
    } catch (e) {
      debugPrint('[BILLING] log out failed: ${e.runtimeType}');
    }
  }

  static Future<void> _identify(String uid) async {
    try {
      if (await Purchases.appUserID == uid) return;
      final had = plus.value;
      final result = await Purchases.logIn(
        uid,
      ).timeout(const Duration(seconds: 10));
      // Bought before signing in, and the account already existed: the
      // purchase stays with the anonymous user until it is sent again.
      if (had && entitlementOf(result.customerInfo) == null) {
        final synced = await Purchases.syncPurchasesForResult();
        _read(synced.customerInfo);
      } else {
        _read(result.customerInfo);
      }
    } catch (e) {
      debugPrint('[BILLING] identify failed: ${e.runtimeType}');
      _known = false;
    }
  }

  /// Has the server read the subscription from RevenueCat right now, instead
  /// of waiting for the webhook. True when it says Plus is active.
  static Future<bool> refreshServerAccess() async {
    try {
      final result =
          await FirebaseFunctions.instanceFor(
            region: 'europe-west1',
          ).httpsCallable('refreshPlusAccess').call<Map<Object?, Object?>>();
      return result.data['active'] == true;
    } catch (e) {
      debugPrint('[BILLING] refreshing access failed: ${e.runtimeType}');
      return false;
    }
  }

  // ─── Buying ───────────────────────────────────────────────

  /// Yearly, monthly and lifetime of the current offering, in that order.
  /// Empty when the store can't be reached.
  static Future<List<PlusPlan>> plans() async {
    if (!_configured) return const [];
    try {
      final offerings = await Purchases.getOfferings();
      final packages = offerings.current?.availablePackages ?? const [];
      final eligible = await _trialEligible(packages);
      return [
        for (final package in packages)
          if (PlusPlan.fromPackage(
                package,
                trialEligible: eligible.contains(
                  package.storeProduct.identifier,
                ),
              )
              case final plan?)
            plan,
      ]..sort((a, b) => a.period.index.compareTo(b.period.index));
    } catch (e) {
      debugPrint('[BILLING] loading plans failed: ${e.runtimeType}');
      return const [];
    }
  }

  /// Apple lists the trial also for people who had it already. Google Play
  /// only returns offers the user can get.
  static Future<Set<String>> _trialEligible(List<Package> packages) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return const {};
    final ids = [
      for (final p in packages)
        if (p.storeProduct.introductoryPrice != null) p.storeProduct.identifier,
    ];
    if (ids.isEmpty) return const {};
    final result = await Purchases.checkTrialOrIntroductoryPriceEligibility(
      ids,
    );
    return {
      for (final MapEntry(:key, :value) in result.entries)
        if (value.status ==
            IntroEligibilityStatus.introEligibilityStatusEligible)
          key,
    };
  }

  static Future<PurchaseOutcome> purchase(PlusPlan plan) async {
    final package = plan.package;
    if (package == null) return PurchaseOutcome.failed;
    try {
      final result = await Purchases.purchase(PurchaseParams.package(package));
      _read(result.customerInfo);
      return hasPlus ? PurchaseOutcome.unlocked : PurchaseOutcome.pending;
    } on PlatformException catch (e) {
      final code = PurchasesErrorHelper.getErrorCode(e);
      debugPrint('[BILLING] purchase failed: $code');
      return switch (code) {
        PurchasesErrorCode.purchaseCancelledError => PurchaseOutcome.cancelled,
        PurchasesErrorCode.paymentPendingError => PurchaseOutcome.pending,
        PurchasesErrorCode.productAlreadyPurchasedError =>
          await restore() ? PurchaseOutcome.unlocked : PurchaseOutcome.failed,
        _ => PurchaseOutcome.failed,
      };
    } catch (e) {
      debugPrint('[BILLING] purchase failed: ${e.runtimeType}');
      return PurchaseOutcome.failed;
    }
  }

  /// Purchases of this store account. Throws when the store can't be reached.
  static Future<bool> restore() async {
    if (!_configured) return false;
    _read(await Purchases.restorePurchases());
    return hasPlus;
  }
}
