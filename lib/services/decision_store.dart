import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:habitt/models/user_decisions.dart';
import 'package:habitt/services/goal_check_in_analyzer.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the [UserDecisions] of this device. `InsightsStore` and
/// `GoalCheckInStore` read and write them here, BackupProvider sends them along
/// with the habits and merges in what other devices send. It tells its
/// listeners when that changed something.
class DecisionStore extends ChangeNotifier {
  DecisionStore._(this._prefs);

  static final Expando<DecisionStore> _stores = Expando();

  /// The one store of [prefs].
  static DecisionStore of(SharedPreferences prefs) =>
      _stores[prefs] ??= DecisionStore._(prefs);

  static const String storageKey = 'user_decisions';

  /// When there last was something to send.
  static const String uploadKey = 'user_decisions_upload_marked_at';

  final SharedPreferences _prefs;

  /// The user decided something here, so it should be sent.
  VoidCallback? onEdited;

  String? _text;
  UserDecisions _value = const UserDecisions();

  UserDecisions get value {
    final text = _prefs.getString(storageKey);
    if (text == null) {
      _carryOver();
    } else if (text != _text) {
      _text = text;
      _value = _read(text);
    }
    return _value;
  }

  static UserDecisions _read(String text) {
    try {
      return UserDecisions.fromMap(jsonDecode(text)) ?? const UserDecisions();
    } on FormatException {
      return const UserDecisions();
    }
  }

  /// False when nothing changed.
  bool _save(UserDecisions next) {
    final text = jsonEncode(next.toMap());
    if (text == _text) return false;
    _text = text;
    _value = next;
    _prefs.setString(storageKey, text);
    return true;
  }

  // ─── Decided here ─────────────────────────────────────────

  void update(UserDecisions Function(UserDecisions now) change) {
    if (!_save(change(value))) return;
    sendAgain();
    onEdited?.call();
  }

  /// [now], or just after [replaced]: what the user chose last always holds
  /// here, also against a device whose clock is a bit ahead.
  static DateTime stamp(DateTime now, DateTime? replaced) {
    final utc = now.toUtc();
    return replaced == null || utc.isAfter(replaced)
        ? utc
        : replaced.add(const Duration(milliseconds: 1));
  }

  // ─── Sync ─────────────────────────────────────────────────

  /// What to send, or null when there is nothing.
  UserDecisions? get forUpload => value.isEmpty ? null : value;

  UserDecisions? changedSince(DateTime time) =>
      _markedAt?.isAfter(time) == true ? forUpload : null;

  /// The latest change this device knows of.
  DateTime? get lastChange {
    final marked = _markedAt, last = value.lastChange;
    return marked == null || (last != null && last.isAfter(marked))
        ? last
        : marked;
  }

  DateTime? get _markedAt {
    final us = _prefs.getInt(uploadKey);
    return us == null ? null : DateTime.fromMicrosecondsSinceEpoch(us);
  }

  /// The next upload has to carry them, changed or not.
  void sendAgain() =>
      _prefs.setInt(uploadKey, DateTime.now().microsecondsSinceEpoch);

  /// Merges what another device or a file has. [full]: a complete backup. What
  /// that is missing goes up again: this device had it before joining, or an
  /// older app version wrote the backup.
  bool merge(UserDecisions? incoming, {required bool full, DateTime? now}) {
    final theirs = incoming?.withoutFuture(now ?? DateTime.now());
    if (full && _lacksOurs(theirs)) sendAgain();
    return theirs != null && _apply(value.merge(theirs));
  }

  bool _lacksOurs(UserDecisions? theirs) {
    if (value.isEmpty) return false;
    if (theirs == null || theirs.format < UserDecisions.currentFormat) {
      return true;
    }
    // theirs first, so the order of the entries is the same
    return jsonEncode(theirs.merge(value).toMap()) !=
        jsonEncode(theirs.toMap());
  }

