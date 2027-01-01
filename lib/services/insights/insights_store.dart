import 'package:habitt/models/user_decisions.dart';
import 'package:habitt/services/decision_store.dart';
import 'package:habitt/services/goal_check_in_store.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/util/date_key.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the user has already seen or dismissed, and what they decided: the
/// focus, its results, "Not now" and the reminders after a miss. Decisions are
/// kept in [DecisionStore] and shared with the user's other devices; what was
/// seen of recaps and connections stays on this one.
class InsightsStore {
  InsightsStore(this._prefs, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const String _kRecapSeen = 'insights_recap_seen';
  static const String _kStoriesSeen = 'insights_year_stories_seen';
  static const String _kStoriesRevealed = 'insights_year_stories_revealed';
  static const String _kConnectionsSeen = 'insights_connections_seen';
  static const String _kCardsClosed = 'insights_cards_closed';
  static const String _kCardFirstShown = 'insights_card_first_shown';

  /// A Home card nobody reacts to goes away after this many days.
  static const int cardDays = 14;

  // old entries are only needed while their news could still show
  static const int _maxCardEntries = 40;

  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  /// Tells its listeners when another device decided something.
  late final DecisionStore decisions = DecisionStore.of(_prefs);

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

  /// Whether the story of a yearly recap has played here.
  bool storySeen(int year) => _set(_kStoriesSeen).contains('$year');

  void markStorySeen(int year) => _add(_kStoriesSeen, ['$year']);

  /// Whether it has played here with what Plus adds.
  bool storyRevealed(int year) => _set(_kStoriesRevealed).contains('$year');

  void markStoryRevealed(int year) => _add(_kStoriesRevealed, ['$year']);

  bool connectionSeen(String pairKey) =>
      _set(_kConnectionsSeen).contains(pairKey);

  void markConnectionsSeen(Iterable<String> pairKeys) =>
      _add(_kConnectionsSeen, pairKeys);

  // ─── Home card ────────────────────────────────────────────

  /// Whether the card for [id] may still show: not closed, and first shown
  /// less than [cardDays] days ago.
  bool cardAllowed(String id) {
    if (_shared(id)?.closed ?? _set(_kCardsClosed).contains(id)) return false;
    final since = _firstShown(id);
    if (since == null) return true;
    final days = calendarDaysBetween(since, _clock());
    // shown "in the future" can only come from a clock moved ahead and back
    return days < cardDays;
  }

  void noteCardShown(String id) {
    final since = _firstShown(id);
    if (since != null && calendarDaysBetween(since, _clock()) >= 0) return;
    if (DecisionStore.isSharedCard(id)) {
      _saveCard(id, (first: _clock().toUtc(), closed: false));
      return;
    }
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
  void closeCard(String id) {
    if (!DecisionStore.isSharedCard(id)) {
      return _add(_kCardsClosed, [id], max: _maxCardEntries);
    }
    final first = _shared(id)?.first ?? _clock().toUtc();
    _saveCard(id, (first: first, closed: true));
  }

  CardState? _shared(String id) =>
      DecisionStore.isSharedCard(id) ? decisions.value.cards[id] : null;

  void _saveCard(String id, CardState card) =>
      decisions.update((now) => now.copyWith(cards: {...now.cards, id: card}));

  DateTime? _firstShown(String id) {
    if (DecisionStore.isSharedCard(id)) return _shared(id)?.first.toLocal();
    for (final e in _prefs.getStringList(_kCardFirstShown) ?? const []) {
      if (e.startsWith('$id|')) return DateTime.tryParse(e.split('|').last);
    }
    return null;
  }

  // ─── Focus ────────────────────────────────────────────────

  static const int maxResults = UserDecisions.maxResults;

  /// "Not now", and a focus that just ended, hide the same idea this long.
  static const int hiddenDays = 28;

  /// The running focus, also one that is over but not concluded yet. Null for
  /// one with a reason only a later version knows.
  Focus? get focus => switch (decisions.value.running) {
    final pick? => _parse(pick.toMap(), Focus.fromJson),
    null => null,
  };

  /// Newest first.
  List<FocusResult> get focusResults => [
    for (final r in decisions.value.results)
      if (_parse(r.json, FocusResult.fromJson) case final result?) result,
  ];

  Focus startFocus(int habitId, FocusReason reason) {
    final now = _clock();
    final focus = Focus(
      habitId: habitId,
      reason: reason,
      start: DateTime(now.year, now.month, now.day),
      decidedAt: DecisionStore.stamp(now, decisions.value.focus?.at),
    );
    decisions.update(
      (now) => now.copyWith(focus: FocusPick.fromMap(focus.toJson())),
    );
    return focus;
  }

  /// Ends the running focus without a result, on every device.
  void stopFocus() => decisions.update((now) {
    final pick = now.running;
    if (pick == null) return now;
    return now.copyWith(
      stopped: [...now.stopped, pick.stopped(_clock().toUtc())],
    );
  });

  /// Ends the focus with [result].
  void concludeFocus(FocusResult result) {
    final stored = StoredResult.fromMap(result.toJson())!;
    decisions.update(
      (now) => now.copyWith(
        storedResults: [
          for (final r in now.storedResults)
            if (r.id != stored.id) r,
          stored,
        ],
      ),
    );
  }

  void markResultSeen(String key) {
    final ids = {
      for (final r in decisions.value.results)
        if (_parse(r.json, FocusResult.fromJson)?.key == key) r.id,
    };
    decisions.update(
      (now) => now.copyWith(
        storedResults: [
          for (final r in now.storedResults)
            ids.contains(r.id) ? r.withSeen(true) : r,
        ],
      ),
    );
  }

  void focusNotNow(int habitId, FocusReason reason) {
    final key = '$habitId|${reason.name}';
    decisions.update(
      (now) => now.copyWith(
        notNow: {
          ...now.notNow,
          key: DecisionStore.stamp(_clock(), now.notNow[key]),
        },
      ),
    );
  }

  bool focusHidden(int habitId, FocusReason reason) {
    final today = _clock();
    // a date ahead can only come from a clock moved ahead and back
    bool recent(DateTime? since) {
      if (since == null) return false;
      final days = calendarDaysBetween(since, today);
      return days >= 0 && days < hiddenDays;
    }

    return recent(
          decisions.value.notNow['$habitId|${reason.name}']?.toLocal(),
        ) ||
        focusResults.any(
          (r) => r.habitId == habitId && r.reason == reason && recent(r.end),
        );
  }

  // ─── Focus suggestions on Home ────────────────────────────

  /// After this many in a row that nobody opened, suggestions stay in
  /// Insights until a focus is started.
  static const int maxIgnored = 2;

  /// Whether Home may still suggest something in the week of [week].
  bool focusOffersAllowed(DateTime week) {
    final now = decisions.value;
    final picked = now.focus?.start;
    final past = [
      for (final e in now.ideas.entries)
        // ignored ones count again from the last pick
        if (e.key != dateKey(week) &&
            (picked == null || DateTime.parse(e.key).isAfter(picked)))
          e,
    ]..sort((a, b) => a.key.compareTo(b.key));
    final last = past.skip(
      past.length > maxIgnored ? past.length - maxIgnored : 0,
    );
    return last.length < maxIgnored || last.any((e) => e.value);
  }

  void noteFocusOffer(DateTime week, {bool opened = false}) {
    final key = dateKey(week);
    decisions.update(
      (now) => now.copyWith(
        ideas: {...now.ideas, key: opened || (now.ideas[key] ?? false)},
      ),
    );
  }

  // ─── Reminder after a miss ────────────────────────────────

  /// Habits with "Remind me after a miss" on.
  Set<int> get nudgedHabits => nudgedHabitsIn(_prefs);

  static Set<int> nudgedHabitsIn(SharedPreferences prefs) => {
    for (final e in DecisionStore.of(prefs).value.nudges.entries)
      if (e.value.on) e.key,
  };

  void setNudge(int habitId, bool on) => decisions.update(
    (now) => now.copyWith(
      nudges: {
        ...now.nudges,
        habitId: (
          on: on,
          at: DecisionStore.stamp(_clock(), now.nudges[habitId]?.at),
        ),
      },
    ),
  );

  /// Null for a name only a later version knows.
  static T? _parse<T>(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) read,
  ) {
    try {
      return read(json);
    } on ArgumentError {
      return null;
    }
  }
}
