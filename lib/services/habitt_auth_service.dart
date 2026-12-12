import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:habitt/services/google_sign_in_setup.dart';
import 'package:habitt/services/habitt_sync/habitt_crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// The ways to sign in to a Habitt account.
enum HabittSignInMethod {
  google('google.com'),
  apple('apple.com'),
  email('password');

  const HabittSignInMethod(this.providerId);
  final String providerId;
}

enum HabittAuthError {
  /// The user closed the sign-in window. Not worth a message.
  cancelled,
  network,

  /// Wrong password, or no such account.
  wrongCredentials,
  invalidEmail,
  emailInUse,
  weakPassword,
  tooManyRequests,

  /// An account with this email exists, but was made with another method. It
  /// gets connected as soon as the user signs in the way they did before.
  otherMethodExists,

  /// That Google/Apple account already belongs to another Habitt account.
  alreadyLinkedElsewhere,

  /// Confirmed with a different account than the one signed in.
  wrongAccount,

  /// Signed in too long ago for this action.
  requiresRecentLogin,
  unknown,
}

class HabittAuthException implements Exception {
  const HabittAuthException(this.error, [this.detail]);

  final HabittAuthError error;

  /// Firebase's error code, for the log.
  final String? detail;

  @override
  String toString() =>
      'HabittAuthException(${error.name}${detail == null ? '' : ', $detail'})';
}

/// Proof of a fresh Apple sign-in, needed to revoke it with the account.
class _AppleProof {
  const _AppleProof({this.authorizationCode, this.accessToken});

  /// iOS / macOS: exchanged by the `deleteUserAccount` function.
  final String? authorizationCode;

  /// Android / web: revoked through Firebase directly.
  final String? accessToken;
}

/// Sign-in for Habitt Sync. Uses the app's one Firebase user, the same one
/// Drive backup signs in with, but never asks for Drive access.
///
/// Nothing here runs on its own: the session is the one Firebase restored, and
/// sign-in windows only open from the methods the user's taps call.
class HabittAuthService {
  HabittAuthService({
    FirebaseAuth? auth,
    FirebaseFunctions? functions,
    Future<bool> Function()? isDriveConnected,
  }) : _authOverride = auth,
       _functionsOverride = functions,
       _isDriveConnected = isDriveConnected ?? _driveConnectedFromPrefs;

  final FirebaseAuth? _authOverride;
  final FirebaseFunctions? _functionsOverride;
  final Future<bool> Function() _isDriveConnected;

  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;
  FirebaseFunctions get _functions =>
      _functionsOverride ??
      FirebaseFunctions.instanceFor(region: 'europe-west1');

  static Future<bool> _driveConnectedFromPrefs() async =>
      (await SharedPreferences.getInstance()).getString(
        kDriveAccountEmailPref,
      ) !=
      null;

  /// Apple's own sign-in sheet; elsewhere Apple opens as a web page.
  static bool get _nativeApple =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  // A Google/Apple sign-in refused with [HabittAuthError.otherMethodExists],
  // connected once the user signs in to the account with that email.
  ({AuthCredential credential, String email})? _pendingLink;

  // --- Session -------------------------------------------------------------

  User? get currentUser => _auth.currentUser;

  /// The signed-in user now, and after each sign-in or sign-out.
  Stream<User?> get authChanges => _auth.authStateChanges();

  /// Whether Drive backup is using the Firebase session too. Then Habitt Sync
  /// uses that account, and must not end or replace its session.
  Future<bool> get sharedWithDrive => _isDriveConnected();

  Set<HabittSignInMethod> get linkedMethods {
    final ids = {...?currentUser?.providerData.map((p) => p.providerId)};
    return {
      for (final m in HabittSignInMethod.values)
        if (ids.contains(m.providerId)) m,
    };
  }

  /// Email accounts have to confirm their address first; Google and Apple
  /// already did.
  bool get needsEmailVerification {
    final user = currentUser;
    if (user == null || user.emailVerified) return false;
    return setEquals(linkedMethods, {HabittSignInMethod.email});
  }

  /// Matches the language of verification and reset emails to the app's.
  /// Firebase has no Bosnian templates; Croatian is the closest.
  Future<void> setLanguage(String languageCode) => _guard(
    () => _auth.setLanguageCode(languageCode == 'bs' ? 'hr' : languageCode),
  );