  /// The user keeps the other side's data. Without decisions in it the ones
  /// here stay, for the habits there are now.
  bool replace(
    UserDecisions? incoming, {
    required Set<int> habitIds,
    DateTime? now,
  }) {
    final changed = _apply(
      incoming == null
          ? value.onlyFor(habitIds)
          : incoming.withoutFuture(now ?? DateTime.now()),
    );
    if ((incoming?.format ?? 0) < UserDecisions.currentFormat &&
        !value.isEmpty) {
      sendAgain();
    }
    return changed;
  }

  bool _apply(UserDecisions next) {
    value; // what is stored, to compare with
    if (!_save(next)) return false;
    notifyListeners();
    return true;
  }

  // ─── Opening the app ──────────────────────────────────────

  /// Once the habits are loaded: corrects times from a wrong clock and drops
  /// what nobody needs any more. [habitIds] also has the ones in the trash.
  void tidy(Set<int> habitIds, {DateTime? now}) {
    final time = now ?? DateTime.now();
    final before = value;
    final corrected = before.withClockAt(time);
    final wasWrong =
        jsonEncode(corrected.toMap()) != jsonEncode(before.toMap());
    if (_apply(corrected.cleanedUp(time, habitIds)) && wasWrong) sendAgain();
  }

  // ─── Older versions ───────────────────────────────────────

  static const _cooldown = Duration(days: 14);

  /// Reads what versions before this one stored under many keys, once. Those
  /// stay for going back to such a version.
  void _carryOver() {
    List<String> list(String key) {
      try {
        return _prefs.getStringList(key) ?? const [];
      } catch (_) {
        return const [];
      }
    }

    String? string(String key) {
      final value = _prefs.get(key);
      return value is String ? value : null;
    }

    Object? json(String? text) {
      try {
        return text == null ? null : jsonDecode(text);
      } on FormatException {
        return null;
      }
    }

    // stored in local time, some of it only as a date
    String? time(String? text) =>
        DateTime.tryParse(text ?? '')?.toUtc().toIso8601String();

    final goals = <String, Object>{};
    for (final key in _prefs.getKeys()) {
      for (final direction in GoalDirection.values) {
        final match = RegExp(
          '^goal_check_in_cooldown_(-?\\d+)_${direction.name}\$',
        ).firstMatch(key);
        final end = match == null ? null : DateTime.tryParse(string(key) ?? '');
        if (end == null) continue;
        goals['${match!.group(1)}|${direction.name}'] = {
          'on': true,
          'at': end.subtract(_cooldown).toUtc().toIso8601String(),
        };
      }
    }

    final cards = <String, Map<String, Object?>>{};
    for (final e in list('insights_card_first_shown')) {
      final cut = e.lastIndexOf('|');
      if (cut < 0 || !isSharedCard(e)) continue;
      cards[e.substring(0, cut)] = {'first': time(e.substring(cut + 1))};
    }
    for (final id in list('insights_cards_closed').where(isSharedCard)) {
      // before the first shown day was noted
      final card =
          cards[id] ??= {'first': DateTime.now().toUtc().toIso8601String()};
      card['closed'] = true;
    }

    final read =
        UserDecisions.fromMap({
          'format': UserDecisions.currentFormat,
          'focus': json(string('insights_focus')),
          'results': [for (final e in list('insights_focus_results')) json(e)],
          'notNow': {
            for (final e in list('insights_focus_not_now'))
              if (e.split('|') case [final habit, final reason, final at])
                '$habit|$reason': at,
          },
          'nudges': {
            for (final e in list('insights_nudges'))
              if (e.split('|') case [final habit, final on, final at])
                habit: {'on': on == '1', 'at': at},
          },
          'goals': goals,
          'goalSheetShown': time(string('goal_check_in_last_shown')),
          'ideas': {
            for (final e in list('insights_focus_offers'))
              if (e.split('|') case [final week, final opened])
                week: opened == '1',
          },
          'cards': cards,
        })!;
    _save(read);
    if (!read.isEmpty) sendAgain();
  }

  /// Whether other devices should know about the Home card [id]. "New" on
  /// recaps and connections stays per device.
  static bool isSharedCard(String id) =>
      id.startsWith('focus:') || id.startsWith('result:');
}
