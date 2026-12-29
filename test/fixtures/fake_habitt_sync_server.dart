import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_store.dart';

/// The synced data of one account, in memory, held to the same limits as
/// firestore.rules and storage.rules. Each device gets its own [connect]ion.
class FakeHabittSyncServer {
  RemoteHead? head;
  final Map<String, RemoteDelta> deltas = {};
  final Map<String, Uint8List> deltaFiles = {};
  final Map<String, RemoteBackup> backups = {};
  final Map<String, Uint8List> backupFiles = {};
  final Map<String, RemoteDevice> devices = {};
  (String, DateTime)? lease;

  /// Every write is refused, as by rules that don't match the app.
  bool rejectWrites = false;
  DateTime? freeUntil;
  DateTime? deleteAt;

  /// The next head is written, but the device never hears that it was.
  bool loseHeadAnswer = false;

  final List<FakeHabittSyncStore> _connections = [];
  DateTime _last = DateTime.utc(2000);

  /// Server time, never the same twice.
  DateTime now() {
    var time = DateTime.now().toUtc();
    if (!time.isAfter(_last)) {
      time = _last.add(const Duration(microseconds: 1));
    }
    return _last = time;
  }

  FakeHabittSyncStore connect() {
    final store = FakeHabittSyncStore(this);
    _connections.add(store);
    return store;
  }

  void _changed() {
    for (final connection in _connections) {
      connection._push();
    }
  }

  void damageDelta(String id) {
    final old = deltas[id]!;
    deltas[id] = RemoteDelta(
      id: id,
      serverTime: old.serverTime,
      payload: Uint8List.fromList([...old.payload!]..[40] ^= 1),
    );
  }

  /// As if the last full backup was made [by] earlier.
  void ageHead(Duration by) =>
      head = RemoteHead(
        payload: head!.payload,
        serverTime: head!.serverTime.subtract(by),
      );

  /// Firestore's TTL.
  void expireDeltas() {
    deltas.clear();
    deltaFiles.clear();
    _changed();
  }
}

class FakeHabittSyncStore implements HabittSyncStore {
  FakeHabittSyncStore(this.server);

  final FakeHabittSyncServer server;

  bool _online = true;
  bool get online => _online;
  set online(bool value) {
    _online = value;
    _push();
  }

  /// Listener events wait while this is false: the test is busy as another
  /// device.
  bool get delivering => _delivering;
  bool _delivering = true;
  set delivering(bool value) {
    _delivering = value;
    _push();
  }

  /// Runs before the named call, to interfere at that very moment.
  final Map<String, void Function()> before = {};
  final List<String> calls = [];

  void _push() {
    if (!_online || !_delivering) return;
    for (final push in [..._watchers]) {
      push();
    }
  }

  final List<void Function()> _watchers = [];

