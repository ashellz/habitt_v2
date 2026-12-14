import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:habitt/services/habitt_sync/habitt_crypto.dart';
import 'package:habitt/services/habitt_sync/habitt_key_bundle.dart';
import 'package:habitt/services/habitt_sync/key_storage.dart';
import 'package:habitt/services/habitt_sync/recovery_code.dart';
import 'package:habitt/services/habitt_sync/vault_store.dart';

/// What this device holds for an account.
enum LocalKeyState {
  /// No key: pair with another device or use the Recovery Code.
  none,

  /// The key is here and ready to use.
  unlocked,
}

enum RecoveryFailure {
  /// Not a Recovery Code, or mistyped.
  invalidCode,

  /// A well-formed code, but not this account's (current) one.
  wrongCode,

  /// The account has no vault to recover.
  noVault,
}

class RecoveryException implements Exception {
  const RecoveryException(this.reason);
  final RecoveryFailure reason;

  @override
  String toString() => 'RecoveryException(${reason.name})';
}

/// Owns the Habitt Sync keys of each account on this device: creating them,
/// keeping them in the keychain and the Recovery Code. There is no PIN: that's
/// for the Drive, iCloud and local backups only.
///
/// Separate from the Drive/iCloud backup key (`habitt_backup_key`): every slot
/// here is named after the account's uid and nothing else is read or written.
class HabittKeyManager {
  HabittKeyManager({KeyStorage? storage, VaultStore? vault})
    : _storage = storage ?? const SecureKeyStorage(),
      _vault = vault ?? FirestoreVaultStore();

  final KeyStorage _storage;
  final VaultStore _vault;

  // Unlocked bundles, in memory only.
  final Map<String, HabittKeyBundle> _open = {};

  static String _localSlot(String uid) => 'habitt_sync_keys_$uid';

  /// iCloud Keychain copy (iPhone/iPad), for the user's other Apple devices.
  static String _syncedSlot(String uid) => 'habitt_sync_keys_icloud_$uid';

  // --- This device's copy --------------------------------------------------

  /// The unlocked keys, or null when there are none (or [loadLocal] wasn't called).
  HabittKeyBundle? unlockedBundle(String uid) => _open[uid];

  Future<LocalKeyState> loadLocal(String uid) async {
    if (_open.containsKey(uid)) return LocalKeyState.unlocked;
    final record = await _readLocal(uid);
    if (record == null) return LocalKeyState.none;
    try {
      _open[uid] = HabittKeyBundle.decode(
        base64Decode(record['bundle'] as String),
      );
      return LocalKeyState.unlocked;
    } catch (_) {
      return LocalKeyState.none;
    }
  }

