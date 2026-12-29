import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:habitt/hive/hive_adapters.dart';
import 'package:habitt/hive/hive_registrar.g.dart';
import 'package:habitt/models/backup_metadata.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/providers/profile_provider.dart';
import 'package:habitt/providers/sync_devices_provider.dart';
import 'package:habitt/services/auto_backup_service.dart';
import 'package:habitt/services/backup_service.dart';
import 'package:habitt/services/decision_store.dart';
import 'package:habitt/services/goal_check_in_store.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/services/habitt_key_manager.dart';
import 'package:habitt/services/habitt_sync/habitt_key_bundle.dart';
import 'package:habitt/services/habitt_sync/sync_access.dart';
import 'package:habitt/services/insights/insights_store.dart';
import 'package:hive_ce/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_firebase_auth.dart';
import 'fake_habitt_sync_server.dart';
import 'habit_factory.dart';
import 'habitt_sync_fakes.dart';
import 'memory_cloud.dart';

/// Several devices of one account in one test. The app has one set of Hive
/// boxes and preferences, so one device is in use at a time; [use] swaps what
/// is in them. The others get no listener events meanwhile and catch up when
/// it's their turn.
class SyncLab {
  SyncLab._(this._root);

  static const uid = 'user-1';

  final Directory _root;
  final server = FakeHabittSyncServer();
  final vault = FakeVaultStore();
  HabittKeyBundle? bundle;
  SyncDevice? current;

  static Box<Habit> get habitBox => Hive.box<Habit>('habits');
  static Box<Day> get daysBox => Hive.box<Day>('days');

  static Future<SyncLab> open() async {
    final root = await Directory.systemTemp.createTemp('sync_lab');
    Hive.init(root.path);
    if (!Hive.isAdapterRegistered(HabitAdapter().typeId)) {
      Hive.registerAdapters();
      Hive.registerAdapter(ScheduleTypeAdapter());
      Hive.registerAdapter(PremadeHabitTypeAdapter());
      Hive.registerAdapter(HabitTrackingTypeAdapter());
      Hive.registerAdapter(HabitNotificationTimeAdapter());
      Hive.registerAdapter(LegacyHabitTrackingTypeAdapter());
    }
    await Hive.openBox<Habit>('habits');
    await Hive.openBox<Day>('days');
    await habitBox.clear();
    await daysBox.clear();
    SharedPreferences.setMockInitialValues({});
    return SyncLab._(root);
  }

  Future<void> close() async {
    await current?.idle();
    BackupService.debugMetadata = null;
    BackupProvider.debugDevice = null;
    AutoBackupService.debugDirectory = null;
    await Hive.close();
    await _root.delete(recursive: true);
  }

  /// A device with the app opened and these [habits], not linked yet.
  Future<SyncDevice> device(
    String name, {
    List<Habit> habits = const [],
    bool knowsDecisions = true,
  }) async {
    final device = SyncDevice._(this, name)..knowsDecisions = knowsDecisions;
    final today = DateTime.now().toIso8601String().split('T').first;
    device._prefs = {
      'lastNotificationSyncDate': today,
      'daySnapshotsSanitized_v1': true,
    };
    device._habits = habits;
    await use(device);
    await device._open();
    return device;
  }

  /// The account gets new keys, as by starting over on another device.
  Future<void> startOver() async {
    final other = FakeVaultStore();
    final keys = HabittKeyManager(storage: FakeKeyStorage(), vault: other);
    await keys.createVault(uid, keys.prepareVault());
    vault.vaults[uid] = other.vaults[uid]!;
  }

  /// Automatic backups fail from now on: there is a file where the folder
  /// should be.
  void breakAutoBackups() {
    final file = File('${_root.path}/blocked')..writeAsStringSync('');
    AutoBackupService.debugDirectory = Directory(file.path);
  }

