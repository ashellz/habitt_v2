part of 'backup_provider.dart';

/// One device of the account, for the list on the Backup & Sync screen.
class LinkedDevice {
  const LinkedDevice({
    required this.id,
    required this.name,
    required this.platform,
    required this.lastSeen,
    required this.isThisDevice,
  });

  final String id;

  /// Empty when it couldn't be read.
  final String name;
  final String platform;
  final DateTime lastSeen;
  final bool isThisDevice;
}

/// Habitt Sync inside BackupProvider: it shares the sync lock, the new-day
/// check, the merge and the sync state with Drive and iCloud, and nothing
/// else. While it's on there is no Drive or iCloud adapter, so none of their
/// code runs, and the other way round.
extension _HabittSync on BackupProvider {
  static const _debounce = Duration(milliseconds: 1500);

  /// Kept, so the card still says it after a restart and the dialog only
  /// comes once.
  static const _endedPref = 'habitt_sync_ended';

  /// The end of the free period the user was told about.
  static const _freeNoticePref = 'habitt_sync_free_notice';

  // ── On and off ──────────────────────────────────────────────────────────

  /// Follows [HabittSyncProvider.stage]: on as soon as this device is linked,
  /// unless Drive or iCloud is the chosen option.
  Future<void> _followHabittSync() async {
    await initializationDone;
    await _habitsAttached.future;
    await _habitProvider!.firstLoadDone;
    switch (_habittSync!.stage) {
      case HabittSyncStage.ready:
        if (!isCloudConnected) await _startHabittSync();
      case HabittSyncStage.loading || HabittSyncStage.error:
        break;
      case HabittSyncStage.signedOut ||
          HabittSyncStage.noVault ||
          HabittSyncStage.needsKey:
        // Its state stays: right after an app start this can also mean "still
        // loading". A new account or new keys don't use the old state anyway.
        _stopHabittSync();
    }
  }

  Future<void> _startHabittSync() async {
    final sync = _habittSync!;
    final uid = sync.auth.currentUser?.uid;
    final bundle = uid == null ? null : sync.keys.unlockedBundle(uid);
    if (uid == null || bundle == null) return;
    final vault = '$uid/${(await bundle.publicKeys()).pubEnc}';
    if (_engine?.state.vault == vault) return;

    final metadata = await BackupService.buildMetadata();
    final prefs = await SharedPreferences.getInstance();
    await _syncAccess.identify(uid);
    // anything may have changed during the awaits
    if (sync.stage != HabittSyncStage.ready ||
        sync.auth.currentUser?.uid != uid ||
        isCloudConnected ||
        _engine?.state.vault == vault) {
      return;
    }
    _stopHabittSync();
    // A Drive account that couldn't be restored would come back as a second
    // option later.
    if (prefs.getString(BackupProvider._kBackupUserEmailKey) != null) {
      await _clearLocalAuthState(prefs);
    }

    final engine = HabittSyncEngine(
      store: sync.openStore(uid),
      state: HabittSyncState.load(prefs, vault),
      deviceId: metadata.deviceId,
      key: SecretKey(bundle.dk),
      local: _HabittSyncDevice(this),
      verifyKeys: () => sync.keys.matchesVault(uid, bundle),
    );
    engine.register = () => _registerDevice(engine, bundle.dk);
    _engine = engine;
    _engineKey = SecretKey(bundle.dk);
    _followLinkedDevices(engine);
    _habittSyncEnded = prefs.getBool(_endedPref) ?? false;
    _hasLocalChanges = true;
    final state = engine.state;
    if (state.resetId == null &&
        state.answer == null &&
        state.publishingResetId == null) {
      await _profile?.startJoining();
      if (!identical(engine, _engine)) return;
    }
    notifyListeners();
    await performSync();
  }

  /// Keeps the Health device list to the devices still linked.
  void _followLinkedDevices(HabittSyncEngine engine) {
    final devices = _syncDevices;
    if (devices == null) return;
    _linkedDevices?.cancel();
    _linkedDevices = engine.store.watchDevices(confirmedOnly: true).listen(
      (remote) {
        // without this device in it, it isn't the whole list yet
        if (!remote.any((d) => d.id == engine.deviceId)) return;
        devices.setLinked({for (final d in remote) d.id}).ignore();
      },
      onError:
          (Object e) => debugPrint(
            '[HABITT_SYNC] watching devices failed: ${e.runtimeType}',
          ),
    );
  }

