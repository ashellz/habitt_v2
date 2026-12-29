import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:habitt/models/backup_data.dart';
import 'package:habitt/services/backup_service.dart';
import 'package:habitt/services/habitt_sync/habitt_crypto.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_state.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_store.dart';
import 'package:habitt/services/habitt_sync/synced_data.dart';

/// What the engine needs from this device. Implemented by BackupProvider on
/// top of the same merge that Drive and iCloud use.
abstract interface class HabittSyncLocal {
  /// Throws when the running sync was given up and must not go on.
  void checkpoint();

  Future<Map<String, dynamic>> fullPayload();

  /// What changed here after [since], null when nothing did.
  Future<Map<String, dynamic>?> deltaPayload(DateTime since);

  /// When the user last decided something in Insights or the goal check-in, as
  /// far as this device knows. Habits and days don't show it.
  DateTime? get decisionsChangedAt;

  Future<void> merge(BackupData data);

  /// Replaces all habits and days on this device with [data].
  Future<void> replaceAll(BackupData data);

  /// Saves [payload] as a file the user can restore from Local Backups.
  Future<void> saveLocalBackup(Map<String, dynamic> payload);

  /// A whole data set is about to be downloaded or uploaded.
  void onFullTransfer({required bool upload});
}

/// The synced data holds other habits than this device.
class KeepQuestion {
  const KeepQuestion({required this.synced, required this.thisDevice});

  final DataSummary synced;
  final DataSummary thisDevice;
}

/// This device's keys don't open the synced data: it was started over on
/// another device.
class HabittSyncKeysChanged implements Exception {
  const HabittSyncKeysChanged();

  @override
  String toString() => 'HabittSyncKeysChanged';
}

/// This device was removed from the list on another one.
class HabittSyncDeviceRemoved implements Exception {
  const HabittSyncDeviceRemoved();

  @override
  String toString() => 'HabittSyncDeviceRemoved';
}

/// The sync starts over: another device wrote a new head meanwhile, or this
/// one's state was corrected.
class _HeadMoved implements Exception {
  const _HeadMoved();
}

/// The decrypted `sync/metadata`: which data set is the current one and the
/// full backup it starts from. The only thing that decides what is valid;
/// deltas and backups of another [resetId] are ignored by every device.
class HabittSyncHead {
  const HabittSyncHead({
    required this.resetId,
    required this.backupId,
    required this.supersedes,
    required this.raw,
    required this.serverTime,
  });

  final String resetId;
  final String backupId;

  /// The backup holds nothing but deltas up to here, so a device that has
  /// those can skip it. Null: every device has to take it.
  final DateTime? supersedes;

  final Uint8List raw;
  final DateTime serverTime;
}

/// Keeps one device's data in step with the synced data. One call of [run] at
/// a time; BackupProvider's sync lock takes care of that.
///
/// The server has one current data set, named by its random `resetId`: a full
/// backup plus the deltas written since. See "Phase 2 notes" in
/// openspec/changes/add-habitt-sync/design.md.
class HabittSyncEngine {
  HabittSyncEngine({
    required this.store,
    required this.state,
    required this.deviceId,
    required SecretKey key,
    required HabittSyncLocal local,
    required Future<bool> Function() verifyKeys,
    DateTime Function()? now,
  }) : _key = key,
       _local = local,
       _verifyKeys = verifyKeys,
       _now = now ?? DateTime.now;

  final HabittSyncStore store;
  final HabittSyncState state;
  final String deviceId;
  final SecretKey _key;
  final HabittSyncLocal _local;

  /// Asks the server whether this device still has the account's keys.
  final Future<bool> Function() _verifyKeys;
  final DateTime Function() _now;

  /// One device uploads a new full backup once this many deltas piled up.
  static const compactionThreshold = 50;

  /// Deltas disappear after 7 days. A full backup at least this often makes
  /// sure that whatever they held is in one by then.
  static const maxBackupAge = Duration(days: 3);
  static const _deltaLifetime = Duration(days: 7);