  Future<void> use(SyncDevice device) async {
    if (identical(current, device)) return;
    final prefs = await SharedPreferences.getInstance();
    final previous = current;
    if (previous != null) {
      await previous.idle();
      previous.store?.delivering = false;
      previous
        .._habits = habitBox.values.toList()
        .._days = {for (final k in daysBox.keys) k as String: daysBox.get(k)!}
        .._prefs = {for (final k in prefs.getKeys()) k: prefs.get(k)!};
    }
    await habitBox.clear();
    await daysBox.clear();
    await prefs.clear();
    for (final e in device._prefs.entries) {
      switch (e.value) {
        case final bool v:
          await prefs.setBool(e.key, v);
        case final int v:
          await prefs.setInt(e.key, v);
        case final double v:
          await prefs.setDouble(e.key, v);
        case final String v:
          await prefs.setString(e.key, v);
        case final List<Object?> v:
          await prefs.setStringList(e.key, v.cast<String>());
      }
    }
    for (final habit in device._habits) {
      await habitBox.add(habit);
    }
    await daysBox.putAll(device._days);
    current = device;
    BackupService.debugMetadata =
        () async => BackupMetadata(
          deviceId: 'device-${device.name}',
          model: device.name,
          os: 'test',
          createdAt: DateTime.now().toUtc(),
        );
    BackupProvider.debugDevice = (
      name: device.name,
      platform: 'android',
      appVersion: '2.3.0',
    );
    AutoBackupService.debugDirectory = Directory(
      '${_root.path}/auto_${device.name}',
    );
    // the devices share one SharedPreferences, so also its store
    DecisionStore.of(prefs).onEdited =
        device._insights == null || !device.knowsDecisions
            ? null
            : device.backup.scheduleAutoSync;
    device.store?.delivering = true;
    await device.settle();
  }
}

class SyncDevice {
  SyncDevice._(this.lab, this.name);

  final SyncLab lab;
  final String name;

  List<Habit> _habits = [];
  Map<String, Day> _days = {};
  Map<String, Object> _prefs = {};

  late HabitProvider habitProvider;
  late BackupProvider backup;
  HabittSyncProvider? sync;
  FakeHabittSyncStore? store;

  /// The Health device list, which other devices fill; set before [link].
  SyncDevicesProvider? devices;
  FakeSyncAccess access = FakeSyncAccess();
  final keychain = FakeKeyStorage();

  /// Google Drive is the chosen option.
  bool driveOn = false;
  final firebase = FakeFirebaseAuth();

  /// The files behind this device's Google Drive.
  MemoryCloud drive = MemoryCloud();
  late ProfileProvider profile;

  /// False: an app version that knows no decisions.
  bool knowsDecisions = true;
  DecisionStore? decisions;
  InsightsStore? _insights;

  /// What the user taps in Insights, and in the goal check-in with [goals].
  InsightsStore get insights => _insights!;
  GoalCheckInStore get goals => insights.goals;

  void signInAgain() =>
      firebase.session(FakeUser(SyncLab.uid, email: 'a@example.com'));

  Future<void> _open() async {
    habitProvider = HabitProvider();
    await habitProvider.firstLoadDone;
    final folder = Directory('${lab._root.path}/files_$name');
    await folder.create();
    profile = ProfileProvider(
      await SharedPreferences.getInstance(),
      folder: () async => folder,
      convert: (bytes) async => bytes,
      isReadable: (_) async => true,
    );
    await profile.load();
    final prefs = await SharedPreferences.getInstance();
    _insights = InsightsStore(prefs);
    decisions = knowsDecisions ? DecisionStore.of(prefs) : null;
    backup =
        _LabBackup(this)
          ..debugSkipInitialize()
          ..attachHabitProvider(habitProvider);
  }

  /// Closes and opens the app. What wasn't saved is gone.
  Future<void> restart({bool killed = false}) async {
    if (!killed) await idle();
    final linked = sync != null;
    store?.online = false;
    backup.pauseRealtime();
    store = null;
    await _open();
    if (linked) await link();
  }

