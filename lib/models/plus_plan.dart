import 'package:purchases_flutter/purchases_flutter.dart';

/// In the order the paywall shows them.
enum PlusPeriod { yearly, monthly, lifetime }

/// One way to buy Habitt Plus, with the store's own prices.
class PlusPlan {
  const PlusPlan({
    required this.period,
    required this.price,
    required this.priceString,
    this.trialDays = 0,
    this.package,
  });

  final PlusPeriod period;
  final double price;
  final String priceString;

  /// Length of the free trial this user can still get, 0 for none.
  final int trialDays;

  /// Null only in tests and previews.
  final Package? package;

  /// Null for packages the paywall doesn't sell (weekly, donations).
  static PlusPlan? fromPackage(Package package, {required bool trialEligible}) {
    final period = switch (package.packageType) {
      PackageType.annual => PlusPeriod.yearly,
      PackageType.monthly => PlusPeriod.monthly,
      PackageType.lifetime => PlusPeriod.lifetime,
      _ => null,
    };
    if (period == null) return null;

    final product = package.storeProduct;
    var trialDays = 0;
    if (product.defaultOption?.freePhase?.billingPeriod case final free?) {
      trialDays = _days(free.unit, free.value);
    } else if (product.introductoryPrice case final intro?
        when trialEligible && intro.price == 0) {
      trialDays =
          _days(intro.periodUnit, intro.periodNumberOfUnits) * intro.cycles;
    }
    return PlusPlan(
      period: period,
      price: product.price,
      priceString: product.priceString,
      trialDays: trialDays,
      package: package,
    );
  }

  static int _days(PeriodUnit unit, int value) =>
      value *
      switch (unit) {
        PeriodUnit.day => 1,
        PeriodUnit.week => 7,
        PeriodUnit.month => 30,
        PeriodUnit.year => 365,
        PeriodUnit.unknown => 0,
      };

  /// How much cheaper the yearly plan is than twelve months, in percent.
  static int? yearlySaving(List<PlusPlan> plans) {
    double? priceOf(PlusPeriod period) =>
        plans.where((p) => p.period == period).firstOrNull?.price;
    final yearly = priceOf(PlusPeriod.yearly);
    final monthly = priceOf(PlusPeriod.monthly);
    if (yearly == null || monthly == null || monthly <= 0) return null;
    // rounded down, so it never promises too much
    final saving = ((1 - yearly / (monthly * 12)) * 100).floor();
    return saving > 0 ? saving : null;
  }
}

/// The plan the user has.
class ActivePlus {
  const ActivePlus({
    required this.period,
    required this.willRenew,
    this.expires,
    this.managementUrl,
    this.store = Store.unknownStore,
    this.isSandbox = false,
    this.productId,
  });

  factory ActivePlus.from(EntitlementInfo info, {String? managementUrl}) =>
      ActivePlus(
        period: _periodOf(info),
        willRenew: info.willRenew,
        expires: DateTime.tryParse(info.expirationDate ?? '')?.toLocal(),
        managementUrl: managementUrl,
        store: info.store,
        isSandbox: info.isSandbox,
        productId: info.productIdentifier,
      );

  /// Null when the product id doesn't say it.
  final PlusPeriod? period;
  final bool willRenew;

  /// Null for lifetime.
  final DateTime? expires;
  final String? managementUrl;

  /// The store it was bought in.
  final Store store;

  /// A test purchase.
  final bool isSandbox;
  final String? productId;

  static PlusPeriod? _periodOf(EntitlementInfo info) {
    if (info.expirationDate == null) return PlusPeriod.lifetime;
    // Google Play keeps the plan in the base plan, not in the product
    final id =
        '${info.productIdentifier} ${info.productPlanIdentifier ?? ''}'
            .toLowerCase();
    if (id.contains('year') || id.contains('annual')) return PlusPeriod.yearly;
    if (id.contains('month')) return PlusPeriod.monthly;
    return null;
  }
}
