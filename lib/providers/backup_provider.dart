import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' show Random;

import 'package:cryptography/cryptography.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive_api;
import 'package:habitt/models/backup_data.dart';
import 'package:habitt/models/backup_metadata.dart';
import 'package:habitt/models/drive_backup_file.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/user_decisions.dart';
import 'package:habitt/models/user_profile.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/providers/profile_provider.dart';
import 'package:habitt/providers/sync_devices_provider.dart';
import 'package:habitt/services/auto_backup_service.dart';
import 'package:habitt/services/backup_service.dart';
import 'package:habitt/services/cloud_stall.dart';
import 'package:habitt/services/cloud_storage_adapter.dart';
import 'package:habitt/services/decision_store.dart';
import 'package:habitt/services/drive_storage_adapter.dart';
import 'package:habitt/services/google_sign_in_setup.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_engine.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_state.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_store.dart';
import 'package:habitt/services/habitt_sync/sync_access.dart';
import 'package:habitt/services/icloud_storage_adapter.dart';
import 'package:habitt/util/day_merge.dart';
import 'package:habitt/util/update_last_date.dart';
import 'package:hive_ce/hive.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'backup_provider_habitt_sync.dart';

enum SyncState { idle, syncing, success, error }

/// One sync (or cloud replace), from the moment it's accepted until it ends.
class _SyncRun {
  /// Set when the new-day check gave up on it (see [NewDayGate]): the lock is
  /// released and, should it ever carry on, it stops at its next checkpoint.
  bool abandoned = false;

  final Completer<void> _gaveUp = Completer<void>();

  /// Completes when it's abandoned, so whoever awaits the sync (the "Back up
  /// now" spinner, say) isn't left waiting on the stuck call.
  Future<void> get gaveUp => _gaveUp.future;

  void abandon() {
    abandoned = true;
    if (!_gaveUp.isCompleted) _gaveUp.complete();
  }
}

/// Thrown at a checkpoint of an abandoned sync.
class _SyncAbandoned implements Exception {
  const _SyncAbandoned();

  @override
  String toString() => 'sync abandoned';
}

/// The latest full backup exists but couldn't be read. Uploading this device's
/// data then would hide it behind a newer one.
class _UnreadableBackup implements Exception {
  const _UnreadableBackup(this.name, {required this.downloaded});

  final String name;

  /// It was downloaded but can't be decrypted: another key, or damaged.
  final bool downloaded;

  @override
  String toString() =>
      'full backup $name could not be '
      '${downloaded ? 'decrypted' : 'downloaded'}';
}

enum BackupBackend { googleDrive, iCloud }

/// Controls which parts of the sync cycle run
enum SyncMode {
  /// full cycle: checks for remote changes from other devices (checks deltas), then uploads own
  /// delta (or full backup on first sync if forced)
  /// Used on app launch and app resume from background
  full,

  /// upload only: skips checking for remote changes, just uploads own delta
  /// used by the debounce timer after changes - auto sync
  uploadOnly,

  /// delta cycle without compaction: downloads remote deltas + uploads own delta,
  /// but never creates a full backup. Used by the manual "Sync now" button.
  syncOnly,

  /// Habitt Sync only: another device changed something while the app is open.
  /// Fetches that, and uploads only if something changed here as well.
  realtimeDelta,
}

/// The decisions of data that replaces the one here, collected until all of it
/// was read.
class _KeptDecisions {
  UserDecisions? read;
  bool hasBackup = false;

  void add(BackupData data) {
    hasBackup |= !data.isDelta;
    final decisions = data.decisions;
    if (decisions != null) read = read?.merge(decisions) ?? decisions;
  }
}

class BackupProvider extends ChangeNotifier {
  BackupProvider({
    SyncDevicesProvider? syncDevices,
    ProfileProvider? profile,
    DecisionStore? decisions,
    SyncAccess syncAccess = const SyncAccess(),
    FirebaseAuth? auth,
    CloudStorageAdapter Function(GoogleIdentity account)? openDrive,
  }) : _syncDevices = syncDevices,
       _syncAccess = syncAccess,
       _authOverride = auth,
       _openDrive =
           openDrive ?? ((account) => DriveStorageAdapter(account: account)),
       _profile = profile,
       _decisions = decisions {
    profile?.onEdited = scheduleAutoSync;
    decisions?.onEdited = scheduleAutoSync;
  }

  /// The user's name and photo, which travel with the habits.
  final ProfileProvider? _profile;

  /// What the user decided in Insights and the goal check-in, which travels
  /// with the habits too.
  final DecisionStore? _decisions;

  final FirebaseAuth? _authOverride;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;
  final CloudStorageAdapter Function(GoogleIdentity account) _openDrive;

  final SyncAccess _syncAccess;

  // the devices syncing this account and the Health device pick; it travels
  // inside Drive and Habitt Sync backups only (iCloud devices share one Apple
  // Health anyway)
  final SyncDevicesProvider? _syncDevices;

  bool get _sharesDevices =>
      isHabittSyncActive ||
      (_activeBackend == BackupBackend.googleDrive && _adapter != null);

  // ─── Habitt Sync ──────────────────────────────────────
  // The work is in backup_provider_habitt_sync.dart.

  HabittSyncProvider? _habittSync;

  /// Set while Habitt Sync is the chosen option and this device is linked.
  HabittSyncEngine? _engine;
  SecretKey? _engineKey;
  StreamSubscription<List<RemoteDevice>>? _linkedDevices;

  /// Habits changed here since the last upload. True after an app start,
  /// where nobody knows.
  bool _hasLocalChanges = true;
  bool _newsDuringSync = false;
  bool _inForeground = true;

  final Completer<void> _habitsAttached = Completer<void>();

  /// The running sync replaced this device's data.
  bool _restoredHere = false;
  bool _habittErrorShown = false;

  /// Values of [pendingNotification] that the UI translates.
  static const habittSyncFailedNotice = 'habitt_sync_failed';
  static const habittSyncRemovedNotice = 'habitt_sync_removed';
  static const habittSyncEndedNotice = 'habitt_sync_ended';
  static const habittSyncFreeUntilNotice = 'habitt_sync_free_until';
  static const driveRevokedNotice = 'drive_revoked';

  @visibleForTesting
  static ({String name, String platform, String appVersion})? debugDevice;

  bool get isHabittSyncActive => _engine != null;

  /// The account Habitt Sync uses while it's on.
  String? get habittSyncEmail => _engine == null ? null : _habittSync?.email;

  /// Not null while the user has to choose which data to keep.
  KeepQuestion? get keepQuestion => _engine?.question;

  /// Syncs with Habitt Sync whenever [sync] says this device is linked.
  /// Never called with the feature off.
  void attachHabittSync(HabittSyncProvider sync) {
    if (identical(_habittSync, sync)) return;
    _habittSync = sync;
    sync.onTurnOff = _leaveHabittSync;
    void follow() => _followHabittSync().catchError((Object e) {
      debugPrint('[HABITT_SYNC] start failed: ${e.runtimeType}');
    });
    sync.addListener(follow);
    _syncAccess.changes.addListener(_onPlusChanged);
    follow();
  }

  Future<void> answerKeepQuestion(KeepChoice choice) async {
    await _waitUntilIdle();
    final engine = _engine;
    if (engine == null) return;
    if (choice == KeepChoice.thisDevice) await _profile?.finishJoining();
    await engine.choose(choice);
    notifyListeners();
    await performSync();
  }

  /// Turns Drive or iCloud sync off here (their files stay) and Habitt Sync
  /// on. The device has to be linked already.
  Future<void> switchToHabittSync() async {
    if (_habittSync?.stage != HabittSyncStage.ready) return;
    _dropRunningSync();
    try {
      // only Google's own sign-in: the Firebase session is Habitt Sync's now
      await _googleSignIn.signOut();
    } catch (e) {
      debugPrint('Google sign-out failed: $e');
    }
    final prefs = await SharedPreferences.getInstance();
    _activeBackend = BackupBackend.googleDrive;
    await prefs.remove(_kActiveBackendKey);
    await prefs.remove(_kLastAppliedBackupIdKey);
    await prefs.remove(_kLastKnownDeltaIdsKey);
    await _clearLocalAuthState(prefs);
    await _startHabittSync();
  }

  /// The app goes to the background: whatever is waiting goes up now, and the
  /// listeners go off until [resumeRealtime].
  void pauseRealtime() {
    _inForeground = false;
    final engine = _engine;
    if (engine == null) return;
    engine.unwatch();
    _periodicSyncTimer?.cancel();
  }

  /// Back in the foreground. The sync that follows starts the listeners.
  void resumeRealtime() {
    _inForeground = true;
    _openedAt = DateTime.now();
    _openingSyncDone = false;
  }

  /// When the app was last opened or came back.
  DateTime get openedAt => _openedAt;
  DateTime _openedAt = DateTime.now();
  bool _openingSyncDone = false;

  /// Other devices' changes haven't been looked for since the app was opened.
  /// Always false with no sync option on.
  bool get isOpeningSyncPending {
    if (!isInitialized) return true;
    if (_openingSyncDone) return false;
    if (_engine != null) return _engine!.question == null;
    if (_adapterRef != null) return !_pendingRestoreDecision;
    return switch (_habittSync?.stage) {
      HabittSyncStage.loading || HabittSyncStage.ready => true,
      _ => false,
    };
  }

  /// Runs [action], which changes habits behind the sync's back, with no
  /// Habitt Sync run in between. [replaced]: the user chose this data, so it
  /// replaces the synced data and every other device follows. Otherwise
  /// everything goes up in full, whatever date the added habits have.
  Future<T> importingData<T>(
    Future<T> Function() action, {
    required bool replaced,
  }) async {
    if (_engine == null) return action();
    await _waitUntilIdle();
    final engine = _engine;
    if (engine == null) return action();
    final run = _SyncRun();
    _activeRun = run;
    try {
      if (replaced) {
        await engine.state.forgetData();
      } else {
        engine.state.publishAll = true;
        await engine.state.save();
      }
      engine.unwatch();
      final result = await action();
      if (replaced && identical(engine, _engine)) {
        // Only now: cut off or failed halfway, the next sync asks instead of
        // sending half an import to every device.
        engine.state.answer = KeepChoice.thisDevice;
        await engine.state.save();
      }
      return result;
    } finally {
      if (identical(_activeRun, run)) {
        _activeRun = null;
        performSync().ignore();
      }
    }
  }

  /// The account's devices, this one first. Empty without Habitt Sync.
  Stream<List<LinkedDevice>> watchLinkedDevices() {
    final engine = _engine;
    final key = _engineKey;
    if (engine == null || key == null) return const Stream.empty();
    return engine.store.watchDevices().asyncMap(
      (devices) => _describeLinked(devices, engine.deviceId, key),
    );
  }

  static Future<List<LinkedDevice>> _describeLinked(
    List<RemoteDevice> remote,
    String thisDevice,
    SecretKey key,
  ) async {
    final devices = <LinkedDevice>[];
    for (final device in remote) {
      var name = '';
      try {
        final label = device.encryptedLabel;
        if (label != null) {
          name =
              (await BackupService.openPayload(label, key))['name'] as String;
        }
      } catch (_) {
        // shown without a name
      }
      devices.add(
        LinkedDevice(
          id: device.id,
          name: name,
          platform: device.platform,
          lastSeen: device.lastSeenAt,
          isThisDevice: device.id == thisDevice,
        ),
      );
    }
    return devices..sort(
      (a, b) =>
          a.isThisDevice != b.isThisDevice
              ? (a.isThisDevice ? -1 : 1)
              : b.lastSeen.compareTo(a.lastSeen),
    );
  }

  Future<void> removeLinkedDevice(String id) async =>
      _engine?.store.deleteDevice(id);

  static const String _kBackupUserEmailKey = kDriveAccountEmailPref;
  static const String _kBackupUserIdKey = 'backup_user_id';
  static const String _kAutoSyncEnabledKey = 'backup_auto_sync_enabled';
  static const String _kLastSyncTimeKey = 'backup_last_sync_time';
  static const String _kLegacyPassphraseKey = 'habitt_backup_passphrase';
  static const String _kPinEnabledKey = 'backup_pin_enabled';

  /// id of JSON-encoded List<String> of Drive file IDs for deltas already applied to
  /// this device. Cleared when a full sync runs.
  static const String _kAppliedDeltaIdsKey = 'backup_applied_delta_ids';

  /// Ids of deltas in the cloud whose changes this device may not have: the
  /// download failed (retried every sync until it works) or the file can't be
  /// decrypted (also in [_kAppliedDeltaIdsKey], so not retried).
  static const String _kUnreadDeltaIdsKey = 'backup_unread_delta_ids';

  /// Cache of Drive delta file IDs seen on the last download pass. Used to
  /// skip re-processing when the file list hasn't changed.
  static const String _kLastKnownDeltaIdsKey = 'backup_known_delta_ids';

  /// SharedPrefs key storing the last time _rotateDeltaFiles ran (ms since epoch).
  static const String _kLastRotationTimeKey = 'backup_last_rotation_time';

  /// Maximum backoff interval when consecutive sync failures occur.
  static const Duration _kMaxBackoffDuration = Duration(minutes: 30);

  /// start a full compaction sync when this many delta files accumulate:
  static const int _kDeltaCompactionThreshold = 20;

  /// ... or when one is this old. Older app versions delete every delta after
  /// 7 days, whether or not a full backup has it, so this has to come first.
  static const Duration _kDeltaCompactionAge = Duration(days: 5);

  /// SharedPrefs key storing when a delta's age last started a compaction.
  static const String _kLastAgeCompactionTimeKey =
      'backup_last_age_compaction_time';

  /// How long a delta this device can't read is kept. Another device may still
  /// read it, or the right key may arrive.
  static const Duration _kUnreadDeltaExpiry = Duration(days: 30);

  static const String _kActiveBackendKey = 'backup_active_backend';

  /// Set while the post-sign-in restore choice is unanswered, so a dismissed
  /// dialog is asked again on the next app open. No syncing until it's cleared.
  static const String _kPendingRestoreDecisionKey =
      'backup_pending_restore_decision';

