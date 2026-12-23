import 'package:habitt/util/date_key.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the user has already seen, dismissed or hidden. On this device only,
/// like the support flags: not synced and not in backups.
class InsightsStore {
  InsightsStore(this._prefs, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const String _kRecapSeen = 'insights_recap_seen';
  static const String _kConnectionsSeen = 'insights_connections_seen';
  static const String _kCardsClosed = 'insights_cards_closed';
  static const String _kCardFirstShown = 'insights_card_first_shown';
  static const String _kHiddenPairs = 'insights_hidden_pairs';

  /// A Home card nobody reacts to goes away after this many days.
  static const int cardDays = 14;

  // old entries are only needed while their news could still show
  static const int _maxCardEntries = 40;

  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  Set<String> _set(String key) => (_prefs.getStringList(key) ?? []).toSet();

  void _add(String key, Iterable<String> values, {int? max}) {
    final list = _prefs.getStringList(key) ?? [];
    final fresh = values.where((v) => !list.contains(v)).toList();
    if (fresh.isEmpty) return;
    var next = [...list, ...fresh];
    if (max != null && next.length > max) {
      next = next.sublist(next.length - max);
    }
    _prefs.setStringList(key, next);
  }

  // ─── Seen ─────────────────────────────────────────────────

  bool recapSeen(String recapKey) => _prefs.getString(_kRecapSeen) == recapKey;

  void markRecapSeen(String recapKey) =>
      _prefs.setString(_kRecapSeen, recapKey);

  bool connectionSeen(String pairKey) =>
      _set(_kConnectionsSeen).contains(pairKey);

  void markConnectionsSeen(Iterable<String> pairKeys) =>
      _add(_kConnectionsSeen, pairKeys);

  // ─── Home card ────────────────────────────────────────────

  /// Whether the card for [id] may still show: not closed, and first shown
  /// less than [cardDays] days ago.
  bool cardAllowed(String id) {
    if (_set(_kCardsClosed).contains(id)) return false;
    final since = _firstShown(id);
    if (since == null) return true;
    final days = calendarDaysBetween(since, _clock());
    // shown "in the future" can only come from a clock moved ahead and back
    return days < cardDays;
  }

  void noteCardShown(String id) {
    final since = _firstShown(id);
    if (since != null && calendarDaysBetween(since, _clock()) >= 0) return;
    final list =
        (_prefs.getStringList(_kCardFirstShown) ?? [])
            .where((e) => !e.startsWith('$id|'))
            .toList()
          ..add('$id|${dateKey(_clock())}');
    _prefs.setStringList(
      _kCardFirstShown,
      list.length > _maxCardEntries
          ? list.sublist(list.length - _maxCardEntries)
          : list,
    );
  }

  /// Dismissed or opened.
  void closeCard(String id) => _add(_kCardsClosed, [id], max: _maxCardEntries);

  DateTime? _firstShown(String id) {
    for (final e in _prefs.getStringList(_kCardFirstShown) ?? const []) {
      if (e.startsWith('$id|')) return DateTime.tryParse(e.split('|').last);
    }
    return null;
  }

  // ─── Hidden connections ───────────────────────────────────

  Set<String> get hiddenPairs => _set(_kHiddenPairs);

  void hidePair(String pairKey) => _add(_kHiddenPairs, [pairKey]);

  void showAllPairs() => _prefs.remove(_kHiddenPairs);
}