  // --- Sign-in -------------------------------------------------------------

  Future<void> signInWithGoogle() => _signIn(() async {
    if (kIsWeb) return _auth.signInWithPopup(GoogleAuthProvider());
    return _auth.signInWithCredential(await _googleCredential());
  });

  Future<void> signInWithApple() => _signIn(() async {
    if (kIsWeb) return _auth.signInWithPopup(_appleWebProvider);
    if (!_nativeApple) return _auth.signInWithProvider(_appleWebProvider);
    return _auth.signInWithCredential((await _appleCredential()).$1);
  });

  Future<void> signInWithEmail(String email, String password) => _signIn(
    () => _auth.signInWithEmailAndPassword(
      email: _filled(email.trim(), HabittAuthError.invalidEmail),
      password: _filled(password, HabittAuthError.wrongCredentials),
    ),
  );

  /// Creates an email account and sends the verification email (which can be
  /// asked for again, so a failure there doesn't undo the sign-up).
  Future<void> createEmailAccount(String email, String password) async {
    await _signIn(
      () => _auth.createUserWithEmailAndPassword(
        email: _filled(email.trim(), HabittAuthError.invalidEmail),
        password: _filled(password, HabittAuthError.weakPassword),
      ),
    );
    try {
      await sendEmailVerification();
    } on HabittAuthException catch (_) {
      // already logged
    }
  }

  Future<void> sendEmailVerification() =>
      _guard(() async => currentUser?.sendEmailVerification());

  /// Asks the server whether the email has been verified meanwhile.
  Future<bool> checkEmailVerified() => _guard(() async {
    await currentUser?.reload();
    if (currentUser?.emailVerified != true) return false;
    await currentUser?.getIdToken(true);
    return true;
  });

  /// Succeeds for unknown addresses too, so it can't be used to find out who
  /// has an account. Doesn't affect the encryption keys.
  Future<void> sendPasswordReset(String email) => _guard(() async {
    try {
      await _auth.sendPasswordResetEmail(
        email: _filled(email.trim(), HabittAuthError.invalidEmail),
      );
    } on FirebaseAuthException catch (e) {
      if (e.code != 'user-not-found') rethrow;
    }
  });

  Future<void> _signIn(Future<UserCredential> Function() attempt) =>
      _guard(() async {
        // Signing in over an existing session would swap the account under
        // Drive backup. The sheet offers the current account instead.
        if (currentUser != null) throw StateError('already signed in');
        final UserCredential result;
        try {
          result = await attempt();
        } on FirebaseAuthException catch (e) {
          if (e.code == 'account-exists-with-different-credential') {
            final credential = e.credential;
            final email = e.email;
            _pendingLink =
                credential == null || email == null
                    ? null
                    : (credential: credential, email: email);
          }
          rethrow;
        }
        await _finishPendingLink(result.user);
      });

  Future<void> _finishPendingLink(User? user) async {
    final pending = _pendingLink;
    _pendingLink = null;
    if (pending == null ||
        user?.email?.toLowerCase() != pending.email.toLowerCase()) {
      return;
    }
    try {
      await user!.linkWithCredential(pending.credential);
    } catch (e) {
      // signed in all the same; it can be added from the sheet later
      debugPrint('[HABITT_SYNC] linking failed: ${e.runtimeType}');
    }
  }

  // --- Linking -------------------------------------------------------------

  /// Adds another way to sign in to the current account. [password] is for
  /// [HabittSignInMethod.email], which uses the account's own address.
  Future<void> link(HabittSignInMethod method, {String? password}) =>
      _guard(() async {
        final user = currentUser;
        if (user == null) throw StateError('signed out');
        switch (method) {
          case HabittSignInMethod.google:
            kIsWeb
                ? await user.linkWithPopup(GoogleAuthProvider())
                : await user.linkWithCredential(await _googleCredential());
          case HabittSignInMethod.apple:
            if (kIsWeb) {
              await user.linkWithPopup(_appleWebProvider);
            } else if (_nativeApple) {
              await user.linkWithCredential((await _appleCredential()).$1);
            } else {
              await user.linkWithProvider(_appleWebProvider);
            }
          case HabittSignInMethod.email:
            await user.linkWithCredential(
              EmailAuthProvider.credential(
                email: user.email!,
                password: _filled(password, HabittAuthError.weakPassword),
              ),
            );
        }
        await user.reload();
      });

