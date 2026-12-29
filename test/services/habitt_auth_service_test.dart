import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../fixtures/fake_firebase_auth.dart';

Matcher _failsWith(HabittAuthError error) =>
    throwsA(isA<HabittAuthException>().having((e) => e.error, 'error', error));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseAuth firebase;
  late FakeFunctions functions;

  HabittAuthService service() =>
      HabittAuthService(auth: firebase, functions: functions);

  setUp(() {
    firebase = FakeFirebaseAuth();
    functions = FakeFunctions();
  });

  group('email', () {
    test('a new account can be used once its email is confirmed', () async {
      final auth = service();
      await auth.createEmailAccount(' a@b.c ', 'secret1');
      expect(firebase.calls, ['verify a@b.c', 'signOut']);
      expect(auth.currentUser, isNull);

      // too early: a new link, still nobody signed in
      firebase.calls.clear();
      await expectLater(
        auth.signInWithEmail('a@b.c', 'secret1'),
        _failsWith(HabittAuthError.confirmationSent),
      );
      expect(firebase.calls, ['verify a@b.c', 'signOut']);
      expect(auth.currentUser, isNull);

      firebase.accounts['a@b.c']!.$2.linkOpened = true;
      await auth.signInWithEmail('a@b.c', 'secret1');
      expect(auth.currentUser, isNotNull);
    });

    test("says so when a new link can't be sent", () async {
      final auth = service();
      await auth.createEmailAccount('a@b.c', 'secret1');
      firebase.accounts['a@b.c']!.$2.emailFails = true;
      await expectLater(
        auth.signInWithEmail('a@b.c', 'secret1'),
        _failsWith(HabittAuthError.notConfirmed),
      );
      expect(auth.currentUser, isNull);
    });

    test('an interrupted sign-up is no obstacle to signing in', () async {
      firebase.session(
        FakeUser('old', providers: ['password'], emailVerified: false),
      );
      firebase.accounts['a@b.c'] = (
        'secret1',
        FakeUser('u', email: 'a@b.c', providers: ['password']),
      );
      await service().signInWithEmail('a@b.c', 'secret1');
      expect(firebase.currentUser!.uid, 'u');
    });

    test('wrong password', () async {
      await expectLater(
        service().signInWithEmail('a@b.c', 'nope'),
        _failsWith(HabittAuthError.wrongCredentials),
      );
    });

    test('empty fields say which one is missing', () async {
      final auth = service();
      await expectLater(
        auth.signInWithEmail(' ', 'secret1'),
        _failsWith(HabittAuthError.invalidEmail),
      );
      await expectLater(
        auth.signInWithEmail('a@b.c', ''),
        _failsWith(HabittAuthError.wrongCredentials),
      );
      await expectLater(
        auth.createEmailAccount('a@b.c', ''),
        _failsWith(HabittAuthError.weakPassword),
      );
      await expectLater(
        auth.sendPasswordReset(''),
        _failsWith(HabittAuthError.invalidEmail),
      );
    });

    test("a reset doesn't tell whether the account exists", () async {
      await service().sendPasswordReset('nobody@b.c');
      expect(firebase.calls, ['reset nobody@b.c']);
    });

    test('Google and Apple accounts need no verification', () {
      firebase.session(
        FakeUser('u', providers: ['apple.com'], emailVerified: false),
      );
      expect(service().needsEmailVerification, isFalse);
    });
  });

  test('never signs in over the session Drive backup uses', () async {
    final driveUser = FakeUser('drive-user', email: 'd@b.c');
    firebase.session(driveUser);
    firebase.accounts['a@b.c'] = ('secret1', FakeUser('other'));
    await expectLater(
      service().signInWithEmail('a@b.c', 'secret1'),
      _failsWith(HabittAuthError.unknown),
    );
    expect(firebase.currentUser, driveUser);
  });

  group('an account made with another method', () {
    Future<FakeUser> signInAfterConflict(String email) async {
      final auth = service();
      firebase.nextError = FirebaseAuthException(
        code: 'account-exists-with-different-credential',
        email: 'a@b.c',
        credential: OAuthProvider('apple.com').credential(idToken: 'x'),
      );
      await expectLater(
        auth.signInWithApple(),
        _failsWith(HabittAuthError.otherMethodExists),
      );
      final user = FakeUser('u', email: email, providers: ['password']);
      firebase.accounts[email] = ('secret1', user);
      await auth.signInWithEmail(email, 'secret1');
      return user;
    }

    test('gets the new one added after signing in', () async {
      final user = await signInAfterConflict('A@b.c');
      expect(user.providers, ['password', 'apple.com']);
    });

    test('but not when a different account was used', () async {
      final user = await signInAfterConflict('else@b.c');
      expect(user.providers, ['password']);
    });
  });

  test('signing out always ends the session', () async {
    firebase.session(FakeUser('u'));
    await service().signOut();
    expect(firebase.currentUser, isNull);
  });

  test('a new account gets the name', () async {
    await service().createEmailAccount('a@b.c', 'secret1', name: 'Ana');
    expect(firebase.accounts['a@b.c']!.$2.displayName, 'Ana');
  });

  test('notices an account that was deleted on another device', () async {
    final user = FakeUser('u');
    firebase.session(user);
    expect(await service().isDeletedElsewhere(), isFalse);
    user.deleted = true;
    expect(await service().isDeletedElsewhere(), isTrue);
  });

  group('deleting the account', () {
    setUp(() {
      final user = FakeUser('u', email: 'a@b.c', providers: ['password']);
      firebase
        ..accounts['a@b.c'] = ('secret1', user)
        ..session(user);
    });

    test('asks for the password first', () async {
      await expectLater(
        service().deleteAccount(password: 'nope'),
        _failsWith(HabittAuthError.wrongCredentials),
      );
      expect(functions.calls, isEmpty);
      expect(firebase.currentUser, isNotNull);
    });

    test('calls the function with a single-use App Check token', () async {
      await service().deleteAccount(password: 'secret1');
      expect(functions.calls, [<String, Object?>{}]);
      expect(functions.options!.limitedUseAppCheckToken, isTrue);
      expect(firebase.currentUser, isNull);
    });

    test('confirms with Apple when linked, and revokes it', () async {
      (firebase.currentUser! as FakeUser).providers.addAll([
        'google.com',
        'apple.com',
      ]);
      await service().deleteAccount();
      expect(
        firebase.calls,
        containsAllInOrder([
          'reauth apple.com',
          'revoke apple-token',
          'signOut',
        ]),
      );
      expect(functions.calls, hasLength(1));
    });

    test('a failure keeps the user signed in', () async {
      functions.error = FirebaseFunctionsException(
        code: 'unavailable',
        message: 'offline',
      );
      await expectLater(
        service().deleteAccount(password: 'secret1'),
        _failsWith(HabittAuthError.network),
      );
      expect(firebase.currentUser, isNotNull);
    });

    test('a lost answer still counts when the account is gone', () async {
      functions.error = FirebaseFunctionsException(
        code: 'deadline-exceeded',
        message: 'timeout',
      );
      (firebase.currentUser! as FakeUser).deleted = true;
      await service().deleteAccount(password: 'secret1');
      expect(firebase.currentUser, isNull);
    });
  });

  test('errors', () {
    HabittAuthError map(Object e) => HabittAuthService.mapError(e).error;
    expect(
      map(
        const GoogleSignInException(code: GoogleSignInExceptionCode.canceled),
      ),
      HabittAuthError.cancelled,
    );
    expect(
      map(
        const SignInWithAppleAuthorizationException(
          code: AuthorizationErrorCode.canceled,
          message: '',
        ),
      ),
      HabittAuthError.cancelled,
    );
    for (final code in ['user-cancelled', 'web-context-canceled']) {
      expect(map(FirebaseAuthException(code: code)), HabittAuthError.cancelled);
    }
    expect(
      map(FirebaseAuthException(code: 'network-request-failed')),
      HabittAuthError.network,
    );
    expect(
      map(
        FirebaseFunctionsException(
          code: 'failed-precondition',
          message: 'requires-recent-login',
        ),
      ),
      HabittAuthError.requiresRecentLogin,
    );
    expect(map(PlatformException(code: 'x')), HabittAuthError.unknown);
  });
}
