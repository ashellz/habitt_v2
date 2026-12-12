import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:habitt/services/habitt_sync/habitt_crypto.dart';
import 'package:habitt/services/habitt_sync/recovery_code.dart';

/// The public half of a [HabittKeyBundle], published to
/// `users/{uid}/public/keys`.
class HabittPublicKeys {
  const HabittPublicKeys({
    required this.pubEnc,
    required this.pubSig,
    required this.keyVersion,
  });

  /// base64 X25519 and Ed25519 public keys.
  final String pubEnc;
  final String pubSig;
  final int keyVersion;

  @override
  bool operator ==(Object other) =>
      other is HabittPublicKeys &&
      other.pubEnc == pubEnc &&
      other.pubSig == pubSig &&
      other.keyVersion == keyVersion;

  @override
  int get hashCode => Object.hash(pubEnc, pubSig, keyVersion);
}

/// All secret keys of one Habitt Sync vault. Only ever leaves the device
/// encrypted: wrapped by the Recovery Code, or inside a pairing session.
class HabittKeyBundle {
  HabittKeyBundle({
    required this.keyVersion,
    required this.dk,
    required this.ikEncPriv,
    required this.ikSigPriv,
    this.recoveryCode,
  });

  static const _bundleVersion = 1;

  final int keyVersion;

  /// AES-256 key that encrypts all synced data.
  final Uint8List dk;

  /// X25519 and Ed25519 private seeds, for sharing later on.
  final Uint8List ikEncPriv;
  final Uint8List ikSigPriv;

  /// Kept with the keys so a paired device can show it again. Opens nothing
  /// the bundle itself doesn't already open.
  final RecoveryCode? recoveryCode;

  factory HabittKeyBundle.generate({int keyVersion = 1}) => HabittKeyBundle(
    keyVersion: keyVersion,
    dk: HabittCrypto.randomBytes(32),
    ikEncPriv: HabittCrypto.randomBytes(32),
    ikSigPriv: HabittCrypto.randomBytes(32),
    recoveryCode: RecoveryCode.generate(),
  );

  HabittKeyBundle withRecoveryCode(RecoveryCode code) => HabittKeyBundle(
    keyVersion: keyVersion,
    dk: dk,
    ikEncPriv: ikEncPriv,
    ikSigPriv: ikSigPriv,
    recoveryCode: code,
  );

  Uint8List encode({bool includeRecoveryCode = true}) => utf8.encode(
    jsonEncode({
      'bundleVersion': _bundleVersion,
      'keyVersion': keyVersion,
      'dk': base64Encode(dk),
      'ikEncPriv': base64Encode(ikEncPriv),
      'ikSigPriv': base64Encode(ikSigPriv),
      if (includeRecoveryCode && recoveryCode != null)
        'recoveryCode': base64Encode(recoveryCode!.entropy),
    }),
  );

  /// Throws [FormatException] for anything that isn't a complete bundle.
  factory HabittKeyBundle.decode(List<int> bytes) {
    final map = jsonDecode(utf8.decode(bytes));
    if (map is! Map<String, dynamic> ||
        map['bundleVersion'] != _bundleVersion) {
      throw const FormatException('unknown key bundle');
    }
    final version = map['keyVersion'];
    if (version is! int || version < 1) {
      throw const FormatException('bad key version');
    }
    Uint8List key(String name, [int length = 32]) {
      final value = map[name];
      if (value is! String) throw FormatException('missing $name');
      final decoded = base64Decode(value);
      if (decoded.length != length) throw FormatException('bad $name');
      return decoded;
    }

    return HabittKeyBundle(
      keyVersion: version,
      dk: key('dk'),
      ikEncPriv: key('ikEncPriv'),
      ikSigPriv: key('ikSigPriv'),
      recoveryCode:
          map['recoveryCode'] == null
              ? null
              : RecoveryCode.fromEntropy(
                key('recoveryCode', RecoveryCode.entropyLength),
              ),
    );
  }

  Future<HabittPublicKeys> publicKeys() async {
    final enc = await HabittCrypto.newX25519KeyPair(ikEncPriv);
    final sig = await Ed25519().newKeyPairFromSeed(ikSigPriv);
    final sigPub = await sig.extractPublicKey();
    return HabittPublicKeys(
      pubEnc: base64Encode(enc.publicKey),
      pubSig: base64Encode(sigPub.bytes),
      keyVersion: keyVersion,
    );
  }

  /// Ed25519 signature tying the encryption key to this account, base64.
  Future<String> signPublicKeys(String uid) async {
    final keys = await publicKeys();
    final signature = await Ed25519().sign(
      signedMessage(uid, keys),
      keyPair: await Ed25519().newKeyPairFromSeed(ikSigPriv),
    );
    return base64Encode(signature.bytes);
  }

  @visibleForTesting
  static Uint8List signedMessage(String uid, HabittPublicKeys keys) =>
      HabittCrypto.encodeFields([
        'habitt-public-keys-v1',
        uid,
        '${keys.keyVersion}',
        base64Decode(keys.pubEnc),
      ]);

  // Keys must never end up in a log by accident.
  @override
  String toString() => 'HabittKeyBundle(v$keyVersion)';
}