  Future<void> _call(String name, {bool write = false}) async {
    calls.add(name);
    before.remove(name)?.call();
    await Future<void>.delayed(Duration.zero);
    if (!_online) throw TimeoutException('offline');
    if (write && server.rejectWrites) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      );
    }
  }

  static void _check(bool ok, String rule) {
    if (!ok) throw StateError('rules: $rule');
  }

  static final _safeId = RegExp(r'^[a-zA-Z0-9_-]{1,64}$');

  static void _checkDevice(String id) =>
      _check(id.length >= 8 && id.length <= 64, 'device id');

  @override
  Future<DateTime?> readFreeUntil() async {
    await _call('readFreeUntil');
    return server.freeUntil;
  }

  @override
  Future<DateTime?> readDeleteAt() async {
    await _call('readDeleteAt');
    return server.deleteAt;
  }

  @override
  Future<RemoteHead?> readHead() async {
    await _call('readHead');
    return server.head;
  }

  @override
  Future<bool> replaceHead(
    Uint8List payload, {
    required Uint8List? expected,
    required String deviceId,
  }) async {
    await _call('replaceHead', write: true);
    _checkDevice(deviceId);
    _check(payload.length <= 16384, 'metadata size');
    if (!listEquals(server.head?.payload, expected)) return false;
    server.head = RemoteHead(payload: payload, serverTime: server.now());
    if (server.loseHeadAnswer) {
      server.loseHeadAnswer = false;
      throw TimeoutException('answer lost');
    }
    server._changed();
    return true;
  }

  List<RemoteDelta> _deltasFrom(DateTime? from) =>
      server.deltas.values
          .where((d) => from == null || !d.serverTime.isBefore(from))
          .toList()
        ..sort((a, b) => a.serverTime.compareTo(b.serverTime));

  @override
  Future<List<RemoteDelta>> listDeltas({DateTime? from}) async {
    await _call('listDeltas');
    return _deltasFrom(from);
  }

  @override
  Future<Uint8List> downloadDelta(String id) async {
    await _call('downloadDelta');
    return server.deltaFiles[id]!;
  }

  @override
  Future<void> addDelta(
    String id,
    Uint8List payload, {
    required String deviceId,
    required DateTime expiresAt,
  }) async {
    await _call('addDelta', write: true);
    _checkDevice(deviceId);
    _check(_safeId.hasMatch(id) && !server.deltas.containsKey(id), 'delta id');
    _check(payload.length <= kMaxDeltaBytes, 'delta size');
    final inline = payload.length <= kMaxInlineDeltaBytes;
    if (!inline) server.deltaFiles[id] = payload;
    server.deltas[id] = RemoteDelta(
      id: id,
      serverTime: server.now(),
      payload: inline ? payload : null,
    );
    server._changed();
  }

  @override
  Future<int> countDeltas() async {
    await _call('countDeltas');
    return server.deltas.length;
  }

  @override
  Future<void> deleteDeltas(List<String> ids) async {
    await _call('deleteDeltas');
    for (final id in ids) {
      server.deltas.remove(id);
      server.deltaFiles.remove(id);
    }
    server._changed();
  }

  @override
  Future<List<RemoteBackup>> listBackups() async {
    await _call('listBackups');
    return server.backups.values.toList()
      ..sort((a, b) => b.serverTime.compareTo(a.serverTime));
  }

  @override
  Future<Uint8List> downloadBackup(String id) async {
    await _call('downloadBackup');
    return server.backupFiles[id]!;
  }

  @override
  Future<void> addBackup(
    String id,
    Uint8List payload, {
    required String deviceId,
    DateTime? supersedesUpTo,
  }) async {
    await _call('addBackup', write: true);
    _checkDevice(deviceId);
    _check(
      _safeId.hasMatch(id) && !server.backups.containsKey(id),
      'backup id',
    );
    server.backupFiles[id] = payload;
    server.backups[id] = RemoteBackup(id: id, serverTime: server.now());
  }

  @override
  Future<void> deleteBackups(List<String> ids) async {
    await _call('deleteBackups');
    for (final id in ids) {
      server.backups.remove(id);
      server.backupFiles.remove(id);
    }
  }

  @override
  Future<bool> takeLease(String deviceId) async {
    await _call('takeLease', write: true);
    final lease = server.lease;
    if (lease != null &&
        lease.$1 != deviceId &&
        lease.$2.isAfter(DateTime.now())) {
      return false;
    }
    server.lease = (deviceId, DateTime.now().add(const Duration(minutes: 2)));
    return true;
  }

  @override
  Future<void> releaseLease(String deviceId) async {
    await _call('releaseLease', write: true);
    server.lease = null;
  }

  @override
  Stream<List<RemoteDevice>> watchDevices({bool confirmedOnly = false}) =>
      _watch(
        () => server.devices.values.toList(),
        (l) => l.map((d) => '${d.id}${d.lastSeenAt}').join(),
      );

  @override
  Future<bool> deviceExists(String id) async {
    await _call('deviceExists');
    return server.devices.containsKey(id);
  }

  @override
  Future<void> putDevice(
    String id, {
    required String platform,
    required String appVersion,
    required Uint8List encryptedLabel,
  }) async {
    await _call('putDevice', write: true);
    _checkDevice(id);
    _check(encryptedLabel.length <= 1024, 'label size');
    _check(appVersion.isNotEmpty && appVersion.length <= 32, 'version');
    server.devices[id] = RemoteDevice(
      id: id,
      platform: platform,
      lastSeenAt: server.now(),
      encryptedLabel: encryptedLabel,
    );
    server._changed();
  }

  @override
  Future<void> touchDevice(String id) async {
    await _call('touchDevice', write: true);
    final old = server.devices[id];
    if (old == null) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'not-found');
    }
    server.devices[id] = RemoteDevice(
      id: id,
      platform: old.platform,
      lastSeenAt: server.now(),
      encryptedLabel: old.encryptedLabel,
    );
    server._changed();
  }

  @override
  Future<void> deleteDevice(String id) async {
    await _call('deleteDevice');
    server.devices.remove(id);
    server._changed();
  }

  Stream<T> _watch<T>(T Function() read, Object? Function(T) version) {
    late final StreamController<T> out;
    Object? seen;
    var sent = false;
    void push() {
      if (!_online || !_delivering) return;
      final value = read();
      final current = version(value);
      if (sent && current == seen) return;
      sent = true;
      seen = current;
      out.add(value);
    }

    out = StreamController<T>(
      onListen: () {
        _watchers.add(push);
        scheduleMicrotask(push);
      },
      onCancel: () => _watchers.remove(push),
    );
    return out.stream;
  }

  int get watchers => _watchers.length;

  @override
  Stream<List<RemoteDelta>> watchDeltas({DateTime? from}) =>
      _watch(() => _deltasFrom(from), (l) => l.map((d) => d.id).join());

  @override
  Stream<RemoteHead?> watchHead() =>
      _watch(() => server.head, (h) => h?.serverTime);
}