  /// Deltas are listed from this much before the cursor, so one that showed up
  /// late isn't missed. Known ones are skipped.
  static const _slack = Duration(minutes: 1);

  /// Above this a full backup is cheaper than a delta.
  static const _maxUsefulDelta = 5 * 1024 * 1024;
  static const _keptBackups = 3;

  /// Set while the user has to choose; nothing syncs until then.
  KeepQuestion? question;

  DateTime? _headMissingSince;
  final Set<String> _unreadable = {};

  Future<void> choose(KeepChoice choice) async {
    question = null;
    state.answer = choice;
    await state.save();
  }

  // ── One sync ────────────────────────────────────────────────────────────

  /// Brings both sides up to date. [upload]: local changes may be waiting.
  /// [full]: also the housekeeping of an app start (compaction, device list),
  /// and a fresh look at the server instead of what the listeners delivered.
  Future<void> run({required bool full, required bool upload}) async {
    for (var attempt = 1; ; attempt++) {
      try {
        await _run(full: full, upload: upload);
        return;
      } on _HeadMoved {
        // Once more from the top with the new head. Only several devices
        // replacing the data at the same moment could need more than that.
        if (attempt == 3) throw StateError('Habitt Sync: head keeps moving');
      }
    }
  }

  Future<void> _run({required bool full, required bool upload}) async {
    question = null;
    // The deltas before the head: a delta is only ever deleted after the head
    // points to a backup that has it, so one missing here means the head read
    // afterwards already says so.
    final live = full || state.resetId == null ? null : _liveDeltas;
    final deltas = live ?? await _listDeltas();
    final head = await _readHead();
    _local.checkpoint();

    if (state.resetId == null) {
      if (full) await _checkIn();
      return _firstSync(head, deltas);
    }
    if (head == null) return _headMissing();
    _headMissingSince = null;
    if (full) await _checkIn();

    if (head.resetId != state.resetId) {
      // "This phone" was chosen on another device: its data replaces ours,
      // changes that weren't uploaded yet included.
      _local.onFullTransfer(upload: false);
      final all = await store.listDeltas();
      await _expectHead(head);
      await _replaceLocal(head, await _download(head, all));
      return _done();
    }

    if (upload) await _uploadChanges(head);
    if (_needsBackup(head)) await _mergeBackup(head);
    await _applyDeltas(deltas);
    if (full || state.publishAll) await _maybeCompact(head);
    await _done();
  }

  Future<void> _done() async {
    state
      ..lastSynced = _now()
      ..pruneApplied(_slack * 10);
    await state.save();
    _showSeen();
  }

  Future<List<RemoteDelta>> _listDeltas() => store.listDeltas(
    from: state.resetId == null ? null : state.cursor?.subtract(_slack),
  );

  Future<HabittSyncHead?> _readHead() async {
    final remote = await store.readHead();
    if (remote == null) return null;
    final Map<String, dynamic> map;
    try {
      map = await BackupService.openPayload(remote.payload, _key);
    } catch (_) {
      throw const HabittSyncKeysChanged();
    }
    final supersedes = map['supersedes'];
    return HabittSyncHead(
      resetId: map['resetId'] as String,
      backupId: map['backupId'] as String,
      supersedes:
          supersedes is int
              ? DateTime.fromMicrosecondsSinceEpoch(supersedes, isUtc: true)
              : null,
      raw: remote.payload,
      serverTime: remote.serverTime,
    );
  }

  /// Starts over when the head is another one by now. Needed after listing
  /// deltas again, see [_run].
  Future<void> _expectHead(HabittSyncHead head) async {
    if (!listEquals((await store.readHead())?.payload, head.raw)) {
      throw const _HeadMoved();
    }
  }

