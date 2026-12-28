import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/services/cloud_storage_adapter.dart';
import 'package:habitt/util/update_last_date.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/memory_cloud.dart';
import '../fixtures/sync_lab.dart';

// Ways a Drive / iCloud backup lost changes: files uploaded within one minute
// shared a name, a full backup that couldn't be read was ignored and hidden
// behind a new one, and deltas were deleted by age alone.

/// A [MemoryCloud] whose downloads can fail. On iCloud a file's id is its path
/// and an upload replaces the file already there, as the plugin does.
class _Cloud extends MemoryCloud {
  _Cloud(this.backend);

  final BackupBackend backend;

  /// Parts of the names of files that can't be downloaded.
  final Set<String> failing = {};

  /// Parts of the names of files that can't be deleted. The adapters only log
  /// that.
  final Set<String> undeletable = {};

  @override
  Future<void> delete(String id) async {
    final name = files.where((f) => f.$1.id == id).firstOrNull?.$1.name;
    if (name != null && undeletable.any(name.contains)) return;
    await super.delete(id);
  }

  /// Makes the files with [part] in their name [days] days old.
  void age(String part, int days) {
    final time = DateTime.now().toUtc().subtract(Duration(days: days));
    for (final (i, (info, bytes)) in files.indexed) {
      if (!info.name.contains(part)) continue;
      files[i] = (
        CloudFileInfo(
          id: info.id,
          name: info.name,
          createdTime: time,
          modifiedTime: time,
        ),
        bytes,
      );
    }
  }

  List<CloudFileInfo> _named(String part) => [
    for (final f in files)
      if (f.$1.name.contains(part)) f.$1,
  ];
  List<CloudFileInfo> get deltas => _named('habitt-delta');
  List<CloudFileInfo> get backups => _named('habitt-backup');

  @override
  Future<void> upload(String filename, Uint8List bytes) async {
    if (backend == BackupBackend.googleDrive) {
      return super.upload(filename, bytes);
    }
    final id = 'habitt_backups/$filename';
    final now = DateTime.now().toUtc();
    files
      ..removeWhere((f) => f.$1.id == id)
      ..add((
        CloudFileInfo(
          id: id,
          name: filename,
          createdTime: now,
          modifiedTime: now,
        ),
        bytes,
      ));
  }

  // Drive throws, the iCloud adapter returns null
  Uint8List? _fail() =>
      backend == BackupBackend.iCloud
          ? null
          : throw StateError('no connection');

  @override
  Future<Uint8List?> download(String filename) async =>
      failing.any(filename.contains) ? _fail() : super.download(filename);

  @override
  Future<Uint8List?> downloadById(String id) async {
    final name = files.firstWhere((f) => f.$1.id == id).$1.name;
    return failing.any(name.contains) ? _fail() : super.downloadById(id);
  }

  void rewrite(String part, Uint8List Function(Uint8List) change) {
    for (final (i, f) in files.indexed) {
      if (f.$1.name.contains(part)) files[i] = (f.$1, change(f.$2));
    }
  }

  void rename(CloudFileInfo file, String name) {
    final i = files.indexWhere((f) => f.$1.id == file.id);
    files[i] = (
      CloudFileInfo(
        id: name,
        name: name,
        createdTime: file.createdTime,
        modifiedTime: file.modifiedTime,
      ),
      files[i].$2,
    );
  }
}

/// As encrypted with another key: well-formed, but it doesn't open.
Uint8List _otherKey(Uint8List bytes) {
  final map = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  map['tag'] = base64Encode(Uint8List(16));
  return utf8.encode(jsonEncode(map));
}

