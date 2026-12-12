import 'dart:async';

import 'package:habitt/services/habitt_sync/habitt_key_bundle.dart';
import 'package:habitt/services/habitt_sync/key_storage.dart';
import 'package:habitt/services/habitt_sync/pairing_store.dart';
import 'package:habitt/services/habitt_sync/vault_store.dart';

/// A device's keychain, in memory. [icloud] can be shared between two fakes to
/// play two Apple devices of one user.
class FakeKeyStorage implements KeyStorage {
  FakeKeyStorage({this.icloud});

  final Map<String, String> local = {};
  final Map<String, String>? icloud;

  Map<String, String> _map(bool synced) => synced ? icloud! : local;

  @override
  bool get supportsSynced => icloud != null;

  @override
  Future<String?> read(String key, {bool synced = false}) async =>
      _map(synced)[key];

  @override
  Future<void> write(String key, String value, {bool synced = false}) async =>
      _map(synced)[key] = value;

  @override
  Future<void> delete(String key, {bool synced = false}) async =>
      _map(synced).remove(key);
}

/// The server's key documents, in memory. Counts every call.
class FakeVaultStore implements VaultStore {
  final Map<String, VaultKeys> vaults = {};
  int calls = 0;
  bool offline = false;

  /// The write arrives, but its answer never reaches the app.
  bool loseAnswer = false;

  void _call() {
    calls++;
    if (offline) throw TimeoutException('offline');
  }

  @override
  Future<HabittPublicKeys?> readPublicKeys(String uid) async {
    _call();
    return vaults[uid]?.publicKeys;
  }

  @override
  Future<WrappedKeyBundle?> readRecovery(String uid) async {
    _call();
    return vaults[uid]?.recovery;
  }

  @override
  Future<void> create(String uid, VaultKeys keys) async {
    _call();
    final existing = vaults[uid];
    if (existing != null) {
      if (existing.publicKeys == keys.publicKeys) return;
      throw const VaultExistsException();
    }
    vaults[uid] = keys;
    if (loseAnswer) throw TimeoutException('answer lost');
  }

  @override
  Future<void> replaceRecovery(
    String uid,
    WrappedKeyBundle recovery, {
    required HabittPublicKeys expected,
  }) async {
    _call();
    final existing = vaults[uid];
    if (existing?.publicKeys != expected) throw const VaultChangedException();
    vaults[uid] = VaultKeys(
      publicKeys: existing!.publicKeys,
      keySig: existing.keySig,
      recovery: recovery,
    );
  }

  @override
  Future<void> reset(String uid, VaultKeys keys) async {
    _call();
    vaults[uid] = keys;
  }
}

/// An honest server for pairing, holding sessions to the same steps as
/// firestore.rules. Tests use [tamper] to play a dishonest one.
class FakePairingStore implements PairingStore {
  final Map<String, PairingSession> sessions = {};
  final _changes = StreamController<String>.broadcast();
  bool offline = false;

  /// Bypasses every rule, as only the server itself could.
  void tamper(String id, Map<String, String> fields) {
    sessions[id] =
        PairingSession.fromMap(id, {...sessions[id]!.toMap(), ...fields})!;
    _changes.add(id);
  }

  @override
  Future<void> create(
    String uid,
    PairingSession session,
    Duration lifetime,
  ) async {
    if (offline) throw TimeoutException('offline');
    sessions[session.id] = session;
  }

  @override
  Stream<PairingSession?> watch(String uid, String id) {
    late final StreamController<PairingSession?> out;
    StreamSubscription<String>? changes;
    out = StreamController(
      onListen: () {
        out.add(sessions[id]);
        changes = _changes.stream
            .where((changed) => changed == id)
            .listen((_) => out.add(sessions[id]));
      },
      onCancel: () => changes?.cancel(),
    );
    return out.stream;
  }

  @override
  Future<PairingSession?> read(String uid, String id) async => sessions[id];

  @override
  Future<PairingSession?> findByCode(String uid, String code) async =>
      sessions.values
          .where((s) => s.code == code && s.phase == PairingPhase.waiting)
          .firstOrNull;

  static const _steps = {
    (PairingMode.qr, PairingPhase.waiting, PairingPhase.delivered): {
      'pubA',
      'nonce',
      'ciphertext',
      'tag',
    },
    (PairingMode.code, PairingPhase.waiting, PairingPhase.joined): {'pubA'},
    (PairingMode.code, PairingPhase.joined, PairingPhase.revealed): {'pubB'},
    (PairingMode.code, PairingPhase.revealed, PairingPhase.delivered): {
      'nonce',
      'ciphertext',
      'tag',
    },
  };

  @override
  Future<void> advance(
    String uid,
    String id,
    PairingPhase phase,
    Map<String, String> fields,
  ) async {
    final session = sessions[id];
    final allowed =
        session == null ? null : _steps[(session.mode, session.phase, phase)];
    if (allowed == null ||
        allowed.length != fields.length ||
        !allowed.containsAll(fields.keys)) {
      throw StateError('permission-denied: $phase ${fields.keys}');
    }
    tamper(id, {'state': phase.name, ...fields});
  }

  @override
  Future<void> delete(String uid, String id) async {
    sessions.remove(id);
    _changes.add(id);
  }
}
