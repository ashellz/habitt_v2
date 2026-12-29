import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:habitt/services/cloud_stall.dart';

/// One change set on the server, `users/{uid}/deltas/{id}`.
class RemoteDelta {
  const RemoteDelta({required this.id, required this.serverTime, this.payload});

  final String id;

  /// When the server stored it.
  final DateTime serverTime;

  /// Null when the payload was too big for the document and sits in Storage.
  final Uint8List? payload;
}

/// One full backup on the server, `users/{uid}/backups/{id}`.
class RemoteBackup {
  const RemoteBackup({required this.id, required this.serverTime});

  final String id;
  final DateTime serverTime;
}

/// The encrypted `users/{uid}/sync/metadata` document, see `HabittSyncHead`.
class RemoteHead {
  const RemoteHead({required this.payload, required this.serverTime});

  final Uint8List payload;
  final DateTime serverTime;
}

/// One linked device, `users/{uid}/devices/{id}`.
class RemoteDevice {
  const RemoteDevice({
    required this.id,
    required this.platform,
    required this.lastSeenAt,
    this.encryptedLabel,
  });

  final String id;
  final String platform;
  final DateTime lastSeenAt;
  final Uint8List? encryptedLabel;
}

/// The raw server calls of Habitt Sync, bound to one account. Everything it
/// carries is already encrypted. Reads always ask the server and throw when it
/// can't be reached: "nothing there" is always a real answer.
abstract class HabittSyncStore {
  // ── Server config ───────────────────────────────────────────────────────

  /// The end of the free period, `config/sync.freeUntil`. Null when none is
  /// set.
  Future<DateTime?> readFreeUntil();

  /// When the server deletes this account's synced data because Habitt Plus is
  /// missing. Null when that isn't planned (yet).
  Future<DateTime?> readDeleteAt();

  // ── Head ────────────────────────────────────────────────────────────────

  Future<RemoteHead?> readHead();

  /// Writes the head only if it still is what was read before ([expected],
  /// null for none). False when another device changed it meanwhile.
  Future<bool> replaceHead(
    Uint8List payload, {
    required Uint8List? expected,
    required String deviceId,
  });

  // ── Deltas ──────────────────────────────────────────────────────────────

  /// Oldest first, stored at or after [from].
  Future<List<RemoteDelta>> listDeltas({DateTime? from});

  Future<Uint8List> downloadDelta(String id);

  Future<void> addDelta(
    String id,
    Uint8List payload, {
    required String deviceId,
    required DateTime expiresAt,
  });

  Future<int> countDeltas();

  Future<void> deleteDeltas(List<String> ids);

  // ── Full backups ────────────────────────────────────────────────────────

  /// Newest first.
  Future<List<RemoteBackup>> listBackups();

  Future<Uint8List> downloadBackup(String id);

  Future<void> addBackup(
    String id,
    Uint8List payload, {
    required String deviceId,
    DateTime? supersedesUpTo,
  });

  Future<void> deleteBackups(List<String> ids);

  // ── Lease ───────────────────────────────────────────────────────────────

  /// Takes the right to compact for two minutes. False while another device
  /// has it.
  Future<bool> takeLease(String deviceId);

  Future<void> releaseLease(String deviceId);

  // ── Devices ─────────────────────────────────────────────────────────────

  /// The account's devices, again on every change. With [confirmedOnly] a
  /// list from the local cache, which can miss devices, is left out.
  Stream<List<RemoteDevice>> watchDevices({bool confirmedOnly = false});

  Future<bool> deviceExists(String id);

  Future<void> putDevice(
    String id, {
    required String platform,
    required String appVersion,
    required Uint8List encryptedLabel,
  });

  /// Sets when the device was last seen. Fails when it isn't in the list.
  Future<void> touchDevice(String id);

  Future<void> deleteDevice(String id);

  // ── Live ────────────────────────────────────────────────────────────────

  /// The deltas stored at or after [from], again on every change. Emits only
  /// what the server confirmed, so also once after the connection comes back.
  Stream<List<RemoteDelta>> watchDeltas({DateTime? from});

  Stream<RemoteHead?> watchHead();
}

/// Deltas up to this size go into the Firestore document, bigger ones to
/// Storage. The rules allow 768000 bytes.
const int kMaxInlineDeltaBytes = 750 * 1024;

