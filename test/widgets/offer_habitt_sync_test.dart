import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/l10n/app_localizations_en.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:habitt/widgets/habitt_sync/offer_habitt_sync.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_firebase_auth.dart';
import '../fixtures/habitt_sync_fakes.dart';

final _loc = AppLocalizationsEn();

void main() {
  late SharedPreferences prefs;
  late FakeVaultStore vault;

  setUp(() async {
    BillingService.plus.value = true;
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    vault = FakeVaultStore();
  });
  tearDown(() => BillingService.plus.value = false);

  /// A logged-in account with Habitt Sync off, then the offer.
  Future<HabittSyncProvider> offer(
    WidgetTester tester, {
    required bool synced,
  }) async {
    final keys = HabittKeyManager(storage: FakeKeyStorage(), vault: vault);
    if (synced) {
      await tester.runAsync(() => keys.createVault('u', keys.prepareVault()));
    }
    final sync = HabittSyncProvider(
      prefs: prefs,
      auth: HabittAuthService(
        auth: FakeFirebaseAuth(FakeUser('u', email: 'a@b.c')),
        functions: FakeFunctions(),
      ),
      keys: keys,
      pairing: FakePairingStore(),
    );
    addTearDown(sync.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ColorProvider(prefs)),
          ChangeNotifierProvider<HabittSyncProvider?>.value(value: sync),
        ],
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => TextButton(
                    onPressed: () => offerHabittSync(context),
                    child: const Text('logged in'),
                  ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('logged in'));
    await tester.pumpAndSettle();
    return sync;
  }

  testWidgets('synced data and Plus: asks, "Not now" leaves it off', (
    tester,
  ) async {
    final sync = await offer(tester, synced: true);
    expect(find.text(_loc.habittSyncOfferTitle), findsOneWidget);

    await tester.tap(find.text(_loc.notNow));
    await tester.pumpAndSettle();
    expect(sync.stage, HabittSyncStage.signedOut);
  });

  testWidgets('an account that never synced is not asked', (tester) async {
    await offer(tester, synced: false);
    expect(find.text(_loc.habittSyncOfferTitle), findsNothing);
  });

  testWidgets('without Plus nothing is asked', (tester) async {
    BillingService.plus.value = false;
    await offer(tester, synced: true);
    expect(find.text(_loc.habittSyncOfferTitle), findsNothing);
  });
}
