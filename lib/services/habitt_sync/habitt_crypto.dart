import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// AES-256-GCM output, with every part base64 encoded as it is stored.
class SealedData {
  const SealedData({
    required this.nonce,
    required this.ciphertext,
    required this.tag,
  });

  final String nonce;
  final String ciphertext;
  final String tag;

  static SealedData? fromMap(Map<String, dynamic> map) {
    final nonce = map['nonce'];
    final ciphertext = map['ciphertext'];
    final tag = map['tag'];
    if (nonce is! String || ciphertext is! String || tag is! String) {
      return null;
    }
    return SealedData(nonce: nonce, ciphertext: ciphertext, tag: tag);
  }

  Map<String, String> toMap() => {
    'nonce': nonce,
    'ciphertext': ciphertext,
    'tag': tag,
  };
}

/// The data could not be decrypted: wrong key, or it was altered.
class HabittDecryptException implements Exception {
  const HabittDecryptException();

  @override
  String toString() => 'HabittDecryptException';
}

/// The few primitives Habitt Sync is built on. The exact byte formats are
/// listed in openspec/changes/add-habitt-sync/design.md (Phase 1 notes).
class HabittCrypto {
  HabittCrypto._();

  static final _rng = Random.secure();
  static final _aes = AesGcm.with256bits();
  static final _x25519 = X25519();

  static Uint8List randomBytes(int length) =>
      Uint8List.fromList(List.generate(length, (_) => _rng.nextInt(256)));

  /// Joins [fields] (strings or bytes) unambiguously: each one is preceded by
  /// its length, so moving a byte from one field to the next changes the
  /// result.
  static Uint8List encodeFields(List<Object> fields) {
    final out = BytesBuilder();
    for (final field in fields) {
      final bytes = switch (field) {
        String s => utf8.encode(s),
        List<int> b => b,
        _ => throw ArgumentError.value(field, 'fields'),
      };
      out.add(
        (ByteData(4)..setUint32(0, bytes.length)).buffer.asUint8List(),
      );
      out.add(bytes);
    }
    return out.toBytes();
  }

  static Future<Uint8List> sha256(List<int> data) async =>
      Uint8List.fromList((await Sha256().hash(data)).bytes);

  static Future<Uint8List> hkdf({
    required List<int> ikm,
    required List<int> salt,
    required String info,
    int length = 32,
  }) async {
    final key = await Hkdf(
      hmac: Hmac.sha256(),
      outputLength: length,
    ).deriveKey(
      secretKey: SecretKey(ikm),
      nonce: salt,
      info: utf8.encode(info),
    );
    return Uint8List.fromList(await key.extractBytes());
  }

  static Future<SealedData> seal(
    List<int> clear, {
    required List<int> key,
    required List<int> aad,
    List<int>? nonce,
  }) async {
    final box = await _aes.encrypt(
      clear,
      secretKey: SecretKey(key),
      nonce: nonce ?? randomBytes(12),
      aad: aad,
    );
    return SealedData(
      nonce: base64Encode(box.nonce),
      ciphertext: base64Encode(box.cipherText),
      tag: base64Encode(box.mac.bytes),
    );
  }

  /// Throws [HabittDecryptException] when [key] is wrong or anything in
  /// [data] or [aad] was changed.
  static Future<Uint8List> open(
    SealedData data, {
    required List<int> key,
    required List<int> aad,
  }) async {
    try {
      final nonce = base64Decode(data.nonce);
      final tag = base64Decode(data.tag);
      if (nonce.length != 12 || tag.length != 16) {
        throw const HabittDecryptException();
      }
      final clear = await _aes.decrypt(
        SecretBox(base64Decode(data.ciphertext), nonce: nonce, mac: Mac(tag)),
        secretKey: SecretKey(key),
        aad: aad,
      );
      return Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      throw const HabittDecryptException();
    } on FormatException {
      throw const HabittDecryptException();
    }
  }

  static Future<X25519KeyPair> newX25519KeyPair([List<int>? seed]) =>
      X25519KeyPair.fromSeed(seed ?? randomBytes(32));

  static Future<Uint8List> _sharedSecret(
    SimpleKeyPair own,
    List<int> peerPublicKey,
  ) async {
    if (peerPublicKey.length != 32) throw const HabittDecryptException();
    final secret = await _x25519.sharedSecretKey(
      keyPair: own,
      remotePublicKey: SimplePublicKey(
        peerPublicKey,
        type: KeyPairType.x25519,
      ),
    );
    final bytes = Uint8List.fromList(await secret.extractBytes());
    // A handful of malformed public keys force the result to all zeroes,
    // whatever our private key is. Never accept that as a secret.
    if (bytes.every((b) => b == 0)) throw const HabittDecryptException();
    return bytes;
  }
}

/// An X25519 key pair with its public key at hand.
class X25519KeyPair {
  X25519KeyPair._(this._pair, this.publicKey);

  final SimpleKeyPair _pair;
  final Uint8List publicKey;

  static Future<X25519KeyPair> fromSeed(List<int> seed) async {
    final pair = await HabittCrypto._x25519.newKeyPairFromSeed(seed);
    final pub = await pair.extractPublicKey();
    return X25519KeyPair._(pair, Uint8List.fromList(pub.bytes));
  }

  Future<Uint8List> sharedSecretWith(List<int> peerPublicKey) =>
      HabittCrypto._sharedSecret(_pair, peerPublicKey);
}
