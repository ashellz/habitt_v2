import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:habitt/services/habitt_sync/habitt_crypto.dart';

enum PairingMode { qr, code }

/// Where a pairing session stands. The security rules only let it move
/// forward, and each step may only add the fields named here.
enum PairingPhase {
  /// Created by the new device (code mode: with [PairingSession.commitB]).
  waiting,

  /// Code mode: the existing device added its public key, `pubA`.
  joined,

  /// Code mode: the new device then revealed its own, `pubB`.
  revealed,

  /// The existing device added the encrypted key bundle (and, in QR mode,
  /// `pubA`).
  delivered,
}

/// One `users/{uid}/pairing/{id}` document. Keys are base64.
class PairingSession {
  const PairingSession({
    required this.id,
    required this.mode,
    required this.phase,
    this.code,
    this.commitB,
    this.pubA,
    this.pubB,
    this.payload,
  });

  final String id;
  final PairingMode mode;
  final PairingPhase phase;
  final String? code;
  final String? commitB;
  final String? pubA;
  final String? pubB;
  final SealedData? payload;

  /// Null for a document that isn't a valid session.
  static PairingSession? fromMap(String id, Map<String, dynamic> map) {
    final mode = PairingMode.values.asNameMap()[map['mode']];
    final phase = PairingPhase.values.asNameMap()[map['state']];
    if (mode == null || phase == null) return null;
    String? text(String key) => map[key] is String ? map[key] as String : null;
    return PairingSession(
      id: id,
      mode: mode,
      phase: phase,
      code: text('code'),
      commitB: text('commitB'),
      pubA: text('pubA'),
      pubB: text('pubB'),
      payload: SealedData.fromMap(map),
    );
  }

  Map<String, String> toMap() => {
    'mode': mode.name,
    'state': phase.name,
    if (code != null) 'code': code!,
    if (commitB != null) 'commitB': commitB!,
    if (pubA != null) 'pubA': pubA!,
    if (pubB != null) 'pubB': pubB!,
    ...?payload?.toMap(),
  };
}

/// The server's side of pairing: a mailbox both devices can reach. It is never
/// trusted, see `pairing.dart`.
abstract class PairingStore {
  Future<void> create(String uid, PairingSession session, Duration lifetime);

  /// Every change of the session; null once it is deleted.
  Stream<PairingSession?> watch(String uid, String id);

  Future<PairingSession?> read(String uid, String id);

  /// The waiting session showing [code], if any.
  Future<PairingSession?> findByCode(String uid, String code);

  /// Moves the session on to [phase], adding [fields].
  Future<void> advance(
    String uid,
    String id,
    PairingPhase phase,
    Map<String, String> fields,
  );

  Future<void> delete(String uid, String id);
}

class FirestorePairingStore implements PairingStore {
  FirestorePairingStore([FirebaseFirestore? firestore])
    : _db = firestore ?? FirebaseFirestore.instance;

  static const _timeout = Duration(seconds: 20);
  static const _server = GetOptions(source: Source.server);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _sessions(String uid) =>
      _db.collection('users/$uid/pairing');

  static PairingSession? _parse(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return data == null ? null : PairingSession.fromMap(doc.id, data);
  }

  @override
  Future<void> create(String uid, PairingSession session, Duration lifetime) =>
      _sessions(uid)
          .doc(session.id)
          .set({
            ...session.toMap(),
            'createdAt': FieldValue.serverTimestamp(),
            'expiresAt': Timestamp.fromDate(DateTime.now().add(lifetime)),
          })
          .timeout(_timeout);

  @override
  Stream<PairingSession?> watch(String uid, String id) => _sessions(uid)
      .doc(id)
      .snapshots()
      // before the first answer from the server there is nothing to go by
      .where((doc) => doc.exists || !doc.metadata.isFromCache)
      .map(_parse);

  @override
  Future<PairingSession?> read(String uid, String id) async =>
      _parse(await _sessions(uid).doc(id).get(_server).timeout(_timeout));

  @override
  Future<PairingSession?> findByCode(String uid, String code) async {
    final found = await _sessions(uid)
        .where('code', isEqualTo: code)
        .limit(5)
        .get(_server)
        .timeout(_timeout);
    for (final doc in found.docs) {
      final session = _parse(doc);
      if (session?.phase == PairingPhase.waiting) return session;
    }
    return null;
  }

  @override
  Future<void> advance(
    String uid,
    String id,
    PairingPhase phase,
    Map<String, String> fields,
  ) => _sessions(
    uid,
  ).doc(id).update({'state': phase.name, ...fields}).timeout(_timeout);

  @override
  Future<void> delete(String uid, String id) =>
      _sessions(uid).doc(id).delete().timeout(_timeout);
}
