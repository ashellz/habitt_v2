import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:habitt/services/habitt_sync/habitt_crypto.dart';
import 'package:habitt/services/habitt_sync/habitt_key_bundle.dart';
import 'package:habitt/services/habitt_sync/pairing_store.dart';
import 'package:habitt/services/habitt_sync/recovery_code.dart';
import 'package:uuid/uuid.dart';

// Passing the Habitt Sync keys from an existing device (A) to a new one (B)
// through a server neither of them trusts.
//
// QR: B's screen shows B's public key and a 128-bit secret. Both reach A
// through its camera, never through the server, so the server can neither swap
// a key nor forge the encrypted bundle.
//
// Short code: everything travels through the server, so the user compares six
// digits on both screens. For six digits to be enough, the server must not be
// able to try keys until they happen to match. That's what the order is for:
//   1. B publishes only a hash of its public key (the commitment);
//   2. A answers with its public key;
//   3. only now does B reveal its own, and A checks it against the hash.
// Whoever sits in between has to pick both of its keys blind and gets a single
// 1-in-a-million try, which the user sees as different digits. Both devices
// have to be told the digits match: A before it hands out the keys, B before
// it accepts any (or the server could hand B keys of its own making).

/// How long a pairing session can be used.
const pairingLifetime = Duration(minutes: 5);

enum PairingFailure {
  /// Couldn't reach the server, or it refused (also: wrong device clock).
  connection,

  /// Five minutes passed.
  expired,

  /// Stopped on the other device.
  cancelledByOther,

  /// Not a Habitt pairing QR code.
  invalidQr,

  /// No waiting device with this code (typo, expired or another account).
  notFound,

  /// Something was altered on the way, or the digits didn't match.
  tampered,

  /// The keys are not the ones this account uses now.
  wrongKeys,
}

/// The protocol's calculations, free of any state or I/O.
class PairingCrypto {
  PairingCrypto._();

  /// What B publishes first: binds B to [pubB] without revealing it.
  static Future<Uint8List> commitment({
    required String uid,
    required String sessionId,
    required List<int> pubB,
  }) => HabittCrypto.sha256(
    HabittCrypto.encodeFields(['habitt-pair-commit-v1', uid, sessionId, pubB]),
  );

  /// Everything both sides must agree on. Salt of every derived value and
  /// additional data of the encrypted bundle.
  static Future<Uint8List> transcript({
    required PairingMode mode,
    required String uid,
    required String sessionId,
    required List<int> pubA,
    required List<int> pubB,
  }) => HabittCrypto.sha256(
    HabittCrypto.encodeFields([
      'habitt-pair-v1',
      mode.name,
      uid,
      sessionId,
      pubA,
      pubB,
    ]),
  );

  /// The six digits both screens show in code mode.
  static Future<String> digits({
    required List<int> sharedSecret,
    required List<int> transcript,
  }) async {
    final bytes = await HabittCrypto.hkdf(
      ikm: sharedSecret,
      salt: transcript,
      info: 'habitt-pair-digits-v1',
      length: 8,
    );
    var value = BigInt.zero;
    for (final b in bytes) {
      value = (value << 8) | BigInt.from(b);
    }
    return (value % BigInt.from(1000000)).toString().padLeft(6, '0');
  }

  static Future<Uint8List> pairKey({
    required List<int> sharedSecret,
    required List<int> transcript,
    List<int> qrSecret = const [],
  }) => HabittCrypto.hkdf(
    ikm: [...sharedSecret, ...qrSecret],
    salt: transcript,
    info: 'habitt-pair-key-v1',
  );
}

/// What the QR code on the new device contains.
class PairingQr {
  const PairingQr({
    required this.sessionId,
    required this.pubB,
    required this.secret,
  });

  static const secretLength = 16;

  final String sessionId;
  final Uint8List pubB;
  final Uint8List secret;

