import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:habitt/services/habitt_sync/habitt_crypto.dart';
import 'package:habitt/services/habitt_sync/habitt_key_bundle.dart';
import 'package:habitt/services/habitt_sync/pairing.dart';
import 'package:habitt/services/habitt_sync/pairing_store.dart';
import 'package:habitt/services/habitt_sync/recovery_code.dart';

import '../../fixtures/habitt_sync_vectors.dart';

Uint8List _range(int start, int length) =>
    Uint8List.fromList(List.generate(length, (i) => start + i));

typedef _V = HabittSyncVectors;

void main() {
  final bundle = HabittKeyBundle(
    keyVersion: 1,
    dk: _range(0x00, 32),
    ikEncPriv: _range(0x20, 32),
    ikSigPriv: _range(0x40, 32),
  );
  final code = RecoveryCode.fromEntropy(_range(0x60, 16));

  group('Recovery Code', () {
    test('matches the fixed vector both ways', () {
      expect(code.formatted, _V.recoveryCode);
      expect(RecoveryCode.tryParse(_V.recoveryCode)!.entropy, code.entropy);
    });

    test('is 28 characters in 7 groups of 4 and survives a round trip', () {
      for (var i = 0; i < 50; i++) {
        final random = RecoveryCode.generate();
        expect(
          random.formatted,
          matches(
            RegExp(r'^([0-9A-HJKMNP-TV-Z]{4}-){6}[0-9A-HJKMNP-TV-Z]{4}$'),
          ),
        );
        expect(
          RecoveryCode.tryParse(random.formatted)!.entropy,
          random.entropy,
        );
      }
    });

    test('forgives case, spacing and look-alike characters', () {
      final sloppy = _V.recoveryCode
          .toLowerCase()
          .replaceAll('-', ' ')
          .replaceAll('1', 'l')
          .replaceAll('0', 'o');
      expect(RecoveryCode.tryParse(sloppy)!.entropy, code.entropy);
    });

    test('rejects typos, wrong lengths and foreign characters', () {
      expect(RecoveryCode.tryParse(''), isNull);
      expect(RecoveryCode.tryParse(_V.recoveryCode.substring(1)), isNull);
      expect(RecoveryCode.tryParse('${_V.recoveryCode}0'), isNull);
      expect(
        RecoveryCode.tryParse(_V.recoveryCode.replaceFirst('C', 'U')),
        isNull,
      );
      // two swapped characters
      expect(
        RecoveryCode.tryParse(_V.recoveryCode.replaceFirst('C1GP', 'C1PG')),
        isNull,
      );
      // the last character carries 4 unused bits that must be zero
      expect(
        RecoveryCode.tryParse('${_V.recoveryCode.substring(0, 33)}1'),
        isNull,
      );
    });
  });

  group('key bundle', () {
    test('derives and signs the public keys of the fixed vector', () async {
      final keys = await bundle.publicKeys();
      expect(keys.pubEnc, _V.pubEnc);
      expect(keys.pubSig, _V.pubSig);
      expect(await bundle.signPublicKeys(_V.uid), _V.keySig);
      expect(
        await Ed25519().verify(
          HabittKeyBundle.signedMessage('someone-else', keys),
          signature: Signature(
            base64Decode(_V.keySig),
            publicKey: SimplePublicKey(
              base64Decode(_V.pubSig),
              type: KeyPairType.ed25519,
            ),
          ),
        ),
        isFalse,
      );
    });

    test('round trips, and refuses incomplete data', () {
      final copy = HabittKeyBundle.decode(
        bundle.withRecoveryCode(code).encode(),
      );
      expect(copy.dk, bundle.dk);
      expect(copy.ikEncPriv, bundle.ikEncPriv);
      expect(copy.ikSigPriv, bundle.ikSigPriv);
      expect(copy.recoveryCode!.entropy, code.entropy);
      expect(
        () => HabittKeyBundle.decode(utf8.encode('{"bundleVersion":1}')),
        throwsFormatException,
      );
      final shortKey = utf8
          .decode(bundle.encode())
          .replaceFirst(base64Encode(bundle.dk), 'AAAA');
      expect(
        () => HabittKeyBundle.decode(utf8.encode(shortKey)),
        throwsFormatException,
      );
    });
  });

  group('wrapping with the Recovery Code', () {
    test('matches the fixed vector', () async {
      final wrapped = await HabittKeyManager.wrapForRecovery(
        _V.uid,
        bundle,
        code,
        salt: _range(0x80, 16),
        nonce: _range(0x90, 12),
      );
      expect(wrapped.data.ciphertext, _V.recoveryCiphertext);
      expect(wrapped.data.tag, _V.recoveryTag);
    });

    test('opens with the right code only, for the right account', () async {
      final wrapped = await HabittKeyManager.wrapForRecovery(
        _V.uid,
        bundle,
        code,
      );
      final opened = await HabittKeyManager.unwrapWithRecovery(
        _V.uid,
        wrapped,
        code,
      );
      expect(opened.dk, bundle.dk);
      expect(opened.recoveryCode!.entropy, code.entropy);
      await expectLater(
        HabittKeyManager.unwrapWithRecovery(
          _V.uid,
          wrapped,
          RecoveryCode.generate(),
        ),
        throwsA(isA<HabittDecryptException>()),
      );
      await expectLater(
        HabittKeyManager.unwrapWithRecovery('user-2', wrapped, code),
        throwsA(isA<HabittDecryptException>()),
      );
    });
  });

  group('pairing values', () {
    Future<Uint8List> transcript(
      PairingMode mode, {
      String uid = _V.uid,
      String sessionId = _V.sessionId,
      String pubA = _V.pubA,
      String pubB = _V.pubB,
    }) => PairingCrypto.transcript(
      mode: mode,
      uid: uid,
      sessionId: sessionId,
      pubA: base64Decode(pubA),
      pubB: base64Decode(pubB),
    );

    test('match the fixed vectors on both sides', () async {
      final a = await HabittCrypto.newX25519KeyPair(_range(0xa0, 32));
      final b = await HabittCrypto.newX25519KeyPair(_range(0xc0, 32));
      expect(base64Encode(a.publicKey), _V.pubA);
      expect(base64Encode(b.publicKey), _V.pubB);
      final shared = await a.sharedSecretWith(b.publicKey);
      expect(base64Encode(shared), _V.sharedSecret);
      expect(await b.sharedSecretWith(a.publicKey), shared);

      final commitment = await PairingCrypto.commitment(
        uid: _V.uid,
        sessionId: _V.sessionId,
        pubB: b.publicKey,
      );
      expect(base64Encode(commitment), _V.commitment);

      final t = await transcript(PairingMode.code);
      expect(base64Encode(t), _V.transcriptCode);
      expect(
        await PairingCrypto.digits(sharedSecret: shared, transcript: t),
        _V.digits,
      );
      final codeKey = await PairingCrypto.pairKey(
        sharedSecret: shared,
        transcript: t,
      );
      expect(base64Encode(codeKey), _V.pairKeyCode);
      final qrKey = await PairingCrypto.pairKey(
        sharedSecret: shared,
        transcript: await transcript(PairingMode.qr),
        qrSecret: _range(0xe0, 16),
      );
      expect(base64Encode(qrKey), _V.pairKeyQr);
    });

    test('depend on mode, account, session and both public keys', () async {
      final all = [
        await transcript(PairingMode.code),
        await transcript(PairingMode.qr),
        await transcript(PairingMode.code, uid: 'user-2'),
        await transcript(PairingMode.code, sessionId: 'session-2'),
        await transcript(PairingMode.code, pubA: _V.pubEnc),
        await transcript(PairingMode.code, pubB: _V.pubEnc),
      ].map(base64Encode);
      expect(all.toSet(), hasLength(6));
    });

    test('a key that forces a known secret is refused', () async {
      final a = await HabittCrypto.newX25519KeyPair();
      await expectLater(
        a.sharedSecretWith(Uint8List(32)),
        throwsA(isA<HabittDecryptException>()),
      );
    });

    test('QR content round trips and rejects anything else', () {
      final qr = PairingQr(
        sessionId: 'abc-123',
        pubB: base64Decode(_V.pubB),
        secret: _range(0xe0, 16),
      );
      final text = qr.encode();
      final parsed = PairingQr.tryParse(text)!;
      expect(parsed.sessionId, 'abc-123');
      expect(parsed.pubB, qr.pubB);
      expect(parsed.secret, qr.secret);
      for (final bad in [
        '',
        'https://example.com',
        'habitt://widget/home',
        text.replaceFirst('v=1', 'v=2'),
        text.replaceFirst('sid=abc-123', 'sid=a/b'),
        text.substring(0, text.length - 4),
      ]) {
        expect(PairingQr.tryParse(bad), isNull, reason: bad);
      }
    });
  });

  test('fields are joined unambiguously', () {
    expect(
      HabittCrypto.encodeFields(['ab', 'c']),
      isNot(HabittCrypto.encodeFields(['a', 'bc'])),
    );
  });

  test('altered ciphertext, tag, nonce or context is refused', () async {
    final key = HabittCrypto.randomBytes(32);
    final good = await HabittCrypto.seal([1, 2, 3], key: key, aad: [9]);
    expect(await HabittCrypto.open(good, key: key, aad: [9]), [1, 2, 3]);

    String flip(String text) {
      final bytes = base64Decode(text);
      bytes[0] ^= 1;
      return base64Encode(bytes);
    }

    SealedData changed(String field) {
      final map = good.toMap();
      map[field] = flip(map[field]!);
      return SealedData.fromMap(map)!;
    }

    for (final (data, aad) in [
      (good, [8]),
      (changed('nonce'), [9]),
      (changed('ciphertext'), [9]),
      (changed('tag'), [9]),
      (const SealedData(nonce: '!', ciphertext: 'AA==', tag: 'AA=='), [9]),
    ]) {
      await expectLater(
        HabittCrypto.open(data, key: key, aad: aad),
        throwsA(isA<HabittDecryptException>()),
      );
    }
  });
}
