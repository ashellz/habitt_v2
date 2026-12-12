import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:habitt/services/google_sign_in_setup.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:habitt/services/habitt_sync/habitt_key_bundle.dart';
import 'package:habitt/services/habitt_sync/pairing.dart';
import 'package:habitt/services/habitt_sync/pairing_store.dart';
import 'package:habitt/services/habitt_sync/recovery_code.dart';
import 'package:habitt/services/habitt_sync/vault_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum HabittSyncStage {
  loading,

  /// Not signed in to Habitt Sync on this device. There may still be a
  /// Firebase account from Drive backup: [HabittSyncProvider.existingAccount].
  signedOut,

  /// Email account whose address isn't confirmed yet.
  verifyEmail,

  /// Signed in, but the account has no vault: set it up.
  noVault,

  /// The account has a vault and this device lacks its key: pair, use the
  /// Recovery Code or start over.
  needsKey,

  /// The key is here, behind the PIN.
  locked,

  ready,

  /// Couldn't find out (offline); [HabittSyncProvider.refresh] tries again.
  error,
}

/// Where this device stands with Habitt Sync, and the steps to get it ready.
/// Only registered when `kHabittSyncEnabled` is on. Syncing itself comes with
/// Phase 2; nothing here touches habits or the Drive/iCloud backup.
class HabittSyncProvider extends ChangeNotifier {
  HabittSyncProvider({
    required SharedPreferences prefs,
    HabittAuthService? auth,
    HabittKeyManager? keys,
    PairingStore? pairing,
  }) : _prefs = prefs,
       auth = auth ?? HabittAuthService(),
       keys = keys ?? HabittKeyManager(),
       _pairing = pairing ?? FirestorePairingStore() {
    _authChanges = this.auth.authChanges.listen((user) {
      if (!_signingIn && user?.uid != _shownUid) refresh();
    });
    refresh();
  }

  /// The account that turned on Habitt Sync here. A Firebase session alone
  /// doesn't mean that: Drive backup creates one too.
  static const uidPref = 'habitt_sync_uid';

  final SharedPreferences _prefs;
  final HabittAuthService auth;
  final HabittKeyManager keys;
  final PairingStore _pairing;

  late final StreamSubscription<User?> _authChanges;
  bool _signingIn = false;
  bool _disposed = false;
  int _run = 0;
  String? _shownUid;

  HabittSyncStage _stage = HabittSyncStage.loading;
  HabittSyncStage get stage => _stage;

  /// With [HabittSyncStage.needsKey]: this device had the key, but the vault
  /// was started over on another one.
  bool get keysReplaced => _keysReplaced;
  bool _keysReplaced = false;

  bool get hasPin => _hasPin;
  bool _hasPin = false;

  String? get email => auth.currentUser?.email;

  /// While [HabittSyncStage.signedOut]: the account Drive backup is signed in
  /// with, which Habitt Sync would share.
  User? get existingAccount => auth.currentUser;

  /// Whether Drive backup uses this Firebase session as well.
  bool get driveConnected => _prefs.getString(kDriveAccountEmailPref) != null;

  String get _uid =>
      auth.currentUser?.uid ?? (throw StateError('Habitt Sync: signed out'));

  @override
  void dispose() {
    _disposed = true;
    _authChanges.cancel();
    super.dispose();
  }

  void _show(HabittSyncStage stage) {
    _stage = stage;
    notifyListeners();
  }

  /// Works out the stage again. A newer call makes a running one give up.
  Future<void> refresh() async {
    final run = ++_run;
    bool stale() => _disposed || run != _run;

    final uid = auth.currentUser?.uid;
    _shownUid = uid;
    if (uid == null || _prefs.getString(uidPref) != uid) {
      return _show(HabittSyncStage.signedOut);
    }
    if (auth.needsEmailVerification) return _show(HabittSyncStage.verifyEmail);

    try {
      final local = await keys.loadLocal(uid);
      final hasPin = await keys.hasPin(uid);
      if (stale()) return;
      _hasPin = hasPin;
      if (local == LocalKeyState.locked) return _show(HabittSyncStage.locked);

      if (local == LocalKeyState.unlocked) {
        // Usable right away, also offline. Then make sure the vault wasn't
        // started over elsewhere.
        if (_stage != HabittSyncStage.needsKey) _show(HabittSyncStage.ready);
        final bool current;
        try {
          current = await keys.matchesVault(uid, keys.unlockedBundle(uid)!);
        } catch (_) {
          return;
        }
        if (stale()) return;
        if (current) return _show(HabittSyncStage.ready);
      } else if (_stage != HabittSyncStage.needsKey &&
          _stage != HabittSyncStage.noVault) {
        _show(HabittSyncStage.loading);
      }

      final vault = await keys.readVault(uid);
      if (stale()) return;
      if (vault == null) return _show(HabittSyncStage.noVault);
      if (await keys.tryInstallFromICloudKeychain(uid)) {
        if (!stale()) _show(HabittSyncStage.ready);
        return;
      }
      if (stale()) return;
      _keysReplaced = local == LocalKeyState.unlocked;
      _show(HabittSyncStage.needsKey);
    } catch (e) {
      debugPrint('[HABITT_SYNC] refresh failed: ${e.runtimeType}');
      if (!stale()) _show(HabittSyncStage.error);
    }
  }