  /// Signs in and gets the keys, the first device by setting up the account.
  Future<void> link() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(HabittSyncProvider.uidPref, SyncLab.uid);
    final connection = store = lab.server.connect();
    signInAgain();
    final provider =
        sync = HabittSyncProvider(
          prefs: prefs,
          auth: HabittAuthService(auth: firebase, functions: FakeFunctions()),
          keys: HabittKeyManager(storage: keychain, vault: lab.vault),
          pairing: FakePairingStore(),
          openStore: (_) => connection,
        );
    backup.attachHabittSync(provider);
    final bundle = lab.bundle;
    if (bundle == null) {
      await provider.createVault(lab.bundle = provider.prepareVault());
    } else if (provider.keys.unlockedBundle(SyncLab.uid) == null) {
      await provider.keys.install(SyncLab.uid, bundle);
      await provider.refresh();
    }
    await _firstSync();
    await settle();
  }

  Future<void> idle() async {
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (backup.syncState == SyncState.syncing) {
      if (DateTime.now().isAfter(deadline)) throw StateError('$name: stuck');
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  /// Until nothing more happens: listener events, and the syncs they start.
  Future<void> settle() async {
    for (var quiet = 0; quiet < 12; quiet++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
      if (sync != null && backup.syncState == SyncState.syncing) {
        await idle();
        quiet = 0;
      }
    }
  }

  /// Until the sync that linking starts is under way. On a busy computer that
  /// takes longer than [settle] waits, and the next device would then swap the
  /// data out from under it. A device that may not sync never starts one.
  Future<void> _firstSync() async {
    final deadline = DateTime.now().add(const Duration(seconds: 1));
    while ((backup as _LabBackup).syncs == 0 &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  /// What the 1.5 s after a change do.
  Future<void> upload() async {
    await backup.performSync(false, SyncMode.uploadOnly);
    await settle();
  }

  /// What opening the app does.
  Future<void> fullSync() async {
    backup.resumeRealtime();
    await backup.performSync();
    await settle();
  }

  Habit habit(int id) => SyncLab.habitBox.values.firstWhere((h) => h.id == id);

  Future<void> complete(int id) async {
    await habit(id).completeHabit();
    await habitProvider.saveHabitDay(DateTime.now());
  }

  Future<void> add(int id, String name) async {
    await SyncLab.habitBox.add(
      buildTestHabit(
        id: id,
        name: name,
        createdAt: DateTime.now(),
        timestamps: {'name': DateTime.now()},
      ),
    );
    habitProvider.reloadAfterMerge();
  }

  Future<void> rename(int id, String name) async {
    final h = habit(id)..name = name;
    h.timestamps['name'] = DateTime.now();
    await h.save();
  }

  /// The notice the home page would show now, once.
  String? takeNotice() {
    final notice = backup.pendingNotification;
    if (notice != null) backup.clearPendingNotification();
    return notice;
  }

  Set<String> get names =>
      SyncLab.habitBox.values
          .where((h) => h.isDeleted != true)
          .map((h) => h.name)
          .toSet();

  /// The names in each automatic backup, newest first.
  Future<List<Set<String>>> autoBackups() async => [
    for (final b in await AutoBackupService.list())
      {
        for (final h
            in (jsonDecode(await File(b.path).readAsString()) as Map)['habits']
                as List)
          (h as Map)['name'] as String,
      },
  ];
}

/// Habitt Plus as the store reports it, active unless [plus] is turned off.
class FakeSyncAccess extends SyncAccess {
  final ValueNotifier<bool> plus = ValueNotifier(true);
  int serverRefreshes = 0;
  void Function()? onServerRefresh;

  @override
  bool get isLocked => !plus.value;

  @override
  bool get hasPlus => plus.value;

  @override
  Listenable get changes => plus;

  @override
  Future<void> identify(String uid) async {}

  @override
  Future<void> refreshServer() async {
    serverRefreshes++;
    onServerRefresh?.call();
  }
}

/// A computer: no store, so nothing is known about Plus.
class NoStoreSyncAccess extends FakeSyncAccess {
  @override
  bool get isLocked => false;

  @override
  bool get hasPlus => false;
}

class _LabBackup extends BackupProvider {
  _LabBackup(this._device)
    : super(
        syncAccess: _device.access,
        profile: _device.profile,
        decisions: _device.decisions,
        syncDevices: _device.devices,
        auth: _device.firebase,
        openDrive: (_) => _device.drive,
      );

  final SyncDevice _device;

  /// Syncs started since the app was opened.
  int syncs = 0;

  @override
  Future<void> performSync([
    bool force = false,
    SyncMode mode = SyncMode.full,
  ]) {
    syncs++;
    return super.performSync(force, mode);
  }

  @override
  bool get isCloudConnected => _device.driveOn || super.isCloudConnected;
}

Habit testHabit(int id, String name, {DateTime? at}) {
  final time = at ?? DateTime.now().subtract(const Duration(days: 2));
  return buildTestHabit(
    id: id,
    name: name,
    createdAt: time,
    timestamps: {'name': time},
  );
}
