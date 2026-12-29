import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:habitt/util/date_key.dart';

/// An answer that can be taken back, and when it was given.
typedef Answer = ({bool on, DateTime at});

/// When a Home card first showed, and whether it was closed or opened.
typedef CardState = ({DateTime first, bool closed});

/// A picked focus. [reason] is the stored name, which a later version may have
/// new ones of.
@immutable
class FocusPick {
  const FocusPick({
    required this.habitId,
    required this.reason,
    required this.start,
    required this.at,
    this.stoppedAt,
  });

  final int habitId;
  final String reason;

  /// Its first day.
  final DateTime start;
  final DateTime at;

  /// Only in [UserDecisions.stopped].
  final DateTime? stoppedAt;

  /// The same on every device, and another one when the same habit is picked
  /// again on the same day.
  String get id => _focusId(habitId, start, at);

  FocusPick stopped(DateTime time) => FocusPick(
    habitId: habitId,
    reason: reason,
    start: start,
    at: at,
    stoppedAt: time,
  );

  Map<String, dynamic> toMap() => {
    'habit': habitId,
    'reason': reason,
    'start': dateKey(start),
    'at': _iso(at),
    if (stoppedAt != null) 'stoppedAt': _iso(stoppedAt!),
  };

  static FocusPick? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final habit = raw['habit'], reason = raw['reason'];
    final start = _date(raw['start']), at = _time(raw['at']);
    if (habit is! int || reason is! String || start == null || at == null) {
      return null;
    }
    return FocusPick(
      habitId: habit,
      reason: reason,
      start: start,
      at: at,
      stoppedAt: _time(raw['stoppedAt']),
    );
  }

  int compareTo(FocusPick other) {
    for (final by in [
      at.compareTo(other.at),
      habitId.compareTo(other.habitId),
      reason.compareTo(other.reason),
      start.compareTo(other.start),
    ]) {
      if (by != 0) return by;
    }
    return 0;
  }
}

/// The saved numbers of a focus that is over, as they are stored
/// (`FocusResult.toJson`).
@immutable
class StoredResult {
  const StoredResult._(this.json, this.start, this.at);

  final Map<String, dynamic> json;
  final DateTime start;
  final DateTime at;

  int get habitId => json['habit'] as int;
  bool get seen => json['seen'] as bool;

  /// [FocusPick.id] of its focus.
  String get id => _focusId(habitId, start, at);

  StoredResult withSeen(bool seen) =>
      StoredResult._({...json, 'seen': seen}, start, at);

  /// Null when anything it needs is missing.
  static StoredResult? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final start = _date(raw['start']), at = _time(raw['at']);
    final days = raw['days'];
    bool number(String key) => raw[key] == null || raw[key] is num;
    if (raw['habit'] is! int ||
        raw['name'] is! String ||
        raw['icon'] is! String ||
        raw['reason'] is! String ||
        start == null ||
        at == null ||
        days is! List ||
        days.any((d) => d is! String) ||
        raw['done'] is! int ||
        raw['planned'] is! int ||
        raw['logged'] is! int ||
        !number('others') ||
        !number('before') ||
        !number('othersBefore')) {
      return null;
    }
    return StoredResult._(
      {
        for (final key in const [
          'habit',
          'name',
          'icon',
          'reason',
          'done',
          'planned',
          'logged',
          'others',
          'before',
          'othersBefore',
        ])
          key: raw[key],
        'days': days.cast<String>().toList(),
        'start': dateKey(start),
        'at': _iso(at),
        'seen': raw['seen'] == true,
      },
      start,
      at,
    );
  }

  /// Of the same focus: the one that knew more days, seen on either.
  StoredResult merge(StoredResult other) {
    var by = (json['logged'] as int).compareTo(other.json['logged'] as int);
    if (by == 0) {
      by = (json['done'] as int).compareTo(other.json['done'] as int);
    }
    if (by == 0) by = _text.compareTo(other._text);
    return (by >= 0 ? this : other).withSeen(seen || other.seen);
  }

  String get _text => jsonEncode(withSeen(false).json);

  static int compare(StoredResult a, StoredResult b) {
    for (final by in [
      a.start.compareTo(b.start),
      a.habitId.compareTo(b.habitId),
      a.at.compareTo(b.at),
    ]) {
      if (by != 0) return by;
    }
    return 0;
  }
}