const int kMaxDeltaBytes = 10 * 1024 * 1024;
const int kMaxBackupBytes = 50 * 1024 * 1024;

/// The documents exactly as `firestore.rules` wants them.
class HabittSyncDocs {
  HabittSyncDocs._();

  static String shortId(String deviceId) =>
      deviceId.length <= 8 ? deviceId : deviceId.substring(0, 8);

  static String deltaPath(String uid, String id) =>
      'users/$uid/delta_blobs/$id.habittd';

  static String backupPath(String uid, String id) =>
      'users/$uid/backups/$id.habitt';

  static Map<String, dynamic> delta(
    String uid,
    String id,
    Uint8List payload, {
    required String deviceId,
    required DateTime expiresAt,
  }) => {
    'name': '$id.habittd',
    'deviceId': deviceId,
    'shortDeviceId': shortId(deviceId),
    'version': 3,
    'compressed': true,
    'sizeBytes': payload.length,
    if (payload.length <= kMaxInlineDeltaBytes)
      'payload': Blob(payload)
    else
      'storagePath': deltaPath(uid, id),
    'serverTime': FieldValue.serverTimestamp(),
    'expiresAt': Timestamp.fromDate(expiresAt),
  };

  static Map<String, dynamic> backup(
    String uid,
    String id, {
    required int sizeBytes,
    required String deviceId,
    DateTime? supersedesUpTo,
  }) => {
    'name': '$id.habitt',
    'deviceId': deviceId,
    'version': 2,
    'compressed': true,
    'sizeBytes': sizeBytes,
    'storagePath': backupPath(uid, id),
    if (supersedesUpTo != null)
      'supersedesUpToServerTime': Timestamp.fromDate(supersedesUpTo),
    'serverTime': FieldValue.serverTimestamp(),
  };

  static Map<String, dynamic> head(Uint8List payload, String deviceId) => {
    'payload': Blob(payload),
    'deviceId': deviceId,
    'serverTime': FieldValue.serverTimestamp(),
  };
}

