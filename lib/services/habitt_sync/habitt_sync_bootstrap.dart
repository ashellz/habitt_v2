import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// Start-up work for Habitt Sync. Only called when `kHabittSyncEnabled` is on,
/// right after `Firebase.initializeApp`.
class HabittSyncBootstrap {
  HabittSyncBootstrap._();

  static Future<void> init() async {
    // Firestore's own disk cache stays off: Hive is the offline store, and a
    // cached answer must never be mistaken for the real state of the vault.
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );

    // App Check on web needs a reCAPTCHA site key, set up with the web work.
    if (kIsWeb) return;
    try {
      await FirebaseAppCheck.instance.activate(
        providerAndroid:
            kDebugMode
                ? const AndroidDebugProvider()
                : const AndroidPlayIntegrityProvider(),
        providerApple:
            kDebugMode
                ? const AppleDebugProvider()
                : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );
    } catch (e) {
      // Not enforced on the server yet, so the app works without it.
      debugPrint('[HABITT_SYNC] App Check unavailable: $e');
    }
  }
}