  // --- Account -------------------------------------------------------------

  /// Runs one of [auth]'s sign-in methods and turns Habitt Sync on for that
  /// account. Throws [HabittAuthException].
  Future<void> signIn(Future<void> Function(HabittAuthService) method) async {
    _signingIn = true;
    try {
      await method(auth);
      await _prefs.setString(uidPref, _uid);
    } finally {
      _signingIn = false;
    }
    await refresh();
  }

  /// Uses the account that's already signed in for Drive backup.
  Future<void> continueWithExistingAccount() => signIn((_) async {});

  /// True once the address is confirmed.
  Future<bool> checkEmailVerified() async {
    if (!await auth.checkEmailVerified()) return false;
    await refresh();
    return true;
  }

  Future<void> link(HabittSignInMethod method, {String? password}) async {
    await auth.link(method, password: password);
    notifyListeners();
  }

  /// Turns Habitt Sync off on this device only. The account, its server data
  /// and the other devices stay, and so does Drive backup's sign-in.
  Future<void> disconnect() async {
    await keys.forgetOnThisDevice(_uid);
    await _prefs.remove(uidPref);
    try {
      await auth.signOut();
    } finally {
      await refresh();
    }
  }

  /// Deletes the account and everything synced. Drive backup shares the
  /// account, so when it's connected [disconnectDrive] turns it off here too;
  /// its files in the user's Drive stay. Throws [HabittAuthException].
  Future<void> deleteAccount({
    String? password,
    required Future<void> Function() disconnectDrive,
  }) async {
    final uid = _uid;
    final driveConnected = this.driveConnected;
    await auth.deleteAccount(password: password);
    await keys.forgetEverywhere(uid);
    await _prefs.remove(uidPref);
    if (driveConnected) await disconnectDrive();
    await refresh();
  }

  // --- Vault ---------------------------------------------------------------

  /// New keys to show the Recovery Code of. Nothing is saved until
  /// [createVault], which the user reaches by confirming they saved the code.
  HabittKeyBundle prepareVault() => keys.prepareVault();

  /// Throws [VaultExistsException] when another device was faster.
  Future<void> createVault(HabittKeyBundle bundle) async {
    try {
      await keys.createVault(_uid, bundle);
    } finally {
      await refresh();
    }
  }

  Future<HabittKeyBundle> prepareReset() => keys.prepareReset(_uid);

  /// Deletes the synced data and starts over. Only after an explicit choice.
  Future<void> resetVault(HabittKeyBundle bundle) async {
    await keys.resetVault(_uid, bundle);
    await refresh();
  }

  /// Throws [RecoveryException].
  Future<void> useRecoveryCode(String input) async {
    await keys.installFromRecoveryCode(_uid, input);
    await refresh();
  }

  /// Null when it was replaced on another device.
  Future<RecoveryCode?> currentRecoveryCode() => keys.currentRecoveryCode(_uid);

  Future<void> replaceRecoveryCode(RecoveryCode code, {String? pin}) =>
      keys.replaceRecoveryCode(_uid, code, pin: pin);

  // --- PIN -----------------------------------------------------------------

  Future<bool> checkPin(String pin) => keys.checkPin(_uid, pin);

  Future<bool> unlockWithPin(String pin) async {
    if (!await keys.unlockWithPin(_uid, pin)) return false;
    await refresh();
    return true;
  }

  Future<void> setPin(String pin) async {
    await keys.setPin(_uid, pin);
    _hasPin = true;
    notifyListeners();
  }

  Future<bool> removePin(String pin) async {
    if (!await keys.removePin(_uid, pin)) return false;
    _hasPin = false;
    notifyListeners();
    return true;
  }

  // --- Pairing -------------------------------------------------------------

  /// This device is new and receives the keys.
  PairingReceiver newReceiver(PairingMode mode) {
    final uid = _uid;
    return PairingReceiver(
      store: _pairing,
      uid: uid,
      mode: mode,
      install: (bundle) async {
        try {
          await keys.install(uid, bundle);
        } on VaultChangedException {
          return false;
        }
        unawaited(refresh());
        return true;
      },
    );
  }

  /// This device has the keys and hands them to a new one.
  PairingSender newSender() => PairingSender(
    store: _pairing,
    uid: _uid,
    bundle: keys.unlockedBundle(_uid)!,
  );
}