/// What the user decided in Insights and the goal check-in, as it travels with
/// the habits and is stored on the device. Every time is UTC and says when
/// something was decided; how long it counts is worked out from that.
///
/// Merging is the same in any order and however often. That is why nothing is
/// dropped for contradicting something else: [results] and [running] leave it
/// out. See docs/backup_system.md.
@immutable
class UserDecisions {
  const UserDecisions({
    this.format = currentFormat,
    this.focus,
    this.stopped = const [],
    this.storedResults = const [],
    this.notNow = const {},
    this.nudges = const {},
    this.goals = const {},
    this.goalSheetShown,
    this.ideas = const {},
    this.cards = const {},
  });

  /// Only grows, and what the fields mean never changes.
  static const int currentFormat = 1;

  static const int maxResults = 12;
  static const int _maxStoredResults = 24;
  static const int _maxStopped = 12;
  static const int _maxIdeas = 3;
  static const int _maxCards = 40;

  static const int focusDays = 14;

  /// How long an answer nobody needs any more stays.
  static const int keptDays = 60;

  /// A time further ahead than this comes from a wrong clock.
  static const Duration maxAhead = Duration(days: 1);

  /// The one it was read from, [currentFormat] for the ones made here.
  final int format;

  /// The last pick, also when it was stopped or is over. See [running].
  final FocusPick? focus;

  /// Every stopped one, oldest first, so none gets a result from a device that
  /// didn't know.
  final List<FocusPick> stopped;

  /// Oldest first, also ones that don't count. See [results].
  final List<StoredResult> storedResults;

  /// By `habit|reason`.
  final Map<String, DateTime> notNow;

  /// "Remind me after a miss", by habit.
  final Map<int, Answer> nudges;

  /// Goal suggestions, by `habit|direction`. Off after Undo.
  final Map<String, Answer> goals;
  final DateTime? goalSheetShown;

  /// Whether the focus idea of a week was opened, by its Monday.
  final Map<String, bool> ideas;

  /// Home cards of focus ideas and results, by id.
  final Map<String, CardState> cards;

  // ─── What counts ──────────────────────────────────────────

  /// The last pick unless it was stopped or has a result.
  FocusPick? get running {
    final pick = focus;
    if (pick == null ||
        stopped.any((s) => s.id == pick.id) ||
        storedResults.any((r) => r.id == pick.id)) {
      return null;
    }
    return pick;
  }

  /// Newest first. Without those of a focus that was stopped, or that another
  /// one was picked during: only one can run.
  List<StoredResult> get results {
    final stops = {for (final s in stopped) s.id};
    final picks = [
      if (focus case final f?) (f.start, f.at),
      for (final s in stopped) (s.start, s.at),
      for (final r in storedResults) (r.start, r.at),
    ];
    return [
      for (final r in storedResults.reversed)
        if (!stops.contains(r.id) &&
            !picks.any(
              (p) =>
                  p.$2.isAfter(r.at) &&
                  p.$1.isBefore(addCalendarDays(r.start, focusDays)),
            ))
          r,
    ].take(maxResults).toList();
  }

  bool get isEmpty =>
      focus == null &&
      stopped.isEmpty &&
      storedResults.isEmpty &&
      notNow.isEmpty &&
      nudges.isEmpty &&
      goals.isEmpty &&
      goalSheetShown == null &&
      ideas.isEmpty &&
      cards.isEmpty;

  /// The latest time in here.
  DateTime? get lastChange {
    DateTime? last;
    for (final time in [
      focus?.at,
      goalSheetShown,
      for (final s in stopped) s.stoppedAt,
      ...notNow.values,
      for (final a in nudges.values) a.at,
      for (final a in goals.values) a.at,
      for (final c in cards.values) c.first,
    ]) {
      last = _latest(last, time);
    }
    return last;
  }

  // ─── Changing ─────────────────────────────────────────────

