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
    expect(d.sync.existingAccount, isNotNull);
    expect(vault.calls, 0);
    await d.sync.continueWithExistingAccount();
    expect(d.sync.stage, HabittSyncStage.noVault);
  });

  test('an unconfirmed email account has to confirm first', () async {
    final user = FakeUser(
      'u',
      email: 'a@b.c',
      providers: ['password'],
      emailVerified: false,
    );
    final d = await device(user: user);
    expect(d.sync.stage, HabittSyncStage.verifyEmail);
    expect(vault.calls, 0);
    user.linkOpened = true;
    await d.sync.checkEmailVerified();
    expect(d.sync.stage, HabittSyncStage.noVault);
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

  test('the PIN is asked for after a restart, without the server', () async {
    final d = await linkedDevice();
    final calls = vault.calls;
    await d.sync.setPin('1234');
    expect(vault.calls, calls);

    final restarted = d.start();
    await pumpEventQueue();
    expect(restarted.stage, HabittSyncStage.locked);
    expect(await restarted.unlockWithPin('0000'), isFalse);
    expect(await restarted.unlockWithPin('1234'), isTrue);
    expect(restarted.stage, HabittSyncStage.ready);
  });

  test('disconnecting keeps the Drive session and the vault', () async {
    final d = await linkedDevice(drive: true);
    await d.sync.disconnect();
    expect(d.sync.stage, HabittSyncStage.signedOut);
    expect(d.firebase.currentUser, isNotNull);
    expect(d.storage.local, isEmpty);
    expect(vault.vaults, contains('u'));
  });

  test('another account signing in for Drive turns it off here', () async {
    final d = await linkedDevice();
    d.firebase.session(FakeUser('someone-else'));
    await pumpEventQueue();
    expect(d.sync.stage, HabittSyncStage.signedOut);
  });

  group('deleting the account', () {
    Future<(_Device, List<String>)> delete({required bool drive}) async {
      final d = await linkedDevice(drive: drive);
      (d.firebase.currentUser! as FakeUser).providers
        ..clear()
        ..add('apple.com');
      final calls = <String>[];
      await d.sync.deleteAccount(
        disconnectDrive: () async => calls.add('drive off'),
      );
      return (d, calls);
    }

    test('removes the keys and signs out', () async {
      final (d, calls) = await delete(drive: false);
      expect(d.functions.calls, hasLength(1));
      expect(d.storage.local, isEmpty);
      expect(d.sync.stage, HabittSyncStage.signedOut);
      expect(calls, isEmpty);
    });

    test('also disconnects Drive backup when it shares the account', () async {
      final (_, calls) = await delete(drive: true);
      expect(calls, ['drive off']);
    });
  });
}
