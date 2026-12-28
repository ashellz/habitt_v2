import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/services/insights/insight_bounce_back.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/services/insights/insight_forecast.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/services/insights/insights_store.dart';
import 'package:habitt/util/date_key.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:hive_ce/hive.dart';

/// Something new worth a card on Home. Exactly one of the two is set.
class InsightNews {
  const InsightNews.recap(Recap this.recap) : connection = null;
  const InsightNews.connection(HabitConnection this.connection) : recap = null;

  final Recap? recap;
  final HabitConnection? connection;

  String get id =>
      recap != null
          ? 'recap:${recap!.period.key}'
          : 'connection:${connection!.pairKey}';
}

/// Advanced stats: calculates recaps, connections, forecast and bounce-back
/// from the stored days when asked, and keeps the results until a past day or a
/// habit changes. See docs/advanced_stats.md.
class InsightsProvider extends ChangeNotifier {
  InsightsProvider({
    required this.store,
    required bool Function() readHasPlus,
    required this.canBuyPlus,
    this.accessChanges,
    Box<Day>? daysBox,
    DateTime Function()? clock,
  }) : _readHasPlus = readHasPlus,
       _clock = clock ?? DateTime.now,
       _daysBox = daysBox ?? Hive.box<Day>('days') {
    _hadPlus = hasPlus;
    accessChanges?.addListener(refreshAccess);
    _daySubscription = _daysBox.watch().listen((event) {
      // today never counts, and it is written on every tap
      if (event.key != dateKey(_clock())) _changed();
    });
  }

  final InsightsStore store;
  final bool Function() _readHasPlus;

  /// Whether this platform has a store to buy Plus in.
  final bool canBuyPlus;

  /// Fires when Plus starts or ends.
  final Listenable? accessChanges;
  final DateTime Function() _clock;
  final Box<Day> _daysBox;
  late final StreamSubscription<BoxEvent> _daySubscription;

  HabitProvider? _habitProvider;
  int? _habitsStamp;
  Timer? _pending;
  bool _hadPlus = false;
  bool _warm = false;

  /// False until [warmUp] had a chance to run.
  bool get isWarm => _warm;

  /// The number of times the history was built, for tests.
  @visibleForTesting
  int builds = 0;

  bool get hasPlus => _readHasPlus();

  /// Nothing of Insights shows to people who can't use or buy it.
  bool get visible => hasPlus || canBuyPlus;

  void attachHabitProvider(HabitProvider provider) {
    if (identical(_habitProvider, provider)) return;
    _habitProvider?.removeListener(_onHabitsChanged);
    _habitProvider = provider..addListener(_onHabitsChanged);
    _habitsStamp = _stampOf(provider.habits);
    _clear();
  }

  // HabitProvider notifies on every tap. Only what the results depend on
  // drops them; the days themselves are watched above.
  void _onHabitsChanged() {
    final stamp = _stampOf(_habitProvider!.habits);
    if (stamp == _habitsStamp) return;
    _habitsStamp = stamp;
    _changed();
  }

  static int _stampOf(List<Habit> habits) => Object.hashAll([
    for (final h in habits)
      Object.hash(
        h.id,
        h.name,
        h.iconPath,
        h.isDeleted,
        h.isPaused,
        Object.hashAll(h.pausedRanges),
        h.createdAt,
        h.optional,
        h.scheduleType,
        h.weeklyTarget,
        h.monthlyTarget,
        Object.hashAll(h.selectedDaysAWeek),
        Object.hashAll(h.selectedDaysAMonth),
        h.customAppearance.length,
        h.customAppearance.isEmpty ? null : h.customAppearance.first,
      ),
  ]);

  // A merge writes hundreds of days one after the other, and calculating again
  // after each would stall it. The results stay until it is quiet.
  void _changed() {
    _pending?.cancel();
    _pending = Timer(settleTime, () {
      _clear();
      notifyListeners();
    });
  }

  void _clear() {
    _history = null;
    _recaps = null;
    _connections.clear();
    _sharedDays = null;
    _forecast = null;
    _milestone = null;
    _bounceBack = null;
  }

  @override
  void dispose() {
    _pending?.cancel();
    _daySubscription.cancel();
    accessChanges?.removeListener(refreshAccess);
    _habitProvider?.removeListener(_onHabitsChanged);
    super.dispose();
  }

  void refreshAccess() {
    if (hasPlus == _hadPlus) return;
    _hadPlus = hasPlus;
    notifyListeners();
  }

  // ─── Results ──────────────────────────────────────────────

  InsightHistory? _history;
  RecapAnalyzer? _recaps;
  final Map<DateTime, ConnectionReport> _connections = {};
  Map<int, int>? _sharedDays;
  ({MonthForecast? value})? _forecast;
  ({MilestoneForecast? value})? _milestone;
  ({BounceBack? value})? _bounceBack;

