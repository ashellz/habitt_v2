import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/services/habitt_sync/habitt_crypto.dart';
import 'package:habitt/services/habitt_sync/habitt_key_bundle.dart';
import 'package:habitt/services/habitt_sync/pairing.dart';
import 'package:habitt/services/habitt_sync/pairing_store.dart';

import '../../fixtures/habitt_sync_fakes.dart';

const _uid = 'user-1';

void main() {
  late FakePairingStore server;
  late HabittKeyBundle bundle;
  late List<HabittKeyBundle> installed;

  setUp(() {
    server = FakePairingStore();
    bundle = HabittKeyBundle.generate();
    installed = [];
  });

  PairingReceiver receiver(PairingMode mode, {bool accept = true}) {
    final r = PairingReceiver(
      store: server,
      uid: _uid,
      mode: mode,
      install: (b) async {
        if (accept) installed.add(b);
        return accept;
      },
    );
    addTearDown(r.dispose);
    return r;
  }

  PairingSender sender({FakePairingStore? on, HabittKeyBundle? keys}) {
    final s = PairingSender(
      store: on ?? server,
      uid: _uid,
      bundle: keys ?? bundle,
    );
    addTearDown(s.dispose);
    return s;
  }

  Future<void> until(Listenable source, bool Function() ready) async {
    final done = Completer<void>();
    void check() {
      if (ready() && !done.isCompleted) done.complete();
    }

    source.addListener(check);
    check();
    await done.future.timeout(const Duration(seconds: 10));
    source.removeListener(check);
  }

  Future<void> receiverAt(PairingReceiver r, ReceiverStep step) =>
      until(r, () => r.step == step);
  Future<void> senderAt(PairingSender s, SenderStep step) =>
      until(s, () => s.step == step);

  /// Lets queued work run, for checking that nothing happens.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 300));

  String flipped(String text) {
    final bytes = base64Decode(text);
    bytes[0] ^= 1;
    return base64Encode(bytes);
  }

  group('QR', () {
    test('hands over the keys and removes the session', () async {
      final b = receiver(PairingMode.qr);
      await b.start();
      // nothing about the keys or the secret reaches the server
      expect(server.sessions.values.single.toMap(), {
        'mode': 'qr',
        'state': 'waiting',
      });
      final a = sender();
      await a.sendToQr(b.qrData!);
      expect(a.step, SenderStep.done);
      await receiverAt(b, ReceiverStep.done);
      expect(installed.single.encode(), bundle.encode());
      expect(server.sessions, isEmpty);
    });

    for (final field in ['pubA', 'nonce', 'ciphertext', 'tag']) {
      test('altered $field is refused and installs nothing', () async {
        final b = receiver(PairingMode.qr);
        await b.start();
        final id = server.sessions.keys.single;
        // the server holds the answer back, changes it, then passes it on
        final held = FakePairingStore();
        held.sessions[id] = server.sessions[id]!;
        await sender(on: held).sendToQr(b.qrData!);
        final answer = held.sessions[id]!.toMap();
        server.tamper(id, {...answer, field: flipped(answer[field]!)});
        await receiverAt(b, ReceiverStep.failed);
        expect(b.failure, PairingFailure.tampered);
        expect(installed, isEmpty);
      });
    }

    test('keys forged without the QR secret are refused', () async {
      final b = receiver(PairingMode.qr);
      await b.start();
      final qr = PairingQr.tryParse(b.qrData!)!;
      final forger = sender(keys: HabittKeyBundle.generate());
      await forger.sendToQr(
        PairingQr(
          sessionId: qr.sessionId,
          pubB: qr.pubB,
          secret: HabittCrypto.randomBytes(16),
        ).encode(),
      );
      await receiverAt(b, ReceiverStep.failed);
      expect(b.failure, PairingFailure.tampered);
      expect(installed, isEmpty);
    });

    test('rejects other QR codes and sessions that are gone', () async {
      final a = sender();
      await a.sendToQr('https://example.com');
      expect(a.failure, PairingFailure.invalidQr);

      final b = receiver(PairingMode.qr);
      await b.start();
      server.sessions.clear();
      final late = sender();
      await late.sendToQr(b.qrData!);
      expect(late.failure, PairingFailure.notFound);
    });

    test('a QR code works once', () async {
      final b = receiver(PairingMode.qr);
      await b.start();
      final qr = b.qrData!;
      await sender().sendToQr(qr);
      await receiverAt(b, ReceiverStep.done);
      final second = sender();
      await second.sendToQr(qr);
      expect(second.failure, PairingFailure.notFound);
    });

    test('keys that are not the account\'s are reported', () async {
      final b = receiver(PairingMode.qr, accept: false);
      await b.start();
      await sender().sendToQr(b.qrData!);
      await receiverAt(b, ReceiverStep.failed);
      expect(b.failure, PairingFailure.wrongKeys);
    });
  });

  group('short code', () {
    Future<(PairingReceiver, PairingSender)> comparing() async {
      final b = receiver(PairingMode.code);
      await b.start();
      final a = sender();
      unawaited(a.joinCode(b.code!));
      await receiverAt(b, ReceiverStep.comparing);
      await senderAt(a, SenderStep.comparing);
      return (b, a);
    }

    test('both show the same digits; keys arrive once both agree', () async {
      final (b, a) = await comparing();
      expect(b.digits, matches(RegExp(r'^\d{6}$')));
      expect(a.digits, b.digits);

      unawaited(b.confirmDigits());
      await receiverAt(b, ReceiverStep.waitingForApproval);
      expect(installed, isEmpty);
      await a.approve();
      expect(a.step, SenderStep.done);
      await receiverAt(b, ReceiverStep.done);
      expect(installed.single.encode(), bundle.encode());
      expect(server.sessions, isEmpty);
    });

    test('works in the other order too', () async {
      final (b, a) = await comparing();
      await a.approve();
      await settle();
      expect(installed, isEmpty);
      unawaited(b.confirmDigits());
      await receiverAt(b, ReceiverStep.done);
      expect(installed.single.encode(), bundle.encode());
    });

    test('the code may be typed sloppily', () async {
      final b = receiver(PairingMode.code);
      await b.start();
      final a = sender();
      final code = b.code!.toLowerCase();
      unawaited(a.joinCode('${code.substring(0, 4)}-${code.substring(4)} '));
      await senderAt(a, SenderStep.comparing);
    });

    test('the new device shows only a hash until pubA is fixed', () async {
      final b = receiver(PairingMode.code);
      await b.start();
      final session = server.sessions.values.single;
      expect(session.toMap().keys, {'mode', 'state', 'code', 'commitB'});
      final a = sender();
      unawaited(a.joinCode(b.code!));
      await senderAt(a, SenderStep.comparing);
      final revealed = server.sessions.values.single;
      final commitment = await PairingCrypto.commitment(
        uid: _uid,
        sessionId: session.id,
        pubB: base64Decode(revealed.pubB!),
      );
      expect(session.commitB, base64Encode(commitment));
    });

    test('a revealed key that breaks the commitment is refused', () async {
      final b = receiver(PairingMode.code);
      await b.start();
      final id = server.sessions.keys.single;
      final held = FakePairingStore();
      held.sessions[id] = server.sessions[id]!;
      final a = sender(on: held);
      await a.joinCode(b.code!);
      // the server has seen pubA and now picks a key of its own for B
      final own = await HabittCrypto.newX25519KeyPair();
      held.tamper(id, {
        'state': 'revealed',
        'pubB': base64Encode(own.publicKey),
      });
      await senderAt(a, SenderStep.failed);
      expect(a.failure, PairingFailure.tampered);
      expect(a.digits, isNull);
    });

    test('a server in the middle shows up as different digits', () async {
      // The server runs its own pairing with each device.
      final b = receiver(PairingMode.code);
      await b.start();
      final id = server.sessions.keys.single;
      final own = await HabittCrypto.newX25519KeyPair();
      final commitment = await PairingCrypto.commitment(
        uid: _uid,
        sessionId: id,
        pubB: own.publicKey,
      );
      final towardsA = FakePairingStore();
      towardsA.sessions[id] = PairingSession(
        id: id,
        mode: PairingMode.code,
        phase: PairingPhase.waiting,
        code: b.code,
        commitB: base64Encode(commitment),
      );
      final a = sender(on: towardsA);
      await a.joinCode(b.code!);
      final ownPub = base64Encode(own.publicKey);
      await towardsA.advance(_uid, id, PairingPhase.revealed, {'pubB': ownPub});
      await server.advance(_uid, id, PairingPhase.joined, {'pubA': ownPub});
      await receiverAt(b, ReceiverStep.comparing);
      await senderAt(a, SenderStep.comparing);
      expect(a.digits, isNot(b.digits));
      a.reject();
      b.rejectDigits();
      expect(a.failure, PairingFailure.tampered);
      expect(b.failure, PairingFailure.tampered);
      expect(installed, isEmpty);
    });

    test('keys from the server itself need the user\'s confirmation', () async {
      final b = receiver(PairingMode.code);
      await b.start();
      // the server plays the existing device all by itself
      final forger = sender(keys: HabittKeyBundle.generate());
      unawaited(forger.joinCode(b.code!));
      await senderAt(forger, SenderStep.comparing);
      await forger.approve();
      await settle();
      expect(b.step, ReceiverStep.comparing);
      expect(installed, isEmpty);
      b.rejectDigits();
      await settle();
      expect(installed, isEmpty);
      expect(server.sessions, isEmpty);
    });

    test('pubA cannot be changed once it was used', () async {
      final (b, _) = await comparing();
      final id = server.sessions.keys.single;
      final own = await HabittCrypto.newX25519KeyPair();
      server.tamper(id, {'pubA': base64Encode(own.publicKey)});
      await receiverAt(b, ReceiverStep.failed);
      expect(b.failure, PairingFailure.tampered);
    });

    test('a skipped step is refused', () async {
      final b = receiver(PairingMode.code);
      await b.start();
      final own = await HabittCrypto.newX25519KeyPair();
      server.tamper(server.sessions.keys.single, {
        'state': 'delivered',
        'pubA': base64Encode(own.publicKey),
        'nonce': 'AA==',
        'ciphertext': 'AA==',
        'tag': 'AA==',
      });
      await receiverAt(b, ReceiverStep.failed);
      expect(b.failure, PairingFailure.tampered);
    });

    test('altered keys are refused after confirmation', () async {
      final (b, a) = await comparing();
      unawaited(b.confirmDigits());
      await receiverAt(b, ReceiverStep.waitingForApproval);
      server.tamper(server.sessions.keys.single, {
        'state': 'delivered',
        'nonce': base64Encode(List.filled(12, 0)),
        'ciphertext': base64Encode(List.filled(64, 0)),
        'tag': base64Encode(List.filled(16, 0)),
      });
      await receiverAt(b, ReceiverStep.failed);
      expect(b.failure, PairingFailure.tampered);
      expect(installed, isEmpty);
      await senderAt(a, SenderStep.failed);
    });

    test('unknown or malformed codes are not found', () async {
      for (final code in ['', '7K3M', '7K3M9QXZ', 'UUUUUUUU']) {
        final a = sender();
        await a.joinCode(code);
        expect(a.failure, PairingFailure.notFound, reason: code);
      }
    });

    test('rejecting on one device stops the other', () async {
      final (b, a) = await comparing();
      a.reject();
      await receiverAt(b, ReceiverStep.failed);
      expect(b.failure, PairingFailure.cancelledByOther);
    });

    test('cancelling on the new device stops the other', () async {
      final (b, a) = await comparing();
      b.cancel();
      await senderAt(a, SenderStep.failed);
      expect(a.failure, PairingFailure.cancelledByOther);
    });
  });

  test('a session that cannot be created reports the connection', () async {
    server.offline = true;
    final b = receiver(PairingMode.qr);
    await b.start();
    expect(b.step, ReceiverStep.failed);
    expect(b.failure, PairingFailure.connection);
  });

  // testWidgets for its fake clock
  testWidgets('expires after five minutes and removes the session', (
    tester,
  ) async {
    final b = receiver(PairingMode.qr);
    unawaited(b.start());
    await tester.pump(const Duration(minutes: 4, seconds: 59));
    expect(b.step, ReceiverStep.waiting);
    await tester.pump(const Duration(seconds: 2));
    expect(b.failure, PairingFailure.expired);
    await tester.pump();
    expect(server.sessions, isEmpty);
  });
}
