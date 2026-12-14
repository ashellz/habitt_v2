import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/backup_data.dart';
import 'package:habitt/services/backup_service.dart';
import 'package:habitt/services/habitt_sync/synced_data.dart';

import '../../fixtures/habit_factory.dart';

void main() {
  final key = SecretKey(List.filled(32, 7));
  final payload = {
    'habits': [
      for (var i = 0; i < 50; i++) {'id': i, 'name': 'Drink water'},
    ],
  };

  test('is compressed, encrypted and comes back the same', () async {
    final bytes = await BackupService.sealPayload(payload, key);
    expect(bytes.length, lessThan(jsonEncode(payload).length));
    final envelope = jsonDecode(utf8.decode(bytes)) as Map;
    expect(envelope['compressed'], isTrue);
    expect(utf8.decode(bytes), isNot(contains('Drink water')));
    expect(await BackupService.openPayload(bytes, key), payload);
  });

  test('another key or a changed byte opens nothing', () async {
    final bytes = await BackupService.sealPayload(payload, key);
    await expectLater(
      BackupService.openPayload(bytes, SecretKey(List.filled(32, 8))),
      throwsA(anything),
    );
    final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    final name = envelope.containsKey('ciphertext') ? 'ciphertext' : 'data';
    final text = base64Decode(envelope[name] as String)..[3] ^= 1;
    envelope[name] = base64Encode(text);
    await expectLater(
      BackupService.openPayload(utf8.encode(jsonEncode(envelope)), key),
      throwsA(anything),
    );
  });

  group('sameData', () {
    BackupData data(List<String> names, {bool completed = false}) {
      final at = DateTime(2026);
      return BackupData.fromMap(
        jsonDecode(
              jsonEncode({
                'version': 2,
                'durationSchemaVersion': 1,
                'metadata': <String, dynamic>{},
                'dateJoined': at.toIso8601String(),
                'habits': [
                  for (final (i, name) in names.indexed)
                    (buildTestHabit(id: i, name: name, createdAt: at)
                      ..completed = completed).toMap(),
                ],
                'days': <Object>[],
              }),
            )
            as Map<String, dynamic>,
      );
    }

    test('only looks at habits and history', () {
      expect(sameData(data(['a']), data(['a'])), isTrue);
      expect(sameData(data(['a']), data(['a'], completed: true)), isTrue);
      expect(sameData(data(['a']), data(['b'])), isFalse);
      expect(sameData(data(['a']), data(['a', 'b'])), isFalse);
    });
  });
}
