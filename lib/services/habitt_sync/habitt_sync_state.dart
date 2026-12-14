import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// What the user wants to keep when this device and the synced data differ.
enum KeepChoice { both, synced, thisDevice }

/// How far this device's copy has got, saved as one JSON value so that a
/// killed app never leaves half of it behind. Belongs to one account and one
/// set of keys ([vault]); for any other it starts empty.
class HabittSyncState {
  HabittSyncState._(this._prefs, this.vault);

  static const prefKey = 'habitt_sync_state';

  final SharedPreferences _prefs;
  final String vault;

  /// The synced data set this device is part of. Null until its first sync is
  /// finished (or was never answered): nothing is uploaded before.
  String? resetId;

  /// Set while a data set of this device is being published, to recognise it
  /// if the answer got lost.
  String? publishingResetId;

  /// The answer to "Which data do you want to keep?", until it's carried out.
  KeepChoice? answer;

  /// The last full backup this device contains.
  String? backupId;

  /// Server time of the newest applied change.
  DateTime? cursor;

  /// Applied changes around [cursor], with their server time when known.
  Map<String, DateTime?> applied = {};

  /// Local changes after this (device clock) still have to be uploaded.
  DateTime? uploadedUpTo;

  /// Everything has to go up as a full backup, e.g. after importing habits
  /// with an old date.
  bool publishAll = false;

  /// This device is in the account's device list.
  bool registered = false;
  DateTime? registeredAt;

  /// The last time everything was in sync.
  DateTime? lastSynced;

  static HabittSyncState load(SharedPreferences prefs, String vault) {
    final state = HabittSyncState._(prefs, vault);
    try {
      final raw = prefs.getString(prefKey);
      if (raw == null) return state;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      if (map['vault'] != vault) return state;
      state
        ..resetId = map['resetId'] as String?
        ..publishingResetId = map['publishingResetId'] as String?
        ..answer = KeepChoice.values.asNameMap()[map['answer']]
        ..backupId = map['backupId'] as String?
        ..cursor = _time(map['cursor'])
        ..applied = {
          for (final e in (map['applied'] as Map? ?? {}).entries)
            e.key as String: _time(e.value),
        }
        ..uploadedUpTo = _time(map['uploadedUpTo'])
        ..publishAll = map['publishAll'] == true
        ..registered = map['registered'] == true
        ..registeredAt = _time(map['registeredAt'])
        ..lastSynced = _time(map['lastSynced']);
      return state;
    } catch (_) {
      // Unreadable: start over. The first sync then compares both sides and
      // asks if they differ, so nothing can be lost.
      return HabittSyncState._(prefs, vault);
    }
  }

  static DateTime? _time(Object? micros) =>
      micros is int
          ? DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true)
          : null;

  static Future<void> clear(SharedPreferences prefs) => prefs.remove(prefKey);

  /// Drops the applied changes far enough behind [cursor] to never be listed
  /// again. One without a time yet is kept.
  void pruneApplied(Duration slack) {
    final limit = cursor?.subtract(slack);
    if (limit == null) return;
    applied.removeWhere((_, time) => time != null && time.isBefore(limit));
  }

  Future<void> save() => _prefs.setString(
    prefKey,
    jsonEncode({
      'vault': vault,
      'resetId': resetId,
      'publishingResetId': publishingResetId,
      'answer': answer?.name,
      'backupId': backupId,
      'cursor': cursor?.microsecondsSinceEpoch,
      'applied': {
        for (final e in applied.entries) e.key: e.value?.microsecondsSinceEpoch,
      },
      'uploadedUpTo': uploadedUpTo?.microsecondsSinceEpoch,
      'publishAll': publishAll,
      'registered': registered,
      'registeredAt': registeredAt?.microsecondsSinceEpoch,
      'lastSynced': lastSynced?.microsecondsSinceEpoch,
    }),
  );

  /// Back to before the first sync, e.g. when the local data was replaced by
  /// hand: the next sync compares and asks again.
  Future<void> forgetData() {
    resetId = null;
    publishingResetId = null;
    answer = null;
    backupId = null;
    cursor = null;
    applied = {};
    uploadedUpTo = null;
    publishAll = false;
    return save();
  }
}