  InsightHistory get history {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    if (_history != null && _history!.today != today) _clear();
    if (_history == null) builds++;
    return _history ??= InsightHistory.build(
      days: _daysBox.values,
      habits: _habitProvider?.habits ?? const [],
      today: today,
    );
  }

  RecapAnalyzer get recaps {
    final h = history;
    return _recaps ??= RecapAnalyzer(h);
  }

  Recap? get latestRecap {
    final period = recaps.latest;
    return period == null ? null : recaps.recap(period);
  }

  /// Connections as they stand this month.
  ConnectionReport get connections => connectionsAt(history.today);

  /// Connections as they stood when the month of [date] began.
  ConnectionReport connectionsAt(DateTime date) {
    final h = history;
    final end = monthStart(date);
    return _connections.putIfAbsent(
      end,
      () => ConnectionAnalyzer.analyze(h, end),
    );
  }

  /// How far a habit is towards its first comparison, counted up to yesterday
  /// while the comparisons themselves wait for the 1st. Without [habitId] the
  /// furthest of all.
  int sharedDays([int? habitId]) {
    final h = history;
    final shared = _sharedDays ??= ConnectionAnalyzer.sharedDays(h, h.today);
    if (habitId != null) return shared[habitId] ?? 0;
    return shared.values.fold(0, math.max);
  }

  /// Null for a habit that isn't there any more.
  ConnectionStatus? statusFor(int habitId) {
    final habit = history.habits[habitId];
    if (habit == null) return null;
    if (InsightHistory.scheduleOf(habit) != InsightSchedule.fixed) {
      return ConnectionStatus.anyDay;
    }
    final report = connections;
    if (report.forHabit(habitId).isNotEmpty) return ConnectionStatus.found;
    final days = report.closestDays[habitId] ?? 0;
    return days < ConnectionAnalyzer.minSharedDays
        ? ConnectionStatus.tooFewDays
        : ConnectionStatus.nothingFound;
  }

  MonthForecast? get forecast {
    final h = history;
    return (_forecast ??= (
          value: ForecastAnalyzer.month(
            h,
            preferredId: _lastMonthRecap?.habitOfPeriod?.habitId,
          ),
        ))
        .value;
  }

  Recap? get _lastMonthRecap => recaps.recap(
    RecapPeriod.month(history.today.year, history.today.month).previous,
  );

  MilestoneForecast? get milestone {
    final h = history;
    return (_milestone ??= (value: ForecastAnalyzer.milestone(h))).value;
  }

  BounceBack? get bounceBack {
    final h = history;
    return (_bounceBack ??= (value: BounceBackAnalyzer.analyze(h))).value;
  }

  // ─── Emojis that give nothing away ────────────────────────

  List<String> _emojis({int? without}) =>
      {
        for (final e in history.habits.entries)
          if (e.key != without) TextIcon.shown(e.value.iconPath),
      }.toList();

  /// Emojis to shuffle on a recap without Plus. Its habit of the month never
  /// comes first, which is all that shows with reduced motion.
  List<String> recapTeaser(Recap recap) {
    final best = recap.habitOfPeriod?.habitId;
    final all = _emojis();
    if (best == null) return all.take(_maxShuffled).toList();
    final others = _emojis(without: best);
    return {
      ...others.take(_maxShuffled - 1),
      TextIcon.shown(history.habits[best]!.iconPath),
    }.toList();
  }

  /// What may stand next to [habitId] in a connection that isn't told. Habits
  /// it really goes with come last.
  List<String> partnerTeaser(int habitId) {
    final real = {
      for (final c in connections.forHabit(habitId))
        TextIcon.shown(
          history.habits[c.habitId == habitId ? c.withId : c.habitId]!.iconPath,
        ),
    };
    final all = _emojis(without: habitId);
    return [
      ...all.where((e) => !real.contains(e)),
      ...all.where(real.contains),
    ].take(_maxShuffled).toList();
  }

  /// Both sides of a connection that isn't told, null with a single habit. They
  /// don't start on two habits that really go together.
  ({List<String> left, List<String> right})? get linkTeaser {
    final all = _emojis().take(_maxShuffled * 2).toList();
    if (all.length < 2) return null;
    final left = [for (var i = 0; i < all.length; i += 2) all[i]];
    var right = [for (var i = 1; i < all.length; i += 2) all[i]];
    String emoji(int id) => TextIcon.shown(history.habits[id]!.iconPath);
    final found = {
      for (final c in connections.connections) ...{
        (emoji(c.withId), emoji(c.habitId)),
        (emoji(c.habitId), emoji(c.withId)),
      },
    };
    for (var i = 1; i < right.length; i++) {
      if (!found.contains((left.first, right.first))) break;
      right = [...right.skip(1), right.first];
    }
    return (left: left, right: right);
  }

  static const int _maxShuffled = 5;

