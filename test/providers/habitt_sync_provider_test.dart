import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/google_sign_in_setup.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:habitt/services/habitt_sync/vault_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_firebase_auth.dart';
import '../fixtures/habitt_sync_fakes.dart';

/// One phone: its own keychain and Firebase session, the same server.
class _Device {
  _Device(this.vault, this.prefs, {FakeUser? user, FakeKeyStorage? storage})
    : firebase = FakeFirebaseAuth(user),
      storage = storage ?? FakeKeyStorage();

  final FakeVaultStore vault;
  final SharedPreferences prefs;
  final FakeFirebaseAuth firebase;
  final FakeKeyStorage storage;
  final functions = FakeFunctions();

  late HabittSyncProvider sync = start();

  HabittSyncProvider start() => HabittSyncProvider(
    prefs: prefs,
    auth: HabittAuthService(auth: firebase, functions: functions),
    keys: HabittKeyManager(storage: storage, vault: vault),
    pairing: FakePairingStore(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeVaultStore vault;

  setUp(() => vault = FakeVaultStore());

  Future<_Device> device({
    bool signedIn = true,
    bool drive = false,
    FakeKeyStorage? storage,
    FakeUser? user,
  }) async {
    SharedPreferences.setMockInitialValues({
      if (drive) kDriveAccountEmailPref: 'a@b.c',
      if (signedIn) HabittSyncProvider.uidPref: 'u',
    });
    final device = _Device(
      vault,
      await SharedPreferences.getInstance(),
      storage: storage,
      user: user ?? FakeUser('u', email: 'a@b.c'),
    );
    device.sync;
    await pumpEventQueue();
    return device;
  }

  Future<_Device> linkedDevice({bool drive = false}) async {
    final d = await device(drive: drive);
    await d.sync.createVault(d.sync.prepareVault());
    expect(d.sync.stage, HabittSyncStage.ready);
    return d;
  }

  test('a Drive account alone does not turn Habitt Sync on', () async {
    final d = await device(signedIn: false, drive: true);
    expect(d.sync.stage, HabittSyncStage.signedOut);
    expect(d.sync.account, isNotNull);
    expect(vault.calls, 0);
    await d.sync.turnOn();
    expect(d.sync.stage, HabittSyncStage.noVault);
  });

  test('an unconfirmed email account counts as signed out', () async {
    final user = FakeUser(
      'u',
      email: 'a@b.c',
      providers: ['password'],
      emailVerified: false,
    );
    final d = await device(user: user);
    expect(d.sync.stage, HabittSyncStage.signedOut);
    expect(d.sync.account, isNull); // no "Continue as"
    expect(vault.calls, 0);
  });

  test('offline is never taken for "no vault"', () async {
    vault.offline = true;
    final d = await device();
    expect(d.sync.stage, HabittSyncStage.error);
    vault.offline = false;
    await d.sync.refresh();
    expect(d.sync.stage, HabittSyncStage.noVault);
  });

  test('a linked device works offline after a restart', () async {
    final d = await linkedDevice();
    vault.offline = true;
    final restarted = d.start();
    await pumpEventQueue();
    expect(restarted.stage, HabittSyncStage.ready);
  });

  test('two devices set up at once: the second has to link', () async {
    final second = await device();
    final bundle = second.sync.prepareVault();
    await linkedDevice();
    final before = vault.vaults['u'];
    await expectLater(
      second.sync.createVault(bundle),
      throwsA(isA<VaultExistsException>()),
    );
    expect(vault.vaults['u'], same(before));
    expect(second.sync.stage, HabittSyncStage.needsKey);
  });

  test('a lost answer during set-up can be retried', () async {
    final d = await device();
    final bundle = d.sync.prepareVault();
    vault.loseAnswer = true;
    await expectLater(d.sync.createVault(bundle), throwsA(anything));
    await d.sync.createVault(bundle);
    expect(d.sync.stage, HabittSyncStage.ready);
  });

  test('the Recovery Code unlocks a new device', () async {
    final first = await linkedDevice();
    final code = (await first.sync.currentRecoveryCode())!.formatted;
    final second = await device();
    expect(second.sync.stage, HabittSyncStage.needsKey);
    await second.sync.useRecoveryCode(code);
    expect(second.sync.stage, HabittSyncStage.ready);
  });

  test('starting over elsewhere asks this device to link again', () async {
    final first = await linkedDevice();
    final second = await device();
    await second.sync.resetVault(await second.sync.prepareReset());
    await first.sync.refresh();
    expect(first.sync.stage, HabittSyncStage.needsKey);
    expect(first.sync.keysReplaced, isTrue);
  });

  test('disconnecting stays logged in and keeps the vault', () async {
    final d = await linkedDevice();
    await d.sync.disconnect();
    expect(d.sync.stage, HabittSyncStage.signedOut);
    expect(d.sync.account, isNotNull);
    expect(d.storage.local, isEmpty);
    expect(vault.vaults, contains('u'));
  });

  test('switching away stays logged in and keeps the keys', () async {
    final d = await linkedDevice();
    await d.sync.switchAway();
    expect(d.sync.stage, HabittSyncStage.signedOut);
    expect(d.sync.account, isNotNull);
    await d.sync.turnOn();
    expect(d.sync.stage, HabittSyncStage.ready);
  });

  test('logging in turns nothing on, even with the keys here', () async {
    final d = await linkedDevice();
    await d.sync.switchAway();
    await d.sync.auth.signOut();
    expect(d.sync.account, isNull);
    await d.sync.logIn((_) async => d.firebase.session(FakeUser('u')));
    await pumpEventQueue();
    expect(d.sync.account, isNotNull);
    expect(d.sync.stage, HabittSyncStage.signedOut);
  });

  test('another account signing in for Drive turns it off here', () async {
    final d = await linkedDevice();
    d.firebase.session(FakeUser('someone-else'));
    await pumpEventQueue();
    expect(d.sync.stage, HabittSyncStage.signedOut);
  });

  test('deleting the account removes the keys and logs out', () async {
    final d = await linkedDevice();
    (d.firebase.currentUser! as FakeUser).providers
      ..clear()
      ..add('apple.com');
    await d.sync.deleteAccount();
    expect(d.functions.calls, hasLength(1));
    expect(d.storage.local, isEmpty);
    expect(d.sync.stage, HabittSyncStage.signedOut);
  });
}
