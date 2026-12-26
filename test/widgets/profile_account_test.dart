import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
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
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:habitt/util/status_overlay_popup.dart';
import 'package:habitt/widgets/backup/connect_cloud.dart';
import 'package:habitt/widgets/default/new_circle_button.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/dialogs/restore_choice_dialog.dart';
import 'package:habitt/widgets/habits_page/greeting.dart';
import 'package:habitt/widgets/habitt_sync/bloom_route.dart';
import 'package:habitt/widgets/profile/edit_profile_sheet.dart';
import 'package:habitt/widgets/profile/profile_top_part.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_firebase_auth.dart';
import '../fixtures/habitt_sync_fakes.dart';

final _loc = AppLocalizationsEn();

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _Backup extends BackupProvider {
  _Backup(FakeFirebaseAuth firebase) : super(auth: firebase);

  bool drive = false;
  bool iCloud = false;
  bool pending = false;
  int iCloudOff = 0;
  Future<bool> Function()? onConnect;

  @override
  bool get isDriveConnected => drive;

  @override
  bool get isICloudConnected => iCloud;

  @override
  bool get isCloudConnected => drive || iCloud;

  @override
  bool get pendingRestoreDecision => pending;

  @override
  Future<bool> connectDrive() => onConnect!();

  @override
  Future<void> disconnectDrive() async => drive = false;

  @override
  Future<void> deactivateICloud() async {
    iCloudOff++;
    iCloud = false;
  }
}

/// Records what gets saved; no files.
class _Profile extends ProfileProvider {
  _Profile(super.prefs) : super(folder: () => throw StateError('no files'));

  bool withPhoto = false;
  final saves = <(String?, Uint8List?, bool)>[];

  @override
  bool get hasPhoto => withPhoto;

  @override
  ImageProvider? get photo => withPhoto ? MemoryImage(_png) : null;

  @override
  Future<void> save({
    String? name,
    Uint8List? photo,
    bool removePhoto = false,
  }) async {
    saves.add((name, photo, removePhoto));
  }
}

class _Picker extends ImagePickerPlatform {
  _Picker(this.bytes);

  final Uint8List bytes;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => XFile.fromData(bytes);
}

