import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/services/cloud_storage_adapter.dart';
import 'package:habitt/util/update_last_date.dart';

import '../fixtures/memory_cloud.dart';
import '../fixtures/sync_lab.dart';

// A forced full sync ("Back up now", joining, compaction) uploads a new full
// backup and deletes deltas. It may only delete those the new backup contains.

/// A [MemoryCloud] whose downloads can fail, and where another device can do
/// something at a chosen moment.
class _Cloud extends MemoryCloud {
  _Cloud(this.backend);

  final BackupBackend backend;
  final Set<String> failing = {};
  void Function()? onBackupUpload;

  Iterable<CloudFileInfo> get deltas =>
      files.map((f) => f.$1).where((f) => f.name.contains('habitt-delta'));
  int get backups => names.where((n) => n.contains('habitt-backup')).length;

  void put(String id, String name, Uint8List bytes) {
    final now = DateTime.now().toUtc();
    files
      ..removeWhere((f) => f.$1.id == id)
      ..add((
        CloudFileInfo(id: id, name: name, createdTime: now, modifiedTime: now),
        bytes,
      ));
  }

  Uint8List bytesOf(String id) => files.firstWhere((f) => f.$1.id == id).$2;

  @override
  Future<void> upload(String filename, Uint8List bytes) async {
    if (filename.contains('habitt-backup')) onBackupUpload?.call();
    await super.upload(filename, bytes);
  }