  /// The synced data is gone although this device has been part of it. Someone
  /// is starting over right now (the new keys come last), or did and stopped
  /// halfway. Only publish again when it stays that way.
  Future<void> _headMissing() async {
    if (!await _verifyKeys()) throw const HabittSyncKeysChanged();
    final since = _headMissingSince ??= _now();
    if (_now().difference(since) < const Duration(minutes: 2)) {
      throw StateError('Habitt Sync: synced data is missing');
    }
    await state.forgetData();
    throw const _HeadMoved();
  }

  // ── First sync (D12) ────────────────────────────────────────────────────

  Future<void> _firstSync(
    HabittSyncHead? head,
    List<RemoteDelta> deltas,
  ) async {
    if (head == null) {
      if (!await _verifyKeys()) throw const HabittSyncKeysChanged();
      await _publish(resetId: _newId(), expected: null);
      return _done();
    }

    if (head.resetId == state.publishingResetId) {
      // Our own upload went through, only its answer got lost. What changed
      // here since isn't known, so everything goes up once more.
      state
        ..resetId = head.resetId
        ..backupId = head.backupId
        ..publishAll = true
        ..publishingResetId = null
        ..answer = null;
      await state.save();
      throw const _HeadMoved();
    }

    _local.onFullTransfer(upload: false);
    final synced = await _download(head, deltas);
    final local = await _readLocal();
    var choice = state.answer;
    if (choice == null) {
      if (isEmptyData(local.data)) {
        // If this is cut off halfway the rest is merged in next time: unlike
        // replacing, that keeps whatever was added here in between.
        state.answer = KeepChoice.both;
        await state.save();
        await _join(head, synced, () => _local.replaceAll(synced.data));
        return _done();
      } else if (sameData(local.data, synced.data)) {
        // nothing to ask; the merge only brings the change times together
        await _join(head, synced, () => _local.merge(synced.data));
        return _done();
      } else if (isEmptyData(synced.data)) {
        // nothing over there to choose; merging keeps what others add meanwhile
        choice = KeepChoice.both;
      } else {
        question = KeepQuestion(
          synced: summarize(synced.data),
          thisDevice: summarize(local.data),
        );
        return;
      }
    }

    _local.checkpoint();
    switch (choice) {
      case KeepChoice.synced:
        await _replaceLocal(head, synced);
      case KeepChoice.both:
        await _local.saveLocalBackup(local.payload);
        // what only this device has isn't in any delta
        await _join(
          head,
          synced,
          () => _local.merge(synced.data),
          publishAll: true,
        );
        await _publish(resetId: head.resetId, expected: head);
      case KeepChoice.thisDevice:
        await _local.saveLocalBackup(synced.data.toMap());
        await _publish(resetId: _newId(), expected: head);
        // Nobody reads these any more, so a failure here does no harm.
        await _tidy(() async {
          await store.deleteDeltas([for (final d in deltas) d.id]);
          await store.deleteBackups([
            for (final b in await store.listBackups())
              if (b.id != state.backupId) b.id,
          ]);
        });
    }
    await _done();
  }

  Future<({Map<String, dynamic> payload, BackupData data})> _readLocal() async {
    final payload = await _local.fullPayload();
    return (
      payload: payload,
      // through JSON: detached copies, exactly what the other side would get
      data: BackupData.fromMap(
        jsonDecode(jsonEncode(payload)) as Map<String, dynamic>,
      ),
    );
  }

  /// The complete synced data, nothing of it applied yet. Throws when any
  /// part of it can't be fetched.
  Future<_Synced> _download(
    HabittSyncHead head,
    List<RemoteDelta> deltas,
  ) async {
    final base = await _openBackup(head);
    final parts = <BackupData>[];
    final applied = <String, DateTime?>{};
    DateTime? cursor = head.supersedes;
    for (final delta in deltas) {
      final data = await _openDelta(delta, head.resetId);
      if (data != null) parts.add(data);
      applied[delta.id] = delta.serverTime;
      cursor = _later(cursor, delta.serverTime);
    }
    return _Synced(combineData(base, parts), applied, cursor);
  }