void main() {
  late SharedPreferences prefs;
  late FakeFirebaseAuth firebase;
  late _Backup backup;
  late _Profile profile;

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
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    firebase = FakeFirebaseAuth();
    backup = _Backup(firebase);
    profile = _Profile(prefs);
  });

  void logIn({String? name, List<String> providers = const ['google.com']}) =>
      firebase.session(
        FakeUser(
          'u',
          email: 'ana@example.com',
          displayName: name,
          providers: providers,
        ),
      );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    Widget? child,
    bool accounts = true,
    Locale locale = const Locale('en'),
  }) async {
    tester.view
      ..physicalSize = const Size(360, 780)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await profile.load();
    HabittSyncProvider? sync;
    if (accounts) {
      sync = HabittSyncProvider(
        prefs: prefs,
        auth: HabittAuthService(auth: firebase, functions: FakeFunctions()),
        keys: HabittKeyManager(
          storage: FakeKeyStorage(),
          vault: FakeVaultStore(),
        ),
        pairing: FakePairingStore(),
      );
      addTearDown(sync.dispose);
    }
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ColorProvider(prefs)),
          ChangeNotifierProvider<HabittSyncProvider?>.value(value: sync),
          if (sync != null)
            ChangeNotifierProvider<HabittSyncProvider>.value(value: sync),
          ChangeNotifierProvider<BackupProvider>.value(value: backup),
          ChangeNotifierProvider<ProfileProvider>.value(value: profile),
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
          home: Scaffold(body: child ?? const _Page()),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await settle(tester);
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byType(NewCircleButton).first);
    await settle(tester);
    expect(find.byType(EditProfileSheet), findsOneWidget);
  }

  Finder button(String label) => find.widgetWithText(NewDefaultButton, label);

  group('header', () {
    testWidgets('logged in', (tester) async {
      logIn(name: 'Ana Account');
      await open(tester);
      expect(find.text('Ana Account'), findsOneWidget);
      expect(find.text('A'), findsOneWidget);
      expect(find.text('ana@example.com'), findsOneWidget);
      expect(find.text(_loc.createAccount), findsNothing);
      expect(find.text(_loc.habittSyncHaveAccount), findsNothing);
    });

    testWidgets('logged out', (tester) async {
      await open(tester);
      expect(find.text(_loc.guest), findsOneWidget);
      expect(find.text(_loc.createAccount), findsOneWidget);
      expect(find.text(_loc.habittSyncHaveAccount), findsOneWidget);
      expect(find.text(_loc.habittSyncLogIn), findsOneWidget);
    });

    testWidgets('where there are no accounts to create', (tester) async {
      await open(tester, accounts: false);
      expect(find.text(_loc.createAccount), findsNothing);
      expect(find.text(_loc.habittSyncLogIn), findsNothing);
      // connecting Drive still logs in there
      await tester.pumpWidget(const SizedBox());
      logIn();
      await open(tester, accounts: false);
      expect(find.text('ana@example.com'), findsOneWidget);
    });

    testWidgets('an empty stored name and an emoji name', (tester) async {
      await prefs.setString('name', '  ');
      await open(tester, child: const Column(children: [_Page(), Greeting()]));
      expect(find.text(_loc.guest), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await prefs.setString('name', '👩‍🚀 Ana');
      await open(tester);
      expect(find.text('👩‍🚀'), findsOneWidget);
    });

    for (final signUp in [true, false]) {
      testWidgets(
        'opens the ${signUp ? 'sign-up' : 'log-in'} step with the bloom',
        (tester) async {
          await open(tester);
          await tap(tester, signUp ? _loc.createAccount : _loc.habittSyncLogIn);
          final page = find.byType(HabittAccountPage);
          expect(page, findsOneWidget);
          expect(ModalRoute.of(tester.element(page)), isA<BloomRoute>());
          // only signing up asks for a name
          expect(find.byType(TextField), findsNWidgets(signUp ? 3 : 2));
        },
      );
    }
  });

  for (final iCloud in [false, true]) {
    testWidgets(
      'signing up ${iCloud ? 'with iCloud on keeps the name off' : 'stores the name with'} the account',
      (tester) async {
        backup.iCloud = iCloud;
        await open(tester);
        await tap(tester, _loc.createAccount);
        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'Ana');
        await tester.enterText(fields.at(1), 'a@b.c');
        await tester.enterText(fields.at(2), 'secret1');
        final submit = find.byType(NewDefaultButton).first;
        await tester.ensureVisible(submit);
        await settle(tester);
        await tester.tap(submit);
        await settle(tester);
        expect(
          firebase.accounts['a@b.c']!.$2.displayName,
          iCloud ? null : 'Ana',
        );
        expect(profile.saves.single.$1, 'Ana');
      },
    );
  }

  group('sheet', () {
    testWidgets('without an account there is nothing to log out of', (
      tester,
    ) async {
      await open(tester);
      await openSheet(tester);
      expect(find.text(_loc.logOut), findsNothing);
      expect(find.text(_loc.deleteAccount), findsNothing);
      expect(find.text(_loc.email), findsNothing);
    });

    testWidgets('only the name', (tester) async {
      profile.withPhoto = true;
      await prefs.setString('name', 'Ana');
      await open(tester);
      await openSheet(tester);
      await tester.enterText(find.byType(TextField), ' Ana B. ');
      await settle(tester);
      await tap(tester, _loc.save);
      expect(profile.saves, [('Ana B.', null, false)]);
      expect(find.byType(EditProfileSheet), findsNothing);
    });

    testWidgets('an empty name, or one typed back, saves nothing', (
      tester,
    ) async {
      await prefs.setString('name', 'Ana');
      await open(tester);
      await openSheet(tester);
      for (final name in ['', '   ', 'Ana']) {
        await tester.enterText(find.byType(TextField), name);
        await settle(tester);
        await tester.tap(button(_loc.save), warnIfMissed: false);
        await settle(tester);
        expect(find.byType(EditProfileSheet), findsOneWidget);
      }
      expect(profile.saves, isEmpty);
    });

    testWidgets('only the removed photo', (tester) async {
      profile.withPhoto = true;
      await prefs.setString('name', 'Ana');
      await open(tester);
      await openSheet(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(EditProfileSheet),
          matching: find.byType(NewCircleButton),
        ),
      );
      await settle(tester);
      await tap(tester, _loc.save);
      expect(profile.saves, [(null, null, true)]);
    });

    testWidgets('only a new photo, and one that is broken', (tester) async {
      await prefs.setString('name', 'Ana');
      await open(tester);
      await openSheet(tester);
      final upload = find.ancestor(
        of: find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == 'DottedBorder',
        ),
        matching: find.byType(GestureDetector),
      );
      Future<void> pick(Uint8List bytes) async {
        ImagePickerPlatform.instance = _Picker(bytes);
        await tester.runAsync(() async {
          await tester.tap(upload.first);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
      }

      await pick(Uint8List.fromList([1, 2, 3]));
      expect(find.text(_loc.photoUnreadable), findsOneWidget);
      await pick(_png);
      expect(find.text(_loc.photoUnreadable), findsNothing);
      await tap(tester, _loc.save);
      expect(profile.saves.single.$1, isNull);
      expect(profile.saves.single.$2, _png);
    });
  });

  group('account', () {
    testWidgets('a free account logs out without a paywall', (tester) async {
      logIn();
      backup.drive = true;
      await open(tester);
      await openSheet(tester);
      expect(find.text('ana@example.com'), findsNWidgets(2));
      await tap(tester, _loc.logOut);
      expect(find.byType(PaywallPage), findsNothing);
      // names what stops, and nothing else
      expect(find.textContaining(_loc.logOutStopsDrive), findsOneWidget);
      expect(find.textContaining(_loc.logOutStopsHabittSync), findsNothing);
      await tap(tester, _loc.logOut);
      expect(firebase.currentUser, isNull);
      expect(backup.drive, isFalse);
      expect(find.byType(EditProfileSheet), findsNothing);
      expect(find.text(_loc.createAccount), findsOneWidget);
      expect(find.text(_loc.iCloudStillOnTitle), findsNothing);
    });

    testWidgets('cancelling keeps everything', (tester) async {
      logIn();
      await open(tester);
      await openSheet(tester);
      await tap(tester, _loc.logOut);
      await tap(tester, _loc.cancel);
      expect(firebase.currentUser, isNotNull);
      expect(find.byType(EditProfileSheet), findsOneWidget);
    });

    for (final (answer, off) in [('off', 1), ('on', 0), ('closed', 0)]) {
      testWidgets('iCloud question after logging out: $answer', (tester) async {
        logIn();
        backup.iCloud = true;
        await open(tester);
        await openSheet(tester);
        await tap(tester, _loc.logOut);
        await tap(tester, _loc.logOut);
        expect(find.text(_loc.iCloudStillOnDesc), findsOneWidget);
        switch (answer) {
          case 'off':
            await tap(tester, _loc.turnOff);
          case 'on':
            await tap(tester, _loc.keepOn);
          default:
            await tester.binding.handlePopRoute();
            await settle(tester);
        }
        expect(find.text(_loc.iCloudStillOnDesc), findsNothing);
        expect(backup.iCloudOff, off);
      });
    }

    testWidgets('deleting the account, then the iCloud question', (
      tester,
    ) async {
      logIn(providers: ['apple.com']);
      backup.iCloud = true;
      await open(tester);
      await openSheet(tester);
      await tap(tester, _loc.deleteAccount);
      await tap(tester, _loc.delete);
      expect(firebase.currentUser, isNull);
      expect(find.text(_loc.accountDeletedSuccessfully), findsOneWidget);
      expect(find.text(_loc.iCloudStillOnTitle), findsOneWidget);
      await tap(tester, _loc.keepOn);
      await tester.pump(const Duration(seconds: 5));
    });
  });

  group('after connecting Drive', () {
    Future<Completer<bool>> connect(WidgetTester tester) async {
      final connected = Completer<bool>();
      backup.onConnect = () => connected.future;
      await open(
        tester,
        child: Builder(
          builder:
              (context) => TextButton(
                onPressed:
                    () => showModalBottomSheet<void>(
                      context: context,
                      builder:
                          (sheet) => TextButton(
                            onPressed:
                                () => connectCloud(
                                  sheet,
                                  CloudOption.googleDrive,
                                  onConnecting: (_) {},
                                ),
                            child: const Text('connect'),
                          ),
                    ),
                child: const Text('sheet'),
              ),
        ),
      );
      await tap(tester, 'sheet');
      await tap(tester, 'connect');
      return connected;
    }

    final notice = find.text(_loc.nowLoggedInDesc('ana@example.com'));

    testWidgets('says so, also when the sheet was closed', (tester) async {
      final connected = await connect(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('connect'), findsNothing);
      logIn();
      connected.complete(true);
      await settle(tester);
      expect(notice, findsOneWidget);
      await tap(tester, _loc.gotIt);
      expect(notice, findsNothing);
    });

    testWidgets('after the restore choice', (tester) async {
      backup.pending = true;
      final connected = await connect(tester);
      logIn();
      connected.complete(true);
      await settle(tester);
      expect(find.byType(RestoreChoiceDialog), findsOneWidget);
      expect(notice, findsNothing);
      Navigator.of(tester.element(find.byType(RestoreChoiceDialog))).pop();
      await settle(tester);
      expect(notice, findsOneWidget);
    });

    testWidgets('not when already logged in', (tester) async {
      logIn();
      final connected = await connect(tester);
      connected.complete(false);
      await settle(tester);
      expect(find.text(_loc.nowLoggedInTitle), findsNothing);
    });
  });

  // An ellipsis on a button, or an overflow anywhere, fails.
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('buttons fit in $locale', (tester) async {
      final loc = lookupAppLocalizations(locale);
      void expectFits(String label) {
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(of: button(label), matching: find.text(label)).last,
        );
        expect(text.didExceedMaxLines, isFalse, reason: label);
        expect(
          text.getMaxIntrinsicWidth(double.infinity),
          lessThanOrEqualTo(text.size.width + 0.5),
          reason: label,
        );
      }

      await open(tester, locale: locale);
      expectFits(loc.createAccount);
      await tester.pumpWidget(const SizedBox());
      logIn();
      backup.iCloud = true;
      await open(tester, locale: locale);
      await openSheet(tester);
      await tap(tester, loc.logOut);
      expectFits(loc.logOut);
      await tap(tester, loc.logOut);
      expectFits(loc.turnOff);
      expectFits(loc.keepOn);
      await tap(tester, loc.keepOn);
    });
  }
}

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> with TickerProviderStateMixin {
  late final _overlay = StatusOverlayPopupController(vsync: this);

  @override
  void dispose() {
    _overlay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ProfileTopPart(cp: context.watch(), statusOverlay: _overlay);
}
