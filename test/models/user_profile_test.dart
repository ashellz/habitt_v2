import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/user_profile.dart';

final _t1 = DateTime.utc(2026, 1, 1);
final _t2 = DateTime.utc(2026, 1, 2);

Uint8List _jpeg(int n) => Uint8List.fromList([0xFF, 0xD8, n, n]);

UserProfile _name(String? name, DateTime? time) =>
    UserProfile(name: ProfileField(name, time));
UserProfile _photo(int? n, DateTime? time) =>
    UserProfile(photo: ProfileField(n == null ? null : _jpeg(n), time));

void main() {
  void expectBoth(UserProfile a, UserProfile b, Map<String, dynamic> result) {
    expect(a.merge(b).toMap(), result);
    expect(b.merge(a).toMap(), result);
  }

  test('the newer change wins, name and photo separately', () {
    final a = UserProfile(
      name: ProfileField('New', _t2),
      photo: ProfileField(_jpeg(1), _t1),
    );
    final b = UserProfile(
      name: ProfileField('Old', _t1),
      photo: ProfileField(_jpeg(2), _t2),
    );
    expectBoth(
      a,
      b,
      UserProfile(name: a.name, photo: b.photo).toMap(),
    );
  });

  test('a tie gives the same result on both devices', () {
    expectBoth(_name('Ana', _t1), _name('Zoe', _t1), _name('Zoe', _t1).toMap());
    expectBoth(_photo(1, _t1), _photo(2, _t1), _photo(2, _t1).toMap());
    expectBoth(_photo(1, _t1), _photo(null, _t1), _photo(1, _t1).toMap());
  });

  test('removing the photo is a change like any other', () {
    expectBoth(_photo(1, _t1), _photo(null, _t2), _photo(null, _t2).toMap());
    expectBoth(_photo(1, _t2), _photo(null, _t1), _photo(1, _t2).toMap());
  });

  test('something never set changes nothing', () {
    expectBoth(_photo(1, _t1), const UserProfile(), _photo(1, _t1).toMap());
  });

  test('joining: synced values win, missing or removed ones do not', () {
    final here = UserProfile(
      name: ProfileField('Here', _t2),
      photo: ProfileField(_jpeg(1), _t2),
    ).demoted;
    expect(here.merge(_name('Synced', _t1)).name.value, 'Synced');
    expect(here.merge(_name('Synced', kProfileOldest)).name.value, 'Synced');
    expect(here.merge(_photo(null, _t1)).photo.value, _jpeg(1));
    expect(here.merge(const UserProfile()).name.value, 'Here');
  });

  test('survives the way through a payload', () {
    for (final profile in [
      UserProfile(
        name: ProfileField('Ana 🌱', _t1),
        photo: ProfileField(_jpeg(3), _t2),
      ),
      _photo(null, _t2),
    ]) {
      final sent = jsonDecode(jsonEncode(profile.toMap()));
      expect(UserProfile.fromMap(sent)!.toMap(), profile.toMap());
    }
  });

  test('ignores what it cannot use', () {
    expect(UserProfile.fromMap('nonsense'), isNull);
    for (final photo in [
      'not base64!',
      base64Encode([1, 2, 3, 4]),
      base64Encode([0xFF, 0xD8, ...List.filled(kProfilePhotoMaxBytes, 0)]),
    ]) {
      final profile = UserProfile.fromMap({
        'name': '   ',
        'photo': photo,
        'photoChangedAt': _t1.toIso8601String(),
      });
      expect(profile!.isUnset, isTrue);
    }
  });

  test('names are trimmed and cut between characters', () {
    expect(cleanProfileName('  '), isNull);
    expect(cleanProfileName(' Ana '), 'Ana');
    final long = cleanProfileName('🌱' * 60)!;
    expect(long.runes.length, kProfileNameLimit);
  });
}