  // --- Re-authentication ---------------------------------------------------

  /// How [reauthenticate] will ask. Apple first when it's linked: deleting the
  /// account has to revoke Apple's access, which takes a fresh Apple sign-in.
  HabittSignInMethod? get reauthMethod {
    final linked = linkedMethods;
    for (final method in const [
      HabittSignInMethod.apple,
      HabittSignInMethod.google,
      HabittSignInMethod.email,
    ]) {
      if (linked.contains(method)) return method;
    }
    return null;
  }

  /// Confirms it's really the user. [password] is for [reauthMethod] email.
  Future<void> reauthenticate({String? password}) =>
      _guard(() => _reauthenticate(password));

  Future<_AppleProof?> _reauthenticate(String? password) async {
    final user = currentUser;
    if (user == null) throw StateError('signed out');
    _AppleProof? proof;
    switch (reauthMethod) {
      case HabittSignInMethod.apple when _nativeApple:
        final (credential, code) = await _appleCredential();
        await user.reauthenticateWithCredential(credential);
        proof = _AppleProof(authorizationCode: code);
      case HabittSignInMethod.apple:
        final result =
            kIsWeb
                ? await user.reauthenticateWithPopup(_appleWebProvider)
                : await user.reauthenticateWithProvider(_appleWebProvider);
        proof = _AppleProof(accessToken: result.credential?.accessToken);
      case HabittSignInMethod.google:
        if (kIsWeb) {
          await user.reauthenticateWithPopup(GoogleAuthProvider());
        } else {
          await user.reauthenticateWithCredential(await _googleCredential());
        }
      case HabittSignInMethod.email:
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(
            email: user.email!,
            password: _filled(password, HabittAuthError.wrongCredentials),
          ),
        );
      case null:
        throw StateError('no sign-in method');
    }
    await user.getIdToken(true);
    return proof;
  }

  // --- Sign-out and deletion -----------------------------------------------

  /// Ends the session, unless Drive backup still uses it.
  Future<void> signOut() => _guard(() async {
    _pendingLink = null;
    if (await sharedWithDrive) return;
    await _signOutOfEverything();
  });

  Future<void> _signOutOfEverything() async {
    if (!kIsWeb) {
      try {
        await ensureGoogleSignInInitialized();
        await GoogleSignIn.instance.signOut();
      } catch (e) {
        debugPrint('[HABITT_SYNC] Google sign-out failed: ${e.runtimeType}');
      }
    }
    await _auth.signOut();
  }

  /// Permanently deletes the account and all its synced data on the server,
  /// after asking the user to sign in once more. Habits on this device stay.
  Future<void> deleteAccount({String? password}) => _guard(() async {
    final proof = await _reauthenticate(password);

    final accessToken = proof?.accessToken;
    if (accessToken != null) {
      try {
        await _auth.revokeAccessToken(accessToken);
      } catch (e) {
        // must not keep the user from deleting their account
        debugPrint('[HABITT_SYNC] Apple revocation failed: ${e.runtimeType}');
      }
    }

    try {
      await _functions
          .httpsCallable(
            'deleteUserAccount',
            options: HttpsCallableOptions(
              timeout: const Duration(seconds: 130),
              limitedUseAppCheckToken: true,
            ),
          )
          .call<Object?>({
            if (proof?.authorizationCode != null)
              'appleAuthCode': proof!.authorizationCode,
          });
    } on FirebaseFunctionsException {
      // The answer can get lost after the account is already gone.
      if (!await _accountIsGone()) rethrow;
    }
    await _signOutOfEverything();
  });

  Future<bool> _accountIsGone() async {
    try {
      await currentUser?.reload();
      return currentUser == null;
    } on FirebaseAuthException catch (e) {
      return e.code == 'user-not-found';
    } catch (_) {
      return false;
    }
  }

  // --- Providers -----------------------------------------------------------

  /// Google's account picker, for identity only: no Drive or other scopes.
  Future<AuthCredential> _googleCredential() async {
    await ensureGoogleSignInInitialized();
    final account = await GoogleSignIn.instance.authenticate();
    return GoogleAuthProvider.credential(
      idToken: account.authentication.idToken,
    );
  }

  static AppleAuthProvider get _appleWebProvider =>
      AppleAuthProvider()..addScope('email');

  /// Apple's native sheet. The nonce ties the answer to this request: Apple
  /// gets its hash, Firebase checks it against the original.
  Future<(AuthCredential, String)> _appleCredential() async {
    final rawNonce = base64Url.encode(HabittCrypto.randomBytes(32));
    final hash = await HabittCrypto.sha256(utf8.encode(rawNonce));
    final apple = await SignInWithApple.getAppleIDCredential(
      scopes: const [AppleIDAuthorizationScopes.email],
      nonce: hash.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
    );
    final credential = OAuthProvider('apple.com').credential(
      idToken: apple.identityToken,
      rawNonce: rawNonce,
      accessToken: apple.authorizationCode,
    );
    return (credential, apple.authorizationCode);
  }

  // --- Errors --------------------------------------------------------------

  /// Firebase answers an empty field with an error that says nothing about it.
  static String _filled(String? value, HabittAuthError ifEmpty) =>
      value == null || value.isEmpty
          ? throw HabittAuthException(ifEmpty, 'empty')
          : value;

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on HabittAuthException {
      rethrow;
    } catch (e) {
      final mapped = mapError(e);
      if (mapped.error != HabittAuthError.cancelled) {
        debugPrint('[HABITT_SYNC] $mapped');
      }
      throw mapped;
    }
  }

  @visibleForTesting
  static HabittAuthException mapError(Object e) {
    switch (e) {
      case FirebaseAuthException():
        return HabittAuthException(_fromAuthCode(e.code), e.code);
      case FirebaseFunctionsException():
        final error =
            e.message == 'requires-recent-login' || e.code == 'unauthenticated'
                ? HabittAuthError.requiresRecentLogin
                : const {'unavailable', 'deadline-exceeded'}.contains(e.code)
                ? HabittAuthError.network
                : HabittAuthError.unknown;
        return HabittAuthException(error, e.code);
      case GoogleSignInException():
        final error = switch (e.code) {
          GoogleSignInExceptionCode.canceled ||
          GoogleSignInExceptionCode.interrupted => HabittAuthError.cancelled,
          _ => HabittAuthError.unknown,
        };
        return HabittAuthException(error, e.code.name);
      case SignInWithAppleAuthorizationException():
        return HabittAuthException(
          e.code == AuthorizationErrorCode.canceled
              ? HabittAuthError.cancelled
              : HabittAuthError.unknown,
          e.code.name,
        );
      default:
        return HabittAuthException(
          HabittAuthError.unknown,
          e.runtimeType.toString(),
        );
    }
  }

  static HabittAuthError _fromAuthCode(String code) => switch (code) {
    'network-request-failed' => HabittAuthError.network,
    'wrong-password' ||
    'user-not-found' ||
    'user-disabled' ||
    'invalid-credential' ||
    'INVALID_LOGIN_CREDENTIALS' => HabittAuthError.wrongCredentials,
    'invalid-email' || 'missing-email' => HabittAuthError.invalidEmail,
    'email-already-in-use' => HabittAuthError.emailInUse,
    'weak-password' ||
    'password-does-not-meet-requirements' => HabittAuthError.weakPassword,
    'too-many-requests' => HabittAuthError.tooManyRequests,
    'account-exists-with-different-credential' =>
      HabittAuthError.otherMethodExists,
    'credential-already-in-use' => HabittAuthError.alreadyLinkedElsewhere,
    'user-mismatch' => HabittAuthError.wrongAccount,
    'requires-recent-login' => HabittAuthError.requiresRecentLogin,
    'canceled' ||
    'cancelled' ||
    'web-context-canceled' ||
    'web-context-cancelled' ||
    'popup-closed-by-user' ||
    'cancelled-popup-request' => HabittAuthError.cancelled,
    _ => HabittAuthError.unknown,
  };
}
