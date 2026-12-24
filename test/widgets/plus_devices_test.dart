import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/l10n/app_localizations_en.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:habitt/widgets/paywall/plus_devices_section.dart';
import 'package:habitt/widgets/paywall/plus_devices_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_firebase_auth.dart';
import '../fixtures/habitt_sync_fakes.dart';

final _loc = AppLocalizationsEn();

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Future<void> pump(
    WidgetTester tester,
    FakeFirebaseAuth firebase, {
    Locale locale = const Locale('en'),
  }) async {
    final sync = HabittSyncProvider(
      prefs: prefs,
      auth: HabittAuthService(auth: firebase, functions: FakeFunctions()),
      keys: HabittKeyManager(
        storage: FakeKeyStorage(),
        vault: FakeVaultStore(),
      ),
      pairing: FakePairingStore(),
    );
    addTearDown(sync.dispose);
    tester.view
      ..physicalSize = const Size(320, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ColorProvider(prefs)),
          ChangeNotifierProvider<HabittSyncProvider?>.value(value: sync),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(
              children: [
                const PlusDevicesSection(),
                Builder(
                  builder:
                      (context) => TextButton(
                        onPressed: () => showPlusDevicesSheet(context),
                        child: const Text('bought'),
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('signed out: the card and the sheet offer to log in', (
    tester,
  ) async {
    await pump(tester, FakeFirebaseAuth());
    expect(find.text(_loc.plusDevicesTitle), findsOneWidget);
    expect(find.text(_loc.habittSyncLogIn), findsOneWidget);

    await tester.tap(find.text('bought'));
    await tester.pumpAndSettle();
    expect(find.text(_loc.notNow), findsOneWidget);
  });

  testWidgets('signed in: says which account, asks nothing', (tester) async {
    await pump(tester, FakeFirebaseAuth(FakeUser('u', email: 'a@b.c')));
    expect(find.text(_loc.plusDevicesSignedIn('a@b.c')), findsOneWidget);
    expect(find.text(_loc.habittSyncLogIn), findsNothing);

    await tester.tap(find.text('bought'));
    await tester.pumpAndSettle();
    expect(find.text(_loc.notNow), findsNothing);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('fits a small screen in $locale', (tester) async {
      await pump(tester, FakeFirebaseAuth(), locale: locale);
      await tester.tap(find.text('bought'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
