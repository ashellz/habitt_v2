import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart'
    show FlutterSecureStorage;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/user_decisions.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/services/auto_backup_service.dart';
import 'package:habitt/services/backup_service.dart';
import 'package:habitt/services/goal_check_in_analyzer.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_engine.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_state.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/util/opening_sync_wait.dart';
import 'package:habitt/util/update_last_date.dart';
import 'package:provider/provider.dart';

import '../fixtures/fake_firebase_auth.dart';
import '../fixtures/memory_cloud.dart';
import '../fixtures/sync_lab.dart';

// What the user decides in Insights and the goal check-in travels with the
// habits: the real BackupProvider, merge and encryption between two devices.

const _numbers = FocusNumbers(
  days: [],
  done: 9,
  planned: 14,
  loggedDays: 12,
  othersNow: .7,
  perWeekBefore: 3,
  othersBefore: .6,
);

void _finish(SyncDevice d) {
  final focus = d.insights.focus!;
  d.insights.concludeFocus(
    FocusResult(
      habitId: focus.habitId,
      name: 'read',
      icon: '📖',
      reason: focus.reason,
      start: focus.start,
      decidedAt: focus.decidedAt,
      numbers: _numbers,
    ),
  );
}

/// Keeps what is exported instead of asking where to put it.
class _SavedFile extends FilePickerPlatform {
  Uint8List? bytes;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    this.bytes = bytes;
    return Uri.file('/$fileName');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SyncLab lab;
  setUp(() async {
    NewDayGate.reset();
    FlutterSecureStorage.setMockInitialValues({});
    lab = await SyncLab.open();
  });
  tearDown(() async {
    await lab.close();
    NewDayGate.reset();
  });

