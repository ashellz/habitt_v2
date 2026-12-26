import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:habitt/models/plus_plan.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// Where the subscription of the current plan can be changed or cancelled.
///
/// That is this device's own store when the plan was bought there. Test
/// purchases always open it too, to manage them on any test device. A real
/// purchase from the other store can only be cancelled through its own link.
class ManageSubscription {
  const ManageSubscription._();

  static const _channel = MethodChannel('habitt/subscriptions');
  static const _package = 'com.shellz.habitt';

  static bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;

  static bool _boughtHere(ActivePlus plan) =>
      plan.store == (_isIos ? Store.appStore : Store.playStore);

  static bool _usesThisStore(ActivePlus plan) =>
      plan.isSandbox || _boughtHere(plan);

  static bool isAvailable(ActivePlus plan) =>
      // nothing to manage about a one-time purchase
      plan.period != PlusPeriod.lifetime &&
      (plan.managementUrl != null || _usesThisStore(plan));

  static Future<void> open(ActivePlus plan) async {
    if (!_usesThisStore(plan)) return _launch(plan.managementUrl);
    if (!_isIos) return _launch(playUrl(plan));
    try {
      // Apple's sheet inside the app; returns once it's closed
      await _channel.invokeMethod<void>('manage');
    } catch (e) {
      debugPrint('[BILLING] manage sheet failed: ${e.runtimeType}');
      await _launch(plan.managementUrl);
    }
  }

  /// Google Play has no sheet for this, only its subscription screen.
  @visibleForTesting
  static String playUrl(ActivePlus plan) =>
      Uri.https(
        'play.google.com',
        '/store/account/subscriptions',
        // another store's product id would mean nothing to Google Play
        plan.store == Store.playStore && plan.productId != null
            ? {'sku': plan.productId, 'package': _package}
            : null,
      ).toString();

  static Future<void> _launch(String? url) async {
    if (url == null) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }
}
