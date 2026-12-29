import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/l10n/app_localizations_en.dart';
import 'package:habitt/pages/other_pages/habitt_account_page.dart';
import 'package:habitt/pages/other_pages/paywall_page.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/providers/profile_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:habitt/services/habitt_sync/pairing.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_sheet.dart';
import 'package:habitt/widgets/habitt_sync/recovery_code_sheet.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_firebase_auth.dart';
import '../fixtures/habitt_sync_fakes.dart';

final _loc = AppLocalizationsEn();

void main() {
  late FakeVaultStore vault;
  late FakePairingStore pairing;
  late SharedPreferences prefs;

  tearDown(() => BillingService.plus.value = false);
  setUp(() async {
    BillingService.plus.value = true;
    vault = FakeVaultStore();
    pairing = FakePairingStore();
    SharedPreferences.setMockInitialValues({HabittSyncProvider.uidPref: 'u'});
    prefs = await SharedPreferences.getInstance();
  });

  HabittSyncProvider device({FakeFirebaseAuth? firebase}) {
    final sync = HabittSyncProvider(
      prefs: prefs,
      auth: HabittAuthService(
        auth: firebase ?? FakeFirebaseAuth(FakeUser('u', email: 'a@b.c')),
        functions: FakeFunctions(),
      ),
      keys: HabittKeyManager(storage: FakeKeyStorage(), vault: vault),
      pairing: pairing,
    );
    addTearDown(sync.dispose);
    return sync;
  }

  /// Not pumpAndSettle: loading spinners never settle.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(
    WidgetTester tester,
    HabittSyncProvider sync, {
    Locale locale = const Locale('en'),
  }) async {
    tester.view
      ..physicalSize = const Size(360, 780)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final profile = ProfileProvider(
      prefs,
      folder: () => throw StateError('no files here'),
    );
    await profile.load();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ColorProvider(prefs)),
          ChangeNotifierProvider.value(value: profile),
          ChangeNotifierProvider.value(value: sync),
          ChangeNotifierProvider(create: (_) => BackupProvider()),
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
            body: Builder(
              builder:
                  (context) => TextButton(
                    onPressed: () => openHabittSync(context),
                    child: const Text('open'),
                  ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await settle(tester);
  }

  testWidgets('starting without Plus opens the paywall first', (tester) async {
    BillingService.plus.value = false;
    await prefs.clear();
    await open(tester, device(firebase: FakeFirebaseAuth()));
    expect(find.byType(PaywallPage), findsOneWidget);
    expect(find.byType(HabittAccountPage), findsNothing);
    expect(find.text(_loc.plusLogIn), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Back'));
    await settle(tester);
    expect(find.byType(HabittAccountPage), findsNothing);
  });

  testWidgets('signing up leads to the filled-in login page', (tester) async {
    await prefs.clear();
    await prefs.setString('name', 'Old');
    final firebase = FakeFirebaseAuth();
    await open(tester, device(firebase: firebase));
    await tap(tester, _loc.habittSyncSignUp);
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(3));
    expect(find.text('Old'), findsOneWidget);
    await tester.enterText(fields.at(0), 'New');
    await tester.enterText(fields.at(1), 'a@b.c');
    await tester.enterText(fields.at(2), 'secret1');
    await tester.tap(find.byType(NewDefaultButton).first);
    await settle(tester);
    final dialog = find.text(_loc.habittSyncVerifyDesc('a@b.c'));
    expect(dialog, findsOneWidget);
    expect(prefs.getString('name'), 'New');
    await tap(tester, _loc.gotIt);
    expect(dialog, findsNothing);
    expect(find.text(_loc.habittSyncForgotPassword), findsOneWidget);
    expect(
      tester.widgetList<TextField>(fields).map((f) => f.controller!.text),
      ['a@b.c', 'secret1'],
    );

    // too early: the dialog again
    Future<void> logIn() async {
      await tester.tap(
        find.widgetWithText(NewDefaultButton, _loc.habittSyncLogIn),
      );
      await settle(tester);
    }

    await logIn();
    expect(dialog, findsOneWidget);
    await tap(tester, _loc.gotIt);

    firebase.accounts['a@b.c']!.$2.linkOpened = true;
    await logIn();
    // the page closed and the sheet goes on
    expect(find.byType(HabittAccountPage), findsNothing);
    expect(find.byType(RecoveryCodeCard), findsOneWidget);
  });

  testWidgets('an empty name keeps the old one', (tester) async {
    await prefs.clear();
    await prefs.setString('name', 'Old');
    await open(tester, device(firebase: FakeFirebaseAuth()));
    await tap(tester, _loc.habittSyncSignUp);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), ' ');
    await tester.enterText(fields.at(1), 'a@b.c');
    await tester.enterText(fields.at(2), 'secret1');
    await tester.tap(find.byType(NewDefaultButton).first);
    await settle(tester);
    expect(prefs.getString('name'), 'Old');
  });

  testWidgets('forgot password, then back to login', (tester) async {
    await prefs.clear();
    await open(tester, device(firebase: FakeFirebaseAuth()));
    await tester.enterText(find.byType(TextField).first, 'a@b.c');
    await tap(tester, _loc.habittSyncForgotPassword);
    expect(find.text('a@b.c'), findsOneWidget); // carried over
    await tap(tester, _loc.habittSyncContinue);
    expect(find.text(_loc.habittSyncResetSent), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text(_loc.habittSyncContinueWithGoogle), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(HabittAccountPage), findsNothing);
    expect(find.byType(HabittSyncSheet), findsNothing);
  });

  testWidgets('set-up stops until the Recovery Code is saved', (tester) async {
    await open(tester, device());
    // right away, with nothing else to choose
    expect(find.byType(RecoveryCodeCard), findsOneWidget);
    expect(find.text(_loc.deleteAccount), findsNothing);

    // the button is off until then
    await tester.tap(find.text(_loc.habittSyncContinue), warnIfMissed: false);
    await settle(tester);
    expect(find.byType(RecoveryCodeCard), findsOneWidget);
    expect(vault.vaults, isEmpty);

    await tap(tester, _loc.habittSyncSavedIt);
    await tap(tester, _loc.habittSyncContinue);
    expect(vault.vaults, contains('u'));
    // nothing left to do here
    expect(find.byType(HabittSyncSheet), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a new device links with the short code', (tester) async {
    final old = device();
    await settle(tester);
    await old.createVault(old.prepareVault());

    final sync = device();
    await open(tester, sync);
    expect(find.text(_loc.habittSyncUnlockTitle), findsOneWidget);
    // right away, without another tap
    expect(find.byType(QrImageView), findsOneWidget);
    await tap(tester, _loc.habittSyncUseCode);

    final code = pairing.sessions.values.single.code!;
    expect(
      find.text('${code.substring(0, 4)}-${code.substring(4)}'),
      findsOneWidget,
    );
    final sender = old.newSender();
    addTearDown(sender.dispose);
    await sender.joinCode(code);
    await settle(tester);
    expect(sender.step, SenderStep.comparing);
    final digits = sender.digits!;
    expect(
      find.text('${digits.substring(0, 3)} ${digits.substring(3)}'),
      findsOneWidget,
    );

    await tap(tester, _loc.habittSyncYes);
    expect(find.text(_loc.habittSyncConfirmOther), findsOneWidget);
    expect(sync.stage, HabittSyncStage.needsKey);
    await sender.approve();
    await settle(tester);
    expect(sync.stage, HabittSyncStage.ready);
    expect(find.byType(HabittSyncSheet), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a wrong Recovery Code says so', (tester) async {
    final old = device();
    await settle(tester);
    await old.createVault(old.prepareVault());
    await open(tester, device());
    await tap(tester, _loc.habittSyncUseRecoveryCode);
    await tester.enterText(find.byType(TextField), 'nonsense');
    await tap(tester, _loc.unlockAction);
    expect(find.text(_loc.habittSyncRecoveryInvalid), findsOneWidget);
    expect(find.byType(NewDefaultButton), findsWidgets);
  });

  // Text in some languages is much longer; an overflow fails the test.
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('the login page fits a small screen in $locale', (
      tester,
    ) async {
      await prefs.clear();
      await open(tester, device(firebase: FakeFirebaseAuth()), locale: locale);
      final loc = lookupAppLocalizations(locale);
      tester.view.physicalSize = const Size(320, 568);
      await settle(tester);
      await tap(tester, loc.habittSyncSignUp);
      expect(find.byType(TextField), findsNWidgets(3));
    });

    testWidgets('fits a small screen in $locale', (tester) async {
      final sync = device();
      await settle(tester);
      await sync.createVault(sync.prepareVault());
      await open(tester, sync, locale: locale);
      final loc = lookupAppLocalizations(locale);
      await tap(tester, loc.habittSyncRecoveryCode);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(RecoveryCodeCard), findsOneWidget);
    });
  }
}