  /// Makes this device part of [head]'s data set once [apply] went through.
  Future<void> _join(
    HabittSyncHead head,
    _Synced synced,
    Future<void> Function() apply, {
    bool publishAll = false,
  }) async {
    _local.checkpoint();
    final startedAt = _now();
    await apply();
    state
      ..resetId = head.resetId
      ..backupId = head.backupId
      ..applied = synced.applied
      ..cursor = synced.cursor
      ..uploadedUpTo = startedAt
      ..publishAll = publishAll
      ..publishingResetId = null
      ..answer = null;
    await state.save();
  }

  /// Everything is downloaded and opened, and the current data saved as a
  /// local backup, before anything on this device is touched.
  Future<void> _replaceLocal(HabittSyncHead head, _Synced synced) async {
    final local = await _readLocal();
    if (!isEmptyData(local.data)) await _local.saveLocalBackup(local.payload);
    await _join(head, synced, () => _local.replaceAll(synced.data));
  }

  // ── Download ────────────────────────────────────────────────────────────

  bool _needsBackup(HabittSyncHead head) {
    if (head.backupId == state.backupId) return false;
    final supersedes = head.supersedes;
    final cursor = state.cursor;
    return supersedes == null || cursor == null || cursor.isBefore(supersedes);
  }

  Future<BackupData> _openBackup(HabittSyncHead head) async {
    final map = await BackupService.openPayload(
      await store.downloadBackup(head.backupId),
      _key,
    );
    if (map['resetId'] != head.resetId) {
      throw StateError('Habitt Sync: backup of other data');
    }
    _local.checkpoint();
    return BackupData.fromMap(map);
  }

  Future<void> _mergeBackup(HabittSyncHead head) async {
    _local.onFullTransfer(upload: false);
    await _local.merge(await _openBackup(head));
    state
      ..backupId = head.backupId
      ..cursor = _later(state.cursor, head.supersedes);
    await state.save();
  }

  /// Null for a delta that isn't part of [resetId]'s data, or whose content is
  /// damaged. Throws when it can't be downloaded.
  Future<BackupData?> _openDelta(RemoteDelta delta, String resetId) async {
    final payload = delta.payload ?? await store.downloadDelta(delta.id);
    try {
      final map = await BackupService.openPayload(payload, _key);
      if (map['resetId'] != resetId) return null;
      return BackupData.fromMap(map);
    } catch (e) {
      // Trying again can't help, and stopping would block every later change.
      // It stays on the server until it expires.
      debugPrint('[HABITT_SYNC] unreadable change: ${e.runtimeType}');
      _unreadable.add(delta.id);
      return null;
    }
  }

  Future<void> _applyDeltas(List<RemoteDelta> deltas) async {
    for (final delta in deltas) {
      if (!state.applied.containsKey(delta.id)) {
        final data = await _openDelta(delta, state.resetId!);
        _local.checkpoint();
        if (data != null) await _local.merge(data);
      }
      // only now: a change that failed above is fetched again next time
      state
        ..applied[delta.id] = delta.serverTime
        ..cursor = _later(state.cursor, delta.serverTime);
    }
    if (deltas.isNotEmpty) await state.save();
  }

  // ── Upload ──────────────────────────────────────────────────────────────

  Future<void> _uploadChanges(HabittSyncHead head) async {
    final startedAt = _now();
    final since = state.uploadedUpTo;
    if (since == null || since.isAfter(startedAt)) {
      // The clock went back: change times can't say any more what is new.
      state.publishAll = true;
      state.uploadedUpTo = startedAt;
      return;
    }
    final payload = await _local.deltaPayload(since);
    if (payload != null) {
      payload['resetId'] = state.resetId;
      final bytes = await BackupService.sealPayload(payload, _key);
      if (bytes.length > _maxUsefulDelta) {
        state.publishAll = true;
      } else {
        _local.checkpoint();
        final id = _newId();
        // first, so it isn't taken for another device's when it comes back
        state.applied[id] = null;
        await store.addDelta(
          id,
          bytes,
          deviceId: deviceId,
          expiresAt: _now().add(_deltaLifetime),
        );
      }
    }
    state.uploadedUpTo = startedAt;
    await state.save();
  }

