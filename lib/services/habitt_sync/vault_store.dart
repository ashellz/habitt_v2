import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:habitt/services/habitt_sync/habitt_crypto.dart';
import 'package:habitt/services/habitt_sync/habitt_key_bundle.dart';

/// The key bundle wrapped by the Recovery Code, `users/{uid}/meta/keyRecovery`.
class WrappedKeyBundle {
  const WrappedKeyBundle({
    required this.keyVersion,
    required this.salt,
    required this.data,
  });

  final int keyVersion;
  final String salt;
  final SealedData data;
}

/// Everything written when a vault's keys are published.
class VaultKeys {
  const VaultKeys({
    required this.publicKeys,
    required this.keySig,
    required this.recovery,
  });

  final HabittPublicKeys publicKeys;
  final String keySig;
  final WrappedKeyBundle recovery;
}

/// The account already has a vault with other keys. Writing over it would lock
/// the user out of their data.
class VaultExistsException implements Exception {
  const VaultExistsException();

  @override
  String toString() => 'VaultExistsException';
}

/// The vault was reset or deleted elsewhere: its keys are not the ones this
/// device has.
class VaultChangedException implements Exception {
  const VaultChangedException();

  @override
  String toString() => 'VaultChangedException';
}

/// Where a vault's public and wrapped keys live on the server.
abstract class VaultStore {
  /// The published keys, or null when the account has no vault yet. Throws
  /// when the server can't be reached; "no vault" is always a real answer.
  Future<HabittPublicKeys?> readPublicKeys(String uid);

  Future<WrappedKeyBundle?> readRecovery(String uid);

  /// Publishes a first set of keys. Throws [VaultExistsException] when other
  /// keys are already there; publishing the same keys again is fine (a retry
  /// after a lost answer).
  Future<void> create(String uid, VaultKeys keys);

  /// Replaces only the Recovery-Code-wrapped bundle. Throws
  /// [VaultChangedException] unless the vault still has [expected].
  Future<void> replaceRecovery(
    String uid,
    WrappedKeyBundle recovery, {
    required HabittPublicKeys expected,
  });

  /// Deletes all synced data of the account and publishes new keys. Only for
  /// the explicit "reset vault" action.
  Future<void> reset(String uid, VaultKeys keys);
}

class FirestoreVaultStore implements VaultStore {
  FirestoreVaultStore([FirebaseFirestore? firestore])
    : _db = firestore ?? FirebaseFirestore.instance;

  static const _timeout = Duration(seconds: 20);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _publicRef(String uid) =>
      _db.doc('users/$uid/public/keys');
  DocumentReference<Map<String, dynamic>> _recoveryRef(String uid) =>
      _db.doc('users/$uid/meta/keyRecovery');

  static const _server = GetOptions(source: Source.server);

  static HabittPublicKeys? _parsePublic(Map<String, dynamic>? data) =>
      data == null
          ? null
          : HabittPublicKeys(
            pubEnc: data['pubEnc'] as String,
            pubSig: data['pubSig'] as String,
            keyVersion: data['keyVersion'] as int,
          );

  static Map<String, dynamic> _publicMap(VaultKeys keys) => {
    'pubEnc': keys.publicKeys.pubEnc,
    'pubSig': keys.publicKeys.pubSig,
    'keySig': keys.keySig,
    'keyVersion': keys.publicKeys.keyVersion,
    'updatedAt': FieldValue.serverTimestamp(),
  };

  static Map<String, dynamic> _recoveryMap(WrappedKeyBundle recovery) => {
    'version': 1,
    'keyVersion': recovery.keyVersion,
    'salt': recovery.salt,
    ...recovery.data.toMap(),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  @override
  Future<HabittPublicKeys?> readPublicKeys(String uid) async => _parsePublic(
    (await _publicRef(uid).get(_server).timeout(_timeout)).data(),
  );

  @override
  Future<WrappedKeyBundle?> readRecovery(String uid) async {
    final data =
        (await _recoveryRef(uid).get(_server).timeout(_timeout)).data();
    if (data == null) return null;
    final sealed = SealedData.fromMap(data);
    final salt = data['salt'];
    final keyVersion = data['keyVersion'];
    if (sealed == null || salt is! String || keyVersion is! int) return null;
    return WrappedKeyBundle(keyVersion: keyVersion, salt: salt, data: sealed);
  }

  // The transactions below report a conflict as their result instead of
  // throwing: on Android the plugin can replace an exception thrown inside a
  // transaction with a meaningless "unknown" one.

  @override
  Future<void> create(String uid, VaultKeys keys) async {
    final ok = await _db
        .runTransaction((tx) async {
          final public = await tx.get(_publicRef(uid));
          final recovery = await tx.get(_recoveryRef(uid));
          if (public.exists || recovery.exists) {
            return public.exists &&
                recovery.exists &&
                _parsePublic(public.data()) == keys.publicKeys;
          }
          tx.set(_publicRef(uid), _publicMap(keys));
          tx.set(_recoveryRef(uid), _recoveryMap(keys.recovery));
          return true;
        }, timeout: _timeout)
        .timeout(_timeout);
    if (!ok) throw const VaultExistsException();
  }

  @override
  Future<void> replaceRecovery(
    String uid,
    WrappedKeyBundle recovery, {
    required HabittPublicKeys expected,
  }) async {
    final ok = await _db
        .runTransaction((tx) async {
          final public = await tx.get(_publicRef(uid));
          if (_parsePublic(public.data()) != expected) return false;
          tx.set(_recoveryRef(uid), _recoveryMap(recovery));
          return true;
        }, timeout: _timeout)
        .timeout(_timeout);
    if (!ok) throw const VaultChangedException();
  }

  @override
  Future<void> reset(String uid, VaultKeys keys) async {
    // Data first: if this is interrupted the old keys still stand and the
    // reset can simply be run again. Cloud Functions remove the matching
    // Storage files.
    for (final name in ['deltas', 'backups', 'devices', 'pairing']) {
      await _deleteCollection(_db.collection('users/$uid/$name'));
    }
    for (final name in ['metadata', 'state']) {
      await _db.doc('users/$uid/sync/$name').delete().timeout(_timeout);
    }
    final batch =
        _db.batch()
          ..set(_publicRef(uid), _publicMap(keys))
          ..set(_recoveryRef(uid), _recoveryMap(keys.recovery));
    await batch.commit().timeout(_timeout);
  }

  Future<void> _deleteCollection(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    const pageSize = 20;
    while (true) {
      final page = await collection
          .limit(pageSize)
          .get(_server)
          .timeout(_timeout);
      if (page.docs.isEmpty) return;
      final batch = _db.batch();
      for (final doc in page.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit().timeout(_timeout);
      if (page.docs.length < pageSize) return;
    }
  }
}
