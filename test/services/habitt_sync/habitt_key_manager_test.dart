import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:habitt/services/habitt_sync/recovery_code.dart';
import 'package:habitt/services/habitt_sync/vault_store.dart';

import '../../fixtures/habitt_sync_fakes.dart';

const _uid = 'user-1';

Matcher _recoveryFails(RecoveryFailure reason) =>
    throwsA(isA<RecoveryException>().having((e) => e.reason, 'reason', reason));

void main() {
  late FakeVaultStore vault;
  late FakeKeyStorage storage;
  late HabittKeyManager keys;

  HabittKeyManager device([FakeKeyStorage? own]) =>
      HabittKeyManager(storage: own ?? FakeKeyStorage(), vault: vault);

  setUp(() {
    vault = FakeVaultStore();
    storage = FakeKeyStorage();
    keys = device(storage);
  });

  test('preparing a vault saves and uploads nothing', () async {
    keys.prepareVault();
    expect(vault.calls, 0);
    expect(storage.local, isEmpty);
    expect(await keys.loadLocal(_uid), LocalKeyState.none);
  });

  test('a created vault is there again after a restart', () async {
    final bundle = keys.prepareVault();
    await keys.createVault(_uid, bundle);
    final restarted = device(storage);
    expect(await restarted.loadLocal(_uid), LocalKeyState.unlocked);
    expect(restarted.unlockedBundle(_uid)!.dk, bundle.dk);
    expect(await restarted.loadLocal('user-2'), LocalKeyState.none);
  });

  test('Drive backup slots are never touched', () async {
    storage.local['habitt_backup_key'] = 'drive';
    await keys.createVault(_uid, keys.prepareVault());
    await keys.setPin(_uid, '1234');
    await keys.forgetEverywhere(_uid);
    expect(storage.local, {'habitt_backup_key': 'drive'});
  });

  group('an existing vault is never overwritten', () {
    test('by setting up again on another device', () async {
      await keys.createVault(_uid, keys.prepareVault());
      final before = vault.vaults[_uid];
      final other = FakeKeyStorage();
      final second = device(other);
      await expectLater(
        second.createVault(_uid, second.prepareVault()),
        throwsA(isA<VaultExistsException>()),
      );
      expect(vault.vaults[_uid], same(before));
      expect(other.local, isEmpty);
    });

    test('and retrying after a lost answer finishes the same set-up', () async {
      final bundle = keys.prepareVault();
      vault.loseAnswer = true;
      await expectLater(keys.createVault(_uid, bundle), throwsA(anything));
      expect(storage.local, isEmpty);
      vault.loseAnswer = false;
      await keys.createVault(_uid, bundle);
      expect(await keys.matchesVault(_uid, bundle), isTrue);
      expect(await keys.loadLocal(_uid), LocalKeyState.unlocked);
    });

    test('and being offline is not taken for "no vault"', () async {
      vault.offline = true;
      await expectLater(keys.readVault(_uid), throwsA(anything));
    });

    test('except by an explicit reset, which retires the old keys', () async {
      final old = keys.prepareVault();
      await keys.createVault(_uid, old);
      final second = device();
      final fresh = await second.prepareReset(_uid);
      expect(fresh.keyVersion, 2);
      await second.resetVault(_uid, fresh);
      expect(await second.matchesVault(_uid, fresh), isTrue);
      expect(await keys.matchesVault(_uid, old), isFalse);
      await expectLater(
        device().installFromRecoveryCode(_uid, old.recoveryCode!.formatted),
        _recoveryFails(RecoveryFailure.wrongCode),
      );
    });
  });

  group('Recovery Code', () {
    test('restores all keys on a new device', () async {
      final bundle = keys.prepareVault();
      await keys.createVault(_uid, bundle);
      final second = device();
      await second.installFromRecoveryCode(
        _uid,
        bundle.recoveryCode!.formatted.toLowerCase(),
      );
      expect(second.unlockedBundle(_uid)!.encode(), bundle.encode());
    });

    test('wrong code, typo or missing vault installs nothing', () async {
      final bundle = keys.prepareVault();
      final other = FakeKeyStorage();
      final second = device(other);
      await expectLater(
        second.installFromRecoveryCode(_uid, bundle.recoveryCode!.formatted),
        _recoveryFails(RecoveryFailure.noVault),
      );
      await keys.createVault(_uid, bundle);
      await expectLater(
        second.installFromRecoveryCode(_uid, 'not a code'),
        _recoveryFails(RecoveryFailure.invalidCode),
      );
      await expectLater(
        second.installFromRecoveryCode(_uid, RecoveryCode.generate().formatted),
        _recoveryFails(RecoveryFailure.wrongCode),
      );
      expect(other.local, isEmpty);
      expect(second.unlockedBundle(_uid), isNull);
    });

    test('a new code replaces the old one; other devices notice', () async {
      final bundle = keys.prepareVault();
      await keys.createVault(_uid, bundle);
      final oldCode = bundle.recoveryCode!.formatted;
      final second = device();
      await second.installFromRecoveryCode(_uid, oldCode);

      final newCode = RecoveryCode.generate();
      await keys.replaceRecoveryCode(_uid, newCode);
      expect(
        (await keys.currentRecoveryCode(_uid))!.formatted,
        newCode.formatted,
      );
      expect(await second.currentRecoveryCode(_uid), isNull);
      await expectLater(
        device().installFromRecoveryCode(_uid, oldCode),
        _recoveryFails(RecoveryFailure.wrongCode),
      );
      final third = device();
      await third.installFromRecoveryCode(_uid, newCode.formatted);
      expect(third.unlockedBundle(_uid)!.dk, bundle.dk);
    });

    test('a device left behind by a reset cannot replace the code', () async {
      await keys.createVault(_uid, keys.prepareVault());
      final second = device();
      await second.resetVault(_uid, await second.prepareReset(_uid));
      final current = vault.vaults[_uid]!.recovery;
      await expectLater(
        keys.replaceRecoveryCode(_uid, RecoveryCode.generate()),
        throwsA(isA<VaultChangedException>()),
      );
      expect(vault.vaults[_uid]!.recovery, same(current));
    });
  });

  test('keys that do not open the vault are not installed', () async {
    await keys.createVault(_uid, keys.prepareVault());
    final other = FakeKeyStorage();
    await expectLater(
      device(other).install(_uid, keys.prepareVault()),
      throwsA(isA<VaultChangedException>()),
    );
    expect(other.local, isEmpty);
  });

  group('PIN lock', () {
    test('locks, unlocks, changes and goes away without the server', () async {
      final bundle = keys.prepareVault();
      await keys.createVault(_uid, bundle);
      vault.calls = 0;

      await keys.setPin(_uid, '1234');
      expect(await keys.hasPin(_uid), isTrue);
      expect(storage.local.values.single, isNot(contains('bundle')));

      var restarted = device(storage);
      expect(await restarted.loadLocal(_uid), LocalKeyState.locked);
      expect(restarted.unlockedBundle(_uid), isNull);
      expect(await restarted.unlockWithPin(_uid, '1235'), isFalse);
      expect(await restarted.unlockWithPin(_uid, '1234'), isTrue);
      expect(restarted.unlockedBundle(_uid)!.encode(), bundle.encode());

      await restarted.setPin(_uid, '567890');
      expect(await restarted.checkPin(_uid, '1234'), isFalse);
      expect(await restarted.removePin(_uid, '1234'), isFalse);
      expect(await restarted.removePin(_uid, '567890'), isTrue);
      restarted = device(storage);
      expect(await restarted.loadLocal(_uid), LocalKeyState.unlocked);

      expect(vault.calls, 0);
    });

    test('a new Recovery Code keeps the lock and needs the PIN', () async {
      await keys.createVault(_uid, keys.prepareVault());
      await keys.setPin(_uid, '1234');
      final before = vault.vaults[_uid]!.recovery;
      final code = RecoveryCode.generate();
      await expectLater(
        keys.replaceRecoveryCode(_uid, code, pin: '9999'),
        throwsA(isA<WrongPinException>()),
      );
      expect(vault.vaults[_uid]!.recovery, same(before));
      await keys.replaceRecoveryCode(_uid, code, pin: '1234');
      final restarted = device(storage);
      expect(await restarted.loadLocal(_uid), LocalKeyState.locked);
      expect(await restarted.unlockWithPin(_uid, '1234'), isTrue);
      expect(
        restarted.unlockedBundle(_uid)!.recoveryCode!.formatted,
        code.formatted,
      );
    });
  });

  group('iCloud Keychain', () {
    late Map<String, String> icloud;

    setUp(() {
      icloud = {};
      keys = device(storage = FakeKeyStorage(icloud: icloud));
    });

    test('unlocks a second Apple device', () async {
      final bundle = keys.prepareVault();
      await keys.createVault(_uid, bundle);
      final ipad = device(FakeKeyStorage(icloud: icloud));
      expect(await ipad.loadLocal(_uid), LocalKeyState.none);
      expect(await ipad.tryInstallFromICloudKeychain(_uid), isTrue);
      expect(ipad.unlockedBundle(_uid)!.dk, bundle.dk);
    });

    test('a copy from before a reset is ignored', () async {
      await keys.createVault(_uid, keys.prepareVault());
      final android = device();
      await android.resetVault(_uid, await android.prepareReset(_uid));
      final ipad = FakeKeyStorage(icloud: icloud);
      expect(await device(ipad).tryInstallFromICloudKeychain(_uid), isFalse);
      expect(ipad.local, isEmpty);
    });

    test('disconnecting a device leaves it for the others', () async {
      await keys.createVault(_uid, keys.prepareVault());
      await keys.forgetOnThisDevice(_uid);
      expect(await keys.loadLocal(_uid), LocalKeyState.none);
      expect(icloud, isNotEmpty);
      await keys.forgetEverywhere(_uid);
      expect(icloud, isEmpty);
    });

    test('is not used on other platforms', () async {
      final android = FakeKeyStorage();
      final manager = device(android);
      await manager.createVault(_uid, manager.prepareVault());
      expect(android.local, hasLength(1));
      expect(await manager.tryInstallFromICloudKeychain(_uid), isFalse);
    });
  });
}
