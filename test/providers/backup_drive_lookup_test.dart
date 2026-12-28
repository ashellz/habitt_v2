import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/services/drive_storage_adapter.dart';
import 'package:habitt/util/update_last_date.dart';
import 'package:habitt/services/cloud_storage_adapter.dart';

import '../fixtures/fake_drive_server.dart';
import '../fixtures/fake_firebase_auth.dart';
import '../fixtures/memory_cloud.dart';
import '../fixtures/sync_lab.dart';

// A Drive lookup that fails must not look like an empty Drive: this device's
// data was then uploaded in front of the existing backup, and its key over the
// account's.

class _Account implements GoogleIdentity {
  @override
  String get id => 'google-ana';
  @override
  String get email => 'ana@gmail.com';
  @override
  String? get displayName => null;
  @override
  String? get photoUrl => null;
}

/// Asking for a token can fail, as without a connection.
class _Google extends FakeGoogleSignIn {
  _Google() : super('ana@gmail.com');
  bool offline = false;

  @override
  Future<ClientAuthorizationTokenData?> clientAuthorizationTokensForScopes(
    ClientAuthorizationTokensForScopesParameters params,
  ) {
    if (offline) throw StateError('no connection');
    return super.clientAuthorizationTokensForScopes(params);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SyncLab lab;
  late _Google google;
  late FakeDriveServer server;

  DriveStorageAdapter adapter() =>
      DriveStorageAdapter(account: _Account(), openClient: server.client);

  setUp(() async {
    NewDayGate.reset();
    FlutterSecureStorage.setMockInitialValues({});
    GoogleSignInPlatform.instance = google = _Google();
    server = FakeDriveServer();
    lab = await SyncLab.open();
  });
  tearDown(() async {
    await lab.close();
    NewDayGate.reset();
  });

  /// Nothing cached, like a freshly opened app.
  Future<SyncDevice> device(String name, List<Habit> habits) async {
    final d = await lab.device(name, habits: habits);
    d.backup.debugUseAdapter(adapter());
    addTearDown(d.backup.disconnectDrive);
    return d;
  }

  Future<void> sync(SyncDevice d) async {
    await d.backup.performSync(true);
    await d.settle();
  }

  /// Fails the first [count] lookups of the backup folder.
  void failLookups(int count) {
    var left = count;
    server.fails =
        (r) => FakeDriveServer.isFolderLookup(r) && left > 0 && left-- > 0;
  }

  group('the adapter', () {
    final calls = {
      'listFiles': (DriveStorageAdapter a) => a.listFiles(nameContains: 'x'),
      'download': (DriveStorageAdapter a) => a.download('metadata.meta'),
      'downloadKeyFile': (DriveStorageAdapter a) => a.downloadKeyFile(),
      'deleteAll': (DriveStorageAdapter a) => a.deleteAll(),
    };
    for (final MapEntry(key: name, value: call) in calls.entries) {
      test('$name fails when the lookup does', () async {
        google.offline = true;
        await expectLater(call(adapter()), throwsA(anything));
        google.offline = false;
        google.driveAllowed = false;
        await expectLater(call(adapter()), throwsA(anything));
        google.driveAllowed = true;
        failLookups(1);
        await expectLater(call(adapter()), throwsA(anything));
      });
    }

    test('no folder or no file is just empty', () async {
      final a = adapter();
      expect(await a.listFiles(nameContains: 'x'), isEmpty);
      expect(await a.download('metadata.meta'), isNull);
      expect(await a.downloadKeyFile(), isNull);
      await a.deleteAll();
      await a.deleteKeyFile();
      expect(server.folders, 0);

      await a.uploadKeyFile(Uint8List.fromList([1, 2, 3]));
      expect(await a.downloadKeyFile(), [1, 2, 3]);
      expect(await a.download('metadata.meta'), isNull);
    });

    test('deleteAll fails when a file stays', () async {
      final a = adapter();
      await a.uploadKeyFile(Uint8List(3));
      server.fails = FakeDriveServer.isDelete;
      await expectLater(a.deleteAll(), throwsA(anything));
    });
  });

  test('the first sync uploads, the next device merges', () async {
    final a = await device('a', [testHabit(1, 'read')]);
    await sync(a);
    expect(a.backup.lastError, isNull);
    expect(server.names, containsAll(['key.key', 'metadata.meta']));
    final b = await device('b', [testHabit(2, 'run')]);
    await sync(b);
    expect(b.backup.lastError, isNull);
    expect(b.names, {'read', 'run'});
  });

  test('a failed folder lookup hides no backup and keeps the key', () async {
    final a = await device('a', [testHabit(1, 'read')]);
    await sync(a);
    final before = server.names.toList();
    final key = server.bytesOf('key.key');

    for (var failures = 1; failures <= 8; failures++) {
      // each device has its own keychain
      FlutterSecureStorage.setMockInitialValues({});
      final b = await device('b$failures', [testHabit(2, 'run')]);
      failLookups(failures);
      await sync(b);
      expect(server.bytesOf('key.key'), key, reason: '$failures failures');
      if (b.backup.lastError != null) {
        expect(server.names, before, reason: '$failures failures');
        server.fails = (_) => false;
        await sync(b);
      }
      expect(b.backup.lastError, isNull);
      expect(b.names, {'read', 'run'}, reason: '$failures failures');
      before
        ..clear()
        ..addAll(server.names);
    }
  });

  test('"Use this device" that fails to delete asks again', () async {
    final a = await device('a', [testHabit(1, 'read')]);
    await sync(a);
    final before = server.names.toList();
    final b = await device('b', [testHabit(2, 'run')]);
    server.fails = FakeDriveServer.isDelete;
    await b.backup.confirmUploadMine();
    expect(b.backup.syncState, SyncState.error);
    expect(server.names, before);
    expect(b.backup.pendingRestoreDecision, isTrue);

    server.fails = (_) => false;
    await b.backup.confirmUploadMine();
    await b.settle();
    expect(b.backup.lastError, isNull);
    expect(server.names.where((n) => n.contains('backup')), hasLength(1));
    expect(b.names, {'run'});
  });

  test('connecting fails when Drive can\'t be checked', () async {
    final a = await device('a', [testHabit(1, 'read')]);
    await sync(a);
    final before = server.names.toList();

    final cloud = _FailingList();
    final b = await lab.device('b', habits: [testHabit(2, 'run')]);
    b.firebase.googleUser = FakeUser('g', email: 'ana@gmail.com');
    b.drive = cloud;
    await b.backup.connectDrive();
    await b.idle();
    expect(b.backup.lastError, isNotNull);
    expect(b.backup.isDriveConnected, isFalse);
    expect(server.names, before);

    cloud.failing = false;
    await b.backup.connectDrive();
    await b.idle();
    addTearDown(b.backup.disconnectDrive);
    expect(b.backup.isDriveConnected, isTrue);
  });
}

class _FailingList extends MemoryCloud {
  bool failing = true;

  @override
  Future<List<CloudFileInfo>> listFiles({
    required String nameContains,
    DateTime? modifiedAfter,
    DateTime? createdBefore,
  }) {
    if (failing) throw StateError('no connection');
    return super.listFiles(
      nameContains: nameContains,
      modifiedAfter: modifiedAfter,
      createdBefore: createdBefore,
    );
  }
}
