import 'dart:convert';

import 'package:flutter/foundation.dart';

/// The time of a name or photo from before changes were timed: older than any
/// real change.
final DateTime kProfileOldest = DateTime.utc(2000);

/// Longest name that can be saved.
const int kProfileNameLimit = 50;

/// Largest photo that is stored and synced.
const int kProfilePhotoMaxBytes = 100 * 1024;

/// [raw] as a name to save, or null when nothing is left of it.
String? cleanProfileName(String? raw) {
  final name = (raw ?? '').trim();
  if (name.isEmpty) return null;
  // by character, not code unit, so an emoji is never cut in half
  final runes = name.runes;
  return runes.length <= kProfileNameLimit
      ? name
      : String.fromCharCodes(runes.take(kProfileNameLimit)).trim();
}

/// One part of the profile and when it changed.
///
/// - never set: both null
/// - removed: only [changedAt]
/// - set: both, or [value] alone while this device joins synced data (see
///   [demoted])
@immutable
class ProfileField<T extends Object> {
  const ProfileField(this.value, this.changedAt);
  const ProfileField.none() : value = null, changedAt = null;

  final T? value;
  final DateTime? changedAt;

  bool get isUnset => value == null && changedAt == null;

  /// Before the first sync with data that already exists: any synced value
  /// wins over this one, but a missing or removed one doesn't take it away.
  ProfileField<T> get demoted => ProfileField(value, null);

  /// The newer of two; both devices pick the same one in either order.
  ProfileField<T> merge(ProfileField<T> theirs, int Function(T, T) compare) {
    if (theirs.isUnset) return this;
    if (isUnset) return theirs;
    final ours = changedAt;
    final other = theirs.changedAt;
    if (ours == null) return theirs.value == null ? this : theirs;
    if (other == null) return value == null ? theirs : this;
    final byTime = ours.compareTo(other);
    if (byTime != 0) return byTime > 0 ? this : theirs;
    final a = value;
    final b = theirs.value;
    if (a == null || b == null) return a == null ? theirs : this;
    return compare(a, b) >= 0 ? this : theirs;
  }
}

/// The user's name and photo as they travel inside Habitt Sync, Drive and
/// iCloud payloads. See docs/backup_system.md.
@immutable
class UserProfile {
  const UserProfile({
    this.name = const ProfileField.none(),
    this.photo = const ProfileField.none(),
  });

  final ProfileField<String> name;

  /// A small JPEG.
  final ProfileField<Uint8List> photo;

  bool get isUnset => name.isUnset && photo.isUnset;

  UserProfile get demoted =>
      UserProfile(name: name.demoted, photo: photo.demoted);

  UserProfile merge(UserProfile theirs) => UserProfile(
    name: name.merge(theirs.name, (a, b) => a.compareTo(b)),
    photo: photo.merge(theirs.photo, _compareBytes),
  );

  static int _compareBytes(Uint8List a, Uint8List b) {
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (a[i] != b[i]) return a[i] - b[i];
    }
    return a.length - b.length;
  }

  Map<String, dynamic> toMap() => {
    if (name.value != null) ...{
      'name': name.value,
      'nameChangedAt': _time(name.changedAt),
    },
    if (!photo.isUnset) ...{
      'photo': photo.value == null ? null : base64Encode(photo.value!),
      'photoChangedAt': _time(photo.changedAt),
    },
  };

  static String _time(DateTime? time) =>
      (time ?? kProfileOldest).toUtc().toIso8601String();

  /// Null when [raw] isn't a profile. Parts that can't be used count as never
  /// set, so they don't change anything here.
  static UserProfile? fromMap(Object? raw) {
    if (raw is! Map) return null;
    DateTime time(String key) =>
        DateTime.tryParse(raw[key]?.toString() ?? '')?.toUtc() ??
        kProfileOldest;

    final rawName = raw['name'];
    final name = rawName is String ? cleanProfileName(rawName) : null;

    var photo = const ProfileField<Uint8List>.none();
    final rawPhoto = raw['photo'];
    if (rawPhoto is String) {
      final bytes = _decodePhoto(rawPhoto);
      if (bytes != null) photo = ProfileField(bytes, time('photoChangedAt'));
    } else if (rawPhoto == null && raw['photoChangedAt'] != null) {
      photo = ProfileField(null, time('photoChangedAt'));
    }

    return UserProfile(
      name:
          name == null
              ? const ProfileField.none()
              : ProfileField(name, time('nameChangedAt')),
      photo: photo,
    );
  }

  static Uint8List? _decodePhoto(String encoded) {
    try {
      final bytes = base64Decode(encoded);
      final isJpeg = bytes.length > 3 && bytes[0] == 0xFF && bytes[1] == 0xD8;
      return isJpeg && bytes.length <= kProfilePhotoMaxBytes ? bytes : null;
    } on FormatException {
      return null;
    }
  }
}
