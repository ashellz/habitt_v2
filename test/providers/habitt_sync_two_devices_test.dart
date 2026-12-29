import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/backup_metadata.dart';
import 'package:habitt/providers/sync_devices_provider.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/services/auto_backup_service.dart';
import 'package:habitt/services/cloud_storage_adapter.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_engine.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_state.dart';
import 'package:habitt/util/update_last_date.dart';

import '../fixtures/sync_lab.dart';

// Whole syncs between devices of one account: the real BackupProvider, engine,
// merge and encryption over an in-memory server.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final photo = Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]);
  late SyncLab lab;

  setUp(() async {
    NewDayGate.reset();
    lab = await SyncLab.open();
  });
  tearDown(() async {
    await lab.close();
    NewDayGate.reset();
  });

  /// Two linked devices with "read" on both. [a] is in use.
  Future<(SyncDevice, SyncDevice)> linkedPair() async {
    final a = await lab.device('a', habits: [testHabit(1, 'read')]);
    await a.link();
    final b = await lab.device('b');
    await b.link();
    await lab.use(a);
    return (a, b);
  }

  group('first sync', () {
    test('the first device uploads everything it has', () async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      await a.link();

      expect(a.backup.syncState, SyncState.success);
      expect(a.backup.isHabittSyncActive, isTrue);
      expect(a.backup.keepQuestion, isNull);
      expect(lab.server.head, isNotNull);
      expect(lab.server.backups, hasLength(1));
      expect(a.names, {'read'});
      expect(a.backup.lastSyncTime, isNotNull);
    });

    test('an empty device downloads it without a question', () async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      await a.link();
      await a.complete(1);
      await a.upload();

      final b = await lab.device('b');
      await b.link();

      expect(b.backup.keepQuestion, isNull);
      expect(b.names, {'read'});
      expect(b.habit(1).completed, isTrue, reason: 'the change after it too');
      expect(await b.autoBackups(), isEmpty, reason: 'nothing to save');
      expect(lab.server.backups, hasLength(1), reason: 'no new upload');
    });

    test('the same habits on both sides are no question either', () async {
      final at = DateTime(2026, 3);
      final a = await lab.device('a', habits: [testHabit(1, 'read', at: at)]);
      await a.link();
      final b = await lab.device('b', habits: [testHabit(1, 'read', at: at)]);
      await b.link();

      expect(b.backup.keepQuestion, isNull);
      expect(b.names, {'read'});
      await b.add(2, 'walk');
      await b.upload();
      await lab.use(a);
      expect(a.names, {'read', 'walk'});
    });

    test('two devices setting up at once end up on one data set', () async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      await a.link();
      final first = lab.server.head;
      // b saw no head yet when it started; then a's arrived
      final b = await lab.device('b', habits: [testHabit(2, 'walk')]);
      lab.server.head = null;
      final linking = b.link();
      while (b.store == null) {
        await Future<void>.delayed(Duration.zero);
      }
      b.store!.before['replaceHead'] = () => lab.server.head = first;
      await linking;

      expect(lab.server.head, same(first));
      expect(b.backup.keepQuestion, isNotNull);
      expect(lab.server.backups, hasLength(1), reason: "b's was removed");
    });

    test('the upload is recognised when its answer got lost', () async {
      lab.server.loseHeadAnswer = true;
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      await a.link();
      expect(a.backup.syncState, SyncState.error);
      expect(lab.server.head, isNotNull);

      await a.add(2, 'walk');
      await a.restart();
      expect(a.backup.syncState, SyncState.success);
      expect(a.backup.keepQuestion, isNull);

      final b = await lab.device('b');
      await b.link();
      expect(b.names, {'read', 'walk'}, reason: 'what was added meanwhile too');
    });
  });

  group('which data to keep', () {
    /// a has "read" synced, b comes with "walk".
    Future<(SyncDevice, SyncDevice)> different() async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      await a.link();
      final b = await lab.device('b', habits: [testHabit(2, 'walk')]);
      await b.link();
      return (a, b);
    }

    test('nothing syncs until the answer', () async {
      final (a, b) = await different();
      final question = b.backup.keepQuestion!;
      expect(question.synced.habitCount, 1);
      expect(question.thisDevice.habitCount, 1);

      final head = lab.server.head;
      await b.add(3, 'stretch');
      b.backup.scheduleAutoSync();
      await b.upload();
      await b.backup.performSync(false, SyncMode.realtimeDelta);

      expect(b.backup.keepQuestion, isNotNull);
      expect(b.names, {'walk', 'stretch'});
      expect(lab.server.deltas, isEmpty);
      expect(lab.server.head, same(head));

      // still there after closing the app without an answer
      await b.restart();
      expect(b.backup.keepQuestion, isNotNull);
      expect(b.names, {'walk', 'stretch'});
      await lab.use(a);
      expect(a.names, {'read'});
    });

    test('keep both', () async {
      final (a, b) = await different();
      await b.backup.answerKeepQuestion(KeepChoice.both);
      await b.settle();

      expect(b.backup.keepQuestion, isNull);
      expect(b.names, {'read', 'walk'});
      expect((await b.autoBackups()).single, {'walk'});
      await lab.use(a);
      expect(a.names, {'read', 'walk'});
      expect(await a.autoBackups(), isEmpty);
    });

    test('Habitt Sync', () async {
      final (a, b) = await different();
      await b.backup.answerKeepQuestion(KeepChoice.synced);
      await b.settle();

      expect(b.names, {'read'});
      expect((await b.autoBackups()).single, {'walk'});
      await lab.use(a);
      expect(a.names, {'read'});
    });

    test('this device, and the third one follows', () async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      await a.link();
      final c = await lab.device('c');
      await c.link();
      expect(c.names, {'read'});
      // c is offline and changes something that will not count any more
      c.store!.online = false;
      await c.add(9, 'offline habit');
      await c.upload();

      final b = await lab.device('b', habits: [testHabit(2, 'walk')]);
      await b.link();
      await b.backup.answerKeepQuestion(KeepChoice.thisDevice);
      await b.settle();
      expect(b.names, {'walk'});
      expect((await b.autoBackups()).single, {
        'read',
      }, reason: 'the data it replaced is saved on the device that did it');

      await lab.use(a);
      expect(a.names, {'walk'});
      expect((await a.autoBackups()).single, {'read'});

      await lab.use(c);
      expect(c.names, {'read', 'offline habit'}, reason: 'still offline');
      c.store!.online = true;
      await c.fullSync();
      expect(c.names, {'walk'});
      expect((await c.autoBackups()).single, {'read', 'offline habit'});

      // and all three go on together
      await c.add(4, 'cook');
      await c.upload();
      await lab.use(b);
      expect(b.names, {'walk', 'cook'});
    });

    test('an answer is carried out after the app was killed', () async {
      final (_, b) = await different();
      b.store!.online = false;
      await b.backup.answerKeepQuestion(KeepChoice.synced);
      await b.settle();
      expect(b.names, {'walk'}, reason: 'nothing replaced before the download');

      await b.restart(killed: true);
      expect(b.backup.keepQuestion, isNull);
      expect(b.names, {'read'});
    });

    test('nothing is replaced when the local backup fails', () async {
      final (_, b) = await different();
      lab.breakAutoBackups();
      await b.backup.answerKeepQuestion(KeepChoice.synced);
      await b.settle();
      expect(b.backup.syncState, SyncState.error);
      expect(b.names, {'walk'});
    });
  });

  group('live', () {
    test('changes arrive in both directions', () async {
      final (a, b) = await linkedPair();
      await a.complete(1);
      await a.upload();
      await lab.use(b);
      expect(b.habit(1).completed, isTrue);

      await b.add(2, 'walk');
      await b.rename(1, 'read a book');
      await b.upload();
      await lab.use(a);
      expect(a.names, {'read a book', 'walk'});
      expect(a.habit(1).completed, isTrue);
    });

    test('a change goes up 1.5 s after it, without being asked', () async {
      final (a, b) = await linkedPair();
      await a.add(2, 'walk');
      a.backup.scheduleAutoSync();
      await Future<void>.delayed(const Duration(milliseconds: 1000));
      expect(lab.server.deltas, isEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      await a.settle();
      expect(lab.server.deltas, hasLength(1));
      await lab.use(b);
      expect(b.names, {'read', 'walk'});
    });

    test("receiving doesn't send anything back", () async {
      final (a, b) = await linkedPair();
      await a.complete(1);
      await a.upload();
      final sent = lab.server.deltas.length;
      await lab.use(b);
      await lab.use(a);
      await lab.use(b);
      expect(lab.server.deltas, hasLength(sent));
    });

    test('both offline, then online: nothing is lost', () async {
      final (a, b) = await linkedPair();
      a.store!.online = false;
      await a.add(2, 'walk');
      await a.complete(1);
      await a.upload();
      expect(a.backup.syncState, SyncState.error);
      expect(a.backup.pendingNotification, isNull, reason: 'offline is normal');

      await lab.use(b);
      b.store!.online = false;
      await b.add(3, 'stretch');
      await b.upload();

      await lab.use(a);
      a.store!.online = true;
      await a.fullSync();
      await lab.use(b);
      b.store!.online = true;
      await b.fullSync();
      expect(b.names, {'read', 'walk', 'stretch'});
      expect(b.habit(1).completed, isTrue);
      await lab.use(a);
      expect(a.names, {'read', 'walk', 'stretch'});
    });

    test('changes made while the app was closed or killed', () async {
      final (a, b) = await linkedPair();
      await a.add(2, 'walk');
      await a.restart(killed: true);
      await lab.use(b);
      expect(b.names, {'read', 'walk'});
      await b.add(3, 'stretch');
      await b.upload();
      await lab.use(a);
      await a.restart();
      expect(a.names, {'read', 'walk', 'stretch'});
    });

    test('a deleted habit stays deleted', () async {
      final (a, b) = await linkedPair();
      final h = a.habit(1)..isDeleted = true;
      h.timestamps['isDeleted'] = DateTime.now();
      await h.save();
      await a.upload();
      await lab.use(b);
      expect(b.names, isEmpty);
      await b.fullSync();
      await lab.use(a);
      expect(a.names, isEmpty);
    });

    test('in the background the listeners are off', () async {
      final (a, _) = await linkedPair();
      expect(a.store!.watchers, 2);
      a.backup.pauseRealtime();
      await a.settle();
      expect(a.store!.watchers, 0);
      await a.fullSync();
      expect(a.store!.watchers, 2);
    });

    test('a rejected write tells once and keeps the change', () async {
      final (a, b) = await linkedPair();
      lab.server.rejectWrites = true;
      await a.add(2, 'walk');
      await a.upload();
      expect(a.backup.syncState, SyncState.error);
      expect(a.takeNotice(), BackupProvider.habittSyncFailedNotice);
      await a.upload();
      expect(a.takeNotice(), isNull);
      expect(a.names, {'read', 'walk'});

      lab.server.rejectWrites = false;
      await a.upload();
      expect(a.backup.syncState, SyncState.success);
      await lab.use(b);
      expect(b.names, {'read', 'walk'});
    });

    test('without a store the server decides, told once', () async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      a.access = NoStoreSyncAccess();
      await a.restart();
      await a.link();
      final b = await lab.device('b');
      await b.link();
      await lab.use(a);
      lab.server
        ..rejectWrites = true
        ..freeUntil = DateTime.now().subtract(const Duration(days: 1));
      await a.add(2, 'walk');
      await a.upload();
      expect(a.backup.habittSyncEnded, isTrue);
      expect(a.takeNotice(), BackupProvider.habittSyncEndedNotice);
      await a.upload();
      expect(a.takeNotice(), isNull, reason: 'told once');
      expect(a.names, {'read', 'walk'});

      // a success that writes nothing doesn't mean it works again
      await a.fullSync();
      expect(a.backup.habittSyncEnded, isTrue);

      lab.server.rejectWrites = false;
      await a.upload();
      expect(a.backup.habittSyncEnded, isFalse);
      await lab.use(b);
      expect(b.names, {'read', 'walk'});
    });

    test('without Plus it goes on until the date, told once', () async {
      final (a, b) = await linkedPair();
      final until = DateTime.now().add(const Duration(days: 15));
      lab.server.freeUntil = until;
      expect(a.backup.habittSyncFreeUntil, isNull);
      a.access.plus.value = false;
      await a.settle();
      expect(a.backup.habittSyncEnded, isFalse);
      expect(a.backup.habittSyncFreeUntil, until);
      expect(a.takeNotice(), BackupProvider.habittSyncFreeUntilNotice);
      await a.add(2, 'walk');
      await a.upload();
      expect(a.takeNotice(), isNull, reason: 'told once');
      await lab.use(b);
      expect(b.names, {'read', 'walk'});

      // moved: told again
      await lab.use(a);
      lab.server.freeUntil = until.add(const Duration(days: 5));
      await a.restart();
      expect(a.takeNotice(), BackupProvider.habittSyncFreeUntilNotice);
      await a.restart();
      expect(a.takeNotice(), isNull);

      lab.server.freeUntil = DateTime.now().subtract(const Duration(days: 1));
      await a.restart();
      expect(a.backup.habittSyncEnded, isTrue);
      expect(a.backup.habittSyncFreeUntil, isNull);
      expect(a.takeNotice(), BackupProvider.habittSyncEndedNotice);
    });

    test('without Plus it pauses, and buying it catches up', () async {
      final (a, b) = await linkedPair();
      lab.server.freeUntil = DateTime.now().subtract(const Duration(days: 1));
      a.access.plus.value = false;
      await a.settle();
      expect(a.backup.habittSyncEnded, isTrue);
      expect(a.backup.syncState, SyncState.idle);
      expect(await a.backup.habittSyncDeletionDate(), isNull);
      final date = DateTime.now().add(const Duration(days: 30));
      lab.server.deleteAt = date;
      expect(await a.backup.habittSyncDeletionDate(), date);
      expect(a.takeNotice(), BackupProvider.habittSyncEndedNotice);
      expect(a.store!.watchers, 0);

      final sent = lab.server.deltas.length;
      await a.add(2, 'walk');
      await a.upload();
      await a.fullSync();
      expect(lab.server.deltas, hasLength(sent));
      expect(a.takeNotice(), isNull, reason: 'told once');
      expect(a.names, {'read', 'walk'});

      await lab.use(b);
      await b.add(3, 'stretch');
      await b.upload();
      await lab.use(a);
      a.access.plus.value = true;
      await a.settle();
      expect(a.access.serverRefreshes, 1);
      expect(a.backup.habittSyncEnded, isFalse);
      expect(a.names, {'read', 'walk', 'stretch'});
      expect(a.store!.watchers, 2);
      await lab.use(b);
      expect(b.names, {'read', 'walk', 'stretch'});
    });

    test('with Plus a server that is behind is told, not the user', () async {
      final (a, _) = await linkedPair();
      lab.server
        ..rejectWrites = true
        ..freeUntil = DateTime.now().subtract(const Duration(days: 1));
      a.access.onServerRefresh = () => lab.server.rejectWrites = false;
      await a.add(2, 'walk');
      await a.upload();
      expect(a.access.serverRefreshes, 1);
      expect(a.backup.habittSyncEnded, isFalse);
      expect(a.takeNotice(), isNull);
      await a.upload();
      expect(a.backup.syncState, SyncState.success);
    });

    test('before the end a rejected write is the usual error', () async {
      final (a, _) = await linkedPair();
      lab.server
        ..rejectWrites = true
        ..freeUntil = DateTime.now().add(const Duration(days: 1));
      await a.add(2, 'walk');
      await a.upload();
      expect(a.backup.habittSyncEnded, isFalse);
      expect(a.takeNotice(), BackupProvider.habittSyncFailedNotice);
    });

    test('a damaged change is skipped, the ones after it are not', () async {
      final (a, b) = await linkedPair();
      await a.add(2, 'walk');
      await a.upload();
      lab.server.damageDelta(lab.server.deltas.keys.single);
      await a.add(3, 'stretch');
      await a.upload();
      await lab.use(b);
      expect(b.names, containsAll({'read', 'stretch'}));
      expect(b.backup.syncState, SyncState.success);
      expect(lab.server.deltas, hasLength(2));
    });
  });

  group('compaction', () {
    test('after 50 changes there is a new backup and no change left', () async {
      final (a, b) = await linkedPair();
      for (var i = 0; i < HabittSyncEngine.compactionThreshold; i++) {
        await a.rename(1, 'read $i');
        await a.upload();
      }
      expect(lab.server.deltas.length, greaterThanOrEqualTo(50));
      await a.fullSync();
      expect(lab.server.deltas, isEmpty);
      expect(lab.server.backups, hasLength(2));
      expect(lab.server.lease, isNull);

      // b missed all of them
      await lab.use(b);
      await b.fullSync();
      expect(b.names, {'read 49'});
      // and a new device starts from the backup
      final c = await lab.device('c');
      await c.link();
      expect(c.names, {'read 49'});
    });

    test("a change nobody applied yet isn't deleted", () async {
      final (a, b) = await linkedPair();
      for (var i = 0; i < HabittSyncEngine.compactionThreshold; i++) {
        await a.rename(1, 'read $i');
        await a.upload();
      }
      await lab.use(b);
      // a change arrives from b while it isn't known to a
      await b.add(2, 'walk');
      await b.upload();
      await lab.use(a);
      await a.fullSync();
      expect(a.names, {'read 49', 'walk'});
      final c = await lab.device('c');
      await c.link();
      expect(c.names, {'read 49', 'walk'});
    });

    test('another device is at it already', () async {
      final (a, _) = await linkedPair();
      for (var i = 0; i < HabittSyncEngine.compactionThreshold; i++) {
        await a.rename(1, 'read $i');
        await a.upload();
      }
      lab.server.lease = (
        'device-x',
        DateTime.now().add(const Duration(minutes: 1)),
      );
      await a.fullSync();
      expect(a.backup.syncState, SyncState.success);
      expect(lab.server.backups, hasLength(1));
    });

    test('a device away for weeks gets what expired meanwhile', () async {
      final (a, b) = await linkedPair();
      await a.add(2, 'walk');
      await a.upload();
      lab.server.expireDeltas();
      lab.server.ageHead(const Duration(days: 4));
      await a.fullSync();
      expect(lab.server.backups, hasLength(2));
      await lab.use(b);
      await b.fullSync();
      expect(b.names, {'read', 'walk'});
    });
  });

  group('devices', () {
    test('the list, and removing one', () async {
      final (a, b) = await linkedPair();
      final devices = await a.backup.watchLinkedDevices().first;
      expect(devices.map((d) => d.name), ['a', 'b']);
      expect(devices.first.isThisDevice, isTrue);

      await a.backup.removeLinkedDevice(devices.last.id);
      await lab.use(b);
      await b.fullSync();
      expect(b.backup.isHabittSyncActive, isFalse);
      expect(b.names, {'read'}, reason: 'its habits stay');
      expect(
        b.backup.pendingNotification,
        BackupProvider.habittSyncRemovedNotice,
      );
    });

    test('a removed device is no longer offered for Health', () async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      final devices = a.devices = SyncDevicesProvider(selfId: 'device-a');
      BackupMetadata from(String name) => BackupMetadata(
        deviceId: 'device-$name',
        model: name,
        os: 'Android 16',
        createdAt: DateTime.now().toUtc(),
      );
      await a.restart(); // the provider is handed over on opening
      await a.link();
      final b = await lab.device('b');
      await b.link();
      await lab.use(a);
      // 'old' was removed, but data synced back then still names it
      for (final name in ['a', 'b', 'old']) {
        await devices.mergeIncoming(null, from(name));
      }
      List<String> listed() =>
          [for (final d in devices.devices) d.model]..sort();
      // the server's list arrives on a listener, later on a busy computer
      Future<void> expectListed(List<String> names) async {
        for (var i = 0; i < 500 && listed().join() != names.join(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 2));
        }
        expect(listed(), names);
      }

      await expectListed(['a', 'b']);

      await a.backup.removeLinkedDevice('device-b');
      await expectListed(['a']);
      expect(devices.isMultiDevice, isFalse);

      await devices.mergeIncoming(null, from('b'));
      expect(listed(), ['a'], reason: 'old data must not bring it back');
    });

    test('every sync updates when a device was last seen', () async {
      HabittSyncEngine.seenInterval = Duration.zero;
      addTearDown(
        () => HabittSyncEngine.seenInterval = const Duration(minutes: 1),
      );
      final (a, b) = await linkedPair();
      DateTime seen() => lab.server.devices['device-b']!.lastSeenAt;

      // b gets a change live, without opening the app again
      await a.add(2, 'walk');
      await a.upload();
      var before = seen();
      await lab.use(b);
      expect(b.names, {'read', 'walk'});
      expect(seen().isAfter(before), isTrue, reason: 'a change came in');

      before = seen();
      await b.add(3, 'run');
      await b.upload();
      expect(seen().isAfter(before), isTrue, reason: 'a change went out');
    });

    test('reopening the app updates it, though just registered', () async {
      final (_, b) = await linkedPair();
      await lab.use(b);
      final before = lab.server.devices['device-b']!.lastSeenAt;
      await b.restart();
      expect(
        lab.server.devices['device-b']!.lastSeenAt.isAfter(before),
        isTrue,
      );
    });

    test('a live sync never brings a removed device back', () async {
      HabittSyncEngine.seenInterval = Duration.zero;
      addTearDown(
        () => HabittSyncEngine.seenInterval = const Duration(minutes: 1),
      );
      final (a, b) = await linkedPair();
      await a.backup.removeLinkedDevice('device-b');
      await lab.use(b);
      await b.add(2, 'walk');
      await b.upload();
      expect(lab.server.devices.keys, ['device-a']);
      expect(b.backup.syncState, SyncState.success);
    });

    test('turning it off leaves the list and keeps the habits', () async {
      final (a, b) = await linkedPair();
      await a.sync!.disconnect();
      await a.settle();
      expect(a.backup.isHabittSyncActive, isFalse);
      expect(a.names, {'read'});
      expect(lab.server.devices.keys, ['device-b']);
      await lab.use(b);
      expect(b.backup.isHabittSyncActive, isTrue);
    });
  });

  group('imports', () {
    test('a restored local backup replaces the data everywhere', () async {
      final (a, b) = await linkedPair();
      await a.backup.importingData(() async {
        await SyncLab.habitBox.clear();
        await SyncLab.daysBox.clear();
        await SyncLab.habitBox.add(testHabit(7, 'from a file'));
        await a.habitProvider.init();
      }, replaced: true);
      await a.settle();
      expect(a.backup.keepQuestion, isNull);
      expect(a.names, {'from a file'});

      await lab.use(b);
      expect(b.names, {'from a file'});
      // what was there before is still on the phones
      expect(await AutoBackupService.list(), isNotEmpty);
    });

    test('an import that breaks off asks instead of spreading', () async {
      final (a, b) = await linkedPair();
      await expectLater(
        a.backup.importingData<void>(() async {
          await SyncLab.habitBox.clear();
          await SyncLab.habitBox.add(testHabit(7, 'half a file'));
          await a.habitProvider.init();
          throw StateError('broken');
        }, replaced: true),
        throwsStateError,
      );
      await a.settle();
      expect(a.backup.keepQuestion, isNotNull);
      await lab.use(b);
      expect(b.names, {'read'});
    });

    test('nothing synced yet means nothing to ask', () async {
      final a = await lab.device('a');
      await a.link();
      final b = await lab.device('b', habits: [testHabit(1, 'walk')]);
      await b.link();
      expect(b.backup.keepQuestion, isNull);
      expect(b.names, {'walk'});
      await lab.use(a);
      expect(a.names, {'walk'});
    });

    test('added habits go up whatever their date is', () async {
      final (a, b) = await linkedPair();
      await a.backup.importingData(() async {
        await SyncLab.habitBox.add(testHabit(7, 'old', at: DateTime(2023)));
        a.habitProvider.reloadAfterMerge();
      }, replaced: false);
      await a.settle();
      await lab.use(b);
      await b.fullSync();
      expect(b.names, {'read', 'old'});
    });
  });

  group('name and photo', () {
    test('a new device gets them, and changes travel', () async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      await a.profile.save(name: 'Ana', photo: photo);
      await a.link();
      final b = await lab.device('b');
      await b.profile.save(name: 'Typed here');
      await b.link();
      expect(b.profile.name, 'Ana');
      expect(b.profile.forUpload!.photo.value, photo);

      await b.profile.save(name: 'Ana B.', removePhoto: true);
      await b.upload();
      await lab.use(a);
      expect(a.profile.name, 'Ana B.');
      expect(a.profile.hasPhoto, isFalse);
    });

    test('a different name alone asks nothing', () async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      await a.profile.save(name: 'Ana');
      await a.link();
      final habits = SyncLab.habitBox.values.toList();
      final b = await lab.device(
        'b',
        habits: [for (final h in habits) h.copy()],
      );
      await b.profile.save(name: 'Phone');
      await b.link();
      expect(b.backup.keepQuestion, isNull);
      expect(b.profile.name, 'Ana');
    });

    for (final (choice, name) in [
      (KeepChoice.synced, 'Ana'),
      (KeepChoice.both, 'Ana'),
      (KeepChoice.thisDevice, 'Phone'),
    ]) {
      test('${choice.name} ends with "$name" everywhere', () async {
        final a = await lab.device('a', habits: [testHabit(1, 'read')]);
        await a.profile.save(name: 'Ana');
        await a.link();
        final b = await lab.device('b', habits: [testHabit(2, 'walk')]);
        await b.profile.save(name: 'Phone');
        await b.link();
        expect(b.backup.keepQuestion, isNotNull);
        await b.backup.answerKeepQuestion(choice);
        await b.settle();
        expect(b.profile.name, name);
        await lab.use(a);
        await a.fullSync();
        expect(a.profile.name, name);
      });
    }

    test('the local backups leave them out', () async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      await a.link();
      final b = await lab.device('b', habits: [testHabit(2, 'walk')]);
      await b.profile.save(name: 'Phone');
      await b.link();
      await b.backup.answerKeepQuestion(KeepChoice.both);
      await b.settle();
      final saved = (await AutoBackupService.list()).single;
      final json = await File(saved.path).readAsString();
      expect(json, isNot(contains('profile')));
      expect(json, contains('walk'));
    });
  });

  group('one option at a time', () {
    test('nothing starts while Drive is on', () async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      final drive = _IdleDrive();
      a.backup.debugUseAdapter(drive);
      a.driveOn = true;
      await a.link();
      expect(a.backup.isHabittSyncActive, isFalse);
      expect(lab.server.head, isNull);

      // switching turns Drive off and starts the first sync
      a.driveOn = false;
      await a.backup.switchToHabittSync();
      await a.settle();
      expect(a.backup.isHabittSyncActive, isTrue);
      expect(a.backup.syncState, SyncState.success);
      expect(drive.disposed, isTrue);
      expect(lab.server.head, isNotNull);
      expect(a.names, {'read'});
    });

    test('switching away and back loses nothing and asks nothing', () async {
      final (a, b) = await linkedPair();
      await a.sync!.switchAway();
      await a.settle();
      expect(a.backup.isHabittSyncActive, isFalse);
      expect(a.names, {'read'});
      expect(lab.server.devices.keys, ['device-b']);

      // the same habits: straight back in, with the keys still on the phone
      await a.sync!.turnOn();
      await a.settle();
      expect(a.backup.isHabittSyncActive, isTrue);
      expect(a.backup.keepQuestion, isNull);
      await a.add(2, 'walk');
      await a.upload();
      await lab.use(b);
      expect(b.names, {'read', 'walk'});
    });

    test('without Habitt Sync an import just runs', () async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      expect(await a.backup.importingData(() async => 5, replaced: true), 5);
      expect(a.backup.debugStartedSyncRuns, 0);
      expect(a.backup.isHabittSyncActive, isFalse);
      expect(a.backup.keepQuestion, isNull);
      expect(a.backup.habittSyncEmail, isNull);
    });
  });

  test('starting over on another device stops this one', () async {
    final (a, _) = await linkedPair();
    // new keys for the account, and data only they open
    await lab.startOver();
    lab.server.head = null;
    await a.fullSync();
    expect(a.names, {'read'});
    expect(a.backup.isHabittSyncActive, isFalse);
    expect(lab.server.head, isNull, reason: 'never writes with old keys');
  });
}

class _IdleDrive implements CloudStorageAdapter {
  bool disposed = false;

  @override
  Future<void> dispose() async => disposed = true;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