  void _stopHabittSync() {
    final engine = _engine;
    if (engine == null) return;
    _linkedDevices?.cancel();
    _linkedDevices = null;
    _syncDevices?.setLinked(null).ignore();
    engine.unwatch();
    _engine = null;
    _engineKey = null;
    _habittSyncEnded = false;
    _habittSyncFreeUntil = null;
    _habittSyncFreeUntilReadAt = null;
    _dropRunningSync();
    notifyListeners();
  }

  /// Gives up on a running sync because its backend goes away.
  void _dropRunningSync() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
    _periodicSyncTimer?.cancel();
    _periodicSyncTimer = null;
    _hasPendingSync = false;
    _uploadRequestedDuringSync = false;
    _newsDuringSync = false;
    _activeRun?.abandon();
    _activeRun = null;
    _consecutiveSyncFailures = 0;
    _syncState = SyncState.idle;
    _lastError = null;
    _progressMessage = null;
    _resetSyncProgress();
  }

  /// Turned off on this device on purpose: out of the device list, and a
  /// later start is a first sync again.
  Future<void> _leaveHabittSync() async {
    final engine = _engine;
    _stopHabittSync();
    if (engine != null) {
      try {
        await engine.store
            .deleteDevice(engine.deviceId)
            .timeout(const Duration(seconds: 5));
      } catch (e) {
        debugPrint('[HABITT_SYNC] leaving the list failed: ${e.runtimeType}');
      }
      await _syncDevices?.clear();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_endedPref);
    await HabittSyncState.clear(prefs);
  }

  // ── One sync ────────────────────────────────────────────────────────────

  Future<void> _performHabittSync(SyncMode mode) async {
    final engine = _engine!;
    final full = mode != SyncMode.uploadOnly && mode != SyncMode.realtimeDelta;
    // nothing syncs until the user answered; an app start asks again
    if (engine.question != null && !full) return;
    final paused = await _isPausedWithoutPlus(engine);
    if (_inAbandonedRun || !identical(engine, _engine)) return;
    if (paused) {
      engine.unwatch();
      _periodicSyncTimer?.cancel();
      _hasLocalChanges = true;
      _lastError = null;
      syncState = SyncState.idle;
      await _setHabittSyncEnded(true);
      return;
    }

    final upload = mode != SyncMode.realtimeDelta || _hasLocalChanges;
    if (upload) _hasLocalChanges = false;
    _syncPillDismissed = false;
    _resetSyncProgress();
    _syncTotalWeight = 1;
    _lastError = null;
    _restoredHere = false;
    syncState = SyncState.syncing;

    try {
      await engine.run(full: full, upload: upload);
      _ensureRunActive();
      if (_habittSyncEnded) await _checkHabittSyncStillEnded(engine);
      await _reloadAfterMerges();
      await _recalculateAfterMerges();
      _consecutiveSyncFailures = 0;
      _habittErrorShown = false;
      _periodicSyncTimer?.cancel();
      _watchHabittSync(engine);
      engine.question != null
          ? _hasLocalChanges = true
          : await _profile?.finishJoining();
      _resetSyncProgress();
      syncState = SyncState.success;
      if (_restoredHere) markRestored();
    } catch (e) {
      if (upload) _hasLocalChanges = true;
      if (e is _SyncAbandoned || _inAbandonedRun) return;
      await _onHabittSyncError(engine, e);
    }
  }

  Future<void> _onHabittSyncError(HabittSyncEngine engine, Object e) async {
    debugPrint(
      '[HABITT_SYNC] sync failed: '
      '${e is FirebaseException ? '${e.plugin}/${e.code}' : e.runtimeType}',
    );
    if (e is HabittSyncDeviceRemoved) {
      _pendingNotification = BackupProvider.habittSyncRemovedNotice;
      notifyListeners();
      // this run ends with the disconnect
      _outsideRun(() => _habittSync!.disconnect().ignore());
      return;
    }
    if (e is HabittSyncKeysChanged) {
      // the provider finds out what to show; it stops this on the way
      _outsideRun(() => _habittSync!.refresh().ignore());
    }

    var ended = _isRejectedWrite(e) && await _freePeriodOver(engine);
    // Just bought or renewed: the server may not have heard of it yet. The
    // retry goes through once it has.
    final serverBehind = ended && _syncAccess.hasPlus;
    if (serverBehind) {
      ended = false;
      await _syncAccess.refreshServer();
    }
    if (!identical(engine, _engine)) return;

    _consecutiveSyncFailures++;
    _retryHabittSync();
    _lastError = 'habitt_sync_failed';
    _resetSyncProgress();
    if (ended) {
      await _setHabittSyncEnded(true);
      syncState = SyncState.error;
      return;
    }
    // Being offline is normal and goes by itself. Anything else, a rejected
    // write above all, is told once.
    if (!_isConnectionError(e) &&
        !_habittErrorShown &&
        !(serverBehind && _consecutiveSyncFailures < 3)) {
      _habittErrorShown = true;
      _pendingNotification = BackupProvider.habittSyncFailedNotice;
    }
    syncState = SyncState.error;
  }

  /// Firestore and Storage name it differently.
  static bool _isRejectedWrite(Object e) =>
      e is FirebaseException &&
      const {'permission-denied', 'unauthorized'}.contains(e.code);

  /// Who synced before Habitt Plus came keeps syncing until
  /// `config/sync.freeUntil`, as on the server, and is told once.
  Future<bool> _isPausedWithoutPlus(HabittSyncEngine engine) async {
    if (!_syncAccess.isLocked) return false;
    final now = DateTime.now();
    final readAt = _habittSyncFreeUntilReadAt;
    // it can be moved while the app is open
    if (readAt == null ||
        now.difference(readAt).abs() > const Duration(hours: 1)) {
      try {
        _habittSyncFreeUntil = await engine.store.readFreeUntil();
        _habittSyncFreeUntilReadAt = now;
      } catch (e) {
        debugPrint('[HABITT_SYNC] reading config failed: ${e.runtimeType}');
        return _habittSyncEnded;
      }
    }
    final until = _habittSyncFreeUntil;
    if (until == null) return false;
    if (!now.isBefore(until)) return true;

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getInt(_freeNoticePref) != until.millisecondsSinceEpoch) {
      await prefs.setInt(_freeNoticePref, until.millisecondsSinceEpoch);
      _pendingNotification = BackupProvider.habittSyncFreeUntilNotice;
      notifyListeners();
    }
    return false;
  }

  /// False when it can't be read: the generic error is shown then.
  Future<bool> _freePeriodOver(HabittSyncEngine engine) async {
    try {
      final until = await engine.store.readFreeUntil();
      return until != null && DateTime.now().isAfter(until);
    } catch (e) {
      debugPrint('[HABITT_SYNC] reading config failed: ${e.runtimeType}');
      return false;
    }
  }

  /// Bought: goes on right away. Ended: the next run pauses it.
  Future<void> _onPlusChanged() async {
    if (_engine == null) return;
    if (_syncAccess.hasPlus) await _syncAccess.refreshServer();
    if (_engine != null) performSync().ignore();
  }

  /// A run can succeed without writing anything, so only a write that goes
  /// through shows that syncing works again.
  Future<void> _checkHabittSyncStillEnded(HabittSyncEngine engine) async {
    try {
      await engine.store.touchDevice(engine.deviceId);
    } catch (_) {
      return;
    }
    if (identical(engine, _engine)) await _setHabittSyncEnded(false);
  }

  Future<void> _setHabittSyncEnded(bool ended) async {
    if (ended == _habittSyncEnded) return;
    _habittSyncEnded = ended;
    if (ended) _pendingNotification = BackupProvider.habittSyncEndedNotice;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_endedPref, ended);
  }

  static bool _isConnectionError(Object e) =>
      e is CloudStallException ||
      e is TimeoutException ||
      (e is FirebaseException &&
          const {
            'unavailable',
            'deadline-exceeded',
            'network-request-failed',
            'retry-limit-exceeded',
          }.contains(e.code));

  /// While the listeners work there is no timer; this only brings a failed
  /// sync back.
  void _retryHabittSync() {
    _periodicSyncTimer?.cancel();
    if (!_inForeground || _engine == null) return;
    final seconds = 15 << _consecutiveSyncFailures.clamp(0, 7);
    _outsideRun(() {
      _periodicSyncTimer = Timer(Duration(seconds: seconds), () {
        performSync().ignore();
      });
    });
  }

  /// What [action] starts doesn't belong to the running sync and goes on when
  /// that is given up.
  static void _outsideRun(void Function() action) =>
      runZoned(action, zoneValues: {BackupProvider._runZoneKey: null});

  // ── Live ────────────────────────────────────────────────────────────────

  void _watchHabittSync(HabittSyncEngine engine) {
    if (!_inForeground || !identical(engine, _engine)) return;
    // the listeners outlive the sync that starts them
    _outsideRun(
      () => engine.watch(
        onNews: () {
          if (!identical(engine, _engine)) return;
          if (_isSyncBusy) {
            _newsDuringSync = true;
          } else {
            performSync(false, SyncMode.realtimeDelta).ignore();
          }
        },
        onLost: (e) {
          debugPrint('[HABITT_SYNC] listener lost: ${e.runtimeType}');
          _consecutiveSyncFailures++;
          _retryHabittSync();
        },
      ),
    );
  }

  void _scheduleHabittUpload() {
    _hasLocalChanges = true;
    if (_engine!.question != null) return;
    _autoSyncTimer?.cancel();
    _hasPendingSync = true;
    _autoSyncTimer = Timer(_debounce, () {
      _hasPendingSync = false;
      performSync(false, SyncMode.uploadOnly).ignore();
    });
  }

  Future<void> _waitUntilIdle() async {
    while (_isSyncBusy) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  // ── Devices ─────────────────────────────────────────────────────────────

  Future<void> _registerDevice(HabittSyncEngine engine, List<int> dk) async {
    final (:name, :platform, :appVersion) = await _describeDevice();
    await engine.store.putDevice(
      engine.deviceId,
      platform: platform,
      appVersion: appVersion,
      encryptedLabel: await BackupService.sealPayload({
        'name': name.length > 80 ? name.substring(0, 80) : name,
      }, SecretKey(dk)),
    );
  }

  static Future<({String name, String platform, String appVersion})>
  _describeDevice() async {
    final debug = BackupProvider.debugDevice;
    if (debug != null) return debug;
    final info = await DeviceIdentity.deviceInfo();
    final version = (await PackageInfo.fromPlatform()).version;
    return (
      name: info['name'] ?? info['model'] ?? '',
      platform: kIsWeb ? 'web' : Platform.operatingSystem,
      appVersion:
          version.isEmpty
              ? '0'
              : version.substring(0, version.length.clamp(1, 32)),
    );
  }
}

