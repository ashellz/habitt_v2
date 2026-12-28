import 'dart:convert';

import 'package:habitt/services/goal_check_in_store.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/util/date_key.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the user has already seen or dismissed, and what they decided: the
/// focus, its results, "Not now" and the nudge switches. On this device only,
/// not synced and not in backups. Decisions carry the time they were made and
/// name habit and reason, so they can be merged between devices later.
class InsightsStore {
  InsightsStore(this._prefs, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const String _kRecapSeen = 'insights_recap_seen';
  static const String _kConnectionsSeen = 'insights_connections_seen';
  static const String _kCardsClosed = 'insights_cards_closed';
  static const String _kCardFirstShown = 'insights_card_first_shown';
  static const String _kFocus = 'insights_focus';
  static const String _kFocusResults = 'insights_focus_results';
  static const String _kFocusNotNow = 'insights_focus_not_now';
  static const String _kFocusOffers = 'insights_focus_offers';
  static const String _kNudges = 'insights_nudges';

  /// A Home card nobody reacts to goes away after this many days.
  static const int cardDays = 14;

  // old entries are only needed while their news could still show
  static const int _maxCardEntries = 40;

  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  /// Answers to goal suggestions, shared with the weekly check-in.
  late final GoalCheckInStore goals = GoalCheckInStore(_prefs, clock: _clock);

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

  // ─── Focus ────────────────────────────────────────────────

  static const int maxResults = 12;

  /// "Not now", and a focus that just ended, hide the same idea this long.
  static const int hiddenDays = 28;

  /// The running focus, also one that is over but not concluded yet.
  Focus? get focus => _read(_prefs.getString(_kFocus), Focus.fromJson);

  /// Newest first.
  List<FocusResult> get focusResults => [
    for (final e in (_prefs.getStringList(_kFocusResults) ?? const []).reversed)
      if (_read(e, FocusResult.fromJson) case final result?) result,
  ];

  Focus startFocus(int habitId, FocusReason reason) {
    final now = _clock();
    final focus = Focus(
      habitId: habitId,
      reason: reason,
      start: DateTime(now.year, now.month, now.day),
      decidedAt: now,
    );
    _prefs.setString(_kFocus, jsonEncode(focus.toJson()));
    // ignored suggestions count again from here
    _prefs.remove(_kFocusOffers);
    return focus;
  }

  void clearFocus() => _prefs.remove(_kFocus);

  /// Ends the focus with [result].
  void concludeFocus(FocusResult result) {
    _saveResults([
      ...focusResults.reversed.where((r) => r.key != result.key),
      result,
    ]);
    clearFocus();
  }

  void markResultSeen(String key) => _saveResults([
    for (final r in focusResults.reversed) r.key == key ? r.asSeen() : r,
  ]);

  void _saveResults(List<FocusResult> oldestFirst) =>
      _prefs.setStringList(_kFocusResults, [
        for (final r in oldestFirst.skip(
          oldestFirst.length > maxResults ? oldestFirst.length - maxResults : 0,
        ))
          jsonEncode(r.toJson()),
      ]);

  void focusNotNow(int habitId, FocusReason reason) =>
      _putDecision(_kFocusNotNow, '$habitId|${reason.name}');

  bool focusHidden(int habitId, FocusReason reason) {
    final today = _clock();
    // a date ahead can only come from a clock moved ahead and back
    bool recent(DateTime? since) {
      if (since == null) return false;
      final days = calendarDaysBetween(since, today);
      return days >= 0 && days < hiddenDays;
    }

    return recent(
          _decision(_kFocusNotNow, '$habitId|${reason.name}')?.toLocal(),
        ) ||
        focusResults.any(
          (r) => r.habitId == habitId && r.reason == reason && recent(r.end),
        );
  }

  // ─── Focus suggestions on Home ────────────────────────────

  /// After this many in a row that nobody opened, suggestions stay in
  /// Insights until a focus is started.
  static const int maxIgnored = 2;

  // `week|opened`, oldest first
  List<String> get _offers => _prefs.getStringList(_kFocusOffers) ?? const [];

  /// Whether Home may still suggest something in the week of [week].
  bool focusOffersAllowed(DateTime week) {
    final key = dateKey(week);
    final past = [
      for (final e in _offers)
        if (!e.startsWith('$key|')) e,
    ];
    final last = past.skip(
      past.length > maxIgnored ? past.length - maxIgnored : 0,
    );
    return last.length < maxIgnored || last.any((e) => e.endsWith('|1'));
  }

  void noteFocusOffer(DateTime week, {bool opened = false}) {
    final key = dateKey(week);
    final wasOpened = _offers.contains('$key|1');
    if (_offers.contains('$key|0') && !opened || wasOpened) return;
    final list = [
      for (final e in _offers)
        if (!e.startsWith('$key|')) e,
      '$key|${opened ? 1 : 0}',
    ];
    _prefs.setStringList(
      _kFocusOffers,
      list.length > maxIgnored + 1
          ? list.sublist(list.length - maxIgnored - 1)
          : list,
    );
  }

  // ─── Nudges ───────────────────────────────────────────────

  /// Habits with "Remind me after a miss" on.
  Set<int> get nudgedHabits => nudgedHabitsIn(_prefs);

  static Set<int> nudgedHabitsIn(SharedPreferences prefs) => {
    for (final e in prefs.getStringList(_kNudges) ?? const <String>[])
      if (e.split('|') case [final id, '1', _])
        if (int.tryParse(id) case final id?) id,
  };

  void setNudge(int habitId, bool on) {
    final list = [
      for (final e in _prefs.getStringList(_kNudges) ?? const <String>[])
        if (!e.startsWith('$habitId|')) e,
      '$habitId|${on ? 1 : 0}|${_clock().toUtc().toIso8601String()}',
    ];
    _prefs.setStringList(_kNudges, list);
  }

  // ─── Stored decisions ─────────────────────────────────────

  // `what|time`, one per what
  void _putDecision(String key, String what) => _prefs.setStringList(key, [
    for (final e in _prefs.getStringList(key) ?? const <String>[])
      if (!e.startsWith('$what|')) e,
    '$what|${_clock().toUtc().toIso8601String()}',
  ]);

  DateTime? _decision(String key, String what) {
    for (final e in _prefs.getStringList(key) ?? const <String>[]) {
      if (e.startsWith('$what|')) return DateTime.tryParse(e.split('|').last);
    }
    return null;
  }

  /// Null for anything that can't be read, such as data of a newer version.
  static T? _read<T>(String? json, T Function(Map<String, dynamic>) parse) {
    if (json == null) return null;
    try {
      return parse(jsonDecode(json) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
