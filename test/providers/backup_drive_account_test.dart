import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:habitt/models/backup_metadata.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/services/account_actions.dart';
import 'package:habitt/services/backup_service.dart';
import 'package:habitt/services/google_sign_in_setup.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/util/update_last_date.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_firebase_auth.dart';
import '../fixtures/memory_cloud.dart';
import '../fixtures/sync_lab.dart';

// Google Drive and the account are two things: connecting Drive logs in only
// who is logged out, and neither turning it off nor losing it logs anyone out.
// Name and photo travel with the backups.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SyncLab lab;
  late FakeGoogleSignIn google;

  setUp(() async {
    NewDayGate.reset();
    FlutterSecureStorage.setMockInitialValues({});
    lab = await SyncLab.open();
    GoogleSignInPlatform.instance = google = FakeGoogleSignIn('ana@gmail.com');
  });
  tearDown(() async {
    await lab.close();
    NewDayGate.reset();
  });

  Future<SyncDevice> device(String name, {MemoryCloud? cloud}) async {
    final d = await lab.device(name, habits: [testHabit(1, 'read')]);
    if (cloud != null) d.drive = cloud;
    d.firebase.googleUser = FakeUser('g', email: 'ana@gmail.com');
    addTearDown(d.backup.disconnectDrive);
    return d;
  }

  Future<bool> connect(SyncDevice d) async {
    final loggedIn = await d.backup.connectDrive();
    await d.idle();
    return loggedIn;
  }

  group('connecting', () {
    test('logged out, it logs in with the Google account', () async {
      final d = await device('a');
      expect(await connect(d), isTrue);
      expect(d.backup.lastError, isNull);
      expect(d.firebase.currentUser!.uid, 'g');
      expect(d.backup.isDriveConnected, isTrue);
      expect(d.backup.isCloudConnected, isTrue);
      expect(d.drive.names, contains(contains('habitt-backup')));
    });

    for (final email in ['ana@gmail.com', 'ana@work.com']) {
      test('logged in, the account stays ($email)', () async {
        final d = await device('a');
        d.firebase.session(FakeUser('mine', email: 'ana@gmail.com'));
        google.email = email;
        expect(await connect(d), isFalse);
        expect(d.firebase.calls, isEmpty);
        expect(d.firebase.currentUser!.uid, 'mine');
        expect(d.backup.driveAccount!.email, email);
      });
    }

    test('closing the picker changes nothing', () async {
      final d = await device('a');
      google.email = null;
      expect(await connect(d), isFalse);
      expect(d.firebase.currentUser, isNull);
      expect(d.backup.isDriveConnected, isFalse);
    });
  });

  group('turning it off', () {
    test('keeps the login, the habits and the files', () async {
      final d = await device('a');
      await connect(d);
      final files = d.drive.names;
      await d.backup.disconnectDrive();
      expect(d.backup.isCloudConnected, isFalse);
      expect(d.firebase.currentUser, isNotNull);
      expect(d.names, {'read'});
      expect(d.drive.names, files);
      expect(files, isNotEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kDriveAccountEmailPref), isNull);
    });

    test('with iCloud on it only forgets the Google account', () async {
      final d = await device('a');
      await connect(d);
      final synced = d.backup.lastSyncTime;
      final iCloud = MemoryCloud();
      d.backup.debugUseAdapter(iCloud, backend: BackupBackend.iCloud);
      await d.backup.disconnectDrive();
      expect(d.backup.isICloudConnected, isTrue);
      expect(iCloud.disposed, isFalse);
      expect(d.backup.lastSyncTime, synced);
      // and iCloud doesn't fall back to it later
      await d.backup.deactivateICloud();
      expect(d.backup.isCloudConnected, isFalse);
    });
  });

  group('app start', () {
    Future<(BackupProvider, FakeFirebaseAuth)> start({FakeUser? user}) async {
      SharedPreferences.setMockInitialValues({
        kDriveAccountEmailPref: 'ana@gmail.com',
      });
      BackupService.debugMetadata =
          () async => BackupMetadata(
            deviceId: 'device',
            model: 'phone',
            os: 'test',
            createdAt: DateTime.now().toUtc(),
          );
      final firebase = FakeFirebaseAuth(user);
      final bp = BackupProvider(
        auth: firebase,
        openDrive: (_) => MemoryCloud(),
      );
      addTearDown(bp.disconnectDrive);
      await bp.initialize();
      return (bp, firebase);
    }

    test('Drive comes back without a login', () async {
      final (bp, _) = await start();
      expect(bp.isDriveConnected, isTrue);
      expect(bp.driveAccount!.email, 'ana@gmail.com');
    });

    test('revoked access disconnects Drive, not the user', () async {
      google.driveAllowed = false;
      final (bp, firebase) = await start(user: FakeUser('mine'));
      expect(bp.isDriveConnected, isFalse);
      expect(bp.pendingNotification, BackupProvider.driveRevokedNotice);
      expect(firebase.currentUser, isNotNull);
      expect(firebase.calls, isEmpty);
    });
  });

  test('logging out without Habitt accounts ends Drive and login', () async {
    final d = await device('a');
    await connect(d);
    await logOut(
      sync: null,
      backup: d.backup,
      auth: HabittAuthService(auth: d.firebase, functions: FakeFunctions()),
    );
    expect(d.backup.isCloudConnected, isFalse);
    expect(d.firebase.currentUser, isNull);
    expect(d.names, {'read'});
  });

  group('deleting the account without Habitt accounts', () {
    test('signs in again when Firebase asks for it', () async {
      final d = await device('a');
      await connect(d);
      (d.firebase.currentUser! as FakeUser).deleteErrors.add(
        'requires-recent-login',
      );
      expect(await d.backup.deleteAccountFromDrive(), isTrue);
      expect(
        d.firebase.calls,
        containsAllInOrder(['reauth google.com', 'delete']),
      );
    });

    test('cancelled or failed, everything stays', () async {
      final d = await device('a');
      await connect(d);
      final user = d.firebase.currentUser! as FakeUser;
      user.deleteErrors.add('requires-recent-login');
      google.email = null;
      expect(await d.backup.deleteAccountFromDrive(), isFalse);
      expect(d.backup.lastError, isNull);
      user.deleteErrors.add('network-request-failed');
      expect(await d.backup.deleteAccountFromDrive(), isFalse);
      expect(d.backup.lastError, isNotNull);
      expect(d.firebase.currentUser, isNotNull);
      expect(d.backup.isDriveConnected, isTrue);
    });
  });

  group('name and photo', () {
    final photoA = Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]);
    final photoB = Uint8List.fromList([0xFF, 0xD8, 0xFF, 2]);
    Uint8List? photoOf(SyncDevice d) => d.profile.forUpload?.photo.value;

    /// [b] is new, in use, and was asked what to do with the backup of [a].
    Future<(SyncDevice, SyncDevice)> pair({
      String? nameOnB,
      Uint8List? photoOnB,
    }) async {
      final cloud = MemoryCloud();
      final a = await device('a', cloud: cloud);
      await a.profile.save(name: 'Ana', photo: photoA);
      await connect(a);
      final b = await device('b', cloud: cloud);
      await b.profile.save(name: nameOnB, photo: photoOnB);
      await connect(b);
      expect(b.backup.pendingRestoreDecision, isTrue);
      return (a, b);
    }

    Future<void> sync(SyncDevice d) async {
      await lab.use(d);
      await d.backup.performSync();
      await d.idle();
      expect(d.backup.lastError, isNull);
    }

    test('the synced ones win over newer ones here', () async {
      final (_, b) = await pair(nameOnB: 'Phone', photoOnB: photoB);
      await b.backup.confirmMerge();
      await b.idle();
      expect(b.profile.name, 'Ana');
      expect(photoOf(b), photoA);
    });

    test('also when the habits here get replaced', () async {
      final (_, b) = await pair(nameOnB: 'Phone');
      await b.backup.confirmReplace();
      await b.idle();
      expect(b.profile.name, 'Ana');
      expect(photoOf(b), photoA);
    });

    test('keeping this phone keeps its name, everywhere', () async {
      final (a, b) = await pair(nameOnB: 'Phone');
      await b.backup.confirmUploadMine();
      await b.idle();
      expect(b.profile.name, 'Phone');
      await sync(a);
      expect(a.profile.name, 'Phone');
      // nothing was chosen instead of it
      expect(photoOf(a), photoA);
    });

    test('later the newest change wins, each on its own', () async {
      final (a, b) = await pair();
      await b.backup.confirmMerge();
      await b.idle();
      await b.profile.save(name: 'Ana B.');
      await sync(b);
      await lab.use(a);
      await a.profile.save(photo: photoB);
      await sync(a);
      expect(a.profile.name, 'Ana B.');
      await sync(b);
      expect(photoOf(b), photoB);
      expect(b.profile.name, 'Ana B.');
      await b.profile.save(removePhoto: true);
      await sync(b);
      await sync(a);
      expect(a.profile.hasPhoto, isFalse);
    });

    test('an unchanged photo is not sent again', () async {
      final (a, b) = await pair();
      await b.backup.confirmMerge();
      await b.idle();
      await sync(a);
      await sync(a);
      final count = a.drive.files.length;
      await sync(a);
      expect(a.drive.files.length, count);
    });

    test('an older backup brings back habits only', () async {
      final d = await device('a');
      await d.profile.save(name: 'Old');
      await connect(d);
      final backup = d.drive.files.firstWhere(
        (f) => f.$1.name.contains('habitt-backup'),
      );
      await d.profile.save(name: 'New');
      await d.backup.replaceFromBackupFile(backup.$1.id);
      await d.idle();
      expect(d.backup.lastError, isNull);
      expect(d.profile.name, 'New');
    });
  });
}
