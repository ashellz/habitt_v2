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
import 'package:habitt/providers/profile_provider.dart';
import 'package:habitt/providers/support_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_engine.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_state.dart';
import 'package:habitt/services/habitt_sync/synced_data.dart';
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

  /// Habitt Sync is on.
  bool habittOn = false;
  KeepQuestion? question;
  KeepChoice? answer;
  DateTime? synced;
  int switched = 0;
  final removed = <String>[];

  @override
  bool get isHabittSyncActive => habittOn;

  @override
  KeepQuestion? get keepQuestion => question;

  @override
  DateTime? get lastSyncTime => synced;

  @override
  Future<void> answerKeepQuestion(KeepChoice choice) async {
    answer = choice;
    question = null;
    notifyListeners();
  }

  @override
  Future<void> switchToHabittSync() async {
    switched++;
    connected = false;
    habittOn = true;
    notifyListeners();
  }

  @override
  Stream<List<LinkedDevice>> watchLinkedDevices() =>
      habittOn
          ? Stream.value([
            LinkedDevice(
              id: '1',
              name: 'Pixel 9',
              platform: 'android',
              lastSeen: DateTime.now(),
              isThisDevice: true,
            ),
            LinkedDevice(
              id: '2',
              name: 'iPhone 17',
              platform: 'ios',
              lastSeen: DateTime.now().subtract(const Duration(minutes: 2)),
              isThisDevice: false,
            ),
          ])
          : const Stream.empty();

  @override
  Future<void> removeLinkedDevice(String id) async => removed.add(id);

  @override
  bool get isCloudConnected => connected;

  @override
  Future<bool> connectDrive() async {
    signIns++;
    connected = true;
    notifyListeners();
    return false;
  }

  @override
  Future<void> disconnectDrive() async {
    connected = false;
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

  tearDown(() => BillingService.plus.value = false);
  setUp(() async {
    BillingService.plus.value = true;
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

  testWidgets('both clouds on iPhone', (tester) async {
    await open(tester, device());
    expect(find.text('Google Drive'), findsOneWidget);
    expect(find.text('iCloud'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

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

  testWidgets('disconnecting Drive offers no account actions', (tester) async {
    final backup = _Backup(connected: true);
    final sync = device(uid: 'u');
    await open(tester, sync, backup: backup);
    expect(find.text(_loc.deleteAccount), findsNothing);
    await tap(tester, _loc.disconnectGoogleDrive);
    expect(find.textContaining(_loc.disconnectDriveDesc), findsOneWidget);
    expect(find.textContaining(_loc.staysLoggedIn), findsOneWidget);
    await tap(tester, _loc.disconnect);
    expect(backup.connected, isFalse);
    expect(sync.account, isNotNull);
    expect(find.byType(BackupSheet), findsNothing);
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
    await tap(tester, _loc.habittSyncSetUp);
    expect(find.byType(RecoveryCodeCard), findsOneWidget);
    await tap(tester, _loc.habittSyncSavedIt);
    await tap(tester, _loc.habittSyncContinue);

    // back on this screen, which now shows the linked state
    expect(find.byType(HabittSyncSheet), findsNothing);
    expect(find.byType(BackupSheet), findsOneWidget);
    expect(find.text(_loc.syncOverlayTitleSyncing), findsOneWidget);
    expect(find.text(_loc.habittSyncLinkAnother), findsOneWidget);
    expect(find.text(_loc.localBackups), findsOneWidget);

    // the account is the profile's business
    expect(find.text(_loc.deleteAccount), findsNothing);
    expect(find.text(_loc.logOut), findsNothing);
    await tap(tester, _loc.habittSyncDisconnect);
    expect(find.textContaining(_loc.staysLoggedIn), findsOneWidget);
    await tap(tester, _loc.disconnect);
    expect(sync.stage, HabittSyncStage.signedOut);
    expect(sync.account, isNotNull);
    expect(find.text(_loc.getStarted), findsOneWidget);
  });

  testWidgets('from Drive to Habitt Sync, after asking', (tester) async {
    final sync = device(uid: 'u');
    await settle(tester);
    await sync.createVault(sync.prepareVault());
    final backup = _Backup(connected: true);
    await open(tester, sync, backup: backup);
    expect(find.byType(HabittSyncLinkedOptions), findsNothing);

    await tap(tester, _loc.habittSyncTitle);
    expect(
      find.text(_loc.habittSyncSwitchFrom('Google Drive')),
      findsOneWidget,
    );
    await tap(tester, _loc.cancel);
    expect(backup.switched, 0);

    await tap(tester, _loc.habittSyncTitle);
    await tap(tester, _loc.habittSyncContinue);
    expect(backup.switched, 1);
    expect(find.byType(HabittSyncLinkedOptions), findsOneWidget);
  });

  testWidgets('Drive stays on when Habitt Sync is not finished', (
    tester,
  ) async {
    final backup = _Backup(connected: true);
    await open(tester, device(uid: 'u'), backup: backup);
    await tap(tester, _loc.habittSyncTitle);
    await tap(tester, _loc.habittSyncContinue);
    expect(find.byType(HabittSyncSheet), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(backup.switched, 0);
    expect(find.text(_loc.syncNow), findsOneWidget);
  });

  /// Linked, and syncing with [backup].
  Future<void> openLinked(
    WidgetTester tester,
    _Backup backup, {
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
  }) async {
    vault.vaults.clear();
    final sync = device(uid: 'u');
    await settle(tester);
    await sync.createVault(sync.prepareVault());
    backup
      ..habittOn = true
      ..synced ??= DateTime.now();
    await open(tester, sync, backup: backup, locale: locale, size: size);
  }

  testWidgets('the devices, and removing one', (tester) async {
    final backup = _Backup();
    await openLinked(tester, backup);
    expect(find.text(_loc.habittSyncUpToDate), findsOneWidget);
    expect(find.text('Pixel 9'), findsOneWidget);
    expect(find.text(_loc.habittSyncThisPhone), findsOneWidget);
    expect(find.text(_loc.timeAgoMinutes(2)), findsOneWidget);

    await tap(tester, 'Pixel 9');
    expect(find.text(_loc.habittSyncRemoveDesc), findsNothing);
    await tap(tester, 'iPhone 17');
    expect(find.text(_loc.habittSyncRemoveTitle('iPhone 17')), findsOneWidget);
    await tap(tester, _loc.habittSyncRemove);
    expect(backup.removed, ['2']);
  });

  testWidgets('without a connection it says when it last synced', (
    tester,
  ) async {
    final backup =
        _Backup()
          ..synced = DateTime.now().subtract(const Duration(minutes: 5))
          ..syncState = SyncState.error;
    await openLinked(tester, backup);
    expect(find.text(_loc.lastSynced(_loc.timeAgoMinutes(5))), findsOneWidget);
  });

  testWidgets('from Habitt Sync to Drive', (tester) async {
    final backup = _Backup();
    await openLinked(tester, backup);
    await tap(tester, _loc.habittSyncSwitch);
    expect(find.text(_loc.habittSyncSwitchDesc), findsOneWidget);
    await tap(tester, 'Google Drive');
    expect(backup.signIns, 1);
    expect(find.text(_loc.habittSyncSwitchDesc), findsNothing);
  });

  testWidgets('the card asks which data to keep', (tester) async {
    final now = DateTime.now();
    final backup =
        _Backup()
          ..question = KeepQuestion(
            synced: DataSummary(
              habitCount: 12,
              lastChange: now.subtract(const Duration(minutes: 5)),
            ),
            thisDevice: const DataSummary(habitCount: 1),
          );
    await openLinked(tester, backup);
    await tap(tester, _loc.habittSyncChooseData);
    expect(find.text('12 habits, changed 5 min ago'), findsOneWidget);
    expect(find.text('1 habit'), findsOneWidget);

    // choosing alone does nothing
    await tap(tester, _loc.habittSyncKeepBoth);
    await tap(tester, '1 habit');
    expect(backup.answer, isNull);
    await tap(tester, _loc.habittSyncContinue);
    expect(backup.answer, KeepChoice.thisDevice);
    expect(find.text(_loc.habittSyncKeepTitle), findsNothing);
  });

  testWidgets('both is preselected, closing answers nothing', (tester) async {
    const same = DataSummary(habitCount: 2);
    const question = KeepQuestion(synced: same, thisDevice: same);
    final backup = _Backup()..question = question;
    await openLinked(tester, backup);
    await tap(tester, _loc.habittSyncChooseData);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(backup.answer, isNull);
    await tap(tester, _loc.habittSyncChooseData);
    await tap(tester, _loc.habittSyncContinue);
    expect(backup.answer, KeepChoice.both);
  });

  // Text in some languages is much longer; an overflow fails the test.
  for (final locale in AppLocalizations.supportedLocales) {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      testWidgets('fits a small screen in $locale on ${platform.name}', (
        tester,
      ) async {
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

        await tester.pumpWidget(const SizedBox());
        const some = DataSummary(habitCount: 22);
        final backup =
            _Backup()
              ..question = const KeepQuestion(synced: some, thisDevice: some);
        await openLinked(tester, backup, locale: locale, size: small);
        await tap(tester, loc.habittSyncSwitch);
        await tester.binding.handlePopRoute();
        await settle(tester);
        await tap(tester, loc.habittSyncChooseData);
        expect(find.text(loc.habittSyncKeepTitle), findsOneWidget);
      }, variant: TargetPlatformVariant.only(platform));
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