  /// Stand in for habits the user doesn't have, on locked screens.
  static const List<String> fallbackIcons = [
    '🧘',
    '📖',
    '💧',
    '🚶',
    '🏋️',
    '🤸',
    '🥗',
    '😴',
  ];

  /// Three emojis to shuffle on a locked screen: the user's own habits, filled
  /// up with [fallbackIcons]. The habits in [answers] are what the screen
  /// hides, so they never come first, which is all that shows with reduced
  /// motion. [slot] starts neighbours on different ones.
  List<String> lockedIcons({Set<int> answers = const {}, int slot = 0}) {
    final told = {
      for (final id in answers)
        if (history.habits[id] case final h?) TextIcon.shown(h.iconPath),
    };
    final mine = _emojis();
    final chosen =
        [
          ...mine.where((e) => !told.contains(e)),
          ...mine.where(told.contains),
        ].take(3).toList();
    final safe = [
      ...chosen.where((e) => !told.contains(e)),
      ...fallbackIcons.where((e) => !mine.contains(e)).take(3 - chosen.length),
    ];
    final turn = safe.isEmpty ? 0 : slot % safe.length;
    return [
      ...safe.skip(turn),
      ...safe.take(turn),
      ...chosen.where(told.contains),
    ];
  }

  /// Eight different emojis for locked screens that show several at once:
  /// the user's own habits, filled up with [fallbackIcons]. The habits in
  /// [answers] go last.
  List<String> lockedPool({Set<int> answers = const {}}) {
    final told = {
      for (final id in answers)
        if (history.habits[id] case final h?) TextIcon.shown(h.iconPath),
    };
    final mine = _emojis();
    final own = [
      ...mine.where((e) => !told.contains(e)),
      ...mine.where(told.contains),
    ].take(_poolSize);
    return {
      ...own.where((e) => !told.contains(e)),
      ...fallbackIcons
          .where((e) => !mine.contains(e))
          .take(math.max(0, _poolSize - own.length)),
      ...own.where(told.contains),
    }.toList();
  }

  static const int _poolSize = 8;

  // ─── News ─────────────────────────────────────────────────

  bool get _recapIsNew {
    final period = recaps.latest;
    return period != null && !store.recapSeen(period.key);
  }

  /// Unseen among the ones Insights shows.
  Iterable<HabitConnection> get _newConnections => connections.connections
      .take(maxShownConnections)
      .where((c) => !store.connectionSeen(c.pairKey));

  static const int maxShownConnections = 3;

  /// How long changes have to stop before the results are dropped.
  static const Duration settleTime = Duration(milliseconds: 400);

  /// The "New" tags, for people with Plus: [hasNews] on the way into Insights
  /// from Calendar, [hasNewRecap] on the recap inside it.
  bool get hasNewRecap => hasPlus && _recapIsNew;
  bool get hasNewConnections => hasPlus && _newConnections.isNotEmpty;
  bool get hasNews => hasNewRecap || hasNewConnections;

  /// Works out the news for Home after its first frame, so opening the app
  /// never waits for it.
  void warmUp() {
    if (_warm || _habitProvider?.isInitialized != true) return;
    _warm = true;
    // touching it fills the cache
    homeNews(freeCardAllowed: true);
    notifyListeners();
  }

  /// The one thing to show on Home, or null. Without Plus only a recap, and
  /// only while the support-ask rules allow it ([freeCardAllowed]).
  InsightNews? homeNews({required bool freeCardAllowed}) {
    if (!_warm || !visible) return null;
    final plus = hasPlus;
    if (!plus && !freeCardAllowed) return null;
    if (_recapIsNew) {
      final news = InsightNews.recap(latestRecap!);
      if (store.cardAllowed(news.id)) return news;
    }
    if (!plus) return null;
    for (final c in _newConnections) {
      final news = InsightNews.connection(c);
      if (store.cardAllowed(news.id)) return news;
    }
    return null;
  }

  void noteCardShown(InsightNews news) => store.noteCardShown(news.id);

  void dismissCard(InsightNews news) {
    store.closeCard(news.id);
    notifyListeners();
  }

  /// Opening Insights: its connections are no longer new. The recap stays new
  /// until it is opened itself ([markRecapSeen]).
  void markConnectionsSeen() {
    final hadNews = _newConnections.isNotEmpty;
    store.markConnectionsSeen(
      connections.connections.take(maxShownConnections).map((c) => c.pairKey),
    );
    if (hadNews) notifyListeners();
  }

  void markRecapSeen(RecapPeriod period) {
    if (period != recaps.latest || store.recapSeen(period.key)) return;
    store.markRecapSeen(period.key);
    notifyListeners();
  }

  void markConnectionSeen(HabitConnection connection) {
    if (store.connectionSeen(connection.pairKey)) return;
    store.markConnectionsSeen([connection.pairKey]);
    notifyListeners();
  }
}