  /// The Drive account. After a cold start this is a [_SavedGoogleIdentity]
  /// rebuilt from local state (see [initialize]), otherwise the account from
  /// the sign-in flow.
  GoogleIdentity? _currentUser;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(
      keyCipherAlgorithm:
          KeyCipherAlgorithm.RSA_ECB_OAEPwithSHA_256andMGF1Padding,
      storageCipherAlgorithm: StorageCipherAlgorithm.AES_GCM_NoPadding,
    ),
  );
  HabitProvider? _habitProvider;

  BackupBackend _activeBackend = BackupBackend.googleDrive;
  CloudStorageAdapter? _adapterRef;

  // Every cloud call goes through here: it counts as sync activity, and an
  // abandoned sync stops at its next one (see _ensureRunActive).
  CloudStorageAdapter? get _adapter {
    _ensureRunActive();
    _lastSyncActivity = DateTime.now();
    return _adapterRef;
  }

  set _adapter(CloudStorageAdapter? adapter) => _adapterRef = adapter;

  @visibleForTesting
  void debugUseAdapter(
    CloudStorageAdapter adapter, {
    BackupBackend backend = BackupBackend.googleDrive,
  }) {
    _adapterRef = adapter;
    _activeBackend = backend;
  }

  SyncState _syncState = SyncState.idle;
  bool _isBackingUp = false;
  String? _lastError;
  BackupMetadata? _localMetadata;
  Timer? _autoSyncTimer;
  Timer? _periodicSyncTimer;

  bool _isAutoSyncEnabled = true;

  /// The sync cursor: when the last successful sync **started**. The next
  /// delta exports local changes after it, and cloud files modified after it
  /// (less [_kCloudClockSlack]) are checked for. Taking the start, not the
  /// end, keeps a change written during a sync (Health sync runs alongside the
  /// one on app open) in the next delta, and a delta the other device uploaded
  /// during this sync in the next listing.
  DateTime? _lastSyncTime;

  /// When the sync cycle now running started (set as [syncState] turns to
  /// syncing); becomes [_lastSyncTime] when it succeeds.
  DateTime? _syncCycleStartedAt;

  /// Cloud modified times come from the server's clock, the cursor from this
  /// device's. Listing cloud files this much before the cursor covers a
  /// skewed clock; files already applied, or uploaded by this device, are
  /// skipped by id/name anyway.
  static const Duration _kCloudClockSlack = Duration(minutes: 2);

  DateTime? get _cloudListingCursor =>
      _lastSyncTime?.subtract(_kCloudClockSlack);

  /// The cursor for listing other devices' deltas and full backups. Null on
  /// iCloud: an iCloud file carries the content change date of the device
  /// that wrote it, not the time it reached this one, so a file iCloud
  /// delivers late (minutes, sometimes more) looks older than the last sync
  /// and a cursor would skip it for good. iCloud filters its listings on the
  /// device anyway, so it lists every file and skips by applied id instead
  /// (deltas expire after 7 days and compaction clears them, so the list
  /// stays short). Drive's modified time is the server's upload time, so the
  /// cursor stays there.
  DateTime? get _remoteListingCursor =>
      _activeBackend == BackupBackend.iCloud ? null : _cloudListingCursor;

  // Set to true when the Drive has data encrypted with the old passphrase
  // system. The UI surfaces a migration prompt in this state.
  bool _needsMigration = false;
  String? _legacyPassphrase;

  bool _dataExists = false;

  /// Set after login when the cloud has data and local DB is non-empty, and
  /// persisted until the user picks merge / replace / upload mine. While set,
  /// every sync path is a no-op. The UI presents the restore choice dialog.
  bool _pendingRestoreDecision = false;

  /// Newest file (full backup or delta) in the cloud when the restore
  /// decision was raised, shown in the "overwrite local data" confirmation.
  DateTime? _restoreDecisionBackupTime;

  bool _isPinEnabled = false;
  // Decrypted keychain key cached in memory after PIN entry. Cleared on restart.
  SecretKey? _cachedKey;

  // True while a scheduleAutoSync timer is pending but hasn't fired yet.
  bool _hasPendingSync = false;

  // Set to true inside _mergeBackupData; consumed once by _onSyncSuccess to
  // trigger streak/stats recalculation only after the full sync completes.
  bool _pendingStreakRecalc = false;

  // Counts consecutive performSync failures; resets on success. Used to
  // compute exponential backoff for the periodic sync timer.
  int _consecutiveSyncFailures = 0;

  String? _progressMessage;

  // --- Sync progress tracking ---
  int _syncTotalDeltas = 0;
  int _syncCurrentDelta = 0;
  bool _syncHasBackup = false;
  bool _syncIsUploading = false;
  bool _syncIsOptimizing = false;
  int _syncOptimizingTotal = 0;
  int _syncOptimizingRemaining = 0;
  double _syncProgress = 0.0;
  double _syncTotalWeight = 0.0;
  double _syncCompletedWeight = 0.0;

  // The running sync, set by performSync (and confirmReplace) before the first
  // await and cleared when that run ends, so only one runs at a time.
  // syncState only turns to syncing after the new-day check and the key sync,
  // so it can't guard that gap on its own: two syncs started together
  // (launch/resume plus the timer, say) both got through, ran the whole cycle
  // twice and optimized twice over one counter.
  _SyncRun? _activeRun;

  // The zone value performSync runs its sync under, so code anywhere in it
  // can tell whether its run was abandoned.
  static final Object _runZoneKey = Object();

  // Last time a sync showed it's alive: a cloud call, a notifyListeners (all
  // progress goes through it), a merged day. The new-day check reads it to
  // tell a slow sync from a stuck one.
  DateTime _lastSyncActivity = DateTime.now();

  // A merge ran since HabitProvider.init last did; set by _mergeBackupData,
  // which only does a light reload per merge (see _reloadAfterMerges).
  bool _pendingHabitReload = false;

  // An upload-only sync was asked for while another sync ran; scheduled again
  // once that one ends so the change isn't held until the next periodic sync.
  bool _uploadRequestedDuringSync = false;

  /// Number of syncs [performSync] actually started (not counting the ones it
  /// dropped because another was running).
  @visibleForTesting
  int debugStartedSyncRuns = 0;

  bool get _isSyncBusy => _activeRun != null || _syncState == SyncState.syncing;

  bool get _inAbandonedRun =>
      (Zone.current[_runZoneKey] as _SyncRun?)?.abandoned ?? false;

  /// Throws [_SyncAbandoned] when called from a sync that was abandoned, so it
  /// can't merge, upload, or change the sync state after giving up the lock.
  void _ensureRunActive() {
    if (_inAbandonedRun) throw const _SyncAbandoned();
  }

  @override
  void notifyListeners() {
    _lastSyncActivity = DateTime.now();
    super.notifyListeners();
  }

  // Used when sync pill is dismissed
  bool _syncPillDismissed = false;

  // Set when the user is silently signed out due to revoked Drive scope.
  // Consumed once by the UI to show a notification popup.
  String? _pendingNotification;
  String? _syncWarning;

  // Set when Drive has a PIN-wrapped key.key and no stored PIN is available
  // locally. UI shows a PIN entry dialog; submitCloudPin() clears this.
  bool _pendingCloudPinEntry = false;
  Map<String, dynamic>? _cloudPinWrapped;

  // Set when a specific backup file could not be decrypted with any known key.
  // UI shows a passphrase prompt; retryRestoreWithPassphrase() clears this.
  String? _failedBackupFileId;
  Uint8List? _failedBackupFileBytes;

  final Completer<void> _initCompleter = Completer<void>();

  /// Completes when [initialize] finishes (successfully or not).
  Future<void> get initializationDone => _initCompleter.future;

  bool get isInitialized => _initCompleter.isCompleted;

  /// Stands in for [initialize], which needs the Google plugins.
  @visibleForTesting
  void debugSkipInitialize() => _initCompleter.complete();

  // --- Getters -----------------------------------------------------------

  /// The Google account Drive uses. It can be another one than the account the
  /// user is logged in with.
  GoogleIdentity? get driveAccount => _currentUser;

  bool get isDriveConnected =>
      _currentUser != null &&
      _adapterRef != null &&
      _activeBackend == BackupBackend.googleDrive;

  /// Google Drive or iCloud is on. Says nothing about being logged in: that's
  /// [HabittSyncProvider.account].
  bool get isCloudConnected => isDriveConnected || isICloudConnected;

  /// The account where Habitt accounts aren't offered on their own (no
  /// [HabittSyncProvider], as on the web): connecting Drive created it.
  User? get accountFromDrive {
    final user = _auth.currentUser;
    return user != null && HabittAuthService.isConfirmed(user) ? user : null;
  }

  BackupMetadata? get localMetadata => _localMetadata;
  SyncState get syncState => _syncState;
  bool get isBackingUp => _isBackingUp;
  String? get lastError => _lastError;
  String? get syncWarning => _syncWarning;
  bool get dataExists => _dataExists;
  String? get progressMessage => _progressMessage;
  bool get isAutoSyncEnabled => _isAutoSyncEnabled;
  DateTime? get lastSyncTime => _engine?.state.lastSynced ?? _lastSyncTime;
  bool get needsMigration => _needsMigration;
  bool get isPinEnabled => _isPinEnabled;
  bool get pendingCloudPinEntry => _pendingCloudPinEntry;
  bool get hasPendingBackupPassphrase => _failedBackupFileId != null;
  String? get pendingNotification => _pendingNotification;

  /// Habitt Sync is on but paused, because it needs Habitt Plus.
  bool get habittSyncEnded => _habittSyncEnded;
  bool _habittSyncEnded = false;

  /// Until when this device syncs without Habitt Plus. Null with Plus, once it
  /// ended and while it isn't known.
  DateTime? get habittSyncFreeUntil =>
      _engine != null && _syncAccess.isLocked && !_habittSyncEnded
          ? _habittSyncFreeUntil
          : null;
  DateTime? _habittSyncFreeUntil;
  DateTime? _habittSyncFreeUntilReadAt;

  /// With [habittSyncEnded]: when the synced data is deleted from the server.
  /// Null when it isn't known, also offline.
  Future<DateTime?> habittSyncDeletionDate() async {
    try {
      final date = await _engine?.store.readDeleteAt();
      return date != null && date.isAfter(DateTime.now()) ? date : null;
    } catch (e) {
      debugPrint('[HABITT_SYNC] reading notices failed: ${e.runtimeType}');
      return null;
    }
  }

  bool get pendingRestoreDecision => _pendingRestoreDecision;

  // ─── Health restore notice ─────────────────────────────

  // set when a backup was restored onto this device, so the home page can
  // compare its Health habits with what this phone can read (once per restore)
  bool _healthRestoreNoticePending = false;

  /// True once after each successful restore; the caller shows the notice.
  bool takeHealthRestoreNotice() {
    if (!_healthRestoreNoticePending || _syncState == SyncState.syncing) {
      return false;
    }
    _healthRestoreNoticePending = false;
    return true;
  }

  /// A backup was restored onto this device (also called by the local file
  /// import, which doesn't run through this provider).
  void markRestored() {
    _healthRestoreNoticePending = true;
    notifyListeners();
  }

  // for restores that run through performSync: only a sync that went through
  void _markRestoredIfSynced() {
    if (_syncState != SyncState.error) markRestored();
  }

  DateTime? get restoreDecisionBackupTime => _restoreDecisionBackupTime;

  Future<void> _setPendingRestoreDecision(bool pending) async {
    _pendingRestoreDecision = pending;
    if (pending) {
      _restoreDecisionBackupTime = await _latestCloudChangeTime();
    } else {
      _restoreDecisionBackupTime = null;
    }
    final prefs = await SharedPreferences.getInstance();
    if (pending) {
      await prefs.setBool(_kPendingRestoreDecisionKey, true);
    } else {
      await prefs.remove(_kPendingRestoreDecisionKey);
    }
  }

  /// True when the backend a restore decision is pending for is iCloud (as
  /// opposed to Google Drive); picks the wording of the restore-choice dialogs.
  bool get restoreDecisionIsICloud => _adapter is ICloudStorageAdapter;
  bool get hasPendingSync => _hasPendingSync;
  int get syncTotalDeltas => _syncTotalDeltas;
  int get syncCurrentDelta => _syncCurrentDelta;
  bool get syncHasBackup => _syncHasBackup;
  bool get syncIsUploading => _syncIsUploading;
  bool get syncIsOptimizing => _syncIsOptimizing;
  int get syncOptimizingTotal => _syncOptimizingTotal;
  int get syncOptimizingRemaining => _syncOptimizingRemaining;
  double get syncProgress => _syncProgress;
  bool get isICloudConnected =>
      _activeBackend == BackupBackend.iCloud && _adapterRef != null;

  bool get syncPillDismissed => _syncPillDismissed;

  // True when the incoming delta is from the minutes-duration version
  bool _outdatedPeerVersionDetected = false;
  bool get outdatedPeerVersionDetected => _outdatedPeerVersionDetected;

  /// Cleared by the UI after it has shown the mismatch dialog.
  void clearOutdatedPeerVersionDetected() {
    _outdatedPeerVersionDetected = false;
  }

  /// Backoff interval for the periodic sync timer. Doubles on each consecutive
  /// failure, capped at [_kMaxBackoffDuration]. Resets to the base interval on
  /// any successful sync.
  Duration get _currentBackoffInterval {
    const base = Duration(seconds: 30);
    if (_consecutiveSyncFailures == 0) return base;
    final factor = 1 << _consecutiveSyncFailures.clamp(0, 10);
    final backed = base * factor;
    return backed > _kMaxBackoffDuration ? _kMaxBackoffDuration : backed;
  }

  void dismissSyncPill() {
    _syncPillDismissed = true;
    notifyListeners();
  }

  void clearPendingNotification() {
    _pendingNotification = null;
  }

  set syncState(SyncState state) {
    if (state == SyncState.syncing && _syncState != SyncState.syncing) {
      _syncCycleStartedAt = DateTime.now();
    }
    _syncState = state;
    notifyListeners();
  }

  set lastError(String? error) {
    _lastError = error;
    notifyListeners();
  }

  set progressMessage(String? message) {
    _progressMessage = message;
    debugPrint(_progressMessage);
    notifyListeners();
  }

  void attachHabitProvider(HabitProvider provider) {
    if (_habitProvider == null) _tidyDecisions(provider);
    _habitProvider = provider;
    if (!_habitsAttached.isCompleted) _habitsAttached.complete();
  }

  // --- Progress helpers --------------------------------------------------

  /// Determines what incoming work this sync cycle will do and sets the
  /// total weight for the progress bar. For upload-only and full-backup paths
  /// no network calls are needed; for the delta path we preflight-list files
  /// (same calls done later in the actual sync methods).
  Future<void> _computeSyncComposition(bool force, SyncMode mode) async {
    _syncTotalDeltas = 0;
    _syncCurrentDelta = 0;
    _syncHasBackup = false;
    _syncIsUploading = false;
    _syncCompletedWeight = 0.0;
    _syncProgress = 0.0;

    if (mode == SyncMode.uploadOnly) {
      _syncTotalWeight = 3.0; // 1 overhead + 2 upload
      notifyListeners();
      return;
    }

    final useDelta = !force && _lastSyncTime != null;

    if (!useDelta) {
      // Full-backup path — always heavy.
      _syncHasBackup = true;
      _syncTotalWeight = 13.0; // 1 overhead + 10 backup + 2 upload
      notifyListeners();
      return;
    }

    // Delta path: preflight to count pending deltas and check for a newer backup.
    double weight = 3.0; // 1 overhead + 2 upload

    if (_adapter == null) {
      _syncTotalWeight = weight;
      notifyListeners();
      return;
    }

    try {
      final files = await _adapter!.listFiles(nameContains: 'habitt-backup');
      if (files.isNotEmpty) {
        files.sort((a, b) {
          final ta = b.modifiedTime ?? b.createdTime ?? DateTime(0);
          final tb = a.modifiedTime ?? a.createdTime ?? DateTime(0);
          return ta.compareTo(tb);
        });
        final latest = files.first;
        final modifiedTime = latest.modifiedTime ?? latest.createdTime;
        final prefs = await SharedPreferences.getInstance();
        final lastAppliedId = prefs.getString(_kLastAppliedBackupIdKey);
        if (lastAppliedId != latest.id &&
            modifiedTime != null &&
            (_remoteListingCursor == null ||
                modifiedTime.isAfter(_remoteListingCursor!))) {
          _syncHasBackup = true;
          weight += 10;
        }
      }
    } catch (_) {}

    try {
      final allFiles = await _adapter!.listFiles(
        nameContains: 'habitt-delta',
        modifiedAfter: _remoteListingCursor,
      );
      final prefs = await SharedPreferences.getInstance();
      final applied = _savedIds(prefs, _kAppliedDeltaIdsKey);
      final unread = _savedIds(prefs, _kUnreadDeltaIdsKey);
      final deviceId = _localMetadata?.deviceId ?? '';
      final shortMyId =
          deviceId.length >= 8 ? deviceId.substring(0, 8) : deviceId;

      _syncTotalDeltas =
          allFiles
              .where(
                (f) =>
                    !applied.contains(f.id) &&
                    // retried quietly, not announced again every time
                    !unread.contains(f.id) &&
                    !(shortMyId.isNotEmpty && f.name.contains(shortMyId)),
              )
              .length;
      _syncCurrentDelta = _syncTotalDeltas;
      weight += _syncTotalDeltas.toDouble();
    } catch (_) {}

    _syncTotalWeight = weight;
    notifyListeners();
  }

  void _advanceProgress(double phaseWeight) {
    if (_syncTotalWeight <= 0) return;
    _syncCompletedWeight = (_syncCompletedWeight + phaseWeight).clamp(
      0.0,
      _syncTotalWeight,
    );
    _syncProgress = (_syncCompletedWeight / _syncTotalWeight).clamp(0.0, 1.0);
    notifyListeners();
  }

  // --- Auto-sync ---------------------------------------------------------

  void scheduleAutoSync() {
    if (isHabittSyncActive) return _scheduleHabittUpload();
    if (_adapter == null || !_isAutoSyncEnabled || _pendingRestoreDecision) {
      return;
    }

    _autoSyncTimer?.cancel();

    // wait 5 s to batch rapid changes
    _hasPendingSync = true;
    _autoSyncTimer = Timer(const Duration(seconds: 5), () {
      _hasPendingSync = false;
      performSync(false, SyncMode.uploadOnly).catchError((e) {
        debugPrint('Auto-sync failed: $e');
      });
    });
  }

  /// Flush any pending debounce-timer sync immediately. Called when the app is
  /// about to be suspended (AppLifecycleState.paused) so changes aren't lost
  /// if the user leaves before the debounce timer fires.
  void flushPendingSyncIfNeeded() {
    if (!_hasPendingSync) return;
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
    _hasPendingSync = false;
    performSync(false, SyncMode.uploadOnly).catchError((e) {
      debugPrint('Auto-sync (app pause) failed: $e');
    });
  }

  /// Starts a recurring timer that pulls remote changes from other devices
  /// while the app is in the foreground.
  ///
  /// Interval: 30 s, doubled on each consecutive failure up to
  /// [_kMaxBackoffDuration].
  void _startPeriodicSync() {
    _periodicSyncTimer?.cancel();
    if (_adapter == null || !_isAutoSyncEnabled || _pendingRestoreDecision) {
      return;
    }

    _periodicSyncTimer = Timer.periodic(_currentBackoffInterval, (_) {
      // Only run when not already syncing and no upload is pending.
      if (_isSyncBusy || _hasPendingSync) return;
      performSync(false, SyncMode.full).catchError((e) {
        debugPrint('Periodic sync failed: $e');
      });
    });

    // iCloud tells us when another device's file lands, so pull it then
    // rather than at the next periodic check.
    final adapter = _adapter;
    if (adapter is ICloudStorageAdapter) {
      adapter.watchRemoteChanges(
        _onRemoteFilesChanged,
        // read when asked: the device id may load after the watch starts
        isOwn: (name) {
          final deviceId = _localMetadata?.deviceId ?? '';
          final shortMyId =
              deviceId.length >= 8 ? deviceId.substring(0, 8) : deviceId;
          return shortMyId.isNotEmpty && name.contains(shortMyId);
        },
      );
    }
  }

  Timer? _remoteChangeRetryTimer;

  /// A backup or delta file appeared in or left the iCloud folder: run a sync
  /// cycle to pull it. If a sync is running or an upload is pending, tries
  /// again a little later (the running one may have listed the folder before
  /// the file landed); the periodic check is the fallback either way.
  void _onRemoteFilesChanged() {
    _remoteChangeRetryTimer?.cancel();
    _remoteChangeRetryTimer = null;
    if (_activeBackend != BackupBackend.iCloud ||
        _adapter == null ||
        !_isAutoSyncEnabled ||
        _pendingRestoreDecision) {
      return;
    }
    if (_isSyncBusy || _hasPendingSync) {
      _remoteChangeRetryTimer = Timer(
        const Duration(seconds: 5),
        _onRemoteFilesChanged,
      );
      return;
    }
    performSync(false, SyncMode.full).catchError((e) {
      debugPrint('Sync after an iCloud change failed: $e');
    });
  }

  Future<void> setAutoSyncEnabled(bool value) async {
    _isAutoSyncEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAutoSyncEnabledKey, value);
    if (!value) {
      _autoSyncTimer?.cancel();
      _autoSyncTimer = null;
      _periodicSyncTimer?.cancel();
      _periodicSyncTimer = null;
      _hasPendingSync = false;
    } else {
      _startPeriodicSync();
    }
    notifyListeners();
  }

  // --- PIN protection ----------------------------------------------------

  /// Returns the backup key. When PIN is enabled the stored PIN is read from
  /// the keychain automatically — no user prompt needed after first setup.
  /// Returns null only if PIN is enabled but no stored PIN is available yet
  /// (e.g. iCloud Keychain hasn't synced to this device yet).
  Future<SecretKey?> _getKey() async {
    if (_cachedKey != null) return _cachedKey!;
    if (!_isPinEnabled) return BackupService.getOrCreateKey(_secureStorage);

    final pin = await BackupService.readStoredPin(_secureStorage);
    if (pin == null) {
      // No stored PIN — will be resolved by _syncKeyWithDrive on next full sync.
      return null;
    }

    final key = await BackupService.unwrapKeyWithPin(_secureStorage, pin);
    if (key != null) {
      _cachedKey = key;
      return key;
    }

    // Stored PIN is wrong or corrupted — force a full sync next cycle so
    // _syncKeyWithDrive can detect the mismatch and surface a re-entry prompt.
    _lastSyncTime = null;
    return null;
  }

  /// Wraps the keychain key with [pin], stores both the wrapped key and the
  /// raw PIN (so auto-sync works on future app launches without re-entry).
  /// Also re-uploads key.key to Drive in PIN-wrapped format.
  Future<bool> enablePin(String pin) async {
    try {
      // gets existing or creates a new key
      final key = await BackupService.getOrCreateKey(_secureStorage);

      // wraps the key with entered pin
      final wrapped = await BackupService.wrapKeyWithPin(key, pin);

      // stores pin with instructions json
      await BackupService.storePinData(_secureStorage, wrapped);

      // stores raw pin for auto-unwrap on future launches
      await BackupService.storePin(_secureStorage, pin);

      final prefs = await SharedPreferences.getInstance();

      // sets PIN enabled flag
      await prefs.setBool(_kPinEnabledKey, true);
      _isPinEnabled = true;
      _cachedKey = key;
      notifyListeners();

      // uploads the key to drive
      await _uploadKeyFile();
      return true;
    } catch (e) {
      debugPrint('Enable PIN failed: $e');
      return false;
    }
  }

  /// Verifies [pin] against the stored wrapped key, then clears all PIN data.
  /// Returns false if [pin] is wrong.
  /// Also re-uploads key.key to Drive in plain format.
  Future<bool> disablePin(String pin) async {
    final key = await BackupService.unwrapKeyWithPin(_secureStorage, pin);
    if (key == null) return false;
    await BackupService.clearPinData(_secureStorage);
    await BackupService.clearStoredPin(_secureStorage);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPinEnabledKey, false);
    _isPinEnabled = false;
    _cachedKey = null;
    notifyListeners();
    await _uploadKeyFile();
    return true;
  }

  // --- Initialization ----------------------------------------------------

  Future<void> initialize() async {
    try {
      await ensureGoogleSignInInitialized();

      final prefs = await SharedPreferences.getInstance();
      _isAutoSyncEnabled = prefs.getBool(_kAutoSyncEnabledKey) ?? true;
      _isPinEnabled = prefs.getBool(_kPinEnabledKey) ?? false;

      // Pre-load key from stored PIN so auto-sync works immediately on startup.
      if (_isPinEnabled) {
        final pin = await BackupService.readStoredPin(_secureStorage);
        if (pin != null) {
          _cachedKey = await BackupService.unwrapKeyWithPin(
            _secureStorage,
            pin,
          );
        }
      }

      _pendingRestoreDecision =
          prefs.getBool(_kPendingRestoreDecisionKey) ?? false;

      final lastSyncMs = prefs.getInt(_kLastSyncTimeKey);
      if (lastSyncMs != null) {
        _lastSyncTime = DateTime.fromMillisecondsSinceEpoch(lastSyncMs);
      }

      final savedEmail = prefs.getString(_kBackupUserEmailKey);
      _localMetadata = await BackupService.buildMetadata();

      // ── Restore iCloud backend if it was the active backend ───────────────
      final savedBackend = prefs.getString(_kActiveBackendKey);
      if (savedBackend == BackupBackend.iCloud.name &&
          !kIsWeb &&
          (Platform.isIOS || Platform.isMacOS)) {
        final candidate = ICloudStorageAdapter();
        if (await candidate.isAvailable) {
          _activeBackend = BackupBackend.iCloud;
          _adapter = candidate;
          _dataExists = await _checkDataExistsAtStartup();
          if (_pendingRestoreDecision) {
            // asked again by the home page; refresh the date it shows
            await _setPendingRestoreDecision(true);
            notifyListeners();
            return;
          }
          notifyListeners();
          if (_dataExists && _lastSyncTime == null) {
            await performSync(true);
            _markRestoredIfSynced();
          }
          _startPeriodicSync();
          return;
        } else {
          // iCloud unavailable (not signed in / disabled) — forget the saved
          // backend silently so the user isn't prompted about Apple accounts.
          await candidate.dispose();
          await prefs.remove(_kActiveBackendKey);
        }
      }

      // ── Restore Google Drive ───────────────────────────────────────────────
      // Restored from local state, never by authenticating again: on Android
      // that goes through Credential Manager, which shows a "sign in with
      // Google" sheet whenever it can't auto-select (and dismissing it left
      // Drive disconnected). Drive tokens only need the account email, and
      // being logged in to a Habitt account has nothing to do with it. The
      // account is published right away so the UI (sync settings etc.)
      // doesn't wait on the network checks.
      if (savedEmail != null) {
        _currentUser = _SavedGoogleIdentity(
          id: prefs.getString(_kBackupUserIdKey) ?? '',
          email: savedEmail,
        );
        _adapter = _openDrive(_currentUser!);
        notifyListeners();

        // iOS / web hand out Drive tokens only for an authenticated session.
        // Their lightweight auth is silent; Android's isn't, so it's skipped.
        if (kIsWeb || !Platform.isAndroid) {
          try {
            final user = await _googleSignIn.attemptLightweightAuthentication();
            if (user != null && user.email == savedEmail) {
              _currentUser = user;
              await _adapter?.dispose();
              _adapter = _openDrive(user);
            }
          } catch (e) {
            debugPrint('Lightweight Google auth failed: $e');
          }
        }

        // If the user revoked Drive scope (e.g. from Google account settings),
        // disconnect it so they can connect it again. Only a definite "not
        // granted" counts; errors (offline etc.) keep it and sync just retries
        // later. The user stays logged in either way.
        bool driveRevoked = false;
        try {
          driveRevoked = await driveAccessToken(_currentUser!) == null;
        } catch (e) {
          debugPrint('Drive authorization check failed: $e');
        }
        if (driveRevoked) {
          await _googleSignIn.signOut();
          _pendingNotification = driveRevokedNotice;
          await _clearLocalAuthState(prefs);
          return;
        }

        // Check for legacy passphrase (old system) to surface migration UI
        _legacyPassphrase = await _secureStorage.read(
          key: _kLegacyPassphraseKey,
        );
        _needsMigration = _legacyPassphrase != null;

        _dataExists = await _checkDataExistsAtStartup();
        if (_pendingRestoreDecision) {
          // asked again by the home page; refresh the date it shows
          await _setPendingRestoreDecision(true);
          notifyListeners();
          return;
        }
        notifyListeners();

        // First sync on this account that never reached a full sync (e.g.
        // the app was killed mid sign-in). Merge is always safe — it never
        // overwrites local data, it only brings in cloud data. A dismissed
        // restore choice is handled above instead.
        if (!_needsMigration && _dataExists && _lastSyncTime == null) {
          await performSync(true);
          _markRestoredIfSynced();
        }

        _startPeriodicSync();
      }
    } catch (e) {
      debugPrint('Failed to restore sign-in state: $e');
    } finally {
      if (!_initCompleter.isCompleted) _initCompleter.complete();
    }
  }

  // --- Connecting and disconnecting Drive --------------------------------

  Future<void> _clearLocalAuthState(SharedPreferences prefs) async {
    await _setPendingRestoreDecision(false);
    _currentUser = null;
    _syncState = SyncState.idle;
    _needsMigration = false;
    _legacyPassphrase = null;
    _lastSyncTime = null;
    _cachedKey = null;
    _isPinEnabled = false;
    _pendingCloudPinEntry = false;
    _cloudPinWrapped = null;
    _failedBackupFileId = null;
    _failedBackupFileBytes = null;
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
    _periodicSyncTimer?.cancel();
    _periodicSyncTimer = null;
    _hasPendingSync = false;
    await _adapter?.dispose();
    _adapter = null;
    await prefs.remove(_kBackupUserEmailKey);
    await prefs.remove(_kBackupUserIdKey);
    await prefs.remove(_kLastSyncTimeKey);
    await _forgetReadDeltas(prefs);
    await _syncDevices?.clear();
    notifyListeners();
  }

  /// Returns Drive-scope authorization for [user], silently if already
  /// granted, otherwise by prompting the user. Throws [GoogleSignInException]
  /// if the user declines.
  Future<GoogleSignInClientAuthorization> _ensureDriveAuthorization(
    GoogleSignInAccount user,
  ) async {
    final existing = await user.authorizationClient.authorizationForScopes([
      drive_api.DriveApi.driveFileScope,
    ]);
    if (existing != null) return existing;
    return user.authorizationClient.authorizeScopes([
      drive_api.DriveApi.driveFileScope,
    ]);
  }

  /// Turns on Google Drive backup. Logged out, the user is logged in with the
  /// chosen Google account as well, and then this returns true. Logged in, the
  /// account stays, whichever Google account is chosen here.
  Future<bool> connectDrive() async {
    var loggedIn = false;
    try {
      final GoogleSignInAccount user;
      try {
        user = await _googleSignIn.authenticate();
      } on GoogleSignInException catch (e) {
        if (e.code == GoogleSignInExceptionCode.canceled) return false;
        rethrow;
      }

      // Verify Drive scope was granted — on Android 12+ users can selectively
      // deny scopes while still completing sign-in.
      final GoogleSignInClientAuthorization authorization;
      try {
        authorization = await _ensureDriveAuthorization(user);
      } on GoogleSignInException {
        await _googleSignIn.signOut();
        _lastError =
            'Google Drive access is required for backup. Please sign in again and allow Drive access when prompted.';
        _pendingNotification = 'Google Drive sync failed';
        notifyListeners();
        return false;
      }

      // Only one option at a time.
      await _habittSync?.switchAway();

      if (accountFromDrive == null) {
        final credential = GoogleAuthProvider.credential(
          accessToken: authorization.accessToken,
          idToken: user.authentication.idToken,
        );
        await _auth.signInWithCredential(credential);
        loggedIn = true;
      }

      await _profile?.startJoining();
      _currentUser = user;
      _activeBackend = BackupBackend.googleDrive;
      _adapter = _openDrive(user);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kBackupUserEmailKey, user.email);
      await prefs.setString(_kBackupUserIdKey, user.id);

      // Check for legacy passphrase
      _legacyPassphrase = await _secureStorage.read(key: _kLegacyPassphraseKey);
      _needsMigration = _legacyPassphrase != null;

      try {
        _dataExists = await _checkDataExists();
      } catch (_) {
        // Whether there is a backup to ask about isn't known, and a later sync
        // would merge without asking. Connecting again starts over.
        await disconnectDrive();
        rethrow;
      }

      if (!_needsMigration) {
        final localIsEmpty = Hive.box<Habit>('habits').isEmpty;
        if (_dataExists && !localIsEmpty) {
          // Local data exists and Drive has a backup — let the user decide.
          await _setPendingRestoreDecision(true);
          notifyListeners();
        } else {
          await _setPendingRestoreDecision(false);
          // Empty local DB → auto-restore from cloud (merge into empty = full
          // restore). No cloud data → upload local as first backup.
          notifyListeners();
          await performSync(true);
          if (_dataExists) _markRestoredIfSynced();
          _startPeriodicSync();
        }
      } else {
        notifyListeners();
      }
    } catch (e) {
      _lastError = 'Failed to sign in: $e';
      _pendingNotification = 'Google Drive sync failed';
      debugPrint(_lastError);
      notifyListeners();
    }
    return loggedIn;
  }

  /// Turns Google Drive backup off here. The files in the user's Drive stay,
  /// and the user stays logged in. With iCloud on it only forgets the saved
  /// Drive account, which turning iCloud off would fall back to.
  Future<void> disconnectDrive() async {
    try {
      await _googleSignIn.signOut();
    } catch (e) {
      debugPrint('Google sign-out failed: ${e.runtimeType}');
    }

    final prefs = await SharedPreferences.getInstance();
    final wasOn = isDriveConnected;
    _currentUser = null;
    await prefs.remove(_kBackupUserEmailKey);
    await prefs.remove(_kBackupUserIdKey);
    if (!wasOn) return notifyListeners();

    _dropRunningSync();
    _needsMigration = false;
    _legacyPassphrase = null;
    await _adapterRef?.dispose();
    _adapter = null;
    await prefs.remove(_kLastSyncTimeKey);
    await _forgetReadDeltas(prefs);
    _lastSyncTime = null;
    await _setPendingRestoreDecision(false);
    await _syncDevices?.clear();
    notifyListeners();
  }

  /// Deletes the account where there is no [HabittSyncProvider] (see
  /// [accountFromDrive]); otherwise `deleteAccount` in account_actions.dart
  /// does it. Only the Firebase account: nothing else is stored for it there.
  /// False when it was cancelled or failed, with everything as it was.
  Future<bool> deleteAccountFromDrive() async {
    _lastError = null;
    try {
      final user = accountFromDrive;
      if (user == null) return false;
      try {
        await user.delete();
      } on FirebaseAuthException catch (e) {
        if (e.code != 'requires-recent-login') rethrow;
        final GoogleSignInAccount googleUser;
        try {
          googleUser = await _googleSignIn.authenticate();
        } on GoogleSignInException catch (e) {
          if (e.code == GoogleSignInExceptionCode.canceled) return false;
          rethrow;
        }
        await user.reauthenticateWithCredential(
          GoogleAuthProvider.credential(
            idToken: googleUser.authentication.idToken,
          ),
        );
        await user.delete();
      }
      return true;
    } catch (e) {
      _lastError = 'Failed to delete account: $e';
      debugPrint(_lastError);
      return false;
    }
  }

  // --- Migration ---------------------------------------------------------

  /// Migrate a passphrase-encrypted Drive backup to the device keychain key.
  /// Returns true on success.
  Future<bool> migrateFromLegacy(String oldPassphrase) async {
    if (_adapter == null) return false;
    syncState = SyncState.syncing;

    try {
      // Verify passphrase by trying to decrypt metadata
      final metadataBytes = await _adapter!.download('metadata.meta');
      if (metadataBytes != null) {
        final meta = await BackupService.importMetadataLegacy(
          encryptedBytes: metadataBytes,
          passphrase: oldPassphrase,
        );
        if (meta == null) {
          lastError = 'Wrong passphrase';
          syncState = SyncState.error;
          return false;
        }
      }

      // Download and decrypt legacy backup
      final backup = await _latestBackup();
      final backupBytes =
          backup == null ? null : await _downloadBackupBytes(backup);
      BackupData? backupData;
      if (backupBytes != null) {
        backupData = await BackupService.importDataFromGoogleDriveLegacy(
          encryptedBytes: backupBytes,
          passphrase: oldPassphrase,
        );
        if (backupData != null) {
          await _mergeBackupData(backupData);
        }
      }

      // Re-encrypt and upload with new keychain key
      final newKey = await BackupService.getOrCreateKey(_secureStorage);
      await _uploadBackupToCloud(newKey);

      // Clear legacy passphrase from keychain
      await _secureStorage.delete(key: _kLegacyPassphraseKey);
      _legacyPassphrase = null;
      _needsMigration = false;

      _lastSyncTime = _syncCycleStartedAt ?? DateTime.now();
      _syncCycleStartedAt = null;
      await _persistLastSyncTime();

      await _reloadAfterMerges();
      if (_pendingStreakRecalc) {
        _pendingStreakRecalc = false;
        await _habitProvider?.assignStreaks();
        await _habitProvider?.recalculateLongestStreaks();
        _habitProvider?.statsProvider?.refreshStats(force: true);
      }

      syncState = SyncState.success;
      return true;
    } catch (e) {
      await _reloadAfterMerges();
      lastError = 'Migration failed: $e';
      syncState = SyncState.error;
      debugPrint(lastError);
      return false;
    }
  }

  // --- Legacy discard --------------

  /// Deletes old passphrase-encrypted Drive backup, clears the local
  /// migration flag, and uploads a fresh backup with the new keychain key
  /// Safe to call when the user has forgotten their old passphrase.
  Future<void> discardLegacyBackup() async {
    if (_adapter == null) return;

    syncState = SyncState.syncing;
    lastError = null;

    try {
      // Clear local legacy passphrase so _needsMigration won't re-trigger
      await _secureStorage.delete(key: _kLegacyPassphraseKey);
      _legacyPassphrase = null;
      _needsMigration = false;

      // Delete all existing cloud files (old encrypted backups + metadata)
      await _adapter!.deleteAll();

      // Upload fresh backup with the new keychain key
      final key = await BackupService.getOrCreateKey(_secureStorage);
      await _uploadBackupToCloud(key);
      await _onSyncSuccess();
    } catch (e) {
      debugPrint('Discard legacy backup failed: $e');
      // Clear migration state even if cloud cleanup partially failed
      _needsMigration = false;
      syncState = SyncState.idle;
      notifyListeners();
    }
  }

  // --- Post-login restore choices ----------------------------------------

  /// Called when the user picks "Merge": pulls cloud data and merges it into
  /// the existing local DB using timestamp-based conflict resolution.
  Future<void> confirmMerge() async {
    await _setPendingRestoreDecision(false);
    notifyListeners();
    await performSync(true); // force=true: bypass same-device skip
    _markRestoredIfSynced();
    _startPeriodicSync();
  }

  /// Called when the user picks "Start fresh": wipes the local DB and
  /// restores entirely from the latest cloud backup + all deltas.
  Future<void> confirmReplace() async {
    await _setPendingRestoreDecision(false);
    notifyListeners();

    if (_isSyncBusy) return;
    // taken before the key sync awaits: syncState only turns to syncing after
    // it, and a sync starting in between would run alongside the replace
    final run = _SyncRun();
    _activeRun = run;
    try {
      await _ensureKeySync();
      final key = await _getKey();
      if (key == null) return;

      progressMessage = 'Preparing restore...';
      syncState = SyncState.syncing;
      lastError = null;

      try {
        await _replaceFromCloud(key);
        await _onSyncSuccess();
        // the ones that stayed because the backup has none
        _decisions?.sendAgain();
        markRestored();
        _startPeriodicSync();
      } catch (e) {
        // ask again: the next sync would merge what was to be replaced
        if (_adapter != null) await _setPendingRestoreDecision(true);
        syncState = SyncState.error;
        lastError = 'Restore failed: $e';
        debugPrint(lastError);
        notifyListeners();
      }
    } finally {
      await _reloadAfterMerges();
      if (identical(_activeRun, run)) _endRun();
    }
  }

  /// Called when the user picks "Ignore backup and upload mine": the backup
  /// found on sign-in is never read. Everything in the cloud folder (full
  /// backups, deltas, metadata, key.key) is deleted and this device's data is
  /// uploaded as the new, only backup. Local data is left untouched.
  Future<void> confirmUploadMine() async {
    await _setPendingRestoreDecision(false);
    await _profile?.finishJoining();
    notifyListeners();

    if (_isSyncBusy || _adapter == null) return;

    progressMessage = 'Replacing cloud backup...';
    _syncPillDismissed = false;
    syncState = SyncState.syncing;
    lastError = null;

    var cleared = false;
    try {
      await _adapter!.deleteAll();
      cleared = true;

      // Nothing from the old cloud state applies to the new backup.
      final prefs = await SharedPreferences.getInstance();
      await _forgetReadDeltas(prefs);
      await prefs.remove(_kLastAppliedBackupIdKey);
      _lastSyncTime = null;
      await prefs.remove(_kLastSyncTimeKey);

      // key.key is gone, so this re-uploads the local key (Drive); on iCloud
      // the key already lives in the synced keychain.
      await _ensureKeySync();
      if (_pendingCloudPinEntry) {
        syncState = SyncState.idle;
        progressMessage = null;
        return;
      }
      final key = await _getKey();
      if (key == null) {
        syncState = SyncState.idle;
        progressMessage = null;
        return;
      }

      progressMessage = 'Uploading your data...';
      _syncIsUploading = true;
      notifyListeners();
      await _uploadBackupToCloud(key);
      _syncIsUploading = false;

      _dataExists = true;
      await _onSyncSuccess();
      _startPeriodicSync();
    } catch (e) {
      _syncIsUploading = false;
      // ask again: the next sync would merge what was to be replaced
      if (!cleared && _adapter != null) await _setPendingRestoreDecision(true);
      syncState = SyncState.error;
      lastError = 'Upload failed: $e';
      debugPrint(lastError);
      notifyListeners();
    }
  }

  /// Downloads the latest full backup, clears the local DB, then restores the
  /// backup and applies every delta on top, giving a clean slate identical to the
  /// cloud state.
  ///
  /// Throws before clearing anything when the backup can't be read.
  Future<void> _replaceFromCloud(SecretKey key) async {
    progressMessage = 'Downloading backup...';
    final backup = await _latestBackup();
    final backupData = backup == null ? null : await _readBackup(backup, key);

    progressMessage = 'Clearing local data...';
    await Hive.box<Habit>('habits').clear();
    await Hive.box<Day>('days').clear();

    // Reset applied-deltas cursor so we fetch them all fresh.
    final prefs = await SharedPreferences.getInstance();
    await _forgetReadDeltas(prefs);

    // Let the habit provider reload the (now empty) state.
    await _habitProvider?.init();

    final decisions = _KeptDecisions();
    // Restore the latest full backup.
    if (backupData != null) {
      progressMessage = 'Restoring data...';
      await _mergeBackupData(backupData, replacing: decisions);
    }

    // Apply every delta file on top (all devices, all deltas).
    if (_adapter != null) {
      progressMessage = 'Applying updates...';
      await _downloadAndApplyAllDeltas(key, replacing: decisions);
    }
    _replaceDecisions(decisions);
  }

  /// Downloads and applies every delta file without skipping by device ID or
  /// already-applied set. Used after a full local wipe to reconstruct cloud state.
  Future<void> _downloadAndApplyAllDeltas(
    SecretKey key, {
    _KeptDecisions? replacing,
  }) async {
    if (_adapter == null) return;
    await _mergeDeltas(
      await _adapter!.listFiles(nameContains: 'habitt-delta'),
      key,
      replacing: replacing,
    );
  }

  // --- Sync --------------------------------------------------------------

  /// User-triggered backup entry point ("Back Up Now").
  /// Sets [isBackingUp] so the UI can show a spinner only on the backup button.
  Future<void> backupNow() async {
    _isBackingUp = true;
    notifyListeners();
    try {
      await performSync(true);
    } finally {
      _isBackingUp = false;
      notifyListeners();
    }
  }

  /// Main sync entry point.
  ///
  /// [force] — when true and [mode] is [SyncMode.full], always performs a full
  /// database upload regardless of which device last synced.
  ///
  /// [mode] — [SyncMode.full] (default) checks Drive for changes from other
  /// devices then uploads own delta or full backup as appropriate.
  /// [SyncMode.uploadOnly] skips the remote-check step and only uploads
  /// this device's pending changes as a delta — used by [scheduleAutoSync].
  Future<void> performSync([
    bool force = false,
    SyncMode mode = SyncMode.full,
  ]) async {
    // One sync at a time: taken here, before anything awaits (see
    // _syncInFlight). A request that comes in meanwhile is dropped, the running
    // sync's cursor is its own start time so a later sync still picks up
    // anything changed after that; an upload is scheduled again afterwards.
    if (_isSyncBusy) {
      if (mode == SyncMode.uploadOnly) _uploadRequestedDuringSync = true;
      debugPrint(
        '[SYNC] performSync($mode) skipped: a sync is already running',
      );
      return;
    }
    final run = _SyncRun();
    _activeRun = run;
    _lastSyncActivity = DateTime.now();
    debugStartedSyncRuns++;
    try {
      // never merge another device's days in while the new-day check is saving
      // or filling days, or before it ran (see NewDayGate)
      if (!await NewDayGate.readyForSync()) return;
      final work = runZoned(
        () => _performSync(force, mode),
        zoneValues: {_runZoneKey: run},
      );
      NewDayGate.syncStarted(
        work,
        idleFor: () => DateTime.now().difference(_lastSyncActivity),
        abandon: () => _abandonRun(run),
      );
      await Future.any([work, run.gaveUp]);
      if (mode != SyncMode.uploadOnly &&
          (_engine != null || _adapterRef != null)) {
        _openingSyncDone = true;
      }
    } finally {
      // a failed sync may have merged some deltas before it failed
      await _reloadAfterMerges();
      // an abandoned run already gave the lock up
      if (identical(_activeRun, run)) _endRun();
    }
  }

  void _endRun() {
    _activeRun = null;
    if (_uploadRequestedDuringSync) {
      _uploadRequestedDuringSync = false;
      scheduleAutoSync();
    }
    if (_newsDuringSync) {
      _newsDuringSync = false;
      if (isHabittSyncActive) {
        performSync(false, SyncMode.realtimeDelta).ignore();
      }
    }
  }

  /// Gives up on [run], which has shown no activity for a long while: called by
  /// the new-day check, which waits for a running sync. Without it a sync stuck
  /// on something that never answers held the new day back (and every sync)
  /// until the app was killed. The lock is released and the sync counts as
  /// failed (retried with backoff); should the stuck call ever return, the run
  /// stops at its next checkpoint (see _ensureRunActive).
  void _abandonRun(_SyncRun run) {
    if (!identical(_activeRun, run)) return;
    run.abandon();
    debugPrint('[SYNC] abandoned a sync that made no progress');
    _syncCycleStartedAt = null;
    _consecutiveSyncFailures++;
    isHabittSyncActive ? _retryHabittSync() : _startPeriodicSync();
    _syncState = SyncState.error;
    _lastError = 'Sync stopped: no progress';
    _progressMessage = null;
    _resetSyncProgress();
    notifyListeners();
    _endRun();
  }

  void _resetSyncProgress() {
    _syncProgress = 0.0;
    _syncTotalDeltas = 0;
    _syncCurrentDelta = 0;
    _syncHasBackup = false;
    _syncIsUploading = false;
    _syncIsOptimizing = false;
    _syncOptimizingTotal = 0;
    _syncOptimizingRemaining = 0;
    _syncCompletedWeight = 0.0;
    _syncTotalWeight = 0.0;
  }

  Future<void> _performSync(bool force, SyncMode mode) async {
    if (_syncState == SyncState.syncing) return;

    if (isHabittSyncActive) return _performHabittSync(mode);

    if (_adapter == null) {
      debugPrint("Adapter is null");
      return; // No backup backend active.
    }

    // The first full sync hasn't succeeded yet. An upload alone would send
    // nothing and still set the cursor, and the full sync would never be
    // retried.
    if (_lastSyncTime == null) mode = SyncMode.full;

    // Nothing syncs until the user answers the restore choice dialog.
    if (_pendingRestoreDecision) {
      debugPrint('Sync paused: pending restore decision');
      return;
    }

    if (_needsMigration) {
      lastError = 'Migration required before syncing.';
      syncState = SyncState.error;
      return;
    }

    // Always sync the Drive key first — Drive is authoritative.
    // This ensures every upload (delta or full backup) uses the same key as
    // every other device, regardless of which device created the backup.
    // Must happen before _getKey() so the cached key is the Drive key.
    try {
      await _ensureKeySync();
      _ensureRunActive();
    } catch (e) {
      if (_inAbandonedRun) return;
      lastError = 'Failed to sync encryption key: $e';
      syncState = SyncState.error;
      debugPrint(lastError);
      return;
    }

    // Key is PIN-protected and user hasn't entered PIN yet — pause sync.
    if (_pendingCloudPinEntry) {
      debugPrint('Sync paused: pending cloud PIN entry');
      syncState = SyncState.idle;
      progressMessage = null;
      return;
    }

    final key = await _getKey();
    if (_inAbandonedRun) return;
    if (key == null) {
      debugPrint('Sync paused: encryption key is null');
      syncState = SyncState.idle;
      progressMessage = null;
      return; // PIN locked
    }

    progressMessage = 'Starting sync...';
    _syncPillDismissed = false;
    syncState = SyncState.syncing;
    lastError = null;

    await _computeSyncComposition(force, mode);

    debugPrint("Starting sync with mode $mode (force: $force)");

    try {
      // ── Upload-only path (post-write auto-sync) ──────────────────────────
      if (mode == SyncMode.uploadOnly) {
        _advanceProgress(1); // overhead
        await _uploadDeltaToCloud(key);
        await _onSyncSuccess();
        return;
      }

      // ── Sync-only path (manual "Sync now" — delta cycle, no backup) ─────
      if (mode == SyncMode.syncOnly) {
        _advanceProgress(1); // overhead
        if (_lastSyncTime != null) {
          progressMessage = 'Checking for updates...';
          await _downloadAndApplyPendingDeltas(key);
        }
        progressMessage = 'Uploading changes...';
        await _uploadDeltaToCloud(key);
        await _onSyncSuccess();
        return;
      }

      // ── Full cycle: delta path or full-backup path ───────────────────────
      // Use delta when: not forced AND we have a sync cursor (_lastSyncTime).
      // First sync or forced always goes to the full backup path.
      final bool useDelta = !force && _lastSyncTime != null;

      if (useDelta) {
        _advanceProgress(1); // overhead
        progressMessage = 'Checking for updates...';
        await _checkAndApplyNewerBackup(key);
        await _downloadAndApplyPendingDeltas(key);

        progressMessage = 'Uploading changes...';
        await _uploadDeltaToCloud(key);

        // Compaction: many or old delta files → collapse to a full backup.
        if (await _shouldCompact()) {
          progressMessage = 'Compacting backups...';
          try {
            await _fullSyncPath(key, force: true);
          } on _UnreadableBackup catch (e) {
            // The changes are synced already. Failing here would keep the
            // cursor back and upload them again every cycle.
            debugPrint('[SYNC] compaction put off: $e');
          }
        }
      } else {
        // Full-backup path: merge what the cloud has, re-upload entire DB.
        await _fullSyncPath(key, force: force);
      }

      await _onSyncSuccess();
    } catch (e) {
      if (e is _SyncAbandoned || _inAbandonedRun) {
        debugPrint('[SYNC] abandoned sync stopped: $e');
        return;
      }
      if (e is CloudStallException) {
        // Usually a connection the OS dropped while the app was in the
        // background; nothing the user can act on, so no popup. Retried with
        // backoff like any failure.
        _consecutiveSyncFailures++;
        _startPeriodicSync();
        syncState = SyncState.error;
        lastError = 'Sync stalled: $e';
        debugPrint('[SYNC] $e');
        return;
      }
      if (e is FormatException && e.message == 'legacy_v1') {
        // Cloud backup encrypted with the old passphrase — surface migration UI.
        _needsMigration = true;
        syncState = SyncState.idle;
        lastError = null;
        notifyListeners();
        return;
      }
      if (_activeBackend == BackupBackend.iCloud &&
          ICloudStorageAdapter.isQuotaExceededError(e)) {
        // The file was written to the local ubiquity container successfully —
        // the quota error comes from the background daemon failing to push to
        // Apple's servers. Data is safe locally; warn without setting error state.
        _syncWarning = 'icloud_quota_warning';
        await _onSyncSuccess(clearWarning: false);
        return;
      }
      if (_activeBackend == BackupBackend.iCloud &&
          ICloudStorageAdapter.isUnavailableError(e)) {
        // iCloud not available (not signed in, disabled, or container invalid).
        // Drop back silently — show a one-off toast but don't set error state
        // or prompt about Apple accounts.
        _pendingNotification = 'iCloud unavailable — check Settings';
        await _silentlyDeactivateICloud(); // calls notifyListeners()
        return;
      }
      if (DriveStorageAdapter.isQuotaExceededError(e)) {
        // Drive storage full — upload failed completely (no local fallback).
        _consecutiveSyncFailures++;
        _startPeriodicSync();
        syncState = SyncState.error;
        lastError = 'drive_quota_exceeded';
        _pendingNotification = 'Google Drive storage full';
        debugPrint('[SYNC] Drive quota exceeded: $e');
        notifyListeners();
        return;
      }
      _consecutiveSyncFailures++;
      _startPeriodicSync(); // restart with backed-off interval
      syncState = SyncState.error;
      lastError = 'Sync failed: $e';
      _pendingNotification =
          _activeBackend == BackupBackend.iCloud
              ? 'iCloud unavailable — check Settings'
              : 'Google Drive sync failed';
      debugPrint(lastError);
      notifyListeners();
    }
  }

  /// Merges the latest full backup and every delta in the cloud, uploads the
  /// result as a new full backup, then deletes the deltas it contains.
  ///
  /// Every delta is read again, also this device's own and those applied
  /// before: only one merged here is known to be in the new backup. The path
  /// runs rarely (first sync, "Back up now", compaction) and merging twice
  /// changes nothing.
  ///
  /// Throws when there is a full backup that can't be read
  /// ([_UnreadableBackup]), unless this device has its data.
  ///
  /// Does nothing when the last backup was from this device, there are no
  /// deltas and [force] is false: there is nothing new to pull.
  Future<void> _fullSyncPath(SecretKey key, {bool force = false}) async {
    if (_adapter == null) return;
    progressMessage = 'Fetching cloud metadata...';
    // Only says which device uploaded last. Whether there is a backup is up to
    // the listing below: the metadata file can be missing or unreadable.
    final metadata = await _fetchCloudMetadata(key);
    // Listed before the backup is downloaded: if another device compacts in
    // between, its new backup is the one downloaded and has these deltas.
    final deltas = await _adapter!.listFiles(nameContains: 'habitt-delta');
    _syncTotalDeltas = deltas.length;
    _syncCurrentDelta = deltas.length;
    _syncTotalWeight += deltas.length;
    _advanceProgress(1); // overhead done

    final sameDevice =
        _localMetadata?.deviceId == metadata?.deviceId &&
        metadata != null &&
        _localMetadata != null;

    if (sameDevice && !force && deltas.isEmpty) return;

    final backup = await _latestBackup();
    if (backup != null) {
      progressMessage = 'Downloading backup...';
      try {
        final backupData = await _readBackup(backup, key);
        progressMessage = 'Merging...';
        await _mergeBackupData(backupData);
      } on _UnreadableBackup catch (e) {
        if (!e.downloaded || !await _alreadyHas(backup)) rethrow;
        debugPrint('[SYNC] $e, but its data is here: replacing it');
      }
    }
    _advanceProgress(10); // backup done, or none to download

    if (deltas.isNotEmpty) progressMessage = 'Applying updates...';
    final merged = await _mergeDeltas(deltas, key);

    progressMessage =
        backup != null
            ? 'Uploading merged backup...'
            : 'No cloud data. Uploading local backup...';
    _syncIsUploading = true;
    notifyListeners();
    final uploaded = await _uploadBackupToCloud(key);
    _syncIsUploading = false;
    _advanceProgress(2); // upload done

    if (uploaded) await _deleteMergedDeltas(merged);
  }

  Future<int> _countDeltaFiles() async {
    if (_adapter == null) return 0;
    return (await _adapter!.listFiles(nameContains: 'habitt-delta')).length;
  }

  /// Whether to collapse the deltas into a new full backup: there are
  /// [_kDeltaCompactionThreshold], or one is [_kDeltaCompactionAge] old. The
  /// unread ones don't count: they stay, and would start one every cycle.
  ///
  /// For age it's tried once per 24 h, in case the old delta can't be deleted
  /// or the compaction is put off.
  Future<bool> _shouldCompact() async {
    if (_adapter == null) return false;
    final files = await _adapter!.listFiles(nameContains: 'habitt-delta');
    final prefs = await SharedPreferences.getInstance();
    final unread = _savedIds(prefs, _kUnreadDeltaIdsKey);
    files.removeWhere((f) => unread.contains(f.id));
    if (files.length >= _kDeltaCompactionThreshold) return true;

    final cutoff = DateTime.now().subtract(_kDeltaCompactionAge);
    final hasOld = files.any(
      (f) => (f.createdTime ?? f.modifiedTime)?.isBefore(cutoff) ?? false,
    );
    if (!hasOld || !_isDue(prefs, _kLastAgeCompactionTimeKey)) return false;
    await _markDone(prefs, _kLastAgeCompactionTimeKey);
    return true;
  }

  Future<void> _onSyncSuccess({bool clearWarning = true}) async {
    _ensureRunActive();
    // Guard: adapter was cleared mid-sync (user signed out or disconnected).
    // Do not persist the sync cursor or set success state for an aborted sync.
    if (_adapter == null) {
      _syncState = SyncState.idle;
      _progressMessage = null;
      _resetSyncProgress();
      notifyListeners();
      return;
    }
    _lastSyncTime = _syncCycleStartedAt ?? DateTime.now();
    _syncCycleStartedAt = null;
    if (clearWarning) _syncWarning = null;
    await _persistLastSyncTime();
    if (_consecutiveSyncFailures > 0) {
      // Came back from backoff — reset counter and restart timer at normal rate.
      _consecutiveSyncFailures = 0;
      _startPeriodicSync();
    }
    await _profile?.finishJoining();
    await _reloadAfterMerges();
    await _recalculateAfterMerges();
    syncState = SyncState.success;
    progressMessage = null;
    _resetSyncProgress();
    notifyListeners();
  }

  Future<void> _recalculateAfterMerges() async {
    if (!_pendingStreakRecalc) return;
    _pendingStreakRecalc = false;
    await _habitProvider?.assignStreaks();
    await _habitProvider?.recalculateLongestStreaks();
    _habitProvider?.statsProvider?.refreshStats(force: true);
  }

  Future<void> _persistLastSyncTime() async {
    final prefs = await SharedPreferences.getInstance();
    if (_lastSyncTime != null) {
      await prefs.setInt(
        _kLastSyncTimeKey,
        _lastSyncTime!.millisecondsSinceEpoch,
      );
    }
  }

  // --- Cross-platform key sync -------------------------------------------

  /// Syncs the backup encryption key with the active cloud backend.
  ///
  /// For iCloud: `downloadKeyFile()` returns null — iCloud Keychain already
  /// syncs all key slots automatically; no reconciliation is needed.
  ///
  /// For Drive: always reads `key.key` and reconciles with local state.
  /// Six cases are handled:
  ///
  ///   • Drive missing  → upload local key
  ///   • Drive plain  + no local key   → install key locally
  ///   • Drive pin    + no local key   → [_handlePinWrappedDriveKey]
  ///   • Drive plain  + local + PIN off → no-op (consistent)
  ///   • Drive plain  + local + PIN on  → [_applyDriveDisabledPin]
  ///   • Drive pin    + local + PIN off → [_handlePinWrappedDriveKey]
  ///   • Drive pin    + local + PIN on + stored PIN works → no-op
  ///   • Drive pin    + local + PIN on + stored PIN fails → [_handlePinWrappedDriveKey]
  Future<void> _syncKey() async {
    if (_adapter == null) return;
    try {
      debugPrint('[SYNC] _syncKey: starting key sync...');
      final driveKeyRaw = await _adapter!.downloadKeyFile();

      if (driveKeyRaw == null) {
        // iCloud: null means keychain already synced — done.
        // Drive: no key.key exists yet — upload our local key.
        if (_activeBackend == BackupBackend.googleDrive) {
          debugPrint(
            '[SYNC] _syncKey: no key.key on Drive — uploading local key.',
          );
          await _uploadKeyFile();
        }
        return;
      }

      final content = utf8.decode(driveKeyRaw);
      final hasLocal = await BackupService.hasStoredKey(_secureStorage);
      debugPrint(
        '[SYNC] _syncKey: Drive key.key found (${driveKeyRaw.length} bytes), hasLocal=$hasLocal',
      );

      // Parse JSON envelope; fall back to old plain-base64 for backward compat.
      Map<String, dynamic> envelope;
      try {
        envelope = jsonDecode(content) as Map<String, dynamic>;
      } catch (_) {
        debugPrint('[SYNC] _syncKey: legacy plain-b64 format detected.');
        if (!hasLocal) {
          await BackupService.storeKeyBytes(
            _secureStorage,
            base64Decode(content),
          );
          debugPrint('Key synced (legacy plain-b64) → local keychain');
        }
        return;
      }

      final type = envelope['type'] as String?;
      debugPrint(
        '[SYNC] _syncKey: envelope parsed — type="$type", isPinEnabled=$_isPinEnabled, hasLocal=$hasLocal',
      );

      if (!hasLocal) {
        debugPrint('[SYNC] _syncKey: new device path.');
        // New device — install whatever Drive has.
        if (type == 'plain') {
          await BackupService.storeKeyBytes(
            _secureStorage,
            base64Decode(envelope['key'] as String),
          );
          debugPrint('Key installed (plain) → local keychain');
        } else {
          await _handlePinWrappedDriveKey(envelope);
        }
        return;
      }

      debugPrint('[SYNC] _syncKey: existing device path.');
      if (type == 'plain') {
        if (_isPinEnabled) {
          // Another device disabled PIN — sync state locally.
          await _applyDriveDisabledPin(envelope);
        } else {
          // Drive is authoritative — always install its plain key locally.
          final driveKeyBytes = base64Decode(envelope['key'] as String);
          final df =
              driveKeyBytes
                  .take(4)
                  .map((b) => b.toRadixString(16).padLeft(2, '0'))
                  .join();
          debugPrint(
            '[SYNC] _syncKey: plain — installing Drive key ($df) into local storage.',
          );
          await BackupService.storeKeyBytes(_secureStorage, driveKeyBytes);
          _cachedKey =
              null; // force _getKey() to re-derive from updated storage
        }
      } else {
        // Drive is PIN-wrapped.
        if (!_isPinEnabled) {
          // Another device enabled PIN — prompt user.
          await _handlePinWrappedDriveKey(envelope);
        } else {
          // PIN enabled on both — verify stored PIN still works.
          final storedPin = await BackupService.readStoredPin(_secureStorage);
          if (storedPin != null) {
            final key = await _unwrapKeyFromEnvelope(envelope, storedPin);
            if (key == null) {
              // PIN changed on another device — prompt re-entry.
              await _handlePinWrappedDriveKey(envelope);
            } else {
              // PIN valid. Drive key is authoritative — install it into both
              // storage slots and cache it so _getKey() returns the right key
              // for the rest of this sync cycle and all future launches.
              //
              // Slot B (raw bytes via storeKeyBytes) — used by getOrCreateKey.
              // Slot C (PIN-wrapped blob via storePinData) — used by unwrapKeyWithPin,
              //   which is what _getKey() actually reads in PIN mode.
              // Both must be updated; comparing only slot B was the old bug.
              final driveKeyBytes = await key.extractBytes();
              final df =
                  driveKeyBytes
                      .take(4)
                      .map((b) => b.toRadixString(16).padLeft(2, '0'))
                      .join();
              debugPrint(
                '[SYNC] _syncKey: PIN valid — installing Drive key ($df) into local storage.',
              );
              await BackupService.storeKeyBytes(_secureStorage, driveKeyBytes);
              final wrapped = await BackupService.wrapKeyWithPin(
                SecretKey(driveKeyBytes),
                storedPin,
              );
              await BackupService.storePinData(_secureStorage, wrapped);
              _cachedKey = SecretKey(driveKeyBytes);
              debugPrint(
                '[SYNC] _syncKey: Drive key installed (both slots updated, cache set).',
              );
            }
          } else {
            await _handlePinWrappedDriveKey(envelope);
          }
        }
      }
    } catch (e) {
      debugPrint('Key sync skipped: $e');
    }
  }

  /// Another device disabled PIN. Downloads the plain key bytes from the Drive
  /// envelope and clears local PIN state so both devices are consistent.
  Future<void> _applyDriveDisabledPin(Map<String, dynamic> envelope) async {
    try {
      final keyBytes = base64Decode(envelope['key'] as String);
      await BackupService.storeKeyBytes(_secureStorage, keyBytes);
      await BackupService.clearPinData(_secureStorage);
      await BackupService.clearStoredPin(_secureStorage);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kPinEnabledKey, false);
      _isPinEnabled = false;
      _cachedKey = null;
      notifyListeners();
      debugPrint('PIN disabled from Drive — local state updated');
    } catch (e) {
      debugPrint('_applyDriveDisabledPin failed: $e');
    }
  }

  /// Drive has a PIN-wrapped key. Tries to unwrap with any locally-stored PIN.
  /// On success, installs the key and enables local PIN state.
  /// On failure (no stored PIN, or wrong PIN), surfaces a user prompt via
  /// [_pendingCloudPinEntry] and [_pendingNotification].
  Future<void> _handlePinWrappedDriveKey(Map<String, dynamic> envelope) async {
    final storedPin = await BackupService.readStoredPin(_secureStorage);
    if (storedPin != null) {
      final key = await _unwrapKeyFromEnvelope(envelope, storedPin);
      if (key != null) {
        final keyBytes = await key.extractBytes();
        await BackupService.storeKeyBytes(_secureStorage, keyBytes);
        await BackupService.storePinData(_secureStorage, {
          'salt': envelope['salt'] as String,
          'nonce': envelope['nonce'] as String,
          'ciphertext': envelope['ciphertext'] as String,
          'tag': envelope['tag'] as String,
        });
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_kPinEnabledKey, true);
        _isPinEnabled = true;
        notifyListeners();
        debugPrint('Key synced (PIN-wrapped) → local keychain');
        return;
      }
    }
    // No stored PIN or wrong PIN — prompt the user.
    _cloudPinWrapped = envelope;
    _pendingCloudPinEntry = true;
    _pendingNotification = 'Backup sync paused — enter PIN';
    notifyListeners();
    debugPrint('Cloud key is PIN-wrapped — awaiting user PIN entry');
  }

  /// Decrypts a PIN-wrapped key envelope directly (without reading local storage).
  Future<SecretKey?> _unwrapKeyFromEnvelope(
    Map<String, dynamic> envelope,
    String pin,
  ) async {
    try {
      final salt = base64Decode(envelope['salt'] as String);
      final nonce = base64Decode(envelope['nonce'] as String);
      final cipher = base64Decode(envelope['ciphertext'] as String);
      final tag = base64Decode(envelope['tag'] as String);

      final aes = AesGcm.with256bits();
      final pbkdf2 = Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: 200000,
        bits: 256,
      );
      final pinKey = await pbkdf2.deriveKey(
        secretKey: SecretKey(utf8.encode(pin)),
        nonce: salt,
      );
      final decrypted = await aes.decrypt(
        SecretBox(cipher, nonce: nonce, mac: Mac(tag)),
        secretKey: pinKey,
      );
      return SecretKey(decrypted);
    } on SecretBoxAuthenticationError {
      return null;
    } catch (e) {
      debugPrint('Envelope unwrap error: $e');
      return null;
    }
  }

  /// Builds the `key.key` file content and uploads it via the active adapter.
  /// iCloud adapters are a no-op — keychain sync handles key distribution.
  Future<void> _uploadKeyFile() async {
    if (_adapter == null) return;
    try {
      final Uint8List content;
      if (_isPinEnabled) {
        final key = await BackupService.getOrCreateKey(_secureStorage);
        final pin = await BackupService.readStoredPin(_secureStorage);
        if (pin == null) return; // Keychain failure — skip, next sync resolves.
        final wrapped = await BackupService.wrapKeyWithPin(key, pin);
        content = Uint8List.fromList(
          utf8.encode(jsonEncode({'type': 'pin', ...wrapped})),
        );
      } else {
        final key = await BackupService.getOrCreateKey(_secureStorage);
        final keyBytes = await key.extractBytes();
        content = Uint8List.fromList(
          utf8.encode(
            jsonEncode({'type': 'plain', 'key': base64Encode(keyBytes)}),
          ),
        );
      }
      await _adapter!.uploadKeyFile(content);
      debugPrint('key.key uploaded (PIN: $_isPinEnabled)');
    } catch (e) {
      debugPrint('_uploadKeyFile failed: $e');
    }
  }

  /// Called when the user enters their PIN to unlock a PIN-protected cloud backup.
  ///
  /// Decrypts the cached [_cloudPinWrapped] envelope, stores the key and PIN
  /// data locally, enables PIN state, then resumes sync.
  /// Returns false if the PIN is wrong.
  Future<bool> submitCloudPin(String pin) async {
    final envelope = _cloudPinWrapped;
    if (envelope == null) return false;

    final key = await _unwrapKeyFromEnvelope(envelope, pin);
    if (key == null) return false;

    final keyBytes = await key.extractBytes();
    await BackupService.storeKeyBytes(_secureStorage, keyBytes);
    await BackupService.storePinData(_secureStorage, {
      'salt': envelope['salt'] as String,
      'nonce': envelope['nonce'] as String,
      'ciphertext': envelope['ciphertext'] as String,
      'tag': envelope['tag'] as String,
    });
    await BackupService.storePin(_secureStorage, pin);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPinEnabledKey, true);
    _isPinEnabled = true;
    _cachedKey = key;
    _pendingCloudPinEntry = false;
    _cloudPinWrapped = null;
    notifyListeners();

    performSync(true);
    return true;
  }

  /// Syncs the key with the active cloud backend before any decrypt operation.
  Future<void> _ensureKeySync() async {
    try {
      await _syncKey();
    } catch (e) {
      debugPrint('_ensureKeySync error: $e');
    }
  }

  // --- Cloud helpers -------------------------------------------------------

  /// The most recently modified full backup, or null when there is none.
  Future<CloudFileInfo?> _latestBackup() async {
    if (_adapter == null) return null;
    final files = await _adapter!.listFiles(nameContains: 'habitt-backup');
    if (files.isEmpty) return null;
    files.sort((a, b) {
      final ta = b.modifiedTime ?? b.createdTime ?? DateTime(0);
      final tb = a.modifiedTime ?? a.createdTime ?? DateTime(0);
      return ta.compareTo(tb);
    });
    return files.first;
  }

  /// The iCloud adapter returns null when a download fails, which must not look
  /// like there is no backup.
  Future<Uint8List> _downloadBackupBytes(CloudFileInfo backup) async =>
      await _adapter?.downloadById(backup.id) ??
      (throw _UnreadableBackup(backup.name, downloaded: false));

  /// Throws [_UnreadableBackup] when it can't be downloaded or decrypted, and
  /// the 'legacy_v1' [FormatException] when it needs migrating.
  Future<BackupData> _readBackup(CloudFileInfo backup, SecretKey key) async {
    final bytes = await _downloadBackupBytes(backup);
    if (_isLegacyV1(bytes)) throw const FormatException('legacy_v1');
    return await _tryDecryptWithFallback(bytes, key) ??
        (throw _UnreadableBackup(backup.name, downloaded: true));
  }

  /// Whether this device uploaded or merged [backup] and still syncs with the
  /// cloud it's in, so a new full backup from here loses nothing.
  Future<bool> _alreadyHas(CloudFileInfo backup) async {
    if (_lastSyncTime == null) return false;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kLastAppliedBackupIdKey) == backup.id;
  }

  /// [_checkDataExists] for startup: a failed check counts as no data, so the
  /// rest of startup (the periodic sync, which retries) still runs.
  Future<bool> _checkDataExistsAtStartup() async {
    try {
      return await _checkDataExists();
    } catch (e) {
      debugPrint('[SYNC] startup data check failed: $e');
      return false;
    }
  }

  Future<bool> _checkDataExists() async {
    if (_adapter == null) return false;
    final backups = await _adapter!.listFiles(nameContains: 'habitt-backup');
    return backups.isNotEmpty;
  }

  /// Latest modified time across the cloud's full backups and deltas, i.e.
  /// how recent the data a replace would restore is. Null when unknown.
  Future<DateTime?> _latestCloudChangeTime() async {
    if (_adapter == null) return null;
    try {
      final files = [
        ...await _adapter!.listFiles(nameContains: 'habitt-backup'),
        ...await _adapter!.listFiles(nameContains: 'habitt-delta'),
      ];
      DateTime? latest;
      for (final f in files) {
        final t = f.modifiedTime ?? f.createdTime;
        if (t != null && (latest == null || t.isAfter(latest))) latest = t;
      }
      return latest?.toLocal();
    } catch (e) {
      debugPrint('Failed to read latest cloud change time: $e');
      return null;
    }
  }

  Future<BackupMetadata?> _fetchCloudMetadata(SecretKey key) async {
    if (_adapter == null) return null;
    final metadataBytes = await _adapter!.download('metadata.meta');
    if (metadataBytes == null) return null;
    try {
      return await BackupService.importMetadata(
        encryptedBytes: metadataBytes,
        secretKey: key,
      );
    } on FormatException catch (e) {
      if (e.message == 'legacy_v1') rethrow;
      return null; // damaged; the next upload replaces it
    }
  }

  /// The start of a cloud file's name, "DD-MM-YY-HHMM", [shortId] of the
  /// device when given, and a random part. The random part keeps apart files
  /// made within the same minute: on iCloud the name is the file's id, and an
  /// upload replaces the file that has it. It's shorter than a short id, so it
  /// can't be taken for one.
  String _cloudNamePrefix([String? shortId]) {
    String two(int n) => n.toString().padLeft(2, '0');
    final now = DateTime.now();
    final random = Random.secure().nextInt(1 << 24).toRadixString(16);
    return [
      two(now.day),
      two(now.month),
      two(now.year % 100),
      '${two(now.hour)}${two(now.minute)}',
      if (shortId != null) shortId,
      random.padLeft(6, '0'),
    ].join('-');
  }

  /// False when there was nothing to upload to or the export failed; a failed
  /// upload throws.
  Future<bool> _uploadBackupToCloud(SecretKey key) async {
    if (_adapter == null) return false;

    final encryptedDatabase = await BackupService.exportDataForGoogleDrive(
      secretKey: key,
      habitProvider: _habitProvider!,
      devices: _sharesDevices ? await _syncDevices?.listForUpload() : null,
      profile: _profile?.forUpload,
      decisions: decisionsForUpload,
    );
    if (encryptedDatabase == null) {
      _lastError = 'Failed to export database.';
      notifyListeners();
      return false;
    }

    final metadata = await BackupService.buildMetadata();
    final encryptedMetadata = await BackupService.exportEncryptedMetadata(
      secretKey: key,
      metadata: metadata,
    );

    final backupFileName = '${_cloudNamePrefix()}-habitt-backup.habitt';

    await _adapter!.upload(backupFileName, encryptedDatabase);
    debugPrint('Uploaded backup: $backupFileName');

    await _rotateOldBackups(uploadedName: backupFileName);
    await _replaceMetadataFile(encryptedMetadata);

    _localMetadata = metadata;
    notifyListeners();
    return true;
  }

  /// Keeps the newest 3 full backups. [uploadedName] is the backup this device
  /// just uploaded: it is recorded as applied, so the next sync's newer-backup
  /// check never downloads this device's own data back (the sync cursor is
  /// the sync's start, so the upload is newer than it).
  Future<void> _rotateOldBackups({String? uploadedName}) async {
    if (_adapter == null) return;
    final files = await _adapter!.listFiles(nameContains: 'habitt-backup');
    // Newest first — sort descending by createdTime/modifiedTime.
    files.sort((a, b) {
      final ta = b.createdTime ?? b.modifiedTime ?? DateTime(0);
      final tb = a.createdTime ?? a.modifiedTime ?? DateTime(0);
      return ta.compareTo(tb);
    });
    if (uploadedName != null) {
      for (final f in files) {
        if (f.name != uploadedName) continue;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kLastAppliedBackupIdKey, f.id);
        break;
      }
    }
    if (files.length <= 3) return;
    for (final f in files.skip(3)) {
      await _adapter!.delete(f.id);
      debugPrint('Deleted old backup: ${f.id}');
    }
  }

  /// Checks whether the latest full backup on Drive is newer than last sync on device
  /// if so download and merge it.
  ///
  /// This handles the compaction case: when another device accumulates
  /// [_kDeltaCompactionThreshold] deltas it creates a new full backup and
  /// wipes all delta files.  A device in delta mode would otherwise find no
  /// deltas to apply and silently miss every change captured in that backup.
  static const String _kLastAppliedBackupIdKey =
      'backup_last_applied_backup_id';

  Future<void> _checkAndApplyNewerBackup(SecretKey key) async {
    if (_adapter == null) return;
    debugPrint(
      '[SYNC] _checkAndApplyNewerBackup: checking for newer full backup...',
    );

    final latest = await _latestBackup();
    if (latest == null) {
      debugPrint('[SYNC] _checkAndApplyNewerBackup: no backup files found.');
      return;
    }
    final fileId = latest.id;
    final modifiedTime = latest.modifiedTime ?? latest.createdTime;
    if (modifiedTime == null) {
      debugPrint(
        '[SYNC] _checkAndApplyNewerBackup: backup file missing modifiedTime.',
      );
      return;
    }

    debugPrint(
      '[SYNC] _checkAndApplyNewerBackup: found backup $fileId modified=$modifiedTime lastSyncTime=$_lastSyncTime',
    );

    // Skip if we already applied this exact backup file.
    final prefs = await SharedPreferences.getInstance();
    final lastAppliedId = prefs.getString(_kLastAppliedBackupIdKey);
    if (lastAppliedId == fileId) {
      debugPrint(
        '[SYNC] _checkAndApplyNewerBackup: SKIP — already applied this backup (id=$fileId).',
      );
      return;
    }

    // Skip if the backup predates our last successful sync (nothing new).
    final cursor = _remoteListingCursor;
    if (cursor != null && !modifiedTime.isAfter(cursor)) {
      debugPrint(
        '[SYNC] _checkAndApplyNewerBackup: SKIP — backup ($modifiedTime) is not newer than lastSyncTime ($_lastSyncTime, less clock slack).',
      );
      return;
    }

    debugPrint(
      '[SYNC] _checkAndApplyNewerBackup: backup is newer than last sync — downloading and merging.',
    );

    try {
      await _mergeBackupData(await _readBackup(latest, key));
      await prefs.setString(_kLastAppliedBackupIdKey, fileId);
      debugPrint(
        '[SYNC] _checkAndApplyNewerBackup: applied newer full backup $fileId',
      );
    } on _UnreadableBackup catch (e) {
      // Without a cursor (iCloud) the next sync tries again. With one, this
      // sync has to fail, or the cursor would move past the backup.
      if (!e.downloaded && cursor != null) rethrow;
      debugPrint('[SYNC] _checkAndApplyNewerBackup: skipped: $e');
    }
    _advanceProgress(10); // backup phase done (downloaded or not)
  }

  /// Download and apply every delta that was not uploaded by this device and
  /// has not already been applied to local storage.
  ///
  /// Deltas whose download failed before are tried again, however old they are.
  Future<void> _downloadAndApplyPendingDeltas(SecretKey key) async {
    if (_adapter == null) {
      debugPrint("Adapter is null");
      return;
    }

    debugPrint("Adapter isnt null");

    final prefs = await SharedPreferences.getInstance();
    final applied = _savedIds(prefs, _kAppliedDeltaIdsKey);
    final retry = _savedIds(prefs, _kUnreadDeltaIdsKey).difference(applied);

    // Pass modifiedTime hint so Drive can filter server-side; iCloud filters
    // client-side. A delta to retry may be older than the cursor.
    final cursor = _remoteListingCursor;
    var allFiles = await _adapter!.listFiles(
      nameContains: 'habitt-delta',
      modifiedAfter: retry.isEmpty ? cursor : null,
    );
    if (retry.isNotEmpty && allFiles.isNotEmpty) {
      // the ones that are gone (expired, or compacted by another device)
      final listed = {for (final f in allFiles) f.id};
      retry.retainAll(listed);
      await _saveIds(
        prefs,
        _kUnreadDeltaIdsKey,
        _savedIds(prefs, _kUnreadDeltaIdsKey).intersection(listed),
      );
      if (cursor != null) {
        allFiles =
            allFiles.where((f) {
              final modified = f.modifiedTime ?? f.createdTime;
              return retry.contains(f.id) ||
                  modified == null ||
                  modified.isAfter(cursor);
            }).toList();
      }
    }
    debugPrint(
      '[SYNC] _downloadAndApplyPendingDeltas: ${allFiles.length} delta file(s) found.',
    );
    if (allFiles.isEmpty) return;

    // Early-return if the file ID set hasn't changed since last pass.
    final currentIds = allFiles.map((f) => f.id).toSet();
    final cachedIdsRaw = prefs.getString(_kLastKnownDeltaIdsKey);
    if (cachedIdsRaw != null && retry.isEmpty) {
      final cachedIds = Set<String>.from(
        jsonDecode(cachedIdsRaw) as List<dynamic>,
      );
      if (cachedIds.length == currentIds.length &&
          cachedIds.containsAll(currentIds)) {
        debugPrint(
          '[SYNC] _downloadAndApplyPendingDeltas: delta file list unchanged — skipping.',
        );
        return;
      }
    }

    final deviceId = _localMetadata?.deviceId ?? '';
    final shortMyId =
        deviceId.length >= 8 ? deviceId.substring(0, 8) : deviceId;
    debugPrint(
      '[SYNC] _downloadAndApplyPendingDeltas: this device shortId="$shortMyId"',
    );

    final pending =
        allFiles.where((f) {
          if (applied.contains(f.id)) {
            debugPrint(
              '[SYNC]   skip delta (already applied): ${f.name} id=${f.id}',
            );
            return false;
          }
          if (shortMyId.isNotEmpty &&
              f.name.contains(shortMyId) &&
              !retry.contains(f.id)) {
            debugPrint('[SYNC]   skip delta (own device): ${f.name}');
            return false;
          }
          debugPrint('[SYNC]   pending delta: ${f.name} id=${f.id}');
          return true;
        }).toList();

    if (pending.isEmpty) {
      debugPrint(
        '[SYNC] _downloadAndApplyPendingDeltas: no pending deltas to apply.',
      );
      return;
    }
    debugPrint(
      '[SYNC] _downloadAndApplyPendingDeltas: applying ${pending.length} delta(s).',
    );

    await _mergeDeltas(pending, key);
    await prefs.setString(
      _kLastKnownDeltaIdsKey,
      jsonEncode(currentIds.toList()),
    );
  }

  Set<String> _savedIds(SharedPreferences prefs, String key) {
    final raw = prefs.getString(key);
    return raw == null
        ? {}
        : Set<String>.from(jsonDecode(raw) as List<dynamic>);
  }

  Future<void> _saveIds(SharedPreferences prefs, String key, Set<String> ids) =>
      ids.isEmpty
          ? prefs.remove(key)
          : prefs.setString(key, jsonEncode(ids.toList()));

  /// For when the local data is replaced, or the cloud is another one.
  Future<void> _forgetReadDeltas(SharedPreferences prefs) async {
    await prefs.remove(_kAppliedDeltaIdsKey);
    await prefs.remove(_kUnreadDeltaIdsKey);
  }

  /// Downloads and merges [files], oldest first so later changes win the
  /// timestamp merge, and returns the ones whose changes are here now. One
  /// that can't be downloaded or decrypted is skipped and remembered (see
  /// [_kUnreadDeltaIdsKey]).
  Future<List<CloudFileInfo>> _mergeDeltas(
    List<CloudFileInfo> files,
    SecretKey key, {
    _KeptDecisions? replacing,
  }) async {
    if (files.isEmpty) return const [];
    final prefs = await SharedPreferences.getInstance();
    final applied = _savedIds(prefs, _kAppliedDeltaIdsKey);
    final unread = _savedIds(prefs, _kUnreadDeltaIdsKey);
    final merged = <CloudFileInfo>[];

    final oldestFirst = [...files]..sort((a, b) {
      final ta = a.createdTime ?? a.modifiedTime ?? DateTime(0);
      final tb = b.createdTime ?? b.modifiedTime ?? DateTime(0);
      return ta.compareTo(tb);
    });
    for (final f in oldestFirst) {
      try {
        debugPrint('[SYNC] Downloading delta: ${f.name} (${f.id})');
        final bytes = await _adapter!.downloadById(f.id);
        if (bytes == null) {
          debugPrint('[SYNC] ERROR: could not download delta ${f.id}');
          unread.add(f.id);
        } else {
          final backupData = await _tryDecryptWithFallback(bytes, key);
          if (backupData != null) {
            debugPrint(
              '[SYNC] Decrypted delta ${f.name}: ${backupData.habits.length} habit(s), ${backupData.days.length} day(s)',
            );
            await _mergeBackupData(backupData, replacing: replacing);
            unread.remove(f.id);
            merged.add(f);
            debugPrint('[SYNC] Applied delta ${f.id} (${f.name})');
          } else {
            // Permanently corrupt / wrong key: never retried.
            unread.add(f.id);
            debugPrint(
              '[SYNC] WARN: delta ${f.name} could not be decrypted — permanently skipping.',
            );
          }
          applied.add(f.id);
        }
      } on _SyncAbandoned {
        rethrow;
      } catch (e) {
        // Network/IO error — do NOT mark applied so we retry next cycle.
        unread.add(f.id);
        debugPrint('[SYNC] ERROR applying delta ${f.id} (${f.name}): $e');
      }
      if (_syncCurrentDelta > 0) _syncCurrentDelta--;
      _advanceProgress(1);
    }

    await _saveIds(prefs, _kAppliedDeltaIdsKey, applied);
    await _saveIds(prefs, _kUnreadDeltaIdsKey, unread);
    return merged;
  }

  /// Upload only the habits and days that changed since [_lastSyncTime].
  ///
  /// Does nothing if there are no changes (delta export returns null) or if
  /// [_lastSyncTime] is null (caller should fall back to a full sync instead).
  Future<void> _uploadDeltaToCloud(SecretKey key) async {
    if (_lastSyncTime == null || _habitProvider == null || _adapter == null) {
      _advanceProgress(2);
      return;
    }

    final devices = _sharesDevices ? await _syncDevices?.listForUpload() : null;
    final bytes = await BackupService.exportDeltaForGoogleDrive(
      secretKey: key,
      habitProvider: _habitProvider!,
      fromTime: _lastSyncTime!,
      devices: devices,
      devicesChanged:
          devices != null && _syncDevices!.changedSince(_lastSyncTime!),
      profile: _changedProfile(_lastSyncTime!),
      decisions: _decisions?.changedSince(_lastSyncTime!),
    );
    if (bytes == null) {
      debugPrint(
        '[SYNC] _uploadDeltaToCloud: no changes since $_lastSyncTime — skipping.',
      );
      _advanceProgress(2);
      return;
    }

    _syncIsUploading = true;
    notifyListeners();
    debugPrint(
      '[SYNC] _uploadDeltaToCloud: exporting delta with fromTime=$_lastSyncTime',
    );

    final deviceId = _localMetadata?.deviceId ?? 'unknown';
    final shortId = deviceId.length >= 8 ? deviceId.substring(0, 8) : deviceId;
    final fileName = '${_cloudNamePrefix(shortId)}-habitt-delta.habittd';

    await _adapter!.upload(fileName, bytes);
    debugPrint('Uploaded delta: $fileName');

    _syncIsUploading = false;
    _advanceProgress(2); // upload done

    await _rotateDeltaFiles();
  }

  /// Deletes deltas this device can't read once they are
  /// [_kUnreadDeltaExpiry] old. Any other delta only goes when a full backup
  /// has its changes ([_deleteMergedDeltas]). At most once per 24 h.
  Future<void> _rotateDeltaFiles() async {
    if (_adapter == null) return;
    final prefs = await SharedPreferences.getInstance();
    final unread = _savedIds(prefs, _kUnreadDeltaIdsKey);
    if (unread.isEmpty || !_isDue(prefs, _kLastRotationTimeKey)) return;

    final old = await _adapter!.listFiles(
      nameContains: 'habitt-delta',
      createdBefore: DateTime.now().toUtc().subtract(_kUnreadDeltaExpiry),
    );
    for (final f in old) {
      if (!unread.contains(f.id)) continue;
      await _adapter!.delete(f.id);
      debugPrint('Deleted expired unreadable delta: ${f.id}');
    }
    await _markDone(prefs, _kLastRotationTimeKey);
  }

  /// Whether the last [_markDone] of [key] is at least 24 h ago.
  bool _isDue(SharedPreferences prefs, String key) {
    final last = prefs.getInt(key);
    return last == null ||
        DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(last)) >=
            const Duration(hours: 24);
  }

  Future<void> _markDone(SharedPreferences prefs, String key) =>
      prefs.setInt(key, DateTime.now().millisecondsSinceEpoch);

  /// Deletes the deltas in [merged], which the full backup just uploaded
  /// contains. Everything else stays: what couldn't be read, and what another
  /// device uploaded meanwhile. On iCloud that can be under the same name (older app
  /// versions name files down to the minute), so the modified time has to
  /// match too.
  Future<void> _deleteMergedDeltas(List<CloudFileInfo> merged) async {
    if (_adapter == null) return;
    final listed = await _adapter!.listFiles(nameContains: 'habitt-delta');
    final mergedTimes = {for (final f in merged) f.id: f.modifiedTime};
    final files =
        listed
            .where(
              (f) =>
                  mergedTimes.containsKey(f.id) &&
                  mergedTimes[f.id] == f.modifiedTime,
            )
            .toList();
    if (files.isNotEmpty) {
      _syncIsOptimizing = true;
      _syncOptimizingTotal = files.length;
      _syncOptimizingRemaining = files.length;
      _syncTotalWeight = files.length.toDouble();
      _syncCompletedWeight = 0.0;
      _syncProgress = 0.0;
      notifyListeners();
    }
    var deleted = 0;
    for (final f in files) {
      await _adapter!.delete(f.id);
      debugPrint('Cleared delta after full sync: ${f.id}');
      deleted++;
      // from this call's own count, so it can't run below zero
      _syncOptimizingRemaining = (files.length - deleted).clamp(
        0,
        files.length,
      );
      _advanceProgress(1);
    }
    if (files.isNotEmpty) {
      _syncIsOptimizing = false;
      notifyListeners();
    }
    _ensureRunActive();
    // only the files that stay still matter
    final stay = {for (final f in listed) f.id}
      ..removeAll([for (final f in files) f.id]);
    final prefs = await SharedPreferences.getInstance();
    await _saveIds(
      prefs,
      _kAppliedDeltaIdsKey,
      _savedIds(prefs, _kAppliedDeltaIdsKey)
          .intersection(stay)
          // same name, new content
          .difference(mergedTimes.keys.toSet()),
    );
    await _saveIds(
      prefs,
      _kUnreadDeltaIdsKey,
      _savedIds(prefs, _kUnreadDeltaIdsKey).intersection(stay),
    );
    await prefs.remove(_kLastKnownDeltaIdsKey);
  }

  Future<void> _replaceMetadataFile(Uint8List? encryptedMetadata) async {
    if (encryptedMetadata == null || _adapter == null) return;
    // Remove stale copies before uploading (Drive allows multiple same-name files).
    final existing = await _adapter!.listFiles(nameContains: 'metadata.meta');
    for (final f in existing) {
      await _adapter!.delete(f.id);
    }
    await _adapter!.upload('metadata.meta', encryptedMetadata);
    debugPrint('Uploaded metadata.meta');
  }

  // --- Merge -------------------------------------------------------------

  /// The name and photo for a delta: only when they changed.
  UserProfile? _changedProfile(DateTime since) =>
      _profile?.changedSince(since) == true ? _profile!.forUpload : null;

  /// Everything decided here, for a full backup or a file. Null for nothing.
  UserDecisions? get decisionsForUpload => _decisions?.forUpload;

  /// From a local file. It never undoes a newer decision.
  void importDecisions(UserDecisions? incoming) {
    _mergeDecisions(incoming, full: true);
    _decisions?.sendAgain();
  }

  void _mergeDecisions(UserDecisions? incoming, {required bool full}) {
    if (_decisions?.merge(incoming, full: full) == true) {
      _habitProvider?.refreshNudges();
    }
  }

  Future<void> _tidyDecisions(HabitProvider provider) async {
    final store = _decisions;
    if (store == null) return;
    await provider.firstLoadDone;
    store.tidy({for (final h in Hive.box<Habit>('habits').values) h.id});
  }

  /// The end of a restore that keeps the other side's data.
  void _replaceDecisions(_KeptDecisions kept) {
    final store = _decisions;
    if (store == null) return;
    // without the backup itself nothing here is given up
    if (!kept.hasBackup) return _mergeDecisions(kept.read, full: false);
    final changed = store.replace(
      kept.read,
      habitIds: {for (final h in Hive.box<Habit>('habits').values) h.id},
    );
    if (changed) _habitProvider?.refreshNudges();
  }

  /// [withProfile] is false for an older backup the user picked: that brings
  /// back habits, not an old name or photo. With [replacing] its decisions are
  /// only collected, for [_replaceDecisions].
  Future<void> _mergeBackupData(
    BackupData backupData, {
    bool withProfile = true,
    _KeptDecisions? replacing,
  }) async {
    _ensureRunActive();
    if (withProfile) {
      await _profile?.mergeIncoming(
        backupData.profile,
        full: !backupData.isDelta,
      );
    }
    final habitsBox = Hive.box<Habit>('habits');
    final daysBox = Hive.box<Day>('days');

    debugPrint(
      '[SYNC] _mergeBackupData: merging ${backupData.habits.length} habit(s), ${backupData.days.length} day(s)',
    );

    // legacy minutes to seconds happens in BackupData.fromMap

    // what each habit's reminders depend on before the merge, so the ones the
    // merge changes (a completion, or a new/edited/paused/deleted habit from
    // the other device) get resynced below
    final reminderStateBefore = _habitProvider?.reminderStateSnapshot();

    if (backupData.isDelta && backupData.wasUpconvertedFromLegacy) {
      _outdatedPeerVersionDetected = true;
    }

    if (_sharesDevices) {
      await _syncDevices?.mergeIncoming(
        backupData.devices,
        backupData.metadata,
      );
    }

    // ── Habits (master records) ──────────────────────────────────────────────
    final addedHabitIds = <int>{};
    for (final incoming in backupData.habits) {
      Habit? existing;
      for (final h in habitsBox.values) {
        if (h.id == incoming.id) {
          existing = h;
          break;
        }
      }

      if (existing != null) {
        final beforeCompleted = existing.completed;
        final beforeAmountC = existing.amountCompleted;
        final beforeDurationC = existing.durationCompleted;
        // Definition-only merge: day-state (completed/skipped/amountCompleted/
        // durationCompleted) belongs to a calendar day and flows ONLY through
        // the dated Day snapshots below. Never let an incoming dateless
        // completion leak onto the live habit (it would land on the receiver's
        // "today"). The live habit's today state is rebuilt from today's
        // snapshot by rehydrateTodayFromSnapshot after the day loop.
        final merged = existing.merge(incoming, preserveLocalDayState: true);
        existing.applyMerge(merged);
        await existing.save();
        // Log only when completion-related fields changed.
        if (existing.completed != beforeCompleted ||
            existing.amountCompleted != beforeAmountC ||
            existing.durationCompleted != beforeDurationC) {
          debugPrint(
            '[SYNC]   habit id=${incoming.id} "${incoming.name}": '
            'completed $beforeCompleted→${existing.completed} '
            'amountC $beforeAmountC→${existing.amountCompleted} '
            'durationC $beforeDurationC→${existing.durationCompleted} '
            '(local completedTs=${existing.timestamps["completed"]}, incoming completedTs=${incoming.timestamps["completed"]})',
          );
        }
      } else {
        addedHabitIds.add(incoming.id);
        await habitsBox.add(incoming);
      }
    }

    // ── Days (snapshots) ─────────────────────────────────────────────────────
    // Every incoming day is merged habit by habit, whatever the two days' own
    // timestamps say (see mergeDaySnapshot). So any later delivery of a day,
    // a delta or the full backup every launch merges, repairs a day the
    // devices disagree on.
    var unchangedDays = 0;
    for (final day in backupData.days) {
      _lastSyncActivity = DateTime.now();
      final dayKey =
          DateTime(
            day.date.year,
            day.date.month,
            day.date.day,
          ).toIso8601String().split('T').first;

      final existingDay = daysBox.get(dayKey);

      // The merge unions both devices' habit lists. A union can pull in habits
      // that are not scheduled on this day (and are left incomplete), which
      // the streak/consistency stats would count as misses, so it is
      // collapsed back to the schedule-filtered set the app writes natively
      // (see saveHabitDay). Completed habits always survive the filter.
      final mergedDay = mergeDaySnapshot(
        local: existingDay,
        incoming: day,
        countingForDay:
            (habits) =>
                _habitProvider?.habitsCountingForDay(day.date, habits) ??
                habits,
        debugLabel: dayKey,
      );

      if (mergedDay == null) {
        // A full backup carries every day; keep the UI responsive while the
        // unchanged ones are compared.
        if (++unchangedDays % 25 == 0)
          await Future<void>.delayed(Duration.zero);
        continue;
      }

      debugPrint(
        '[SYNC]   day $dayKey: MERGE — local=${existingDay != null ? "${existingDay.habits.length} habits, ts=${existingDay.timestamp}" : "none"} '
        '| incoming=${day.habits.length} habits, ts=${day.timestamp} '
        '→ ${mergedDay.habits.length} habits, ts=${mergedDay.timestamp}',
      );

      await daysBox.put(dayKey, mergedDay);
    }
    if (unchangedDays > 0) {
      debugPrint('[SYNC]   $unchangedDays day(s) unchanged by the merge.');
    }

    // Day-state is authoritative in the dated snapshots above; rebuild the live
    // habits' TODAY state from today's snapshot before init()/refreshTodaysHabits
    // reads the live records, so the home screen reflects the date-correct merge
    // rather than the stale dateless master-record flag. A habit changed on
    // this device while the merge ran keeps its newer state (see there).
    await BackupService.rehydrateTodayFromSnapshot(
      keepNewerLocal: true,
      adoptAlways: addedHabitIds,
    );

    // after the habits they are about
    replacing == null
        ? _mergeDecisions(backupData.decisions, full: !backupData.isDelta)
        : replacing.add(backupData);

    // A light reload per merge (habit list, today's list, redraw) and the full
    // HabitProvider.init once the flow's merges are done (_reloadAfterMerges):
    // a sync can apply 20 delta files, and init per file reran its walk over
    // every day since joining and its startup repairs each time. Reminders
    // still follow each merge right away, so a reminder a delta cancelled is
    // cancelled even if the app is killed before the sync ends.
    await _habitProvider?.importDateJoined(backupData.dateJoined);
    _habitProvider?.reloadAfterMerge();
    _pendingHabitReload = true;
    if (reminderStateBefore != null) {
      await _habitProvider?.resyncRemindersAfterMerge(reminderStateBefore);
    }
    _pendingStreakRecalc = true;
    notifyListeners();
  }

  /// Runs the HabitProvider.init the merges since the last one put off (see
  /// _mergeBackupData). Called when a merging flow ends, whether it succeeded
  /// or not; a no-op when nothing merged.
  Future<void> _reloadAfterMerges() async {
    if (!_pendingHabitReload) return;
    _pendingHabitReload = false;
    // never throws: it runs in finally blocks that still have to release the
    // sync lock
    try {
      await _habitProvider?.init();
    } catch (e, st) {
      debugPrint('[SYNC] reload after merges failed: $e\n$st');
    }
  }

  // --- Version history ---------------------------------------------------

  /// Returns the list of versioned backups, newest first (max 3).
  Future<List<DriveBackupFile>> listCloudBackups() async {
    if (_adapter == null) return [];
    try {
      final files = await _adapter!.listFiles(nameContains: 'habitt-backup');
      files.sort((a, b) {
        final ta = b.createdTime ?? b.modifiedTime ?? DateTime(0);
        final tb = a.createdTime ?? a.modifiedTime ?? DateTime(0);
        return ta.compareTo(tb);
      });
      return files
          .take(3)
          .where((f) => f.createdTime != null || f.modifiedTime != null)
          .map(
            (f) => DriveBackupFile(
              id: f.id,
              name: f.name,
              createdAt: f.createdTime ?? f.modifiedTime!,
            ),
          )
          .toList();
    } catch (e) {
      debugPrint('Failed to list cloud backups: $e');
      return [];
    }
  }

  /// Wipes the local DB and restores entirely from a specific Drive backup
  /// file. When [includeDeltasSince] is true, all Drive delta files are applied
  /// on top of the restored backup before completing.
  ///
  /// Decryption fallback order:
  ///   1. Current key (_getKey)
  ///   2. Plain device key (when PIN is enabled and might differ from Try 1)
  ///
  /// Local data is only cleared after successful decryption. If all keys fail,
  /// [hasPendingBackupPassphrase] is set to true and the UI should prompt for
  /// a passphrase via [retryRestoreWithPassphrase].
  Future<void> replaceFromBackupFile(
    String fileId, {
    bool includeDeltasSince = false,
  }) async {
    if (_isSyncBusy) return;
    syncState = SyncState.syncing;
    lastError = null;

    await _ensureKeySync();
    final key = await _getKey(); // includes pin if exists
    if (key == null) return;

    progressMessage = 'Downloading backup...';

    try {
      // Download bytes once; cache for passphrase retry if needed.
      final rawBytes = await _fetchRawFileBytes(fileId);
      if (rawBytes == null) {
        lastError = 'Could not download backup.';
        syncState = SyncState.error;
        return;
      }

      // Try decryption with available keys before touching local data.
      final backupData = await _tryDecryptBackupFile(rawBytes, key);

      if (backupData == null) {
        // Only offer passphrase entry for v1 (passphrase-based) backups.
        // v2/v3 backups use a device key; a passphrase cannot decrypt them.
        if (_isLegacyV1(rawBytes)) {
          _failedBackupFileId = fileId;
          _failedBackupFileBytes = rawBytes;
        }
        lastError = 'Failed to decrypt backup.';
        syncState = SyncState.error;
        notifyListeners();
        return;
      }

      // Decryption succeeded — now safe to wipe and restore.
      progressMessage = 'Clearing local data...';
      await Hive.box<Habit>('habits').clear();
      await Hive.box<Day>('days').clear();
      final prefs = await SharedPreferences.getInstance();
      await _forgetReadDeltas(prefs);
      await _habitProvider?.init();

      progressMessage = 'Restoring...';
      await _mergeBackupData(backupData, withProfile: false);

      if (includeDeltasSince) {
        progressMessage = 'Applying updates...';
        await _downloadAndApplyAllDeltas(key);
      }

      await _onSyncSuccess();
      // the restore moved the sync cursor past an edit not sent yet
      await _profile?.sendAgain();
      _decisions?.sendAgain();
      markRestored();
    } catch (e) {
      await _reloadAfterMerges();
      lastError = 'Restore failed: $e';
      syncState = SyncState.error;
      debugPrint(lastError);
    }
  }

  Future<bool> hasDeltaFiles() async {
    try {
      return await _countDeltaFiles() > 0;
    } catch (_) {
      return false;
    }
  }

  /// Retries the last failed backup restore using a user-supplied passphrase.
  /// Used when decryption failed with the device key and the backup might have
  /// been created with the old passphrase-based system.
  /// Returns true on success.
  Future<bool> retryRestoreWithPassphrase(String passphrase) async {
    final bytes = _failedBackupFileBytes;
    if (bytes == null) return false;

    syncState = SyncState.syncing;
    lastError = null;
    progressMessage = 'Decrypting with passphrase...';

    try {
      final backupData = await BackupService.importDataFromGoogleDriveLegacy(
        encryptedBytes: bytes,
        passphrase: passphrase,
      );

      if (backupData == null) {
        lastError = 'Failed to decrypt backup.';
        syncState = SyncState.error;
        progressMessage = null;
        notifyListeners();
        return false;
      }

      progressMessage = 'Clearing local data...';
      await Hive.box<Habit>('habits').clear();
      await Hive.box<Day>('days').clear();
      final prefs = await SharedPreferences.getInstance();
      await _forgetReadDeltas(prefs);
      await _habitProvider?.init();

      progressMessage = 'Restoring...';
      await _mergeBackupData(backupData, withProfile: false);
      _failedBackupFileId = null;
      _failedBackupFileBytes = null;
      await _onSyncSuccess();
      // the restore moved the sync cursor past an edit not sent yet
      await _profile?.sendAgain();
      _decisions?.sendAgain();
      markRestored();
      return true;
    } catch (e) {
      await _reloadAfterMerges();
      lastError = 'Restore failed: $e';
      syncState = SyncState.error;
      progressMessage = null;
      debugPrint(lastError);
      notifyListeners();
      return false;
    }
  }

  Future<Uint8List?> _fetchRawFileBytes(String fileId) =>
      _adapter?.downloadById(fileId) ?? Future.value(null);

  /// Tries to decrypt [bytes] with the current key, then (if PIN is enabled)
  /// with the raw plain device key as a fallback.
  /// Returns null if no key works, signalling that the UI should prompt for a passphrase.
  /// Tries [currentKey] first, then falls back to the plain device key when
  /// PIN is enabled — covers files encrypted before PIN was set or by a device
  /// without PIN. A [FormatException] from either attempt means the file is
  /// legacy v1 or corrupt; returns null immediately in that case.
  Future<BackupData?> _tryDecryptWithFallback(
    Uint8List bytes,
    SecretKey currentKey,
  ) async {
    // Try 1: current key (plain or PIN-derived).
    try {
      final data = await BackupService.importDataFromGoogleDrive(
        encryptedBytes: bytes,
        secretKey: currentKey,
      );
      if (data != null) return data;
    } on FormatException {
      return null;
    }

    // Try 2: plain device key — for files created before PIN was set.
    if (_isPinEnabled) {
      final plainKey = await BackupService.getOrCreateKey(_secureStorage);
      try {
        final data = await BackupService.importDataFromGoogleDrive(
          encryptedBytes: bytes,
          secretKey: plainKey,
        );
        if (data != null) return data;
      } on FormatException {
        return null;
      }
    }

    return null;
  }

  Future<BackupData?> _tryDecryptBackupFile(
    Uint8List bytes,
    SecretKey currentKey,
  ) async {
    debugPrint('Trying to decrypt backup...');
    final data = await _tryDecryptWithFallback(bytes, currentKey);
    if (data != null) return data;
    notifyListeners();
    return null;
  }

  bool _isLegacyV1(Uint8List bytes) {
    try {
      final wrapper = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      return (wrapper['version'] as int? ?? 1) == 1;
    } catch (_) {
      return false;
    }
  }

  // --- Delete ------------------------------------------------------------

  Future<void> deleteCloudBackup() async {
    if (_adapter == null) {
      _lastError = 'No backup backend active.';
      notifyListeners();
      return;
    }
    try {
      await _adapter!.deleteAll();
      notifyListeners();
    } catch (e) {
      _lastError = 'Failed to delete backup: $e';
      debugPrint(_lastError);
      notifyListeners();
    }
  }

  // --- iCloud activation -------------------------------------------------

  /// Switch the active backend to iCloud.
  /// Only available on iOS and macOS.
  Future<void> activateICloud() async {
    if (kIsWeb || (!Platform.isIOS && !Platform.isMacOS)) return;

    final candidate = ICloudStorageAdapter();
    if (!await candidate.isAvailable) {
      await candidate.dispose();
      _pendingNotification = 'iCloud unavailable — check Settings';
      notifyListeners();
      return;
    }

    await _habittSync?.switchAway();
    await _profile?.startJoining();
    await _adapter?.dispose();
    _adapter = candidate;
    _activeBackend = BackupBackend.iCloud;
    // off Drive this device no longer shares with Android or other accounts
    await _syncDevices?.clear();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kActiveBackendKey, BackupBackend.iCloud.name);

    _dataExists = await _checkDataExists();

    final localIsEmpty = Hive.box<Habit>('habits').isEmpty;
    if (_dataExists && !localIsEmpty) {
      // Local data exists and iCloud has a backup — let the user decide
      // (merge / replace local / ignore backup and upload mine).
      await _setPendingRestoreDecision(true);
      notifyListeners();
      return;
    }
    await _setPendingRestoreDecision(false);

    notifyListeners();
    await performSync(true);
    if (_dataExists) _markRestoredIfSynced();
    _startPeriodicSync();
  }

  /// Called when iCloud becomes unavailable mid-session (E_CTR).
  /// Drops the adapter silently with no error state shown to the user.
  Future<void> _silentlyDeactivateICloud() async {
    await _setPendingRestoreDecision(false);
    await _adapter?.dispose();
    _adapter = _currentUser != null ? _openDrive(_currentUser!) : null;
    _activeBackend = BackupBackend.googleDrive;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kActiveBackendKey);
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
    _periodicSyncTimer?.cancel();
    _periodicSyncTimer = null;
    lastError = 'icloud_unavailable';
    syncState = SyncState.error;
    if (_adapter != null) _startPeriodicSync();
    notifyListeners();
  }

  /// Switch back to Google Drive (or no backend if not signed in).
  Future<void> deactivateICloud() async {
    // the pending choice was about the iCloud backup
    await _setPendingRestoreDecision(false);
    await _adapter?.dispose();
    _adapter = _currentUser != null ? _openDrive(_currentUser!) : null;
    _activeBackend = BackupBackend.googleDrive;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kActiveBackendKey);

    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
    _periodicSyncTimer?.cancel();
    _periodicSyncTimer = null;

    if (_adapter != null) _startPeriodicSync();
    notifyListeners();
  }
}

/// A Google account rebuilt from saved state on app start (email and id from
/// prefs), so Drive works without authenticating again. See [BackupProvider.initialize].
class _SavedGoogleIdentity implements GoogleIdentity {
  const _SavedGoogleIdentity({required this.id, required this.email});

  @override
  final String id;
  @override
  final String email;
  @override
  String? get displayName => null;
  @override
  String? get photoUrl => null;
}