  /// A copy with the given parts, cut to what is kept.
  UserDecisions copyWith({
    FocusPick? focus,
    List<FocusPick>? stopped,
    List<StoredResult>? storedResults,
    Map<String, DateTime>? notNow,
    Map<int, Answer>? nudges,
    Map<String, Answer>? goals,
    DateTime? goalSheetShown,
    Map<String, bool>? ideas,
    Map<String, CardState>? cards,
  }) => UserDecisions(
    focus: focus ?? this.focus,
    stopped: _last(stopped ?? this.stopped, _maxStopped, (a, b) {
      return a.compareTo(b);
    }),
    storedResults: _last(
      storedResults ?? this.storedResults,
      _maxStoredResults,
      StoredResult.compare,
    ),
    notNow: notNow ?? this.notNow,
    nudges: nudges ?? this.nudges,
    goals: goals ?? this.goals,
    goalSheetShown: goalSheetShown ?? this.goalSheetShown,
    ideas: Map.fromEntries(
      _last(
        (ideas ?? this.ideas).entries.toList(),
        _maxIdeas,
        (a, b) => a.key.compareTo(b.key),
      ),
    ),
    cards: Map.fromEntries(
      _last((cards ?? this.cards).entries.toList(), _maxCards, (a, b) {
        final by = a.value.first.compareTo(b.value.first);
        return by != 0 ? by : a.key.compareTo(b.key);
      }),
    ),
  );

  static List<T> _last<T>(List<T> all, int max, int Function(T, T) compare) {
    final sorted = [...all]..sort(compare);
    return sorted.sublist(math.max(0, sorted.length - max));
  }

  UserDecisions merge(UserDecisions other) {
    final a = focus, b = other.focus;
    return copyWith(
      focus:
          a == null || b == null
              ? a ?? b
              : a.compareTo(b) >= 0
              ? a
              : b,
      stopped:
          _merge(
            {for (final s in stopped) s.id: s},
            {for (final s in other.stopped) s.id: s},
            // stopped on both: the first time, then by reason
            (x, y) {
              final by = x.stoppedAt!.compareTo(y.stoppedAt!);
              if (by != 0) return by < 0 ? x : y;
              return x.reason.compareTo(y.reason) >= 0 ? x : y;
            },
          ).values.toList(),
      storedResults:
          _merge(
            {for (final r in storedResults) r.id: r},
            {for (final r in other.storedResults) r.id: r},
            (x, y) => x.merge(y),
          ).values.toList(),
      notNow: _merge(notNow, other.notNow, (x, y) => _latest(x, y)!),
      // in doubt no reminder, and no question asked twice
      nudges: _merge(nudges, other.nudges, (x, y) => _later(x, y, tie: false)),
      goals: _merge(goals, other.goals, (x, y) => _later(x, y, tie: true)),
      goalSheetShown: _latest(goalSheetShown, other.goalSheetShown),
      ideas: _merge(ideas, other.ideas, (x, y) => x || y),
      cards: _merge(
        cards,
        other.cards,
        (x, y) => (
          first: x.first.isBefore(y.first) ? x.first : y.first,
          closed: x.closed || y.closed,
        ),
      ),
    )._withFormat(math.min(format, other.format));
  }

  static Map<K, V> _merge<K, V>(
    Map<K, V> a,
    Map<K, V> b,
    V Function(V, V) both,
  ) => {
    ...a,
    for (final e in b.entries)
      e.key: a.containsKey(e.key) ? both(a[e.key] as V, e.value) : e.value,
  };

  static Answer _later(Answer x, Answer y, {required bool tie}) {
    final by = x.at.compareTo(y.at);
    if (by != 0) return by > 0 ? x : y;
    return x.on == tie ? x : y;
  }

  static DateTime? _latest(DateTime? a, DateTime? b) =>
      a == null || (b != null && b.isAfter(a)) ? b : a;

  // ─── Clocks and cleaning up ───────────────────────────────

