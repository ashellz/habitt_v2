import 'dart:typed_data';

import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:habitt/services/cloud_storage_adapter.dart';

/// A Drive or iCloud folder. Shared by the devices of one test.
class MemoryCloud implements CloudStorageAdapter {
  final List<(CloudFileInfo, Uint8List)> files = [];
  Uint8List? key;
  int _nextId = 0;
  bool disposed = false;

  List<String> get names => [for (final f in files) f.$1.name];

  @override
  Future<void> upload(String filename, Uint8List bytes) async {
    final now = DateTime.now().toUtc();
    files.add((
      CloudFileInfo(
        id: 'file-${_nextId++}',
        name: filename,
        createdTime: now,
        modifiedTime: now,
      ),
      bytes,
    ));
  }

  @override
  Future<Uint8List?> download(String filename) async {
    for (final f in files.reversed) {
      if (f.$1.name.contains(filename)) return f.$2;
    }
    return null;
  }

  @override
  Future<Uint8List?> downloadById(String id) async {
    for (final f in files) {
      if (f.$1.id == id) return f.$2;
    }
    return null;
  }

  @override
  Future<void> delete(String id) async =>
      files.removeWhere((f) => f.$1.id == id);

  @override
  Future<void> deleteAll() async {
    files.clear();
    key = null;
  }

  @override
  Future<List<CloudFileInfo>> listFiles({
    required String nameContains,
    DateTime? modifiedAfter,
    DateTime? createdBefore,
  }) async => [
    for (final (info, _) in files)
      if (info.name.contains(nameContains) &&
          (modifiedAfter == null ||
              info.modifiedTime!.isAfter(modifiedAfter)) &&
          (createdBefore == null || info.createdTime!.isBefore(createdBefore)))
        info,
  ];

  @override
  Future<Uint8List?> downloadKeyFile() async => key;

  @override
  Future<void> uploadKeyFile(Uint8List bytes) async => key = bytes;

  @override
  Future<void> deleteKeyFile() async => key = null;

  @override
  Future<bool> get isAvailable async => true;

  @override
  Future<void> dispose() async => disposed = true;
}

/// Google's account picker: always chooses [email].
class FakeGoogleSignIn extends GoogleSignInPlatform {
  FakeGoogleSignIn(this.email);

  /// Null: the user closes the picker.
  String? email;

  /// Whether Habitt may use Drive.
  bool driveAllowed = true;
  int signOuts = 0;

  @override
  Future<void> init(InitParameters params) async {}

  @override
  Future<AuthenticationResults?>? attemptLightweightAuthentication(
    AttemptLightweightAuthenticationParameters params,
  ) => null;

  @override
  bool supportsAuthenticate() => true;

  @override
  Future<AuthenticationResults> authenticate(
    AuthenticateParameters params,
  ) async {
    final email = this.email;
    if (email == null) {
      throw const GoogleSignInException(
        code: GoogleSignInExceptionCode.canceled,
      );
    }
    return AuthenticationResults(
      user: GoogleSignInUserData(email: email, id: 'google-$email'),
      authenticationTokens: const AuthenticationTokenData(idToken: 'id'),
    );
  }

  @override
  bool authorizationRequiresUserInteraction() => false;

  @override
  Future<ClientAuthorizationTokenData?> clientAuthorizationTokensForScopes(
    ClientAuthorizationTokensForScopesParameters params,
  ) async =>
      driveAllowed
          ? const ClientAuthorizationTokenData(accessToken: 'token')
          : null;

  @override
  Future<ServerAuthorizationTokenData?> serverAuthorizationTokensForScopes(
    ServerAuthorizationTokensForScopesParameters params,
  ) async => null;

  @override
  Future<void> signOut(SignOutParams params) async => signOuts++;

  @override
  Future<void> disconnect(DisconnectParams params) async {}
}