  static String _b64(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  String encode() =>
      'habitt://pair?v=1&sid=$sessionId&pub=${_b64(pubB)}&s=${_b64(secret)}';

  static PairingQr? tryParse(String text) {
    final uri = Uri.tryParse(text.trim());
    if (uri == null || uri.scheme != 'habitt' || uri.host != 'pair') {
      return null;
    }
    final query = uri.queryParameters;
    final sid = query['sid'] ?? '';
    if (query['v'] != '1' || !RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(sid)) {
      return null;
    }
    try {
      final pub = base64Url.decode(base64Url.normalize(query['pub'] ?? ''));
      final secret = base64Url.decode(base64Url.normalize(query['s'] ?? ''));
      if (pub.length != 32 || secret.length != secretLength) return null;
      return PairingQr(sessionId: sid, pubB: pub, secret: secret);
    } on FormatException {
      return null;
    }
  }
}

Uint8List? _decodeKey(String? text) {
  if (text == null) return null;
  try {
    final bytes = base64Decode(text);
    return bytes.length == 32 ? bytes : null;
  } on FormatException {
    return null;
  }
}

/// Shared between the two roles: one session, handled one event at a time,
/// ended by success, failure, the five minute limit or [cancel].
abstract class _PairingRole extends ChangeNotifier {
  _PairingRole(this._store, this._uid);

  final PairingStore _store;
  final String _uid;

  StreamSubscription<PairingSession?>? _subscription;
  Timer? _expiry;
  Future<void> _queue = Future.value();
  bool _ended = false;
  bool _disposed = false;

  PairingFailure? _failure;
  PairingFailure? get failure => _failure;

  String? get _sessionId;

  void _listen(String sessionId, Future<void> Function(PairingSession?) on) {
    _subscription = _store
        .watch(_uid, sessionId)
        .listen(
          (session) => _run(() => on(session)),
          onError: (Object e) => _fail(PairingFailure.connection),
        );
  }

  void _startExpiry() => _expiry = Timer(
    pairingLifetime,
    () => _fail(PairingFailure.expired, deleteSession: true),
  );

  /// Runs [step] after the ones before it, unless the pairing ended meanwhile.
  Future<void> _run(Future<void> Function() step) =>
      _queue = _queue.then((_) async {
        if (_ended) return;
        try {
          await step();
        } on HabittDecryptException {
          _fail(PairingFailure.tampered, deleteSession: true);
        } catch (e) {
          debugPrint('[HABITT_SYNC] pairing step failed: ${e.runtimeType}');
          _fail(PairingFailure.connection);
        }
      });

  void _fail(PairingFailure reason, {bool deleteSession = false}) {
    if (_ended) return;
    _failure = reason;
    _end(deleteSession: deleteSession);
    _changed();
  }

  void _end({bool deleteSession = false}) {
    _ended = true;
    _expiry?.cancel();
    _subscription?.cancel();
    final id = _sessionId;
    if (deleteSession && id != null) _deleteQuietly(id);
  }

  Future<void> _deleteQuietly(String id) async {
    try {
      await _store.delete(_uid, id);
    } catch (_) {
      // expires on the server by itself
    }
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  /// Stops and removes the session, so the other device notices.
  void cancel() {
    if (!_ended) _end(deleteSession: true);
  }

  @override
  void dispose() {
    cancel();
    _disposed = true;
    super.dispose();
  }
}

enum ReceiverStep {
  starting,

  /// The QR code or short code is on screen.
  waiting,

  /// Code mode: the user compares the digits.
  comparing,

  /// Code mode: confirmed here, not yet on the other device.
  waitingForApproval,

  /// The keys are installed.
  done,

  failed,
}

/// The new device (B): shows a QR code or short code and receives the keys.
class PairingReceiver extends _PairingRole {
  PairingReceiver({
    required PairingStore store,
    required String uid,
    required this.mode,
    required this.install,
  }) : super(store, uid);

  final PairingMode mode;

  /// Checks the received keys against the account and saves them. Returns
  /// false when they are not the account's keys.
  final Future<bool> Function(HabittKeyBundle bundle) install;

  ReceiverStep _step = ReceiverStep.starting;
  ReceiverStep get step => failure != null ? ReceiverStep.failed : _step;

  /// Content of the QR code (QR mode), once [ReceiverStep.waiting].
  String? get qrData => _qr?.encode();
  PairingQr? _qr;

  /// The 8 characters to type on the other device (code mode).
  String? get code => _code;
  String? _code;

  /// Six digits to compare (code mode), from [ReceiverStep.comparing] on.
  String? get digits => _digits;
  String? _digits;

  @override
  String? _sessionId;

  late final X25519KeyPair _keys;

  // Fixed when they first arrive; a later change means tampering.
  Uint8List? _pubA;
  Uint8List? _transcript;
  Uint8List? _shared;
  SealedData? _payload;
  bool _confirmed = false;