class FirestoreHabittSyncStore implements HabittSyncStore {
  FirestoreHabittSyncStore(
    this.uid, {
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _storageOverride = storage;

  final String uid;
  final FirebaseFirestore _db;
  final FirebaseStorage? _storageOverride;
  FirebaseStorage get _storage => _storageOverride ?? FirebaseStorage.instance;

  static const _limit = Duration(seconds: 20);
  static const _server = GetOptions(source: Source.server);

  /// Slowest connection allowed for before a file transfer counts as stalled.
  static Duration _transferLimit(int bytes) =>
      const Duration(seconds: 30) +
      Duration(milliseconds: bytes * 1000 ~/ (20 * 1024));

  DocumentReference<Map<String, dynamic>> _doc(String path) =>
      _db.doc('users/$uid/$path');
  CollectionReference<Map<String, dynamic>> _collection(String name) =>
      _db.collection('users/$uid/$name');

  Future<T> _call<T>(String what, Future<T> future) =>
      withStallLimit(future, _limit, 'Habitt Sync: $what');

  // ── Server config ───────────────────────────────────────────────────────

  @override
  Future<DateTime?> readFreeUntil() async {
    final doc = await _call('read config', _db.doc('config/sync').get(_server));
    return (doc.data()?['freeUntil'] as Timestamp?)?.toDate();
  }

  @override
  Future<DateTime?> readDeleteAt() async {
    final doc = await _call('read notices', _doc('meta/notices').get(_server));
    return (doc.data()?['deleteAt'] as Timestamp?)?.toDate();
  }

  // ── Head ────────────────────────────────────────────────────────────────

  static RemoteHead? _parseHead(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) return null;
    final time = data['serverTime'];
    return RemoteHead(
      payload: (data['payload'] as Blob).bytes,
      serverTime: time is Timestamp ? time.toDate() : DateTime.now(),
    );
  }

  @override
  Future<RemoteHead?> readHead() async =>
      _parseHead(await _call('read head', _doc('sync/metadata').get(_server)));

  @override
  Future<bool> replaceHead(
    Uint8List payload, {
    required Uint8List? expected,
    required String deviceId,
  }) => _call(
    'write head',
    // the conflict is the result: the Android plugin can replace an exception
    // thrown in here with a meaningless one
    _db.runTransaction((tx) async {
      final ref = _doc('sync/metadata');
      final current = _parseHead(await tx.get(ref))?.payload;
      if (!_sameBytes(current, expected)) return false;
      tx.set(ref, HabittSyncDocs.head(payload, deviceId));
      return true;
    }, timeout: _limit),
  );

  static bool _sameBytes(Uint8List? a, Uint8List? b) {
    if (a == null || b == null) return a == null && b == null;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  // ── Deltas ──────────────────────────────────────────────────────────────

  Query<Map<String, dynamic>> _deltasFrom(DateTime? from) {
    final query = _collection('deltas').orderBy('serverTime');
    return from == null
        ? query
        : query.where(
          'serverTime',
          isGreaterThanOrEqualTo: Timestamp.fromDate(from),
        );
  }

  static List<RemoteDelta> _parseDeltas(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) => [
    for (final doc in snapshot.docs)
      // no server time yet: this device's own write, still on its way
      if (doc.data()['serverTime'] case final Timestamp time)
        RemoteDelta(
          id: doc.id,
          serverTime: time.toDate(),
          payload: (doc.data()['payload'] as Blob?)?.bytes,
        ),
  ];

  @override
  Future<List<RemoteDelta>> listDeltas({DateTime? from}) async =>
      _parseDeltas(await _call('list deltas', _deltasFrom(from).get(_server)));

  @override
  Future<Uint8List> downloadDelta(String id) =>
      _download(HabittSyncDocs.deltaPath(uid, id), kMaxDeltaBytes);

  Future<Uint8List> _download(String path, int maxBytes) async {
    final bytes = await withStallLimit(
      _storage.ref(path).getData(maxBytes),
      _transferLimit(maxBytes ~/ 10),
      'Habitt Sync: download',
    );
    if (bytes == null) throw StateError('Habitt Sync: empty file');
    return bytes;
  }

  Future<void> _upload(String path, Uint8List bytes) async {
    final task = _storage
        .ref(path)
        .putData(
          bytes,
          SettableMetadata(contentType: 'application/octet-stream'),
        );
    try {
      await withStallLimit(
        task.then((_) {}),
        _transferLimit(bytes.length),
        'Habitt Sync: upload',
      );
    } on CloudStallException {
      task.cancel().ignore();
      rethrow;
    }
  }

  @override
  Future<void> addDelta(
    String id,
    Uint8List payload, {
    required String deviceId,
    required DateTime expiresAt,
  }) async {
    if (payload.length > kMaxInlineDeltaBytes) {
      await _upload(HabittSyncDocs.deltaPath(uid, id), payload);
    }
    await _call(
      'add delta',
      _doc('deltas/$id').set(
        HabittSyncDocs.delta(
          uid,
          id,
          payload,
          deviceId: deviceId,
          expiresAt: expiresAt,
        ),
      ),
    );
  }

  @override
  Future<int> countDeltas() async =>
      (await _call(
        'count deltas',
        _collection('deltas').count().get(),
      )).count ??
      0;

  @override
  Future<void> deleteDeltas(List<String> ids) => _deleteAll('deltas', ids);

  // Cloud Functions remove the files that belong to them
  Future<void> _deleteAll(String collection, List<String> ids) async {
    const batchSize = 400; // Firestore allows 500 writes
    for (var i = 0; i < ids.length; i += batchSize) {
      final batch = _db.batch();
      for (final id in ids.skip(i).take(batchSize)) {
        batch.delete(_doc('$collection/$id'));
      }
      await _call('delete $collection', batch.commit());
    }
  }

  // ── Full backups ────────────────────────────────────────────────────────

  @override
  Future<List<RemoteBackup>> listBackups() async {
    final snapshot = await _call(
      'list backups',
      _collection(
        'backups',
      ).orderBy('serverTime', descending: true).get(_server),
    );
    return [
      for (final doc in snapshot.docs)
        if (doc.data()['serverTime'] case final Timestamp time)
          RemoteBackup(id: doc.id, serverTime: time.toDate()),
    ];
  }

  @override
  Future<Uint8List> downloadBackup(String id) =>
      _download(HabittSyncDocs.backupPath(uid, id), kMaxBackupBytes);

  @override
  Future<void> addBackup(
    String id,
    Uint8List payload, {
    required String deviceId,
    DateTime? supersedesUpTo,
  }) async {
    await _upload(HabittSyncDocs.backupPath(uid, id), payload);
    await _call(
      'add backup',
      _doc('backups/$id').set(
        HabittSyncDocs.backup(
          uid,
          id,
          sizeBytes: payload.length,
          deviceId: deviceId,
          supersedesUpTo: supersedesUpTo,
        ),
      ),
    );
  }

  @override
  Future<void> deleteBackups(List<String> ids) => _deleteAll('backups', ids);

  // ── Lease ───────────────────────────────────────────────────────────────

  @override
  Future<bool> takeLease(String deviceId) => _call(
    'take lease',
    _db.runTransaction((tx) async {
      final ref = _doc('sync/state');
      final data = (await tx.get(ref)).data();
      final until = data?['compactingUntil'];
      final holder = data?['compactingBy'];
      if (holder != null &&
          holder != deviceId &&
          until is Timestamp &&
          until.toDate().isAfter(DateTime.now())) {
        return false;
      }
      tx.set(ref, {
        'compactingBy': deviceId,
        'compactingUntil': Timestamp.fromDate(
          DateTime.now().add(const Duration(minutes: 2)),
        ),
      });
      return true;
    }, timeout: _limit),
  );

  @override
  Future<void> releaseLease(String deviceId) => _call(
    'release lease',
    _doc('sync/state').set({'compactingBy': null, 'compactingUntil': null}),
  );

  // ── Devices ─────────────────────────────────────────────────────────────

  @override
  Stream<List<RemoteDevice>> watchDevices({bool confirmedOnly = false}) =>
      _collection('devices')
          // also the change from "from memory" to "confirmed"
          .snapshots(includeMetadataChanges: confirmedOnly)
          .where((s) => !confirmedOnly || !s.metadata.isFromCache)
          .map(
            (snapshot) => [
              for (final doc in snapshot.docs)
                RemoteDevice(
                  id: doc.id,
                  platform: doc.data()['platform'] as String? ?? '',
                  lastSeenAt: switch (doc.data()['lastSeenAt']) {
                    final Timestamp time => time.toDate(),
                    _ => DateTime.now(),
                  },
                  encryptedLabel:
                      (doc.data()['encryptedLabel'] as Blob?)?.bytes,
                ),
            ],
          );

  @override
  Future<bool> deviceExists(String id) async =>
      (await _call('read device', _doc('devices/$id').get(_server))).exists;

  @override
  Future<void> putDevice(
    String id, {
    required String platform,
    required String appVersion,
    required Uint8List encryptedLabel,
  }) => _call(
    'write device',
    _db.runTransaction((tx) async {
      final ref = _doc('devices/$id');
      final existing = (await tx.get(ref)).data();
      tx.set(ref, {
        'deviceId': id,
        'platform': platform,
        'encryptedLabel': Blob(encryptedLabel),
        'appVersion': appVersion,
        // fixed after the first time
        'createdAt': existing?['createdAt'] ?? FieldValue.serverTimestamp(),
        'lastSeenAt': FieldValue.serverTimestamp(),
      });
    }, timeout: _limit),
  );

  @override
  Future<void> touchDevice(String id) => _call(
    'touch device',
    _doc('devices/$id').update({'lastSeenAt': FieldValue.serverTimestamp()}),
  );

  @override
  Future<void> deleteDevice(String id) =>
      _call('delete device', _doc('devices/$id').delete());

  // ── Live ────────────────────────────────────────────────────────────────

  @override
  Stream<List<RemoteDelta>> watchDeltas({DateTime? from}) => _deltasFrom(from)
      // also the change from "from memory" to "confirmed" after being offline
      .snapshots(includeMetadataChanges: true)
      .where((s) => !s.metadata.isFromCache && !s.metadata.hasPendingWrites)
      .map(_parseDeltas);

  @override
  Stream<RemoteHead?> watchHead() => _doc('sync/metadata')
      .snapshots(includeMetadataChanges: true)
      .where((d) => !d.metadata.isFromCache && !d.metadata.hasPendingWrites)
      .map(_parseHead);
}
