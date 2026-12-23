import 'package:flutter/foundation.dart';
import 'package:habitt/models/plus_plan.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/services/plus_store.dart';

const yearlyPlan = PlusPlan(
  period: PlusPeriod.yearly,
  price: 19.99,
  priceString: '€19.99',
  trialDays: 7,
);
const noTrialYearlyPlan = PlusPlan(
  period: PlusPeriod.yearly,
  price: 19.99,
  priceString: '€19.99',
);
const monthlyPlan = PlusPlan(
  period: PlusPeriod.monthly,
  price: 2.99,
  priceString: '€2.99',
  trialDays: 7,
);
const lifetimePlan = PlusPlan(
  period: PlusPeriod.lifetime,
  price: 39.99,
  priceString: '€39.99',
);
const allPlans = [yearlyPlan, monthlyPlan, lifetimePlan];

/// The store and RevenueCat, without either.
class FakePlusStore extends PlusStore {
  FakePlusStore({this.available = allPlans});

  List<PlusPlan> available;
  PurchaseOutcome outcome = PurchaseOutcome.unlocked;
  bool? restores = false;
  final List<PlusPlan> bought = [];

  @override
  final ValueNotifier<bool> plus = ValueNotifier(false);

  @override
  Future<List<PlusPlan>> plans() async => available;

  @override
  Future<PurchaseOutcome> purchase(PlusPlan plan) async {
    bought.add(plan);
    if (outcome == PurchaseOutcome.unlocked) plus.value = true;
    return outcome;
  }

  /// Null [restores]: the store can't be reached.
  @override
  Future<bool> restore() async {
    final found = restores;
    if (found == null) throw Exception('offline');
    plus.value = found;
    return found;
  }

  @override
  Future<void> identify(String uid) async {}
}