  /// Without what another device dated too far ahead of [now].
  UserDecisions withoutFuture(DateTime now) {
    final limit = now.toUtc().add(maxAhead);
    bool ok(DateTime? time) => time == null || !time.isAfter(limit);
    bool pickOk(FocusPick p) => ok(p.at) && ok(p.start) && ok(p.stoppedAt);
    final pick = focus;
    return UserDecisions(
      format: format,
      focus: pick != null && pickOk(pick) ? pick : null,
      stopped: stopped.where(pickOk).toList(),
      storedResults:
          storedResults.where((r) => ok(r.at) && ok(r.start)).toList(),
      notNow: _where(notNow, (_, at) => ok(at)),
      nudges: _where(nudges, (_, a) => ok(a.at)),
      goals: _where(goals, (_, a) => ok(a.at)),
      goalSheetShown: ok(goalSheetShown) ? goalSheetShown : null,
      ideas: _where(ideas, (week, _) => ok(DateTime.parse(week))),
      cards: _where(cards, (_, c) => ok(c.first)),
    );
  }

  /// This device's clock was ahead and has been corrected: what it dated too
  /// far ahead of [now] was decided now.
  UserDecisions withClockAt(DateTime now) {
    final utc = now.toUtc();
    final limit = utc.add(maxAhead);
    DateTime fix(DateTime time) => time.isAfter(limit) ? utc : time;
    final today = DateTime(now.year, now.month, now.day);
    FocusPick fixPick(FocusPick p) => FocusPick(
      habitId: p.habitId,
      reason: p.reason,
      start: p.start.isAfter(limit) ? today : p.start,
      at: fix(p.at),
      stoppedAt: p.stoppedAt == null ? null : fix(p.stoppedAt!),
    );
    return UserDecisions(
      format: format,
      focus: focus == null ? null : fixPick(focus!),
      stopped: [for (final s in stopped) fixPick(s)],
      // one from days that haven't come yet can't be told from now
      storedResults:
          storedResults
              .where((r) => !r.at.isAfter(limit) && !r.start.isAfter(limit))
              .toList(),
      notNow: notNow.map((k, at) => MapEntry(k, fix(at))),
      nudges: nudges.map((k, a) => MapEntry(k, (on: a.on, at: fix(a.at)))),
      goals: goals.map((k, a) => MapEntry(k, (on: a.on, at: fix(a.at)))),
      goalSheetShown: goalSheetShown == null ? null : fix(goalSheetShown!),
      ideas: _where(ideas, (w, _) => !DateTime.parse(w).isAfter(limit)),
      cards: cards.map(
        (k, c) => MapEntry(k, (first: fix(c.first), closed: c.closed)),
      ),
    );
  }

  /// Without what stopped counting long ago, and without old choices about
  /// habits that are gone for good. [habitIds] are all there are, also those
  /// in the trash.
  UserDecisions cleanedUp(DateTime now, Set<int> habitIds) {
    final oldest = now.toUtc().subtract(const Duration(days: keptDays));
    bool old(DateTime at) => at.isBefore(oldest);
    final pick = focus;
    return UserDecisions(
      format: format,
      focus:
          pick != null && old(pick.at) && !habitIds.contains(pick.habitId)
              ? null
              : pick,
      stopped: stopped,
      storedResults: storedResults,
      notNow: _where(notNow, (_, at) => !old(at)),
      nudges: _where(nudges, (id, a) => habitIds.contains(id) || !old(a.at)),
      goals: _where(goals, (_, a) => !old(a.at)),
      goalSheetShown: goalSheetShown,
      ideas: ideas,
      cards: cards,
    );
  }

  /// Without choices about other habits than [habitIds]. Results stay.
  UserDecisions onlyFor(Set<int> habitIds) {
    bool has(String key) => habitIds.contains(int.parse(key.split('|').first));
    final pick = focus;
    return UserDecisions(
      format: format,
      focus: pick != null && habitIds.contains(pick.habitId) ? pick : null,
      stopped: stopped,
      storedResults: storedResults,
      notNow: _where(notNow, (key, _) => has(key)),
      nudges: _where(nudges, (id, _) => habitIds.contains(id)),
      goals: _where(goals, (key, _) => has(key)),
      goalSheetShown: goalSheetShown,
      ideas: ideas,
      cards: cards,
    );
  }

  static Map<K, V> _where<K, V>(Map<K, V> map, bool Function(K, V) keep) => {
    for (final e in map.entries)
      if (keep(e.key, e.value)) e.key: e.value,
  };

  // ─── Stored ───────────────────────────────────────────────

