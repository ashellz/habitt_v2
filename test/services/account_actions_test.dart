import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/account_actions.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_firebase_auth.dart';
import '../fixtures/habitt_sync_fakes.dart';

class _Backup extends BackupProvider {
  bool drive = false;
  bool iCloud = false;
  bool habittOn = false;
  bool fails = false;
  int disconnects = 0;

  @override
  bool get isDriveConnected => drive;

  @override
  bool get isICloudConnected => iCloud;

  @override
  bool get isCloudConnected => drive || iCloud;

  @override
  bool get isHabittSyncActive => habittOn;

  @override
  Future<void> get initializationDone async {}

  @override
  Future<void> disconnectDrive() async {
    disconnects++;
    if (fails) throw StateError('no connection');
    drive = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseAuth firebase;
  late FakeFunctions functions;
  late FakeKeyStorage storage;
  late FakeVaultStore vault;
  late HabittSyncProvider sync;
  late _Backup backup;

  setUp(() async {
    SharedPreferences.setMockInitialValues({HabittSyncProvider.uidPref: 'u'});
    firebase = FakeFirebaseAuth(
      FakeUser('u', email: 'a@b.c', providers: ['apple.com']),
    );
    functions = FakeFunctions();
    storage = FakeKeyStorage();
    vault = FakeVaultStore();
    sync = HabittSyncProvider(
      prefs: await SharedPreferences.getInstance(),
      auth: HabittAuthService(auth: firebase, functions: functions),
      keys: HabittKeyManager(storage: storage, vault: vault),
      pairing: FakePairingStore(),
    );
    addTearDown(sync.dispose);
    backup = _Backup();
    await pumpEventQueue();
    await sync.createVault(sync.prepareVault());
    expect(sync.stage, HabittSyncStage.ready);
  });

  group('logging out', () {
    test('ends Habitt Sync, Drive and the session', () async {
      backup.drive = true;
      await logOut(sync: sync, backup: backup);
      expect(sync.stage, HabittSyncStage.signedOut);
      expect(storage.local, isEmpty);
      expect(backup.drive, isFalse);
      expect(sync.account, isNull);
      expect(vault.vaults, contains('u')); // the synced data stays
    });

    test('works offline and with a failing step', () async {
      vault.offline = true;
      backup.fails = true;
      await logOut(sync: sync, backup: backup);
      expect(backup.disconnects, 1);
      expect(sync.account, isNull);
      expect(sync.stage, HabittSyncStage.signedOut);
    });

    test('leaves iCloud on', () async {
      backup.iCloud = true;
      await logOut(sync: sync, backup: backup);
      expect(backup.isICloudConnected, isTrue);
    });
  });

  group('deleting', () {
    test('disconnects Drive once the account is gone', () async {
      await deleteAccount(sync: sync, backup: backup);
      expect(functions.calls, hasLength(1));
      expect(backup.disconnects, 1);
      expect(sync.account, isNull);
    });

    test('changes nothing when it fails', () async {
      functions.error = StateError('server');
      await expectLater(
        deleteAccount(sync: sync, backup: backup),
        throwsA(isA<HabittAuthException>()),
      );
      expect(backup.disconnects, 0);
      expect(sync.account, isNotNull);
      expect(sync.stage, HabittSyncStage.ready);
    });
  });

  test('an account deleted elsewhere is logged out here', () async {
    await logOutIfDeletedElsewhere(sync: sync, backup: backup);
    expect(sync.account, isNotNull);
    (firebase.currentUser! as FakeUser).deleted = true;
    await logOutIfDeletedElsewhere(sync: sync, backup: backup);
    expect(sync.account, isNull);
    expect(backup.disconnects, 1);
  });

  group('the name goes to the account', () {
    test('without sync', () async {
      await nameAccount('Ana', sync: sync, backup: backup);
      expect(firebase.currentUser!.displayName, 'Ana');
    });

    test('but not with any sync option on, or logged out', () async {
      final user = firebase.currentUser!;
      backup.habittOn = true;
      await nameAccount('Ana', sync: sync, backup: backup);
      backup
        ..habittOn = false
        ..iCloud = true;
      await nameAccount('Ana', sync: sync, backup: backup);
      backup.iCloud = false;
      await firebase.signOut();
      await nameAccount('Ana', sync: sync, backup: backup);
      expect(user.displayName, isNull);
    });
  });
}
