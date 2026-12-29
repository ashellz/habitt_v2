import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/backup_data.dart';
import 'package:habitt/models/backup_metadata.dart';
import 'package:habitt/models/user_profile.dart';
import 'package:habitt/services/habitt_sync/synced_data.dart';

BackupData _data({UserProfile? profile}) => BackupData(
  version: 3,
  metadata: BackupMetadata(
    deviceId: 'd',
    model: 'm',
    os: 'test',
    createdAt: DateTime.utc(2026),
  ),
  habits: const [],
  days: const [],
  dateJoined: DateTime(2025),
  profile: profile,
);

BackupData _sent(BackupData data) => BackupData.fromMap(
  jsonDecode(jsonEncode(data.toMap())) as Map<String, dynamic>,
);

UserProfile _named(String name, int day) =>
    UserProfile(name: ProfileField(name, DateTime.utc(2026, 1, day)));

void main() {
  test('survives the way through a payload', () {
    final photo = Uint8List.fromList([0xFF, 0xD8, 0xFF, 7]);
    final sent =
        _sent(
          _data(
            profile: UserProfile(
              name: ProfileField('Ana', DateTime.utc(2026, 1, 2)),
              photo: ProfileField(photo, DateTime.utc(2026, 1, 3)),
            ),
          ),
        ).profile!;
    expect(sent.name.value, 'Ana');
    expect(sent.name.changedAt, DateTime.utc(2026, 1, 2));
    expect(sent.photo.value, photo);
    expect(sent.photo.changedAt, DateTime.utc(2026, 1, 3));
  });

  test('payloads of older versions have none', () {
    expect(_data().toMap(), isNot(contains('profile')));
    expect(_sent(_data()).profile, isNull);
  });

  test('changes combine to the newest, whatever their order', () {
    final base = _data(profile: _named('old', 1));
    final deltas = [
      _data(profile: _named('newest', 5)),
      _data(),
      _data(profile: _named('newer', 3)),
    ];
    expect(combineData(base, deltas).profile!.name.value, 'newest');
    expect(
      combineData(base, deltas.reversed.toList()).profile!.name.value,
      'newest',
    );
    expect(combineData(_data(), deltas).profile!.name.value, 'newest');
    expect(combineData(_data(), const []).profile, isNull);
  });

  test("doesn't count as data to choose between", () {
    expect(
      sameData(_data(profile: _named('a', 1)), _data(profile: _named('b', 1))),
      isTrue,
    );
    expect(isEmptyData(_data(profile: _named('a', 1))), isTrue);
  });
}
