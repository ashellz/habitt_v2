import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:habitt/models/user_profile.dart';
import 'package:habitt/util/profile_photo.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The chosen photo can't be read as an image.
class ProfilePhotoException implements Exception {
  const ProfilePhotoException();
}

/// The user's own name and photo. BackupProvider sends them along with the
/// habits and merges in what other devices send.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider(
    this._prefs, {
    Future<Directory> Function()? folder,
    Future<Uint8List?> Function(Uint8List source)? convert,
    Future<bool> Function(Uint8List bytes)? isReadable,
  }) : _folder = folder ?? getApplicationDocumentsDirectory,
       _convert = convert ?? toProfilePhoto,
       _isReadable = isReadable ?? isReadableImage;

  static const _nameKey = 'name';
  static const _nameTimeKey = 'profile_name_changed_at';
  static const _photoTimeKey = 'profile_photo_changed_at';

  /// The stored photo is in the small format. Older versions kept the
  /// original.
  static const _photoReadyKey = 'profile_photo_ready';

  /// When there last was something to send.
  static const _uploadKey = 'profile_upload_marked_at';

  /// Only written, for going back to an older version. The path of the app's
  /// folder can change with an update, so it's never read.
  static const _legacyPathKey = 'profile_image_path';
  static const _fileName = 'profile_picture.jpg';

  final SharedPreferences _prefs;
  final Future<Directory> Function() _folder;
  final Future<Uint8List?> Function(Uint8List source) _convert;
  final Future<bool> Function(Uint8List bytes) _isReadable;

  UserProfile _profile = const UserProfile();

  /// A photo from an older version that isn't converted (yet). It's shown, but
  /// not sent.
  Uint8List? _original;

  Future<void> _queue = Future.value();

  /// The user changed something here, so it should be sent.
  VoidCallback? onEdited;

  String? get name => _profile.name.value;

  MemoryImage? _image;
  ImageProvider? get photo => _image;
  bool get hasPhoto => _image != null;

  /// What to send, or null when there is nothing.
  UserProfile? get forUpload => _profile.isUnset ? null : _profile;

  bool changedSince(DateTime time) {
    final marked = _readTime(_uploadKey);
    return marked != null && marked.isAfter(time) && !_profile.isUnset;
  }

  // --- Loading -------------------------------------------------------------

  Future<void> load() async {
    final name = cleanProfileName(_prefs.getString(_nameKey));
    final bytes = await _readPhoto();
    final ready =
        bytes != null &&
        bytes.length <= kProfilePhotoMaxBytes &&
        _prefs.getBool(_photoReadyKey) == true;
    final photoTime = _readTime(_photoTimeKey);

    _original = bytes != null && !ready ? bytes : null;
    _profile = UserProfile(
      name:
          name == null
              ? const ProfileField.none()
              : ProfileField(name, _readTime(_nameTimeKey)),
      photo:
          ready
              ? ProfileField(bytes, photoTime)
              : bytes == null
              ? ProfileField(null, photoTime)
              : const ProfileField.none(),
    );
    _showPhoto();

    // saved before changes were timed: sent once, and any real change wins
    if (_prefs.getInt(_uploadKey) == null && !_profile.isUnset) {
      _profile = _timed(_profile, kProfileOldest);
      await _saveTimes();
      await _markForUpload();
    }
    notifyListeners();
    if (_original != null) unawaited(_run(_convertOriginal));
  }

  Future<void> _convertOriginal() async {
    final original = _original;
    if (original == null) return;
    final small = await _convert(original);
    // replaced or removed meanwhile, or not readable: then it stays as it is
    if (small == null || !identical(original, _original)) return;
    await _writePhoto(small);
    _original = null;
    _profile = UserProfile(
      name: _profile.name,
      photo: ProfileField(small, _readTime(_photoTimeKey) ?? kProfileOldest),
    );
    _showPhoto();
    await _saveTimes();
    await _markForUpload();
    notifyListeners();
    onEdited?.call();
  }

  /// Waits for conversions and saves that are still running.
  @visibleForTesting
  Future<void> get idle => _queue;

  // --- Editing -------------------------------------------------------------

  /// Saves only what is given. An empty [name] is ignored. Throws
  /// [ProfilePhotoException] before anything is saved.
  Future<void> save({
    String? name,
    Uint8List? photo,
    bool removePhoto = false,
  }) => _run(() async {
    final small = photo == null ? null : await _convert(photo);
    if (photo != null && small == null) throw const ProfilePhotoException();

    final now = _now();
    final cleanName = cleanProfileName(name);
    var newName = _profile.name;
    var newPhoto = _profile.photo;
    if (cleanName != null && cleanName != this.name) {
      newName = ProfileField(cleanName, now);
    }
    if (small != null) {
      newPhoto = ProfileField(small, now);
    } else if (removePhoto && hasPhoto) {
      newPhoto = ProfileField(null, now);
    }
    if (identical(newName, _profile.name) &&
        identical(newPhoto, _profile.photo)) {
      return;
    }
    await _apply(UserProfile(name: newName, photo: newPhoto));
    await _markForUpload();
    onEdited?.call();
  });

  // --- Sync ----------------------------------------------------------------

  /// Before the first sync with data that may already exist: the synced name
  /// and photo win over the ones here, whatever their time.
  Future<void> startJoining() => _run(() async {
    if (_profile.isUnset) return;
    _profile = _profile.demoted;
    await _saveTimes();
  });

  /// The first sync is through, or the user chose this device's data: what is
  /// still here is the current state.
  Future<void> finishJoining() => _run(() async {
    final timed = _timed(_profile, _now());
    if (timed.name.changedAt == _profile.name.changedAt &&
        timed.photo.changedAt == _profile.photo.changedAt) {
      return;
    }
    _profile = timed;
    await _saveTimes();
    await _markForUpload();
  });

  /// The next upload has to carry the profile, changed or not.
  Future<void> sendAgain() => _run(_markForUpload);

  /// Merges what another device sent. [full]: a complete backup, which has to
  /// hold the profile too; one from an older app version doesn't.
  Future<void> mergeIncoming(UserProfile? incoming, {required bool full}) =>
      _run(() async {
        if (incoming == null) {
          if (full) await _markForUpload();
          return;
        }
        final theirPhoto = incoming.photo.value;
        final usable = theirPhoto == null || await _isReadable(theirPhoto);
        final merged = _withOriginal.merge(
          usable ? incoming : UserProfile(name: incoming.name),
        );
        if (identical(merged.name, _profile.name) &&
            (identical(merged.photo, _profile.photo) ||
                (_original != null &&
                    identical(merged.photo.value, _original)))) {
          return;
        }
        await _apply(merged);
      });

  /// The photo of an older version takes part before it's converted, so a
  /// synced one can replace it.
  UserProfile get _withOriginal =>
      _original == null
          ? _profile
          : UserProfile(
            name: _profile.name,
            photo: ProfileField(
              _original,
              _readTime(_photoTimeKey) ?? kProfileOldest,
            ),
          );

  // --- Storage -------------------------------------------------------------

  Future<void> _apply(UserProfile next) async {
    final photo = next.photo;
    final isOriginal = _original != null && identical(photo.value, _original);
    final photoChanged = !identical(photo, _profile.photo) && !isOriginal;
    if (photoChanged) {
      photo.value == null
          ? await _deletePhoto()
          : await _writePhoto(photo.value!);
      _original = null;
    }
    _profile = UserProfile(
      name: next.name,
      photo: isOriginal ? _profile.photo : photo,
    );
    final name = next.name.value;
    if (name != null) await _prefs.setString(_nameKey, name);
    await _saveTimes();
    _showPhoto();
    notifyListeners();
  }

  void _showPhoto() {
    final bytes = _original ?? _profile.photo.value;
    if (bytes == null) {
      _image = null;
    } else if (!identical(_image?.bytes, bytes)) {
      _image = MemoryImage(bytes);
    }
  }

  static UserProfile _timed(UserProfile profile, DateTime time) {
    ProfileField<T> timed<T extends Object>(ProfileField<T> field) =>
        field.value != null && field.changedAt == null
            ? ProfileField(field.value, time)
            : field;
    return UserProfile(
      name: timed(profile.name),
      photo: timed(profile.photo),
    );
  }

  Future<File> _file() async => File('${(await _folder()).path}/$_fileName');

  Future<Uint8List?> _readPhoto() async {
    if (kIsWeb) return null;
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      return bytes.isEmpty ? null : bytes;
    } catch (e) {
      debugPrint('Profile photo could not be read: ${e.runtimeType}');
      return null;
    }
  }

  Future<void> _writePhoto(Uint8List bytes) async {
    final file = await _file();
    // cut off halfway, the old photo is still there
    final next = File('${file.path}.new');
    await next.writeAsBytes(bytes, flush: true);
    await next.rename(file.path);
    await _prefs.setBool(_photoReadyKey, true);
    await _prefs.setString(_legacyPathKey, file.path);
  }

  Future<void> _deletePhoto() async {
    final file = await _file();
    if (await file.exists()) await file.delete();
    await _prefs.remove(_legacyPathKey);
  }

  /// As exact as it's stored, so it's the same after a restart.
  static DateTime _now() => DateTime.fromMillisecondsSinceEpoch(
    DateTime.now().millisecondsSinceEpoch,
    isUtc: true,
  );

  DateTime? _readTime(String key) {
    final ms = _prefs.getInt(key);
    return ms == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  Future<void> _saveTimes() async {
    Future<void> save(String key, DateTime? time) async =>
        time == null
            ? await _prefs.remove(key)
            : await _prefs.setInt(key, time.millisecondsSinceEpoch);
    await save(_nameTimeKey, _profile.name.changedAt);
    if (_original == null) await save(_photoTimeKey, _profile.photo.changedAt);
  }

  Future<void> _markForUpload() =>
      _prefs.setInt(_uploadKey, DateTime.now().millisecondsSinceEpoch);

  /// One change at a time: a sync can come in while the user saves.
  Future<void> _run(Future<void> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.catchError((_) {});
    return result;
  }
}