  Future<Map<String, dynamic>?> _readLocal(String uid) async {
    final stored = await _storage.read(_localSlot(uid));
    if (stored == null) return null;
    try {
      final map = jsonDecode(stored);
      return map is Map<String, dynamic> ? map : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> _writeLocal(String uid, HabittKeyBundle bundle) async {
    await _storage.write(
      _localSlot(uid),
      jsonEncode({'v': 1, 'bundle': base64Encode(bundle.encode())}),
    );
    _open[uid] = bundle;
  }

  /// Saves [bundle] on this device, replacing an older copy, once it's certain
  /// that it opens the account's vault. Throws [VaultChangedException]
  /// otherwise.
  Future<void> install(String uid, HabittKeyBundle bundle) async {
    if (!await matchesVault(uid, bundle)) throw const VaultChangedException();
    await _writeLocal(uid, bundle);
    await _writeSynced(uid, bundle);
  }

  /// Whether [bundle] holds the keys the account currently publishes.
  Future<bool> matchesVault(String uid, HabittKeyBundle bundle) async =>
      await _vault.readPublicKeys(uid) == await bundle.publicKeys();

  /// Removes the keys from this device only. The server copy, other devices
  /// and the iCloud Keychain item stay.
  Future<void> forgetOnThisDevice(String uid) async {
    _open.remove(uid);
    await _storage.delete(_localSlot(uid));
  }

  /// Also removes the iCloud Keychain item: the account is gone.
  Future<void> forgetEverywhere(String uid) async {
    await forgetOnThisDevice(uid);
    if (_storage.supportsSynced) {
      await _storage.delete(_syncedSlot(uid), synced: true);
    }
  }

  // --- iCloud Keychain (D3) ------------------------------------------------

  Future<void> _writeSynced(String uid, HabittKeyBundle bundle) async {
    if (!_storage.supportsSynced) return;
    try {
      await _storage.write(
        _syncedSlot(uid),
        base64Encode(bundle.encode()),
        synced: true,
      );
    } catch (e) {
      // A convenience only; this device's own copy is already saved.
      debugPrint('[HABITT_SYNC] iCloud Keychain copy not saved: $e');
    }
  }

  /// Installs the keys another Apple device left in iCloud Keychain. They are
  /// used only when they match the account's published keys, so a copy from
  /// before a vault reset is ignored.
  Future<bool> tryInstallFromICloudKeychain(String uid) async {
    if (!_storage.supportsSynced) return false;
    final HabittKeyBundle bundle;
    try {
      final stored = await _storage.read(_syncedSlot(uid), synced: true);
      if (stored == null) return false;
      bundle = HabittKeyBundle.decode(base64Decode(stored));
    } catch (_) {
      return false;
    }
    if (!await matchesVault(uid, bundle)) return false;
    await _writeLocal(uid, bundle);
    return true;
  }

  // --- The vault on the server ---------------------------------------------

  Future<HabittPublicKeys?> readVault(String uid) => _vault.readPublicKeys(uid);

  /// New keys for an account without a vault. Nothing is saved or uploaded
  /// until [createVault], after the user confirmed they saved the Recovery
  /// Code.
  HabittKeyBundle prepareVault() => HabittKeyBundle.generate();

  /// Publishes [bundle]'s public keys and its Recovery-Code-wrapped copy, then
  /// saves it here. Throws [VaultExistsException], leaving everything as it
  /// was, when the account already has other keys.
  Future<void> createVault(String uid, HabittKeyBundle bundle) async {
    await _vault.create(uid, await _vaultKeys(uid, bundle));
    await _writeLocal(uid, bundle);
    await _writeSynced(uid, bundle);
  }

  /// New keys for [resetVault]: one version up, so the old ones are never
  /// mistaken for them.
  Future<HabittKeyBundle> prepareReset(String uid) async {
    final current = await _vault.readPublicKeys(uid);
    return HabittKeyBundle.generate(keyVersion: (current?.keyVersion ?? 0) + 1);
  }

  /// Deletes everything synced for this account and starts over with
  /// [bundle]. The only way existing keys are ever replaced: call it only
  /// after the user explicitly chose to reset.
  Future<void> resetVault(String uid, HabittKeyBundle bundle) async {
    await _vault.reset(uid, await _vaultKeys(uid, bundle));
    await _writeLocal(uid, bundle);
    await _writeSynced(uid, bundle);
  }

  Future<VaultKeys> _vaultKeys(String uid, HabittKeyBundle bundle) async {
    final code = bundle.recoveryCode;
    if (code == null) throw StateError('bundle has no recovery code');
    return VaultKeys(
      publicKeys: await bundle.publicKeys(),
      keySig: await bundle.signPublicKeys(uid),
      recovery: await wrapForRecovery(uid, bundle, code),
    );
  }

  // --- Recovery Code -------------------------------------------------------

  static Future<Uint8List> _recoveryKey(
    String uid,
    RecoveryCode code,
    List<int> salt,
  ) => HabittCrypto.hkdf(
    ikm: code.entropy,
    salt: salt,
    info: 'habitt-recovery-v1:$uid',
  );

  static Uint8List _recoveryAad(String uid, int keyVersion) =>
      HabittCrypto.encodeFields([uid, 'keyRecovery', '$keyVersion']);

  /// [salt] and [nonce] are random; they can only be given for fixed test
  /// vectors.
  @visibleForTesting
  static Future<WrappedKeyBundle> wrapForRecovery(
    String uid,
    HabittKeyBundle bundle,
    RecoveryCode code, {
    List<int>? salt,
    List<int>? nonce,
  }) async {
    final s = salt ?? HabittCrypto.randomBytes(16);
    return WrappedKeyBundle(
      keyVersion: bundle.keyVersion,
      salt: base64Encode(s),
      data: await HabittCrypto.seal(
        bundle.encode(includeRecoveryCode: false),
        key: await _recoveryKey(uid, code, s),
        aad: _recoveryAad(uid, bundle.keyVersion),
        nonce: nonce,
      ),
    );
  }

  /// Throws [HabittDecryptException] when [code] isn't the one it was wrapped
  /// with, or the wrapped copy was altered.
  @visibleForTesting
  static Future<HabittKeyBundle> unwrapWithRecovery(
    String uid,
    WrappedKeyBundle wrapped,
    RecoveryCode code,
  ) async {
    try {
      final clear = await HabittCrypto.open(
        wrapped.data,
        key: await _recoveryKey(uid, code, base64Decode(wrapped.salt)),
        aad: _recoveryAad(uid, wrapped.keyVersion),
      );
      return HabittKeyBundle.decode(clear).withRecoveryCode(code);
    } on FormatException {
      throw const HabittDecryptException();
    }
  }

  /// Opens the vault with the Recovery Code the user typed and saves the keys
  /// here. Nothing is installed when it throws.
  Future<void> installFromRecoveryCode(String uid, String input) async {
    final code = RecoveryCode.tryParse(input);
    if (code == null) {
      throw const RecoveryException(RecoveryFailure.invalidCode);
    }
    final wrapped = await _vault.readRecovery(uid);
    if (wrapped == null) throw const RecoveryException(RecoveryFailure.noVault);
    final HabittKeyBundle bundle;
    try {
      bundle = await unwrapWithRecovery(uid, wrapped, code);
    } on HabittDecryptException {
      throw const RecoveryException(RecoveryFailure.wrongCode);
    }
    await install(uid, bundle);
  }

  /// The Recovery Code to show on a paired device. Null when this device
  /// doesn't have the current one, because it was replaced on another device.
  Future<RecoveryCode?> currentRecoveryCode(String uid) async {
    final bundle = _requireOpen(uid);
    final code = bundle.recoveryCode;
    if (code == null) return null;
    final wrapped = await _vault.readRecovery(uid);
    if (wrapped == null) return null;
    try {
      await unwrapWithRecovery(uid, wrapped, code);
      return code;
    } on HabittDecryptException {
      return null;
    }
  }

  /// Makes [code] the Recovery Code from now on; the previous one stops
  /// working. Synced data is not re-encrypted.
  Future<void> replaceRecoveryCode(String uid, RecoveryCode code) async {
    final bundle = _requireOpen(uid).withRecoveryCode(code);
    await _vault.replaceRecovery(
      uid,
      await wrapForRecovery(uid, bundle, code),
      expected: await bundle.publicKeys(),
    );
    await _writeLocal(uid, bundle);
    await _writeSynced(uid, bundle);
  }

  HabittKeyBundle _requireOpen(String uid) {
    final bundle = _open[uid];
    if (bundle == null) throw StateError('Habitt Sync: no key here');
    return bundle;
  }
}