  group('Habitt Sync', () {
    Future<(SyncDevice, SyncDevice)> linkedPair() async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      await a.link();
      final b = await lab.device('b');
      await b.link();
      await lab.use(a);
      return (a, b);
    }

    test('every kind arrives, as a change of its own', () async {
      final (a, b) = await linkedPair();
      a.insights
        ..startFocus(1, FocusReason.driver)
        ..focusNotNow(2, FocusReason.slipping)
        ..setNudge(1, true)
        ..noteFocusOffer(DateTime(2026, 11, 2), opened: true)
        ..closeCard('focus:x');
      a.goals
        ..startCooldown(3, [GoalDirection.lower])
        ..markShown();
      final before = lab.server.deltas.length;
      await a.upload();
      expect(lab.server.deltas, hasLength(before + 1));
      // nothing more to say
      await a.upload();
      expect(lab.server.deltas, hasLength(before + 1));

      await lab.use(b);
      expect(b.insights.focus!.habitId, 1);
      expect(b.insights.focusHidden(2, FocusReason.slipping), isTrue);
      expect(b.insights.nudgedHabits, {1});
      expect(b.insights.cardAllowed('focus:x'), isFalse);
      expect(b.goals.blocked(3), {GoalDirection.lower});
      // the focus rests its goal here too
      expect(b.goals.blocked(1), GoalDirection.values.toSet());
      expect(b.goals.weeklyDue, isFalse);
      // receiving sends nothing back
      expect(b.decisions!.changedSince(DateTime(2020)), isNull);

      b.insights
        ..stopFocus()
        ..setNudge(1, false);
      b.goals.clearCooldown(3, [GoalDirection.lower]);
      await b.upload();
      await lab.use(a);
      expect(a.insights.focus, isNull);
      expect(a.insights.nudgedHabits, isEmpty);
      expect(a.goals.blocked(1), isEmpty);
      expect(a.goals.blocked(3), isEmpty);
    });

    test('goes up by itself', () async {
      final (a, b) = await linkedPair();
      a.insights.setNudge(1, true);
      await Future<void>.delayed(const Duration(milliseconds: 1700));
      await a.settle();
      await lab.use(b);
      expect(b.insights.nudgedHabits, {1});
    });

    test('a result, and that it was seen', () async {
      final (a, b) = await linkedPair();
      a.insights.startFocus(1, FocusReason.driver);
      _finish(a);
      await a.upload();
      await lab.use(b);
      expect(b.insights.focus, isNull);
      final result = b.insights.focusResults.single;
      expect(result.seen, isFalse);
      b.insights.markResultSeen(result.key);
      await b.upload();
      await lab.use(a);
      expect(a.insights.focusResults.single.seen, isTrue);
    });

    test('both offline: the later pick wins, a stop holds', () async {
      final (a, b) = await linkedPair();
      a.store!.online = false;
      a.insights
        ..startFocus(1, FocusReason.driver)
        ..stopFocus()
        ..startFocus(2, FocusReason.slipping);
      await lab.use(b);
      b.store!.online = false;
      b.insights.startFocus(3, FocusReason.driver);
      b.store!.online = true;
      await b.fullSync();
      await lab.use(a);
      a.store!.online = true;
      await a.fullSync();
      expect(a.insights.focus!.habitId, 3);
      await lab.use(b);
      await b.fullSync();
      expect(b.insights.focus!.habitId, 3);
    });

    group('first sync', () {
      Future<(SyncDevice, SyncDevice)> different({bool oldA = false}) async {
        final a = await lab.device(
          'a',
          habits: [testHabit(1, 'read')],
          knowsDecisions: !oldA,
        );
        if (!oldA) a.insights.startFocus(1, FocusReason.driver);
        await a.link();
        final b = await lab.device('b', habits: [testHabit(2, 'walk')]);
        b.insights
          ..startFocus(2, FocusReason.driver)
          ..setNudge(2, true);
        await b.link();
        expect(b.backup.keepQuestion, isNotNull);
        return (a, b);
      }

      for (final (choice, focus, nudges) in [
        (KeepChoice.synced, 1, <int>{}),
        (KeepChoice.both, 2, {2}),
        (KeepChoice.thisDevice, 2, {2}),
      ]) {
        test('${choice.name}: the focus on $focus, everywhere', () async {
          final (a, b) = await different();
          // nothing is given up before the answer
          expect(b.insights.focus!.habitId, 2);
          await b.backup.answerKeepQuestion(choice);
          await b.settle();
          expect(b.insights.focus!.habitId, focus);
          expect(b.insights.nudgedHabits, nudges);
          await lab.use(a);
          await a.fullSync();
          expect(a.insights.focus!.habitId, focus);
          expect(a.insights.nudgedHabits, nudges);
        });
      }

      test('a replaced phone has them in its local backup', () async {
        final (_, b) = await different();
        await b.backup.answerKeepQuestion(KeepChoice.synced);
        await b.settle();
        final saved = (await AutoBackupService.list()).single;
        final json = jsonDecode(await File(saved.path).readAsString()) as Map;
        expect((json['decisions'] as Map)['focus'], containsPair('habit', 2));
      });

      test('synced data without any: ours stay for the habits', () async {
        final (_, b) = await different(oldA: true);
        b.insights.setNudge(1, true);
        await b.backup.answerKeepQuestion(KeepChoice.synced);
        await b.settle();
        expect(b.names, {'read'});
        expect(b.insights.focus, isNull);
        expect(b.insights.nudgedHabits, {1});
        // and go up with the next sync
        await b.upload();
        final c = await lab.device('c');
        await c.link();
        expect(c.insights.nudgedHabits, {1});
      });

      test('a replacement that breaks off gives nothing up', () async {
        final (_, b) = await different();
        lab.breakAutoBackups();
        await b.backup.answerKeepQuestion(KeepChoice.synced);
        await b.settle();
        expect(b.backup.syncState, SyncState.error);
        expect(b.insights.focus!.habitId, 2);
      });

      test('decisions alone ask nothing', () async {
        final a = await lab.device('a', habits: [testHabit(1, 'read')]);
        a.insights.setNudge(1, true);
        await a.link();
        final habits = SyncLab.habitBox.values.toList();
        final b = await lab.device(
          'b',
          habits: [for (final h in habits) h.copy()],
        );
        b.insights.startFocus(1, FocusReason.driver);
        await b.link();
        expect(b.backup.keepQuestion, isNull);
        expect(b.insights.nudgedHabits, {1});
        await b.upload();
        await lab.use(a);
        await a.fullSync();
        expect(a.insights.focus!.habitId, 1);
      });
    });

    test('only a decision changed and every change expired', () async {
      final (a, b) = await linkedPair();
      a.insights.setNudge(1, true);
      await a.upload();
      lab.server.expireDeltas();
      lab.server.ageHead(const Duration(days: 4));
      await a.fullSync();
      expect(lab.server.backups, hasLength(2));
      final c = await lab.device('c');
      await c.link();
      expect(c.insights.nudgedHabits, {1});
      await lab.use(b);
      await b.fullSync();
      expect(b.insights.nudgedHabits, {1});
    });

    test('an older version next to it syncs habits both ways', () async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      await a.link();
      a.insights.setNudge(1, true);
      await a.upload();
      final old = await lab.device('old', knowsDecisions: false);
      await old.link();
      await old.add(2, 'walk');
      await old.upload();
      // and writes the next full backup, for every device to take
      lab.server.expireDeltas();
      lab.server.ageHead(const Duration(days: 4));
      await old.fullSync();
      expect(lab.server.backups, hasLength(2));

      await lab.use(a);
      await a.fullSync();
      expect(a.names, {'read', 'walk'});
      expect(a.insights.nudgedHabits, {1});
      await a.upload();
      final c = await lab.device('c');
      await c.link();
      expect(c.insights.nudgedHabits, {1}, reason: 'sent again');
    });

