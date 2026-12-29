import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/plus_plan.dart';
import 'package:habitt/services/manage_subscription.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

ActivePlus plan({
  required Store store,
  bool isSandbox = false,
  String? url,
  PlusPeriod period = PlusPeriod.yearly,
}) => ActivePlus(
  period: period,
  willRenew: true,
  store: store,
  isSandbox: isSandbox,
  managementUrl: url,
  productId: 'plus_yearly',
);

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('Google Play opens on the bought subscription', () {
    expect(
      ManageSubscription.playUrl(plan(store: Store.playStore)),
      'https://play.google.com/store/account/subscriptions'
      '?sku=plus_yearly&package=com.shellz.habitt',
    );
    expect(
      ManageSubscription.playUrl(plan(store: Store.appStore, isSandbox: true)),
      'https://play.google.com/store/account/subscriptions',
    );
  });

  test('the button shows when there is somewhere to manage it', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(
      ManageSubscription.isAvailable(plan(store: Store.playStore)),
      isTrue,
    );
    expect(
      ManageSubscription.isAvailable(
        plan(store: Store.appStore, isSandbox: true),
      ),
      isTrue,
    );
    expect(
      ManageSubscription.isAvailable(plan(store: Store.appStore)),
      isFalse,
    );
    expect(
      ManageSubscription.isAvailable(
        plan(store: Store.playStore, period: PlusPeriod.lifetime),
      ),
      isFalse,
    );
  });
}