  // Drive throws, the iCloud adapter returns null
  @override
  Future<Uint8List?> downloadById(String id) async {
    if (!failing.contains(id)) return super.downloadById(id);
    if (backend == BackupBackend.iCloud) return null;
    throw StateError('no connection');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SyncLab lab;

  setUp(() async {
    NewDayGate.reset();
    FlutterSecureStorage.setMockInitialValues({});
    GoogleSignInPlatform.instance = FakeGoogleSignIn('ana@gmail.com');
    lab = await SyncLab.open();
  });
  tearDown(() async {
    await lab.close();
    NewDayGate.reset();
  });

  for (final backend in BackupBackend.values) {
    group(backend.name, () {
      late _Cloud cloud;
      setUp(() => cloud = _Cloud(backend));

      Future<SyncDevice> device(String name, {List<Habit>? habits}) async {
        final d = await lab.device(
          name,
          habits: habits ?? [testHabit(1, 'read')],
        );
        d.backup.debugUseAdapter(cloud, backend: backend);
        // stops its timers
        addTearDown(
          backend == BackupBackend.iCloud
              ? d.backup.deactivateICloud
              : d.backup.disconnectDrive,
        );
        return d;
      }

      Future<void> sync(SyncDevice d, {bool force = false}) async {
        await lab.use(d);
        await d.backup.performSync(force);
        await d.settle();
        expect(d.backup.lastError, isNull);
      }

      /// [a] adds a habit and uploads it as a delta. It syncs again after, so
      /// its later deltas no longer carry it.
      Future<CloudFileInfo> addOn(SyncDevice a, int id, String name) async {
        await lab.use(a);
        final before = {for (final f in cloud.deltas) f.id};
        await a.add(id, name);
        await a.upload();
        final delta = cloud.deltas.singleWhere((f) => !before.contains(f.id));
        await sync(a);
        await sync(a);
        cloud.files.removeWhere(
          (f) =>
              f.$1.name.contains('habitt-delta') &&
              f.$1.id != delta.id &&
              !before.contains(f.$1.id),
        );
        return delta;
      }

      /// Two devices that have synced the same habit.
      Future<(SyncDevice, SyncDevice)> pair() async {
        final a = await device('a');
        await sync(a, force: true);
        final b = await device('b');
        await sync(b, force: true);
        return (a, b);
      }

      test('"Back up now" merges a pending delta before deleting it', () async {
        final (a, b) = await pair();
        await addOn(a, 2, 'run');

        await sync(b, force: true);
        expect(b.names, {'read', 'run'});
        expect(cloud.deltas, isEmpty);

        // and the new full backup has it
        final c = await device('c', habits: []);
        await sync(c, force: true);
        expect(c.names, {'read', 'run'});
      });

      test('a joining device gets pending deltas', () async {
        final a = await device('a');
        await sync(a, force: true);
        await addOn(a, 2, 'run');

        final b = await device('b', habits: [testHabit(3, 'swim')]);
        await b.backup.confirmMerge();
        await b.settle();
        expect(b.backup.lastError, isNull);
        expect(b.names, {'read', 'run', 'swim'});
        expect(cloud.deltas, isEmpty);

        await sync(a);
        expect(a.names, {'read', 'run', 'swim'});
      });

      test('a reinstalled device gets its own deltas back', () async {
        final a = await device('a');
        await sync(a, force: true);
        await addOn(a, 2, 'run');

        // same name: same device id
        final again = await device('a', habits: []);
        await sync(again, force: true);
        expect(again.names, {'read', 'run'});
        expect(cloud.deltas, isEmpty);
      });

      test('a delta that fails to download stays and is retried', () async {
        final (a, b) = await pair();
        final lost = await addOn(a, 2, 'run');
        await addOn(a, 3, 'swim');
        cloud.failing.add(lost.id);

        await sync(b, force: true);
        expect(b.names, {'read', 'swim'});
        expect(cloud.deltas.map((f) => f.id), [lost.id]);

        // still failing in ordinary syncs
        await sync(b);
        await sync(b);
        expect(b.names, {'read', 'swim'});
        expect(cloud.deltas.map((f) => f.id), contains(lost.id));

        // older than the sync cursor by now, beyond its slack
        final i = cloud.files.indexWhere((f) => f.$1.id == lost.id);
        final old = DateTime.now().toUtc().subtract(const Duration(hours: 1));
        cloud.files[i] = (
          CloudFileInfo(
            id: lost.id,
            name: lost.name,
            createdTime: old,
            modifiedTime: old,
          ),
          cloud.files[i].$2,
        );
        cloud.failing.clear();
        await sync(b);
        expect(b.names, {'read', 'run', 'swim'});

        await sync(b, force: true);
        expect(cloud.deltas, isEmpty);
      });

      test('a delta that cannot be read stays', () async {
        final (_, b) = await pair();
        cloud.put('bad', '1-device-c-habitt-delta.habittd', Uint8List(3));
        await sync(b, force: true);
        expect(cloud.deltas.map((f) => f.id), ['bad']);
        await sync(b);
        await sync(b, force: true);
        expect(cloud.deltas.map((f) => f.id), ['bad']);
      });

      test('a delta uploaded meanwhile stays and is applied next', () async {
        final (a, b) = await pair();
        final delta = await addOn(a, 2, 'run');
        final bytes = cloud.bytesOf(delta.id);
        await cloud.delete(delta.id);
        cloud.onBackupUpload = () {
          cloud.onBackupUpload = null;
          cloud.put('late', delta.name, bytes);
        };

        await sync(b, force: true);
        expect(b.names, {'read'});
        expect(cloud.deltas.map((f) => f.id), ['late']);
        await sync(b);
        expect(b.names, {'read', 'run'});
      });

      test('nor is one replaced meanwhile under the same name', () async {
        // iCloud: two uploads within a minute are one file
        final (a, b) = await pair();
        final second = await addOn(a, 2, 'run');
        final newer = cloud.bytesOf(second.id);
        await cloud.delete(second.id);
        final first = await addOn(a, 3, 'swim');
        cloud.onBackupUpload = () {
          cloud.onBackupUpload = null;
          cloud.put(first.id, first.name, newer);
        };

        await sync(b, force: true);
        expect(b.names, {'read', 'swim'});
        expect(cloud.deltas.map((f) => f.id), [first.id]);
        await sync(b);
        expect(b.names, {'read', 'run', 'swim'});
      });

      test('a failed upload deletes nothing', () async {
        final (a, b) = await pair();
        final delta = await addOn(a, 2, 'run');
        cloud.onBackupUpload = () => throw StateError('no connection');
        await lab.use(b);
        await b.backup.performSync(true);
        expect(b.backup.syncState, SyncState.error);
        expect(cloud.deltas.map((f) => f.id), [delta.id]);
      });

      test('compaction keeps what it could not read, and ends', () async {
        final (a, b) = await pair();
        final lost = await addOn(a, 2, 'run');
        final good = await addOn(a, 3, 'swim');
        final bytes = cloud.bytesOf(good.id);
        for (var i = 0; i < 20; i++) {
          cloud.put('more-$i', '$i-device-a-habitt-delta.habittd', bytes);
          cloud.put('bad-$i', '$i-device-c-habitt-delta.habittd', Uint8List(3));
        }
        cloud.failing.add(lost.id);

        await sync(b);
        expect(b.names, {'read', 'swim'});
        final stay = {lost.id, for (var i = 0; i < 20; i++) 'bad-$i'};
        expect({for (final f in cloud.deltas) f.id}, stay);

        var uploads = 0;
        cloud.onBackupUpload = () => uploads++;
        await sync(b);
        await sync(b);
        expect(uploads, 0);
      });

      test('the first upload, and replacing the cloud backup', () async {
        final a = await device('a');
        await sync(a, force: true);
        expect(cloud.backups, 1);
        await addOn(a, 2, 'run');

        final b = await device('b', habits: [testHabit(3, 'swim')]);
        await b.backup.confirmUploadMine();
        await b.settle();
        expect(b.backup.lastError, isNull);
        expect(b.names, {'swim'});
        expect(cloud.backups, 1);
        expect(cloud.deltas, isEmpty);

        await sync(b, force: true);
        expect(b.names, {'swim'});
      });
    });
  }
}
