import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

/// One Firebase session without Firebase: only what HabittAuthService uses.
class FakeFirebaseAuth extends Fake implements FirebaseAuth {
  FakeFirebaseAuth([this._user]) {
    _user?._auth = this;
  }

  FakeUser? _user;
  final _changes = StreamController<User?>.broadcast();

  /// Accounts with a password, by email.
  final Map<String, (String, FakeUser)> accounts = {};
  final List<String> calls = [];

  /// Thrown by the next sign-in.
  FirebaseAuthException? nextError;

  void session(FakeUser? user) {
    _user = user?.._auth = this;
    _changes.add(user);
  }

  @override
  User? get currentUser => _user;

  @override
  Stream<User?> authStateChanges() => _changes.stream;

  @override
  Future<void> setLanguageCode(String? languageCode) async =>
      calls.add('language $languageCode');

  void _failIfAsked() {
    final error = nextError;
    nextError = null;
    if (error != null) throw error;
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _failIfAsked();
    final account = accounts[email];
    if (account == null || account.$1 != password) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    if (account.$2.linkOpened) account.$2.emailVerified = true;
    session(account.$2);
    return FakeUserCredential(account.$2);
  }

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (accounts.containsKey(email)) {
      throw FirebaseAuthException(code: 'email-already-in-use');
    }
    final user = FakeUser(
      'uid-$email',
      email: email,
      providers: ['password'],
      emailVerified: false,
    );
    accounts[email] = (password, user);
    session(user);
    return FakeUserCredential(user);
  }

  /// Who the next Google credential belongs to.
  FakeUser? googleUser;

  @override
  Future<UserCredential> signInWithCredential(AuthCredential credential) async {
    _failIfAsked();
    calls.add('signInWithCredential');
    session(googleUser);
    return FakeUserCredential(googleUser!);
  }

  @override
  Future<UserCredential> signInWithProvider(AuthProvider provider) async {
    _failIfAsked();
    throw UnimplementedError();
  }

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    calls.add('reset $email');
    if (!accounts.containsKey(email)) {
      throw FirebaseAuthException(code: 'user-not-found');
    }
  }

  @override
  Future<void> revokeAccessToken(String accessToken) async =>
      calls.add('revoke $accessToken');

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    session(null);
  }
}

class FakeUserCredential extends Fake implements UserCredential {
  FakeUserCredential(this.user, {this.credential});

  @override
  final User user;

  @override
  final AuthCredential? credential;
}

class FakeUser extends Fake implements User {
  FakeUser(
    this.uid, {
    this.email,
    List<String> providers = const ['google.com'],
    this.emailVerified = true,
    this.displayName,
    this.photoURL,
  }) : providers = [...providers];

  late FakeFirebaseAuth _auth;
  final List<String> providers;

  /// The account no longer exists on the server.
  bool deleted = false;

  /// The link in the email was opened, which the app sees at the next login.
  bool linkOpened = false;

  /// Sending the email with the link fails.
  bool emailFails = false;

  @override
  final String uid;

  @override
  final String? email;

  @override
  String? displayName;

  @override
  final String? photoURL;

  @override
  Future<void> updateDisplayName(String? displayName) async {
    this.displayName = displayName;
    _auth.calls.add('name $displayName');
  }

  /// Codes thrown by the next [delete] calls.
  final List<String> deleteErrors = [];

  @override
  Future<void> delete() async {
    if (deleteErrors.isNotEmpty) {
      throw FirebaseAuthException(code: deleteErrors.removeAt(0));
    }
    deleted = true;
    _auth
      ..calls.add('delete')
      ..session(null);
  }

  @override
  bool emailVerified;

  @override
  List<UserInfo> get providerData => [
    for (final id in providers) _FakeUserInfo(id),
  ];

  @override
  Future<void> reload() async {
    if (deleted) throw FirebaseAuthException(code: 'user-not-found');
  }

  @override
  Future<void> sendEmailVerification([ActionCodeSettings? settings]) async {
    if (emailFails) throw FirebaseAuthException(code: 'too-many-requests');
    _auth.calls.add('verify $email');
  }

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async => 'token';

  @override
  Future<UserCredential> linkWithCredential(AuthCredential credential) async {
    providers.add(credential.providerId);
    return FakeUserCredential(this);
  }

  @override
  Future<UserCredential> reauthenticateWithCredential(
    AuthCredential credential,
  ) async {
    if (credential is! EmailAuthCredential) {
      _auth.calls.add('reauth ${credential.providerId}');
      return FakeUserCredential(this);
    }
    final password = credential.password;
    if (_auth.accounts[email]?.$1 != password) {
      throw FirebaseAuthException(code: 'wrong-password');
    }
    _auth.calls.add('reauth password');
    return FakeUserCredential(this);
  }

  @override
  Future<UserCredential> reauthenticateWithProvider(
    AuthProvider provider,
  ) async {
    _auth.calls.add('reauth ${provider.providerId}');
    return FakeUserCredential(
      this,
      credential: OAuthCredential(
        providerId: provider.providerId,
        signInMethod: 'oauth',
        accessToken: 'apple-token',
      ),
    );
  }
}

class _FakeUserInfo extends Fake implements UserInfo {
  _FakeUserInfo(this.providerId);

  @override
  final String providerId;
}

/// Records calls to `deleteUserAccount`.
class FakeFunctions extends Fake implements FirebaseFunctions {
  final List<Object?> calls = [];
  HttpsCallableOptions? options;
  Object? error;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    expect(name, 'deleteUserAccount');
    this.options = options;
    return _FakeCallable(this);
  }
}

class _FakeCallable extends Fake implements HttpsCallable {
  _FakeCallable(this._functions);

  final FakeFunctions _functions;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    _functions.calls.add(parameters);
    final error = _functions.error;
    if (error != null) throw error;
    return _FakeResult<T>();
  }
}

class _FakeResult<T> extends Fake implements HttpsCallableResult<T> {}