/// This device's Hive data, for the engine.
class _HabittSyncDevice implements HabittSyncLocal {
  const _HabittSyncDevice(this._bp);

  final BackupProvider _bp;

  DateTime get _dateJoined => _bp._habitProvider!.dateJoined;

  @override
  void checkpoint() {
    _bp._ensureRunActive();
    _bp._lastSyncActivity = DateTime.now();
  }

  @override
  Future<Map<String, dynamic>> fullPayload() async =>
      BackupService.buildFullPayload(
        dateJoined: _dateJoined,
        devices: await _bp._syncDevices?.listForUpload(),
        profile: _bp._profile?.forUpload,
        decisions: _bp.decisionsForUpload,
      );

  @override
  Future<Map<String, dynamic>?> deltaPayload(DateTime since) async {
    final devices = await _bp._syncDevices?.listForUpload();
    return BackupService.buildDeltaPayload(
      fromTime: since,
      dateJoined: _dateJoined,
      devices: devices,
      devicesChanged: devices != null && _bp._syncDevices!.changedSince(since),
      profile: _bp._changedProfile(since),
      decisions: _bp._decisions?.changedSince(since),
    );
  }

  @override
  DateTime? get decisionsChangedAt => _bp._decisions?.lastChange;

  @override
  Future<void> merge(BackupData data) => _bp._mergeBackupData(data);

  @override
  Future<void> replaceAll(BackupData data) async {
    checkpoint();
    await Hive.box<Habit>('habits').clear();
    await Hive.box<Day>('days').clear();
    await _bp._habitProvider?.init();
    // today's progress comes from today's snapshot, not from whatever the
    // habit last had on the other device
    for (final habit in data.habits) {
      habit.clearDayState();
    }
    final decisions = _KeptDecisions();
    await _bp._mergeBackupData(data, replacing: decisions);
    _bp._replaceDecisions(decisions);
    _bp._restoredHere = true;
  }

  @override
  Future<void> saveLocalBackup(Map<String, dynamic> payload) =>
  // a file only brings back habits
  AutoBackupService.save({...payload}..remove('profile'));

  @override
  void onFullTransfer({required bool upload}) {
    _bp._syncHasBackup = !upload;
    _bp._syncIsUploading = upload;
    _bp.notifyListeners();
  }
}