  Future<void> start() => _run(() async {
    final id = const Uuid().v4();
    _keys = await HabittCrypto.newX25519KeyPair();
    final PairingSession session;
    if (mode == PairingMode.qr) {
      _qr = PairingQr(
        sessionId: id,
        pubB: _keys.publicKey,
        secret: HabittCrypto.randomBytes(PairingQr.secretLength),
      );
      session = PairingSession(
        id: id,
        mode: mode,
        phase: PairingPhase.waiting,
      );
    } else {
      _code = CrockfordBase32.random(8);
      session = PairingSession(
        id: id,
        mode: mode,
        phase: PairingPhase.waiting,
        code: _code,
        commitB: base64Encode(
          await PairingCrypto.commitment(
            uid: _uid,
            sessionId: id,
            pubB: _keys.publicKey,
          ),
        ),
      );
    }
    await _store.create(_uid, session, pairingLifetime);
    _sessionId = id;
    if (_ended) {
      // cancelled while it was being created
      await _deleteQuietly(id);
      return;
    }
    _startExpiry();
    _listen(id, _onSession);
    _step = ReceiverStep.waiting;
    _changed();
  });

  Future<void> _onSession(PairingSession? session) async {
    if (session == null) return _fail(PairingFailure.cancelledByOther);
    if (session.phase == PairingPhase.waiting) return;

    final pubA = _decodeKey(session.pubA);
    if (pubA == null) throw const HabittDecryptException();
    if (_pubA == null) {
      // In code mode the key has to come before anything else: the digits
      // are worthless once pubB is known and pubA can still be chosen.
      if (mode == PairingMode.code && session.phase != PairingPhase.joined) {
        throw const HabittDecryptException();
      }
      _pubA = pubA;
      _shared = await _keys.sharedSecretWith(pubA);
      _transcript = await PairingCrypto.transcript(
        mode: mode,
        uid: _uid,
        sessionId: session.id,
        pubA: pubA,
        pubB: _keys.publicKey,
      );
      if (mode == PairingMode.code) {
        await _store.advance(_uid, session.id, PairingPhase.revealed, {
          'pubB': base64Encode(_keys.publicKey),
        });
        _digits = await PairingCrypto.digits(
          sharedSecret: _shared!,
          transcript: _transcript!,
        );
        _step = ReceiverStep.comparing;
        _changed();
      }
    } else if (!listEquals(_pubA, pubA)) {
      throw const HabittDecryptException();
    }

    if (session.phase == PairingPhase.delivered) {
      _payload = session.payload ?? (throw const HabittDecryptException());
      await _openPayload();
    }
  }

  /// The user says both screens show the same digits.
  Future<void> confirmDigits() => _run(() async {
    if (_step != ReceiverStep.comparing) return;
    _confirmed = true;
    _step = ReceiverStep.waitingForApproval;
    _changed();
    await _openPayload();
  });

  /// The user says the digits differ.
  void rejectDigits() => _fail(PairingFailure.tampered, deleteSession: true);

  Future<void> _openPayload() async {
    final payload = _payload;
    if (payload == null) return;
    if (mode == PairingMode.code && !_confirmed) return;
    final HabittKeyBundle bundle;
    try {
      bundle = HabittKeyBundle.decode(
        await HabittCrypto.open(
          payload,
          key: await PairingCrypto.pairKey(
            sharedSecret: _shared!,
            transcript: _transcript!,
            qrSecret: _qr?.secret ?? const [],
          ),
          aad: _transcript!,
        ),
      );
    } on FormatException {
      throw const HabittDecryptException();
    }
    if (_ended) return;
    if (!await install(bundle)) {
      return _fail(PairingFailure.wrongKeys, deleteSession: true);
    }
    _step = ReceiverStep.done;
    _end(deleteSession: true);
    _changed();
  }
}

enum SenderStep {
  /// Ready for a QR code or a typed code.
  idle,

  /// Talking to the other device.
  connecting,

  /// Code mode: the user compares the digits.
  comparing,

  /// The encrypted keys are on their way.
  done,

  failed,
}

/// An existing device (A): hands its keys to a new one.
class PairingSender extends _PairingRole {
  PairingSender({
    required PairingStore store,
    required String uid,
    required this.bundle,
  }) : super(store, uid);