    test('deleted, and back from the trash', () async {
      final (a, b) = await linkedPair();
      a.insights.setNudge(1, true);
      Habit read(SyncDevice d) => d.habit(1);
      read(a)
        ..isDeleted = true
        ..timestamps['isDeleted'] = DateTime.now();
      await read(a).save();
      await a.upload();
      await lab.use(b);
      expect(b.names, isEmpty);
      read(b)
        ..isDeleted = false
        ..timestamps['isDeleted'] = DateTime.now();
      await read(b).save();
      await b.upload();
      expect(b.insights.nudgedHabits, {1});
      await lab.use(a);
      expect(a.names, {'read'});
      expect(a.insights.nudgedHabits, {1});
    });

    test('the opening sync', () async {
      final a = await lab.device('a', habits: [testHabit(1, 'read')]);
      expect(a.backup.isOpeningSyncPending, isFalse, reason: 'no sync option');
      await a.link();
      expect(a.backup.isOpeningSyncPending, isFalse);
      a.backup.resumeRealtime();
      expect(a.backup.isOpeningSyncPending, isTrue);
      await a.backup.performSync(false, SyncMode.uploadOnly);
      expect(a.backup.isOpeningSyncPending, isTrue);
      await a.backup.performSync();
      expect(a.backup.isOpeningSyncPending, isFalse);
      a.store!.online = false;
      a.backup.resumeRealtime();
      await a.backup.performSync();
      expect(a.backup.isOpeningSyncPending, isFalse, reason: 'offline');
    });
  });

  for (final backend in BackupBackend.values) {
    group('$backend', () {
      final cloud = MemoryCloud();
      setUp(() async {
        await cloud.deleteAll();
        GoogleSignInPlatform.instance = FakeGoogleSignIn('ana@gmail.com');
      });

      Future<SyncDevice> device(
        String name, {
        List<Habit>? habits,
        bool old = false,
      }) async {
        final d = await lab.device(
          name,
          habits: habits ?? [testHabit(1, 'read')],
          knowsDecisions: !old,
        );
        d.drive = cloud;
        d.firebase.googleUser = FakeUser('g', email: 'ana@gmail.com');
        if (backend == BackupBackend.googleDrive) {
          addTearDown(d.backup.disconnectDrive);
        }
        return d;
      }

      /// Turns it on. On Drive a device that isn't the first is asked.
      Future<void> connect(SyncDevice d) async {
        if (backend == BackupBackend.googleDrive) {
          await d.backup.connectDrive();
        } else {
          d.backup.debugUseAdapter(cloud, backend: backend);
          if (cloud.files.isEmpty) await d.backup.performSync(true);
        }
        await d.idle();
      }

      Future<void> sync(SyncDevice d) async {
        await lab.use(d);
        await d.backup.performSync();
        await d.idle();
        expect(d.backup.lastError, isNull);
      }

      test('two devices share them', () async {
        final a = await device('a');
        a.insights
          ..setNudge(1, true)
          ..startFocus(1, FocusReason.driver);
        await connect(a);
        final b = await device('b');
        await connect(b);
        await b.backup.confirmMerge();
        await b.idle();
        expect(b.insights.nudgedHabits, {1});
        expect(b.insights.focus!.habitId, 1);

        b.insights
          ..stopFocus()
          ..setNudge(1, false);
        b.goals.startCooldown(1, [GoalDirection.raise]);
        await sync(b);
        await sync(a);
        expect(a.insights.focus, isNull);
        expect(a.insights.nudgedHabits, isEmpty);
        expect(a.goals.blocked(1), {GoalDirection.raise});

        // once more for what the merge changed in the habits
        await sync(a);
        final count = cloud.files.length;
        await sync(a);
        expect(cloud.files.length, count, reason: 'nothing new to send');
      });

      test('a full backup by an older version takes nothing away', () async {
        final a = await device('a');
        a.insights.setNudge(1, true);
        await connect(a);
        final old = await device('old', old: true);
        await connect(old);
        await old.backup.confirmMerge();
        await old.idle();
        await sync(a);
        expect(a.insights.nudgedHabits, {1});
        // sent again, next to a backup that has none
        final c = await device('c');
        await connect(c);
        await c.backup.confirmReplace();
        await c.idle();
        expect(c.insights.nudgedHabits, {1});
      });

      test('replacing takes theirs, uploading keeps ours', () async {
        final a = await device('a');
        a.insights.startFocus(1, FocusReason.driver);
        await connect(a);

        final b = await device('b', habits: [testHabit(2, 'walk')]);
        b.insights.startFocus(2, FocusReason.driver);
        await connect(b);
        await b.backup.confirmReplace();
        await b.idle();
        expect(b.names, {'read'});
        expect(b.insights.focus!.habitId, 1);

        final c = await device('c', habits: [testHabit(3, 'run')]);
        c.insights.startFocus(3, FocusReason.driver);
        await connect(c);
        await c.backup.confirmUploadMine();
        await c.idle();
        final d = await device('d');
        await connect(d);
        await d.backup.confirmReplace();
        await d.idle();
        expect(d.insights.focus!.habitId, 3);
      });

      test('a backup without any keeps ours, and sends them', () async {
        final old = await device('old', old: true);
        await connect(old);
        final b = await device('b');
        b.insights
          ..setNudge(1, true)
          ..setNudge(2, true);
        await connect(b);
        await b.backup.confirmReplace();
        await b.idle();
        expect(b.insights.nudgedHabits, {1});
        await sync(b);
        final c = await device('c');
        await connect(c);
        await c.backup.confirmReplace();
        await c.idle();
        expect(c.insights.nudgedHabits, {1});
      });

      test('a download that fails gives nothing up', () async {
        final a = await device('a');
        await connect(a);
        final b = await device('b');
        b.insights.startFocus(1, FocusReason.driver);
        await connect(b);
        final files = [...cloud.files];
        cloud.files.removeWhere((f) => f.$1.name.contains('habitt-backup'));
        await b.backup.confirmReplace();
        await b.idle();
        cloud.files
          ..clear()
          ..addAll(files);
        expect(b.insights.focus!.habitId, 1);
      });

      test('an older backup never undoes a newer decision', () async {
        final a = await device('a');
        a.insights
          ..startFocus(1, FocusReason.driver)
          ..setNudge(1, true);
        await connect(a);
        final backup = cloud.files.firstWhere(
          (f) => f.$1.name.contains('habitt-backup'),
        );
        a.insights.stopFocus();
        await a.backup.replaceFromBackupFile(backup.$1.id);
        await a.idle();
        expect(a.backup.lastError, isNull);
        expect(a.insights.focus, isNull);
        expect(a.insights.nudgedHabits, {1});
        // it is sent although the restore moved the cursor
        final before = cloud.files.length;
        await sync(a);
        expect(cloud.files.length, before + 1);
      });
    });
  }

  group('local file', () {
    late _SavedFile saved;
    setUp(() => FilePickerPlatform.instance = saved = _SavedFile());

    Future<BuildContext> show(WidgetTester tester, SyncDevice d) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HabitProvider>.value(value: d.habitProvider),
            ChangeNotifierProvider<BackupProvider>.value(value: d.backup),
          ],
          child: const SizedBox(),
        ),
      );
      return tester.element(find.byType(SizedBox));
    }

    /// Exports, applies [then], and imports the file, changed by [edit].
    Future<SyncDevice> roundTrip(
      WidgetTester tester, {
      String? pin,
      void Function(SyncDevice d)? then,
      void Function(Map<String, dynamic> json)? edit,
    }) async {
      final d =
          (await tester.runAsync(
            () => lab.device('a', habits: [testHabit(1, 'read')]),
          ))!;
      d.insights
        ..startFocus(1, FocusReason.driver)
        ..setNudge(1, true);
      final context = await show(tester, d);
      await tester.runAsync(() async {
        expect(
          await BackupService.exportDataLocally(
            context: context,
            passphrase: pin,
          ),
          BackupOperationResult.success,
        );
        then?.call(d);
        var bytes = saved.bytes!;
        if (edit != null) {
          final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
          edit(json);
          bytes = utf8.encode(jsonEncode(json));
        }
        final dir = await Directory.systemTemp.createTemp('decision_file');
        addTearDown(() => dir.delete(recursive: true));
        final file = File('${dir.path}/a.habitt');
        await file.writeAsBytes(bytes);
        expect(
          await BackupService.importLocalData(
            // ignore: use_build_context_synchronously
            context: context,
            filePath: file.path,
            passphrase: pin,
          ),
          BackupOperationResult.success,
        );
      });
      expect(d.names, {'read'});
      return d;
    }

    void forget(SyncDevice d) =>
        d.decisions!.replace(const UserDecisions(), habitIds: {1});

    for (final pin in [null, '1234']) {
      testWidgets('brings them back, pin: ${pin != null}', (tester) async {
        final d = await roundTrip(tester, pin: pin, then: forget);
        expect(d.insights.focus!.habitId, 1);
        expect(d.insights.nudgedHabits, {1});
      });
    }

    testWidgets('never undoes a newer decision', (tester) async {
      final d = await roundTrip(tester, then: (d) => d.insights.stopFocus());
      expect(d.insights.focus, isNull);
      expect(d.insights.nudgedHabits, {1});
    });

    testWidgets('one from before changes none', (tester) async {
      final d = await roundTrip(tester, edit: (j) => j.remove('decisions'));
      expect(d.insights.focus!.habitId, 1);
    });

    testWidgets('a damaged part is left out, not the habits', (tester) async {
      final d = await roundTrip(
        tester,
        then: forget,
        edit:
            (j) =>
                (j['decisions'] as Map)
                  ..['focus'] = 3
                  ..['results'] = 'x',
      );
      expect(d.insights.focus, isNull);
      expect(d.insights.nudgedHabits, {1});
    });
  });

  group('waiting for the opening sync', () {
    final opened = DateTime(2026, 11, 2, 9);
    bool holds(OpeningSyncWait w, int seconds, {bool syncing = true}) =>
        w.holds(
          syncing: syncing,
          opened: opened,
          now: opened.add(Duration(seconds: seconds)),
        );

    test('until it is through', () {
      final w = OpeningSyncWait();
      expect(holds(w, 1), isTrue);
      expect(holds(w, 4), isTrue);
      expect(holds(w, 5, syncing: false), isFalse);
    });

    test('at most 10 seconds when it hangs', () {
      final w = OpeningSyncWait();
      expect(holds(w, 1), isTrue);
      expect(holds(w, 10), isTrue);
      expect(holds(w, 11), isFalse);
      expect(holds(w, 12), isFalse);
      // opened again
      expect(
        w.holds(
          syncing: true,
          opened: opened.add(const Duration(hours: 1)),
          now: opened.add(const Duration(hours: 1, seconds: 1)),
        ),
        isTrue,
      );
    });

    test('nothing to wait for', () {
      expect(holds(OpeningSyncWait(), 1, syncing: false), isFalse);
    });
  });
}
