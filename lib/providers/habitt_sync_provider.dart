import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:habitt/services/google_sign_in_setup.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:habitt/services/habitt_sync/habitt_key_bundle.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_store.dart';
import 'package:habitt/services/habitt_sync/pairing.dart';
import 'package:habitt/services/habitt_sync/pairing_store.dart';
import 'package:habitt/services/habitt_sync/recovery_code.dart';
import 'package:habitt/services/habitt_sync/vault_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum HabittSyncStage {
  loading,

  /// Habitt Sync is off on this device. The user may still be logged in:
  /// [HabittSyncProvider.account].
  signedOut,

  /// Signed in, but the account has no vault: set it up.
  noVault,

  /// The account has a vault and this device lacks its key: pair, use the
  /// Recovery Code or start over.
  needsKey,

  ready,

  /// Couldn't find out (offline); [HabittSyncProvider.refresh] tries again.
  error,
}

/// Where this device stands with Habitt Sync, and the steps to get it ready.
/// Only registered when `kHabittSyncEnabled` is on. Syncing itself is in
/// BackupProvider, which follows [stage]; nothing here touches habits.
class HabittSyncProvider extends ChangeNotifier {
  HabittSyncProvider({
    required SharedPreferences prefs,
    HabittAuthService? auth,
    HabittKeyManager? keys,
    PairingStore? pairing,
    HabittSyncStore Function(String uid)? openStore,
  }) : _prefs = prefs,
       openStore = openStore ?? FirestoreHabittSyncStore.new,
       auth = auth ?? HabittAuthService(),
       keys = keys ?? HabittKeyManager(),
       _pairing = pairing ?? FirestorePairingStore() {
    _authChanges = this.auth.authChanges.listen((user) {
      if (!_signingIn && user?.uid != _shownUid) refresh();
    });
    refresh();
  }

  /// The account that turned on Habitt Sync here. Being logged in alone
  /// doesn't mean that.
  static const uidPref = 'habitt_sync_uid';

  final SharedPreferences _prefs;
  final HabittAuthService auth;
  final HabittKeyManager keys;
  final PairingStore _pairing;

  /// The synced data of one account, see BackupProvider.
  final HabittSyncStore Function(String uid) openStore;

  /// Stops the sync itself, while the account can still be used. Set by
  /// BackupProvider; never throws.
  Future<void> Function()? onTurnOff;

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

  String? get email => auth.currentUser?.email;

  /// The account the user is logged in with, whether any sync is on or not.
  /// Null means logged out, also while an email address isn't confirmed.
  User? get account => auth.needsEmailVerification ? null : auth.currentUser;

  /// Whether Google Drive is connected on this device.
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
    // Memory only: never leaves the session, and is dropped as soon as this
    // account isn't linked and unlocked on this device any more.
    if (stage != HabittSyncStage.ready) _recoveryCode = null;
    _stage = stage;
    notifyListeners();
  }

  /// Works out the stage again. A newer call makes a running one give up.
  Future<void> refresh() async {
    final run = ++_run;
    bool stale() => _disposed || run != _run;

    final uid = auth.currentUser?.uid;
    if (uid != _shownUid) _recoveryCode = null;
    _shownUid = uid;
    if (uid == null ||
        auth.needsEmailVerification ||
        _prefs.getString(uidPref) != uid) {
      return _show(HabittSyncStage.signedOut);
    }

    try {
      final local = await keys.loadLocal(uid);
      if (stale()) return;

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

  /// Runs one of [auth]'s sign-in methods. Turns nothing on: that's [turnOn].
  /// Throws [HabittAuthException].
  Future<void> logIn(Future<void> Function(HabittAuthService) method) async {
    _signingIn = true;
    try {
      await method(auth);
    } finally {
      _signingIn = false;
    }
    await refresh();
  }

  /// Chooses Habitt Sync on this device, with the account that's logged in.
  Future<void> turnOn() async {
    final uid = _uid;
    _show(HabittSyncStage.loading);
    await _prefs.setString(uidPref, uid);
    await refresh();
  }

  /// Turns Habitt Sync off on this device only and forgets its keys here. The
  /// user stays logged in; the synced data and the other devices stay.
  Future<void> disconnect() async {
    _recoveryCode = null;
    final uid = auth.currentUser?.uid;
    await onTurnOff?.call();
    try {
      if (uid != null) await keys.forgetOnThisDevice(uid);
    } finally {
      await _prefs.remove(uidPref);
      await refresh();
    }
  }

  /// Another sync option takes over on this device. The user stays logged in
  /// and the keys stay here, so coming back takes no unlocking.
  Future<void> switchAway() async {
    if (_prefs.getString(uidPref) == null) return;
    _recoveryCode = null;
    await onTurnOff?.call();
    await _prefs.remove(uidPref);
    await refresh();
  }

  /// Deletes the account and everything synced, which also logs out, and
  /// forgets the keys. Throws [HabittAuthException] with nothing changed; once
  /// the account is gone it doesn't throw any more. Use `deleteAccount` in
  /// account_actions.dart, which disconnects Drive too.
  Future<void> deleteAccount({String? password}) async {
    final uid = _uid;
    await auth.deleteAccount(password: password);
    _recoveryCode = null;
    await onTurnOff?.call();
    try {
      await keys.forgetEverywhere(uid);
    } catch (e) {
      debugPrint('[HABITT_SYNC] forgetting keys failed: ${e.runtimeType}');
    }
    await _prefs.remove(uidPref);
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
    _recoveryCode = null;
    await keys.resetVault(_uid, bundle);
    await refresh();
  }

  /// Throws [RecoveryException].
  Future<void> useRecoveryCode(String input) async {
    await keys.installFromRecoveryCode(_uid, input);
    await refresh();
  }

  /// The Recovery Code once loaded, kept in memory only (never written to
  /// disk) so the sheet doesn't load it every time it opens.
  RecoveryCode? _recoveryCode;

  /// Null when it was replaced on another device.
  Future<RecoveryCode?> currentRecoveryCode() async {
    final cached = _recoveryCode;
    if (cached != null) return cached;
    final uid = _uid;
    final code = await keys.currentRecoveryCode(uid);
    if (code != null && uid == auth.currentUser?.uid) _recoveryCode = code;
    return code;
  }

  Future<void> replaceRecoveryCode(RecoveryCode code) async {
    _recoveryCode = null;
    await keys.replaceRecoveryCode(_uid, code);
    _recoveryCode = code;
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