  /// Uploads all data of this device as the new starting point of [resetId].
  /// The head is what makes it count; it only changes if nobody else changed
  /// it meanwhile.
  Future<void> _publish({
    required String resetId,
    required HabittSyncHead? expected,
    DateTime? supersedes,
  }) async {
    _local.onFullTransfer(upload: true);
    final startedAt = _now();
    final local = await _readLocal();
    final payload = {...local.payload, 'resetId': resetId};
    final bytes = await BackupService.sealPayload(payload, _key);
    if (bytes.length > kMaxBackupBytes) {
      throw StateError('Habitt Sync: backup too big (${bytes.length})');
    }

    final id = _newId();
    final summary = summarize(local.data);
    final head = await BackupService.sealPayload({
      'version': 2,
      'metadata': payload['metadata'],
      'resetId': resetId,
      'backupId': id,
      'supersedes': supersedes?.microsecondsSinceEpoch,
      'habitCount': summary.habitCount,
      'lastChange': summary.lastChange?.toUtc().toIso8601String(),
    }, _key);

    state.publishingResetId = resetId;
    await state.save();
    _local.checkpoint();
    await store.addBackup(
      id,
      bytes,
      deviceId: deviceId,
      supersedesUpTo: supersedes,
    );
    _local.checkpoint();
    final written = await store.replaceHead(
      head,
      expected: expected?.raw,
      deviceId: deviceId,
    );
    if (!written) {
      state.publishingResetId = null;
      await state.save();
      await _tidy(() => store.deleteBackups([id]));
      throw const _HeadMoved();
    }

    final newData = state.resetId != resetId;
    state
      ..resetId = resetId
      ..backupId = id
      ..publishingResetId = null
      ..answer = null
      ..publishAll = false
      ..uploadedUpTo = startedAt;
    if (newData) {
      state
        ..applied = {}
        ..cursor = null;
    }
    await state.save();
  }

  // ── Housekeeping ────────────────────────────────────────────────────────

  Future<void> _maybeCompact(HabittSyncHead head) async {
    final tooOld = _now().difference(head.serverTime) > maxBackupAge;
    final count = await store.countDeltas();
    if (!state.publishAll && count < compactionThreshold) {
      if (!tooOld) return;
      if (count == 0) {
        // Every delta since may have expired before all devices got it. Only
        // a device that has newer changes than the backup can tell.
        final last = _later(
          summarize((await _readLocal()).data).lastChange,
          _local.decisionsChangedAt,
        );
        if (last == null || last.isBefore(head.serverTime)) return;
      }
    }

    _local.checkpoint();
    if (!await store.takeLease(deviceId)) return;
    try {
      await _applyDeltas(await _listDeltas());
      final cutoff = state.cursor;
      await _expectHead(head);
      await _publish(
        resetId: state.resetId!,
        expected: head,
        // After a while, or with data that was in no delta, every device has
        // to take it. That also evens out anything that ever went missing.
        supersedes: tooOld || state.publishAll ? null : cutoff,
      );
      await _tidy(() => _deleteOld(cutoff));
    } finally {
      await _tidy(() => store.releaseLease(deviceId));
    }
  }

