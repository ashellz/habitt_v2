import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/l10n/app_localizations_en.dart';
import 'package:habitt/pages/other_pages/habitt_account_page.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/providers/support_provider.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:habitt/util/status_overlay_popup.dart';
import 'package:habitt/widgets/backup/sync_options_section.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_hero.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_linked.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_sheet.dart';
import 'package:habitt/widgets/habitt_sync/recovery_code_sheet.dart';
import 'package:habitt/widgets/sheets/backup_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_firebase_auth.dart';
import '../fixtures/habitt_sync_fakes.dart';

final _loc = AppLocalizationsEn();

class _Backup extends BackupProvider {
  _Backup({this.connected = false});

  bool connected;
  int signIns = 0;

  @override
  bool get isLoggedIn => connected;

  @override
  Future<void> signIn(BuildContext context) async {
    signIns++;
    connected = true;
    notifyListeners();
  }
}

/// Never asks for support.
class _Support extends ChangeNotifier implements SupportProvider {
  @override
  bool get asksHidden => true;

  @override
  bool get sheetDue => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeVaultStore vault;
  late SharedPreferences prefs;

  // the test font is much wider than the app's
  setUpAll(() async {
    final font = FontLoader('Satoshi');
    for (final weight in ['Regular', 'Medium']) {
      font.addFont(
        File(
          'assets/new-fonts/Satoshi-$weight.otf',
        ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
      );
    }
    await font.load();
  });

  setUp(() async {
    vault = FakeVaultStore();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  /// [uid] null: nobody signed in.
  HabittSyncProvider device({String? uid}) {
    if (uid != null) prefs.setString(HabittSyncProvider.uidPref, uid);
    final sync = HabittSyncProvider(
      prefs: prefs,
      auth: HabittAuthService(
        auth: FakeFirebaseAuth(
          uid == null ? null : FakeUser(uid, email: 'ana@example.com'),
        ),
        functions: FakeFunctions(),
      ),
      keys: HabittKeyManager(storage: FakeKeyStorage(), vault: vault),
      pairing: FakePairingStore(),
    );
    addTearDown(sync.dispose);
    return sync;
  }

  /// Not pumpAndSettle: loading spinners never settle.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(
    WidgetTester tester,
    HabittSyncProvider sync, {
    BackupProvider? backup,
    bool habittSync = true,
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ColorProvider(prefs)),
          ChangeNotifierProvider.value(value: sync),
          ChangeNotifierProvider<BackupProvider>.value(
            value: backup ?? _Backup(),
          ),
          ChangeNotifierProvider<SupportProvider>(create: (_) => _Support()),
        ],
        child: MaterialApp(
          theme: ThemeData(fontFamily: 'Satoshi'),
          locale: locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: _Host(habittSync: habittSync),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await settle(tester);
  }

  testWidgets('without Habitt Sync the screen stays as it was', (tester) async {
    await open(tester, device(), habittSync: false);
    expect(find.text(_loc.keepHabitsSafe), findsOneWidget);
    expect(find.text(_loc.connectGoogleDrive), findsOneWidget);
    expect(find.text(_loc.habittSyncTitle), findsNothing);
  });

  testWidgets('iCloud is offered on iPhones only', (tester) async {
    await open(tester, device());
    expect(find.text('Google Drive'), findsOneWidget);
    expect(find.text('iCloud'), findsNothing);
  });

  testWidgets(
    'both clouds on iPhone',
    (tester) async {
      await open(tester, device());
      expect(find.text('Google Drive'), findsOneWidget);
      expect(find.text('iCloud'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('connecting Drive shows its own section', (tester) async {
    final backup = _Backup();
    await open(tester, device(), backup: backup);
    await tap(tester, 'Google Drive');
    expect(backup.signIns, 1);
    expect(find.byType(SyncOptionsSection), findsNothing);
    expect(find.text(_loc.syncNow), findsOneWidget);
    // and Habitt Sync stays within reach
    expect(find.byType(HabittSyncStatusCard), findsOneWidget);
  });

  testWidgets('Get started opens the login page', (tester) async {
    await open(tester, device());
    expect(find.text(_loc.habittSyncAccountNeeded), findsOneWidget);
    await tap(tester, _loc.getStarted);
    expect(find.byType(HabittAccountPage), findsOneWidget);
  });

  testWidgets('from setting up to linked, and out again', (tester) async {
    final sync = device(uid: 'u');
    await open(tester, sync);
    expect(find.text('ana@example.com'), findsOneWidget);
    await tap(tester, _loc.habittSyncSetUp); // the card
    await tap(tester, _loc.habittSyncSetUp); // the sheet
    expect(find.byType(RecoveryCodeCard), findsOneWidget);
    await tap(tester, _loc.habittSyncSavedIt);
    await tap(tester, _loc.habittSyncContinue);

    // back on this screen, which now shows the linked state
    expect(find.byType(HabittSyncSheet), findsNothing);
    expect(find.byType(BackupSheet), findsOneWidget);
    expect(find.text(_loc.habittSyncThisDeviceLinked), findsOneWidget);
    expect(find.text(_loc.habittSyncLinkAnother), findsOneWidget);
    expect(find.text(_loc.localBackups), findsOneWidget);

    await tap(tester, _loc.habittSyncAccount);
    expect(find.byType(HabittSyncAccountSheet), findsOneWidget);
    await tap(tester, _loc.habittSyncDisconnect);
    await tap(tester, _loc.confirm);
    expect(find.byType(HabittSyncAccountSheet), findsNothing);
    expect(sync.stage, HabittSyncStage.signedOut);
    expect(find.text(_loc.getStarted), findsOneWidget);
  });

  testWidgets('with Drive connected, the card opens Habitt Sync', (
    tester,
  ) async {
    final sync = device(uid: 'u');
    await settle(tester);
    await sync.createVault(sync.prepareVault());
    await open(tester, sync, backup: _Backup(connected: true));
    expect(find.byType(HabittSyncLinkedOptions), findsNothing);
    await tap(tester, _loc.habittSyncTitle);
    expect(find.byType(HabittSyncLinkedOptions), findsOneWidget);
  });

  // Text in some languages is much longer; an overflow fails the test.
  for (final locale in AppLocalizations.supportedLocales) {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      testWidgets(
        'fits a small screen in $locale on ${platform.name}',
        (tester) async {
          const small = Size(320, 568);
          final loc = lookupAppLocalizations(locale);
          await open(tester, device(), locale: locale, size: small);
          expect(find.text(loc.habittSyncTagline), findsOneWidget);

          await tester.pumpWidget(const SizedBox());
          final sync = device(uid: 'u');
          await settle(tester);
          await sync.createVault(sync.prepareVault());
          await open(tester, sync, locale: locale, size: small);
          expect(find.text(loc.habittSyncLinkAnother), findsOneWidget);
        },
        variant: TargetPlatformVariant.only(platform),
      );
    }
  }
}

class _Host extends StatefulWidget {
  const _Host({required this.habittSync});

  final bool habittSync;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with TickerProviderStateMixin {
  late final _overlay = StatusOverlayPopupController(vsync: this);

  @override
  void dispose() {
    _overlay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TextButton(
        onPressed: () {
          final cp = context.read<ColorProvider>();
          showModalBottomSheet<void>(
            context: context,
            backgroundColor: cp.isDark ? cp.habitBg : cp.bg,
            isScrollControlled: true,
            builder:
                (_) => BackupSheet(
                  statusOverlay: _overlay,
                  habittSync: widget.habittSync,
                ),
          );
        },
        child: const Text('open'),
      ),
    );
  }
}