Uint8List _cutOff(Uint8List bytes) =>
    Uint8List.sublistView(bytes, 0, bytes.length ~/ 2);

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

      Future<void> run(
        SyncDevice d, {
        bool force = false,
        SyncMode mode = SyncMode.full,
      }) async {
        await lab.use(d);
        await d.backup.performSync(force, mode);
        await d.settle();
      }

      Future<void> sync(SyncDevice d, {bool force = false}) async {
        await run(d, force: force);
        expect(d.backup.lastError, isNull);
      }

      Future<void> syncFails(
        SyncDevice d, {
        bool force = false,
        SyncMode mode = SyncMode.full,
      }) async {
        await run(d, force: force, mode: mode);
        expect(d.backup.syncState, SyncState.error);
      }

      Future<(SyncDevice, SyncDevice)> pair() async {
        final a = await device('a');
        await sync(a, force: true);
        final b = await device('b');
        await sync(b, force: true);
        await sync(a);
        return (a, b);
      }

      group('names', () {
        test('deltas uploaded within a minute all stay', () async {
          final (a, b) = await pair();
          await lab.use(a);
          await a.add(2, 'run');
          await a.upload();
          // so the next delta doesn't carry it any more
          await sync(a);
          await sync(a);
          final first = {for (final f in cloud.deltas) f.id};
          await a.add(3, 'swim');
          await a.upload();
          expect({for (final f in cloud.deltas) f.id}, containsAll(first));
          expect(cloud.deltas.length, greaterThan(first.length));

          await sync(b);
          expect(b.names, {'read', 'run', 'swim'});
        });

        test('a device that has the first delta gets the second', () async {
          final (a, b) = await pair();
          await lab.use(a);
          await a.add(2, 'run');
          await a.upload();
          await sync(b);
          expect(b.names, {'read', 'run'});

          await lab.use(a);
          await a.add(3, 'swim');
          await a.upload();
          await sync(b);
          expect(b.names, {'read', 'run', 'swim'});
        });

        test('two devices\' full backups within a minute both stay', () async {
          final a = await device('a');
          await sync(a, force: true);
          final b = await device('b', habits: [testHabit(2, 'run')]);
          await sync(b, force: true);
          expect(cloud.backups, hasLength(2));
          expect({for (final f in cloud.backups) f.name}, hasLength(2));

          // not taken for a's own upload
          await sync(a);
          expect(a.names, {'read', 'run'});
        });

        test('keep the parts files are recognised by', () async {
          final (a, _) = await pair();
          await lab.use(a);
          await a.add(2, 'run');
          await a.upload();
          expect(
            cloud.deltas.last.name,
            matches(
              r'^\d\d-\d\d-\d\d-\d{4}-device-a-[0-9a-f]{6}'
              r'-habitt-delta\.habittd$',
            ),
          );
          expect(
            cloud.backups.last.name,
            matches(
              r'^\d\d-\d\d-\d\d-\d{4}-[0-9a-f]{6}-habitt-backup\.habitt$',
            ),
          );
        });

        test('files with the old names are still read', () async {
          final (a, b) = await pair();
          await lab.use(a);
          await a.add(2, 'run');
          await a.upload();
          cloud.rename(
            cloud.deltas.last,
            '28-12-26-1920-device-a-habitt-delta.habittd',
          );
          await sync(b);
          expect(b.names, {'read', 'run'});

          await sync(b, force: true);
          cloud.files.removeWhere(
            (f) =>
                f.$1.name.contains('habitt-backup') &&
                f.$1.id != cloud.backups.last.id,
          );
          cloud.rename(
            cloud.backups.last,
            '28-12-26-1920-habitt-backup.habitt',
          );
          final c = await device('c', habits: []);
          await sync(c, force: true);
          expect(c.names, {'read', 'run'});
        });
      });

      group('a full backup that can\'t be downloaded', () {
        late SyncDevice b;
        late List<String> before;
        setUp(() async {
          final a = await device('a');
          await sync(a, force: true);
          before = cloud.names;
          b = await device('b', habits: [testHabit(2, 'run')]);
          cloud.failing.add('habitt-backup');
        });

        test('fails the sync, which is retried', () async {
          await syncFails(b, force: true);
          await syncFails(b);
          expect(cloud.names, before);
          expect(b.names, {'run'});

          cloud.failing.clear();
          await sync(b);
          expect(b.names, {'read', 'run'});
          final c = await device('c', habits: []);
          await sync(c, force: true);
          expect(c.names, {'read', 'run'});
        });

        test('is retried by whichever sync comes next', () async {
          for (final mode in [SyncMode.uploadOnly, SyncMode.syncOnly]) {
            await syncFails(b, force: true);
            await syncFails(b, mode: mode);
          }
          cloud.failing.clear();
          await run(b, mode: SyncMode.uploadOnly);
          expect(b.backup.lastError, isNull);
          expect(b.names, {'read', 'run'});
        });

        test('can still be replaced', () async {
          await b.backup.confirmUploadMine();
          await b.settle();
          expect(b.backup.lastError, isNull);
          expect(cloud.backups, hasLength(1));
          cloud.failing.clear();
          final c = await device('c', habits: []);
          await sync(c, force: true);
          expect(c.names, {'run'});
        });

        test('leaves the data here when it was to replace it', () async {
          await b.backup.confirmReplace();
          await b.settle();
          expect(b.backup.syncState, SyncState.error);
          expect(b.names, {'run'});
          expect(cloud.names, before);

          // asked again, not merged by the next sync
          expect(b.backup.pendingRestoreDecision, isTrue);
          cloud.failing.clear();
          await run(b);
          expect(b.names, {'run'});
          await b.backup.confirmReplace();
          await b.settle();
          expect(b.names, {'read'});
        });
      });

      test('missing or unreadable metadata doesn\'t hide a backup', () async {
        final a = await device('a');
        await sync(a, force: true);
        cloud.rewrite('metadata.meta', _cutOff);
        final b = await device('b', habits: [testHabit(2, 'run')]);
        await sync(b, force: true);
        expect(b.names, {'read', 'run'});

        cloud.files.removeWhere((f) => f.$1.name == 'metadata.meta');
        final c = await device('c', habits: [testHabit(3, 'swim')]);
        await sync(c, force: true);
        expect(c.names, {'read', 'run', 'swim'});
      });

      for (final (what, damage) in [
        ('another key', _otherKey),
        ('a damaged file', _cutOff),
      ]) {
        group('a full backup that can\'t be decrypted, $what:', () {
          test('is not hidden by a joining device', () async {
            final a = await device('a');
            await sync(a, force: true);
            final before = cloud.names;
            cloud.rewrite('habitt-backup', damage);
            final b = await device('b', habits: [testHabit(2, 'run')]);
            await syncFails(b, force: true);
            await syncFails(b);
            expect(cloud.names, before);
          });

          test('is replaced by a device that has its data', () async {
            final a = await device('a');
            await sync(a, force: true);
            cloud.rewrite('habitt-backup', damage);
            await sync(a, force: true);
            expect(cloud.backups, hasLength(2));
            final b = await device('b', habits: []);
            await sync(b, force: true);
            expect(b.names, {'read'});
          });

          test('only puts compaction off', () async {
            final (a, b) = await pair();
            // another device's backup, which a never applied
            await sync(b, force: true);
            cloud.rewrite('habitt-backup', damage);
            await lab.use(a);
            await a.add(2, 'run');
            await a.upload();
            final (info, bytes) = cloud.files.lastWhere(
              (f) => f.$1.name.contains('habitt-delta'),
            );
            for (var i = 0; i < 20; i++) {
              cloud.files.add((
                CloudFileInfo(
                  id: 'more-$i',
                  name: '$i-device-b-habitt-delta.habittd',
                  createdTime: info.createdTime,
                  modifiedTime: info.modifiedTime,
                ),
                bytes,
              ));
            }
            final before = cloud.names;
            // damaged JSON used to end the ordinary sync too
            await sync(a);
            await sync(a);
            await sync(a);
            expect(cloud.names, containsAll(before));
            expect(cloud.backups, hasLength(3));
            // the change isn't uploaded again and again
            expect(cloud.deltas.length, lessThanOrEqualTo(22));
          });
        });
      }

      group('old deltas', () {
        /// A day later, for what runs at most once a day.
        Future<void> nextDay() async {
          final prefs = await SharedPreferences.getInstance();
          for (final key in prefs.getKeys()) {
            if (key.startsWith('backup_last_') && key.endsWith('_time')) {
              if (key != 'backup_last_sync_time') await prefs.remove(key);
            }
          }
        }

        /// a's "run", in a delta [days] old that no full backup has.
        Future<SyncDevice> withDelta(int days) async {
          final a = await device('a');
          await sync(a, force: true);
          await a.add(2, 'run');
          await a.upload();
          await sync(a);
          await sync(a);
          cloud.age('habitt-', days);
          await nextDay();
          return a;
        }

        test('stay until a full backup has them', () async {
          final a = await withDelta(8);
          final old = cloud.deltas.first.id;
          await a.add(3, 'swim');
          await a.upload();
          expect(cloud.deltas.map((f) => f.id), contains(old));

          await sync(a);
          expect(cloud.deltas, isEmpty);
          final b = await device('b', habits: []);
          await sync(b, force: true);
          expect(b.names, {'read', 'run', 'swim'});
        });

        test('go into a full backup before older versions delete them, '
            'also without a new change', () async {
          final a = await withDelta(6);
          await sync(a);
          expect(cloud.deltas, isEmpty);
          expect(cloud.backups, hasLength(2));
          await nextDay();
          await sync(a);
          expect(cloud.backups, hasLength(2));
        });

        test('newer ones wait', () async {
          final a = await withDelta(3);
          await sync(a);
          expect(cloud.deltas, isNotEmpty);
          expect(cloud.backups, hasLength(1));
        });

        test(
          'that can\'t be deleted don\'t upload a backup every sync',
          () async {
            final a = await withDelta(8);
            cloud.undeletable.add('habitt-delta');
            for (var i = 0; i < 3; i++) {
              await sync(a);
            }
            expect(cloud.backups, hasLength(2));
          },
        );

        test('stay while the full backup can\'t be read', () async {
          final a = await withDelta(40);
          final old = cloud.deltas.first.id;
          final prefs = await SharedPreferences.getInstance();
          // another device's backup
          await prefs.remove('backup_last_applied_backup_id');
          cloud.rewrite('habitt-backup', _otherKey);
          await sync(a);
          await a.add(3, 'swim');
          await a.upload();
          expect(cloud.deltas.map((f) => f.id), contains(old));
          expect(cloud.backups, hasLength(1));
        });

        test('that can\'t be read go after a month', () async {
          final a = await withDelta(1);
          cloud.files.add((
            CloudFileInfo(
              id: 'bad',
              name: '1-device-c-habitt-delta.habittd',
              createdTime: DateTime.now().toUtc(),
              modifiedTime: DateTime.now().toUtc(),
            ),
            Uint8List(3),
          ));
          await sync(a);
          for (final (days, there) in [(8, true), (29, true), (31, false)]) {
            cloud.age('device-c', days);
            await nextDay();
            await a.add(100 + days, 'habit $days');
            await a.upload();
            await sync(a);
            expect(
              cloud.deltas.any((f) => f.id == 'bad'),
              there,
              reason: '$days days',
            );
          }
          // and it started no compaction
          expect(cloud.backups, hasLength(1));
        });
      });

      test('an empty cloud gets its first upload', () async {
        final a = await device('a');
        await sync(a, force: true);
        expect(cloud.backups, hasLength(1));
        expect(cloud.names, contains('metadata.meta'));
      });
    });
  }
}
