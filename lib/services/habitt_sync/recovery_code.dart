import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';
import 'package:habitt/services/habitt_sync/habitt_crypto.dart';

/// Crockford Base32: no I, L, O or U, so codes survive being read aloud or
/// copied by hand.
class CrockfordBase32 {
  CrockfordBase32._();

  static const alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  /// Upper-cases, drops spaces and dashes, and reads the usual look-alikes
  /// (O as 0, I and L as 1). Anything else is left for [decode] to reject.
  static String normalize(String input) => input
      .toUpperCase()
      .replaceAll(RegExp(r'[\s\-–—_.]'), '')
      .replaceAll('O', '0')
      .replaceAll(RegExp('[IL]'), '1');

  static String encode(List<int> bytes) {
    final out = StringBuffer();
    var buffer = 0;
    var bits = 0;
    for (final byte in bytes) {
      buffer = (buffer << 8) | byte;
      bits += 8;
      while (bits >= 5) {
        bits -= 5;
        out.write(alphabet[(buffer >> bits) & 31]);
      }
      buffer &= (1 << bits) - 1;
    }
    if (bits > 0) out.write(alphabet[(buffer << (5 - bits)) & 31]);
    return out.toString();
  }

  /// Null for characters outside the alphabet or non-zero padding bits.
  static Uint8List? decode(String text) {
    final out = BytesBuilder();
    var buffer = 0;
    var bits = 0;
    for (final char in text.split('')) {
      final value = alphabet.indexOf(char);
      if (char.isEmpty || value < 0) return null;
      buffer = (buffer << 5) | value;
      bits += 5;
      if (bits >= 8) {
        bits -= 8;
        out.addByte((buffer >> bits) & 255);
      }
      buffer &= (1 << bits) - 1;
    }
    return buffer == 0 ? out.toBytes() : null;
  }

  /// [length] random characters (5 bits each).
  static String random(int length) =>
      HabittCrypto.randomBytes(
        length,
      ).map((b) => alphabet[b & 31]).join();
}

/// The Recovery Code: 128 random bits plus one check byte, written as 28
/// characters in 7 groups of 4.
class RecoveryCode {
  RecoveryCode._(this.entropy);

  static const _checkDomain = 'habitt-recovery-check-v1';
  static const entropyLength = 16;

  /// Characters without the dashes.
  static const length = 28;

  final Uint8List entropy;

  factory RecoveryCode.generate() =>
      RecoveryCode._(HabittCrypto.randomBytes(entropyLength));

  factory RecoveryCode.fromEntropy(List<int> entropy) {
    if (entropy.length != entropyLength) {
      throw ArgumentError.value(entropy.length, 'entropy.length');
    }
    return RecoveryCode._(Uint8List.fromList(entropy));
  }

  /// Null when [input] is not a Recovery Code or has a typo in it (the check
  /// byte catches all but about 1 in 250).
  static RecoveryCode? tryParse(String input) {
    final text = CrockfordBase32.normalize(input);
    if (text.length != length) return null;
    final bytes = CrockfordBase32.decode(text);
    if (bytes == null || bytes.length != entropyLength + 1) return null;
    final entropy = Uint8List.sublistView(bytes, 0, entropyLength);
    if (bytes.last != _check(entropy)) return null;
    return RecoveryCode._(Uint8List.fromList(entropy));
  }

  static int _check(List<int> entropy) =>
      const DartSha256().hashSync([
        ...utf8.encode(_checkDomain),
        ...entropy,
      ]).bytes.first;

  /// Grouped for display: `XXXX-XXXX-XXXX-XXXX-XXXX-XXXX-XXXX`.
  String get formatted {
    final text = CrockfordBase32.encode([...entropy, _check(entropy)]);
    return [
      for (var i = 0; i < text.length; i += 4) text.substring(i, i + 4),
    ].join('-');
  }
}