  final HabittKeyBundle bundle;

  SenderStep _step = SenderStep.idle;
  SenderStep get step => failure != null ? SenderStep.failed : _step;

  /// Six digits to compare (code mode).
  String? get digits => _digits;
  String? _digits;

  @override
  String? _sessionId;

  late final X25519KeyPair _keys;
  Uint8List? _commitB;
  Uint8List? _transcript;
  Uint8List? _shared;

  /// QR mode: the camera read [text] off the new device's screen.
  Future<void> sendToQr(String text) => _run(() async {
    if (_step != SenderStep.idle) return;
    final qr = PairingQr.tryParse(text);
    if (qr == null) return _fail(PairingFailure.invalidQr);
    _connecting();
    final session = await _store.read(_uid, qr.sessionId);
    if (session == null ||
        session.mode != PairingMode.qr ||
        session.phase != PairingPhase.waiting) {
      return _fail(PairingFailure.notFound);
    }
    _sessionId = session.id;
    _keys = await HabittCrypto.newX25519KeyPair();
    _shared = await _keys.sharedSecretWith(qr.pubB);
    _transcript = await PairingCrypto.transcript(
      mode: PairingMode.qr,
      uid: _uid,
      sessionId: session.id,
      pubA: _keys.publicKey,
      pubB: qr.pubB,
    );
    await _deliver(
      qrSecret: qr.secret,
      extra: {'pubA': base64Encode(_keys.publicKey)},
    );
  });

  /// Code mode: the user typed the 8 characters shown on the new device.
  Future<void> joinCode(String input) => _run(() async {
    if (_step != SenderStep.idle) return;
    final code = CrockfordBase32.normalize(input);
    if (code.length != 8 || CrockfordBase32.decode(code) == null) {
      return _fail(PairingFailure.notFound);
    }
    _connecting();
    final session = await _store.findByCode(_uid, code);
    _commitB = _decodeKey(session?.commitB);
    if (session == null || session.mode != PairingMode.code) {
      return _fail(PairingFailure.notFound);
    }
    if (_commitB == null) throw const HabittDecryptException();
    _sessionId = session.id;
    _keys = await HabittCrypto.newX25519KeyPair();
    await _store.advance(_uid, session.id, PairingPhase.joined, {
      'pubA': base64Encode(_keys.publicKey),
    });
    if (_ended) return;
    _startExpiry();
    _listen(session.id, _onSession);
  });

  Future<void> _onSession(PairingSession? session) async {
    if (session == null) return _fail(PairingFailure.cancelledByOther);
    if (session.phase != PairingPhase.revealed || _transcript != null) return;
    final pubB = _decodeKey(session.pubB);
    if (pubB == null ||
        !listEquals(
          await PairingCrypto.commitment(
            uid: _uid,
            sessionId: session.id,
            pubB: pubB,
          ),
          _commitB,
        )) {
      throw const HabittDecryptException();
    }
    _shared = await _keys.sharedSecretWith(pubB);
    _transcript = await PairingCrypto.transcript(
      mode: PairingMode.code,
      uid: _uid,
      sessionId: session.id,
      pubA: _keys.publicKey,
      pubB: pubB,
    );
    _digits = await PairingCrypto.digits(
      sharedSecret: _shared!,
      transcript: _transcript!,
    );
    _step = SenderStep.comparing;
    _changed();
  }

  /// The user says both screens show the same digits: hand over the keys.
  Future<void> approve() => _run(() async {
    if (_step != SenderStep.comparing) return;
    _connecting();
    await _deliver();
  });

  /// The user says the digits differ.
  void reject() => _fail(PairingFailure.tampered, deleteSession: true);

  void _connecting() {
    _step = SenderStep.connecting;
    _changed();
  }

  Future<void> _deliver({
    List<int> qrSecret = const [],
    Map<String, String> extra = const {},
  }) async {
    final sealed = await HabittCrypto.seal(
      bundle.encode(),
      key: await PairingCrypto.pairKey(
        sharedSecret: _shared!,
        transcript: _transcript!,
        qrSecret: qrSecret,
      ),
      aad: _transcript!,
    );
    if (_ended) return;
    await _store.advance(_uid, _sessionId!, PairingPhase.delivered, {
      ...extra,
      ...sealed.toMap(),
    });
    _step = SenderStep.done;
    _end();
    _changed();
  }
}