  /// In a fixed order, so the same decisions are the same text.
  Map<String, dynamic> toMap() => {
    'format': currentFormat,
    if (focus != null) 'focus': focus!.toMap(),
    if (stopped.isNotEmpty) 'stopped': [for (final s in stopped) s.toMap()],
    if (storedResults.isNotEmpty)
      'results': [for (final r in storedResults) r.json],
    if (notNow.isNotEmpty) 'notNow': _sorted(notNow, _iso),
    if (nudges.isNotEmpty) 'nudges': _sorted(nudges, _answerMap),
    if (goals.isNotEmpty) 'goals': _sorted(goals, _answerMap),
    if (goalSheetShown != null) 'goalSheetShown': _iso(goalSheetShown!),
    if (ideas.isNotEmpty) 'ideas': _sorted(ideas, (opened) => opened),
    if (cards.isNotEmpty)
      'cards': _sorted(
        cards,
        (c) => {'first': _iso(c.first), 'closed': c.closed},
      ),
  };

  static Map<String, dynamic> _answerMap(Answer a) => {
    'on': a.on,
    'at': _iso(a.at),
  };

  static Map<String, Object> _sorted<K, V>(
    Map<K, V> map,
    Object Function(V) write,
  ) {
    final text = {for (final e in map.entries) '${e.key}': write(e.value)};
    return {for (final key in text.keys.toList()..sort()) key: text[key]!};
  }

  /// Null when [raw] isn't this at all. What can't be read is left out by
  /// itself. Never throws: the habits next to it have to arrive.
  static UserDecisions? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final format = raw['format'];

    List<T> list<T>(String key, T? Function(Object?) read) => [
      if (raw[key] case final List items)
        for (final e in items)
          if (read(e) case final T value) value,
    ];
    Map<String, V> map<V extends Object>(
      String key,
      V? Function(String key, Object? value) read,
    ) => {
      if (raw[key] case final Map items)
        for (final e in items.entries)
          if (e.key case final String k)
            if (read(k, e.value) case final V value) k: value,
    };

    return UserDecisions(
      focus: FocusPick.fromMap(raw['focus']),
      stopped:
          list(
            'stopped',
            FocusPick.fromMap,
          ).where((s) => s.stoppedAt != null).toList(),
      storedResults: list('results', StoredResult.fromMap),
      notNow: map('notNow', (k, v) => _isHabitKey(k) ? _time(v) : null),
      nudges: {
        for (final e in map('nudges', (_, v) => _answer(v)).entries)
          if (int.tryParse(e.key) case final id?) id: e.value,
      },
      goals: map('goals', (k, v) => _isHabitKey(k) ? _answer(v) : null),
      goalSheetShown: _time(raw['goalSheetShown']),
      ideas: map('ideas', (k, v) => v is bool && _date(k) != null ? v : null),
      cards: map('cards', (_, v) {
        if (v is! Map) return null;
        final first = _time(v['first']);
        return first == null
            ? null
            : (first: first, closed: v['closed'] == true);
      }),
    ).copyWith()._withFormat(format is int ? format : 0);
  }

  UserDecisions _withFormat(int format) => UserDecisions(
    format: format,
    focus: focus,
    stopped: stopped,
    storedResults: storedResults,
    notNow: notNow,
    nudges: nudges,
    goals: goals,
    goalSheetShown: goalSheetShown,
    ideas: ideas,
    cards: cards,
  );

  static bool _isHabitKey(String key) =>
      int.tryParse(key.split('|').first) != null && key.contains('|');

  static Answer? _answer(Object? raw) {
    if (raw is! Map || raw['on'] is! bool) return null;
    final at = _time(raw['at']);
    return at == null ? null : (on: raw['on'] as bool, at: at);
  }
}

String _focusId(int habitId, DateTime start, DateTime at) =>
    '$habitId|${dateKey(start)}|${_iso(at)}';

String _iso(DateTime time) => time.toUtc().toIso8601String();

DateTime? _time(Object? raw) =>
    raw is String ? DateTime.tryParse(raw)?.toUtc() : null;

/// A calendar day, the same one in every time zone.
DateTime? _date(Object? raw) {
  final parsed = raw is String ? DateTime.tryParse(raw) : null;
  return parsed == null
      ? null
      : DateTime(parsed.year, parsed.month, parsed.day);
}
