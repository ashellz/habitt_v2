import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The device's keychain / keystore, as far as Habitt Sync needs it.
abstract class KeyStorage {
  Future<String?> read(String key, {bool synced = false});
  Future<void> write(String key, String value, {bool synced = false});
  Future<void> delete(String key, {bool synced = false});

  /// Whether `synced: true` items reach the user's other Apple devices.
  bool get supportsSynced;
}

class SecureKeyStorage implements KeyStorage {
  const SecureKeyStorage();

  // Same Android options as the Drive/local backup slots: they share one
  // underlying store, which must always be opened the same way.
  static const _storage = FlutterSecureStorage();

  // iPhone and iPad only. On macOS a synced item additionally needs a shared
  // keychain group, so Macs pair like any other device (design.md, D3).
  @override
  bool get supportsSynced =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static IOSOptions _ios(bool synced) => IOSOptions(synchronizable: synced);

  @override
  Future<String?> read(String key, {bool synced = false}) =>
      _storage.read(key: key, iOptions: _ios(synced));

  @override
  Future<void> write(String key, String value, {bool synced = false}) =>
      _storage.write(key: key, value: value, iOptions: _ios(synced));

  @override
  Future<void> delete(String key, {bool synced = false}) =>
      _storage.delete(key: key, iOptions: _ios(synced));
}