  /// Only deltas that are certainly in the backup just published.
  Future<void> _deleteOld(DateTime? cutoff) async {
    if (cutoff != null) {
      final safelyOld = cutoff.subtract(_slack * 10);
      await store.deleteDeltas([
        for (final d in await store.listDeltas())
          if (!_unreadable.contains(d.id) &&
              !d.serverTime.isAfter(cutoff) &&
              (state.applied.containsKey(d.id) ||
                  d.serverTime.isBefore(safelyOld)))
            d.id,
      ]);
    }
    final old =
        (await store.listBackups())
            .where((b) => b.id != state.backupId)
            .skip(_keptBackups - 1)
            .map((b) => b.id)
            .toList();
    if (old.isNotEmpty) await store.deleteBackups(old);
  }

  /// Cleaning up can wait for the next time.
  Future<void> _tidy(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('[HABITT_SYNC] clean-up failed: ${e.runtimeType}');
    }
  }

  // ── Device list ─────────────────────────────────────────────────────────

  /// Writes this device into the account's list. Set by BackupProvider, which
  /// knows its name.
  Future<void> Function()? register;

  static const _checkInInterval = Duration(hours: 1);

  /// At most one "last seen" write in this time.
  @visibleForTesting
  static Duration seenInterval = const Duration(minutes: 1);
  DateTime? _seenAt;

  /// Every sync counts as "last seen" on the other devices, the live ones too.
  /// Nothing waits for it, and it never brings a removed device back.
  void _showSeen() {
    final last = _seenAt;
    if (!state.registered ||
        (last != null && _now().difference(last).abs() < seenInterval)) {
      return;
    }
    _seenAt = _now();
    unawaited(_tidy(() => store.touchDevice(deviceId)));
  }

  Future<void> _checkIn() async {
    final register = this.register;
    if (register == null) return;
    if (state.registered && !await store.deviceExists(deviceId)) {
      // Starting over clears the list as well, but then the keys changed too.
      if (!await _verifyKeys()) throw const HabittSyncKeysChanged();
      throw const HabittSyncDeviceRemoved();
    }
    final last = state.registeredAt;
    final recent =
        last != null && _now().difference(last).abs() < _checkInInterval;
    if (state.registered && recent) return;
    await register();
    state
      ..registered = true
      ..registeredAt = _now();
    _seenAt = _now();
    await state.save();
  }

  // ── Live ────────────────────────────────────────────────────────────────

  StreamSubscription<List<RemoteDelta>>? _deltaWatch;
  StreamSubscription<RemoteHead?>? _headWatch;
  List<RemoteDelta>? _liveDeltas;

  bool get isWatching => _deltaWatch != null;

  /// Listens for other devices' changes. [onNews] when there is something to
  /// fetch, [onLost] when the connection was refused (it doesn't come back on
  /// its own then; being offline isn't that).
  void watch({
    required void Function() onNews,
    required void Function(Object error) onLost,
  }) {
    if (isWatching || state.resetId == null) return;
    void lost(Object e, StackTrace _) {
      unwatch();
      onLost(e);
    }

    _deltaWatch = store
        .watchDeltas(from: state.cursor?.subtract(_slack))
        .listen((deltas) {
          _liveDeltas = deltas;
          if (deltas.any((d) => !state.applied.containsKey(d.id))) onNews();
        }, onError: lost);
    Uint8List? seen;
    var first = true;
    _headWatch = store.watchHead().listen((head) {
      final changed = !first && !listEquals(seen, head?.payload);
      seen = head?.payload;
      first = false;
      if (changed) onNews();
    }, onError: lost);
  }

  void unwatch() {
    _deltaWatch?.cancel();
    _headWatch?.cancel();
    _deltaWatch = null;
    _headWatch = null;
    _liveDeltas = null;
  }

  static String _newId() =>
      HabittCrypto.randomBytes(
        16,
      ).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static DateTime? _later(DateTime? a, DateTime? b) =>
      a == null || (b != null && b.isAfter(a)) ? b : a;
}

class _Synced {
  const _Synced(this.data, this.applied, this.cursor);

  final BackupData data;
  final Map<String, DateTime?> applied;
  final DateTime? cursor;
}
