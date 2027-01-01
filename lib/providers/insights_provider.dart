import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:habitt/config/feature_flags.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/services/goal_check_in_analyzer.dart';
import 'package:habitt/services/goal_suggestions.dart';
import 'package:habitt/services/insights/insight_bounce_back.dart';
import 'package:habitt/services/insights/insight_connections.dart';
import 'package:habitt/services/insights/insight_driver.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/services/insights/insight_forecast.dart';
import 'package:habitt/services/insights/insight_history.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/services/insights/insight_trends.dart';
import 'package:habitt/services/insights/insights_store.dart';
import 'package:habitt/util/date_key.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:hive_ce/hive.dart';

/// Something new worth a card on Home.
sealed class InsightNews {
  const InsightNews();

  /// What closing or ignoring its card is saved under.
  String get id;
}

class RecapNews extends InsightNews {
  const RecapNews(this.recap, {this.full = false});

  final Recap recap;

  /// A year whose story was watched without Plus, see
  /// [InsightsProvider.revealReady].
  final bool full;

  @override
  String get id => 'recap:${recap.period.key}${full ? ':full' : ''}';
}

/// A focus is over.
class FocusResultNews extends InsightNews {
  const FocusResultNews(this.result);

  final FocusResult result;

  @override
  String get id => 'result:${result.key}';
}

/// This week's idea. The week is part of the id, so its card ends with it.
class FocusNews extends InsightNews {
  const FocusNews(this.suggestion, this.week);

  final FocusSuggestion suggestion;
  final DateTime week;

  @override
  String get id =>
      'focus:${dateKey(week)}:${suggestion.habitId}:${suggestion.reason.name}';
}

class ConnectionNews extends InsightNews {
  const ConnectionNews(this.connection);

  final HabitConnection connection;

  @override
  String get id => 'connection:${connection.pairKey}';
}

/// A weekday that was just taken off or made optional, until its page is left.
class DayOff {
  const DayOff._(this.pattern, this._before, {required this.optional});

  final WeekdayPattern pattern;

  /// Made optional, still planned.
  final bool optional;
  final Habit _before;
}

/// Advanced stats: calculates recaps, trends, the driver, connections and the
/// forecast from the stored days when asked, and keeps the results until a past day or a
/// habit changes. See docs/advanced_stats.md.
class InsightsProvider extends ChangeNotifier {
  InsightsProvider({
    required this.store,
    required bool Function() readHasPlus,
    required this.canBuyPlus,
    this.accessChanges,
    this.focusEnabled = kWeeklyFocusEnabled,
    Box<Day>? daysBox,
    DateTime Function()? clock,
  }) : _readHasPlus = readHasPlus,
       _clock = clock ?? DateTime.now,
       _daysBox = daysBox ?? Hive.box<Day>('days') {
    _hadPlus = hasPlus;
    accessChanges?.addListener(refreshAccess);
    store.decisions.addListener(_onOtherDevice);
    _daySubscription = _daysBox.watch().listen((event) {
      // today never counts, and it is written on every tap
      if (event.key != dateKey(_clock())) _changed();
    });
  }

  final InsightsStore store;
  final bool Function() _readHasPlus;

  /// Whether this platform has a store to buy Plus in.
  final bool canBuyPlus;

  /// The weekly focus and the reminder after a miss.
  final bool focusEnabled;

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
    goalActions = _RefreshingActions(
      GoalSuggestions(provider, store.goals),
      this,
    );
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
        Object.hash(h.optional, Object.hashAll(h.optionalDays)),
        h.trackingType,
        h.amount,
        h.duration,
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

  // A focus that arrived may be over already, which only a new calculation
  // finds out.
  void _onOtherDevice() {
    _focusNumbers = null;
    notifyListeners();
    _changed();
  }

  void _clear() {
    _history = null;
    _recaps = null;
    _connections.clear();
    _sharedDays = null;
    _forecast = null;
    _milestone = null;
    _breaks = null;
    _driver = null;
    _driverDays = null;
    _trends = null;
    _weekdays = null;
    _goalItems = null;
    _focusNumbers = null;
  }

  @override
  void dispose() {
    _pending?.cancel();
    _daySubscription.cancel();
    accessChanges?.removeListener(refreshAccess);
    store.decisions.removeListener(_onOtherDevice);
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
  Map<int, HabitBreaks>? _breaks;
  DriverReport? _driver;
  int? _driverDays;
  TrendReport? _trends;
  Map<int, WeekdayPattern>? _weekdays;
  Map<int, GoalCheckInItem>? _goalItems;
  FocusNumbers? _focusNumbers;

  InsightHistory get history {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    if (_history != null && _history!.today != today) _clear();
    if (_history case final built?) return built;
    builds++;
    final built =
        _history = InsightHistory.build(
          days: _daysBox.values,
          habits: _habitProvider?.habits ?? const [],
          today: today,
        );
    _settleFocus(built);
    return built;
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

  /// How each habit comes back after a miss.
  Map<int, HabitBreaks> get breaks {
    final h = history;
    return _breaks ??= BounceBackAnalyzer.analyze(h);
  }

  /// Like connections, as it stands this month.
  DriverReport get driver {
    final h = history;
    return _driver ??= DriverAnalyzer.analyze(h, monthStart(h.today));
  }

  /// Days towards the first driver, counted up to yesterday.
  int get driverDays {
    final h = history;
    return _driverDays ??= DriverAnalyzer.daysSoFar(h, h.today);
  }

  /// Connections for their own section: those the driver's page already shows
  /// are left out.
  List<HabitConnection> get shownConnections {
    final d = driver.driver;
    bool onDriverPage(HabitConnection c) =>
        d != null &&
        c.involves(d.habitId) &&
        d.carried.containsKey(c.habitId == d.habitId ? c.withId : c.habitId);
    return connections.connections
        .where((c) => !onDriverPage(c))
        .take(maxShownConnections)
        .toList();
  }

  /// Up to last Sunday.
  TrendReport get trends {
    final h = history;
    return _trends ??= TrendAnalyzer.analyze(h, week);
  }

  /// The Monday of this week.
  DateTime get week => TrendAnalyzer.weekStart(history.today);

  // ─── A weekday that stands out ────────────────────────────

  DayOff? _dayOff;

  /// The day just taken off or made optional, while it can be undone.
  DayOff? get dayOff => _dayOff;

  Map<int, WeekdayPattern> get _weekdayPatterns {
    final h = history;
    return _weekdays ??= TrendAnalyzer.weekdays(h, monthStart(h.today));
  }

  /// The clearest of all habits, for Insights.
  WeekdayPattern? get weekdayPattern =>
      _dayOff?.pattern ?? TrendAnalyzer.strongest(_weekdayPatterns.values);

  /// The one of [habitId], for its details.
  WeekdayPattern? weekdayFor(int habitId) => switch (_dayOff?.pattern) {
    final off? when off.habitId == habitId => off,
    _ => _weekdayPatterns[habitId],
  };

  /// From now on. Past days keep the schedule they were planned with.
  void takeDayOff(WeekdayPattern pattern) {
    final live = _live(pattern.habitId);
    final left = pattern.daysLeft;
    if (live == null || left == null) return;
    _dayOff = DayOff._(pattern, live.copy(), optional: false);
    final optional = Habit.resolveOptional(
      optional: live.optional,
      days: live.optionalDays,
      scheduleType: ScheduleType.weekly,
      selectedDaysAWeek: left,
    );
    _habitProvider!.updateHabit(
      live.copy()
        ..scheduleType = ScheduleType.weekly
        ..selectedDaysAWeek = [...left]
        ..optional = optional.optional
        ..optionalDays = optional.days,
    );
    notifyListeners();
  }

  /// From now on: still planned, but a day can be perfect without it. Past days
  /// stay as they were.
  void makeDayOptional(WeekdayPattern pattern) {
    final live = _live(pattern.habitId);
    if (live == null || !pattern.canBeOptional) return;
    _dayOff = DayOff._(pattern, live.copy(), optional: true);
    final optional = Habit.resolveOptional(
      optional: live.optional,
      days: [...live.optionalDays, ...pattern.weekdays],
      scheduleType: live.scheduleType,
      selectedDaysAWeek: live.selectedDaysAWeek,
    );
    _habitProvider!.updateHabit(
      live.copy()
        ..optional = optional.optional
        ..optionalDays = optional.days,
    );
    notifyListeners();
  }

  void undoDayOff() {
    final off = _dayOff;
    if (off == null) return;
    _dayOff = null;
    final live = _live(off.pattern.habitId);
    if (live != null) {
      _habitProvider!.updateHabit(
        live.copy()
          ..scheduleType = off._before.scheduleType
          ..selectedDaysAWeek = [...off._before.selectedDaysAWeek]
          ..optional = off._before.optional
          ..optionalDays = [...off._before.optionalDays],
      );
    }
    // back at once, not only after [settleTime]
    _weekdays = {..._weekdayPatterns, off.pattern.habitId: off.pattern};
    notifyListeners();
  }

  /// Leaving Insights: nothing can be undone there any more.
  void forgetAnswers({DayOff? keep}) {
    forgetDayOff(keep: keep);
    _answeredGoals.clear();
  }

  /// Leaving a page that offers it. [keep] was taken off on the page below,
  /// which still has its undo.
  void forgetDayOff({DayOff? keep}) {
    if (!identical(_dayOff, keep)) _dayOff = null;
  }

  Habit? _live(int id) {
    for (final h in _habitProvider?.habits ?? const <Habit>[]) {
      if (h.id == id) return h;
    }
    return null;
  }

  // ─── Goal suggestions ─────────────────────────────────────

  /// Answers count for the weekly check-in too.
  late GoalCheckInActions goalActions;

  /// The open goal suggestion of [habitId], the one the weekly check-in has.
  GoalCheckInItem? goalFor(int habitId) {
    final offer = goalOffer(habitId);
    return offer == null || offer.skipped ? null : offer.item;
  }

  /// Like [goalFor], and also one the user said "Not now" to: the check-in
  /// leaves it alone for two weeks, but here it can still be taken.
  ({GoalCheckInItem item, bool skipped})? goalOffer(int habitId) {
    final today = history.today;
    final items =
        _goalItems ??= {
          for (final i in GoalSuggestions.items(
            habits: _habitProvider?.habits ?? const [],
            days: _daysBox.values,
            inactiveOnDay: _habitProvider!.inactiveOnPastDay,
            // the weekly check-in changes these, so they aren't cached
            blocked: (_) => const {},
            now: today,
          ))
            i.habit.id: i,
        };
    final item = items[habitId];
    if (item == null || _goalRests(habitId)) return null;
    return (
      item: item,
      skipped: store.goals.blocked(habitId).contains(item.suggestion.direction),
    );
  }

  /// Both directions only rest after a goal was changed, or during a focus.
  bool _goalRests(int habitId) =>
      store.goals.blocked(habitId).length == GoalDirection.values.length;

  /// Habits with a goal suggestion. Those just answered stay for the undo.
  List<int> get goalHabits => [
    for (final id in history.habits.keys)
      if (_answeredGoals.contains(id) || goalOffer(id) != null) id,
  ];

  final Set<int> _answeredGoals = {};

  void _answered(int habitId) {
    _answeredGoals.add(habitId);
    // a goal changed, and the habits' own change only counts after [settleTime]
    _goalItems = null;
    notifyListeners();
  }

  // ─── Focus ────────────────────────────────────────────────

  bool get _focusShown => focusEnabled && hasPlus;

  /// The running focus.
  Focus? get focus {
    final h = history; // ends one that is over
    if (!_focusShown) return null;
    final running = store.focus;
    // from another device, before its habit
    return h.habits.containsKey(running?.habitId) ? running : null;
  }

  FocusNumbers? get focusNumbers {
    final running = focus;
    if (running == null) return null;
    return _focusNumbers ??= FocusAnalyzer.numbers(history, running);
  }

  /// Newest first.
  List<FocusResult> get focusResults {
    history;
    return _focusShown ? store.focusResults : const [];
  }

  /// The last result until it was opened.
  FocusResult? get newResult {
    final last = focusResults.firstOrNull;
    return last == null || last.seen ? null : last;
  }

  // Saves the numbers of a focus that is over, and stops one whose habit is
  // deleted or paused. One that isn't here at all may still arrive.
  void _settleFocus(InsightHistory h) {
    // without the habits it would look deleted
    if (!focusEnabled || _habitProvider?.isInitialized != true) return;
    final running = store.focus;
    if (running == null) return;
    final habit = _live(running.habitId);
    if (habit == null) return;
    if (habit.isDeleted == true || habit.isPaused == true) {
      store.stopFocus();
      return;
    }
    // the clock was set back
    if (running.start.isAfter(h.today)) return;
    if (h.today.isBefore(running.end)) return;
    store.concludeFocus(
      FocusResult(
        habitId: habit.id,
        name: habit.name,
        icon: habit.iconPath,
        reason: running.reason,
        start: running.start,
        decidedAt: running.decidedAt,
        numbers: FocusAnalyzer.numbers(h, running),
      ),
    );
  }

  /// This week's idea, only while there is no focus and no unopened result.
  FocusSuggestion? get focusSuggestion =>
      _ideas(skip: _hasDirectFix).firstOrNull;

  /// Everything worth a focus now, also with another suggestion of its own. A
  /// goal that was just changed needs its two weeks first.
  List<FocusSuggestion> get focusIdeas =>
      _ideas(skip: (id, _) => _goalRests(id));

  /// Nothing to work on, also not among what was turned down.
  bool get nothingToFocusOn =>
      _ideas(skip: (_, _) => false, hidden: (_, _) => false).isEmpty;

  List<FocusSuggestion> _ideas({
    required bool Function(int habitId, FocusReason reason) skip,
    bool Function(int habitId, FocusReason reason)? hidden,
  }) {
    if (!_focusShown || focus != null || newResult != null) return const [];
    return FocusAnalyzer.ideas(
      history: history,
      week: week,
      driverId: driver.driver?.habitId,
      trends: trends,
      skip: skip,
      hidden: hidden ?? store.focusHidden,
    );
  }

  bool _hasDirectFix(int habitId, FocusReason reason) {
    if (goalFor(habitId) != null) return true;
    if (_goalRests(habitId)) return true;
    if (reason == FocusReason.driver) return false;
    final day = weekdayPattern;
    return day != null && day.habitId == habitId && day.daysLeft != null;
  }

  /// Which day of the running focus today is, from 1.
  int? get focusDay {
    final days = focusNumbers?.days;
    if (days == null) return null;
    final passed = days.where((d) => d != FocusDay.ahead).length;
    return (passed + 1).clamp(1, FocusAnalyzer.focusDays);
  }

  /// Whether this week's idea is the driver, which then has no section of its
  /// own.
  bool get suggestsDriver => focusSuggestion?.reason == FocusReason.driver;

  /// Whether the driver can be picked on its own page.
  bool get canFocusDriver =>
      _focusShown &&
      focus == null &&
      driver.driver != null &&
      history.habits[driver.driver!.habitId]?.isPaused != true;

  void startFocus(int habitId, FocusReason reason) {
    // a result that was never opened stays in the past results
    if (newResult case final open?) store.markResultSeen(open.key);
    store.startFocus(habitId, reason);
    _focusNumbers = null;
    notifyListeners();
  }

  void stopFocus() {
    store.stopFocus();
    _focusNumbers = null;
    notifyListeners();
  }

  void focusNotNow(FocusSuggestion suggestion) {
    store.focusNotNow(suggestion.habitId, suggestion.reason);
    notifyListeners();
  }

  void markResultSeen(FocusResult result) {
    if (result.seen) return;
    store.markResultSeen(result.key);
    notifyListeners();
  }

  // ─── Reminder after a miss ────────────────────────────────

  bool nudgeOn(int habitId) => store.nudgedHabits.contains(habitId);

  /// Offered where a miss often becomes a longer break. One that is on can
  /// always be turned off here.
  bool nudgeOffered(int habitId) =>
      _focusShown &&
      ((breaks[habitId]?.comesBackLate ?? false) || nudgeOn(habitId));

  void setNudge(int habitId, bool on) {
    store.setNudge(habitId, on);
    _habitProvider?.refreshNudges();
    notifyListeners();
  }

  // ─── Emojis that give nothing away ────────────────────────

  List<String> _emojis({int? without}) =>
      {
        for (final e in history.habits.entries)
          if (e.key != without) TextIcon.shown(e.value.iconPath),
      }.toList();

  /// The user's habits in their own order, each emoji once. Says nothing about
  /// which did best, so it may show without Plus.
  List<String> get habitEmojis => _emojis();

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
  Iterable<HabitConnection> get _newConnections =>
      shownConnections.where((c) => !store.connectionSeen(c.pairKey));

  static const int maxShownConnections = 3;

  /// How long changes have to stop before the results are dropped.
  static const Duration settleTime = Duration(milliseconds: 400);

  /// The "New" tags, for people with Plus: [hasNews] on the way into Insights
  /// from Calendar, [hasNewRecap] on the recap inside it.
  bool get hasNewRecap => hasPlus && _recapIsNew;
  bool get hasNewConnections => hasPlus && _newConnections.isNotEmpty;
  bool get hasNews => hasNewRecap || hasNewConnections || newResult != null;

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
      final news = RecapNews(latestRecap!);
      if (store.cardAllowed(news.id)) return news;
    }
    if (!plus) return null;
    if (latestRecap case final recap? when revealReady(recap)) {
      final news = RecapNews(recap, full: true);
      if (store.cardAllowed(news.id)) return news;
    }
    if (newResult case final result?) {
      final news = FocusResultNews(result);
      if (store.cardAllowed(news.id)) return news;
    }
    if (focusSuggestion case final idea? when _clearlyNow(idea)) {
      final news = FocusNews(idea, week);
      if (store.focusOffersAllowed(week) && store.cardAllowed(news.id)) {
        return news;
      }
    }
    for (final c in _newConnections) {
      final news = ConnectionNews(c);
      if (store.cardAllowed(news.id)) return news;
    }
    return null;
  }

  /// Milder falls and habits seldom done are there nearly every week, so they
  /// wait inside Insights.
  bool _clearlyNow(FocusSuggestion idea) =>
      idea.reason == FocusReason.driver ||
      trends.slipping.any((t) => t.habitId == idea.habitId);

  void noteCardShown(InsightNews news) {
    store.noteCardShown(news.id);
    if (news is FocusNews) store.noteFocusOffer(news.week);
  }

  /// Opened from Home, which is what keeps suggestions coming.
  void openCard(InsightNews news) {
    if (news is FocusNews) store.noteFocusOffer(news.week, opened: true);
    dismissCard(news);
  }

  void dismissCard(InsightNews news) {
    store.closeCard(news.id);
    notifyListeners();
  }

  /// Opening Insights: its connections are no longer new. The recap stays new
  /// until it is opened itself ([markRecapSeen]).
  void markConnectionsSeen() {
    final hadNews = _newConnections.isNotEmpty;
    store.markConnectionsSeen(shownConnections.map((c) => c.pairKey));
    if (hadNews) notifyListeners();
  }

  void markRecapSeen(RecapPeriod period) {
    if (period != recaps.latest || store.recapSeen(period.key)) return;
    store.markRecapSeen(period.key);
    notifyListeners();
  }

  /// The film of a yearly recap plays once by itself, then only from its page.
  bool storySeen(int year) => store.storySeen(year);

  /// Its story was watched without Plus, and now there is more to it.
  bool revealReady(Recap recap) =>
      hasPlus &&
      recap.hasReveal &&
      storySeen(recap.period.year) &&
      !store.storyRevealed(recap.period.year);

  void markStorySeen(int year) {
    store.markStorySeen(year);
    if (!hasPlus || store.storyRevealed(year)) return;
    store.markStoryRevealed(year);
    notifyListeners();
  }

  void markConnectionSeen(HabitConnection connection) {
    if (store.connectionSeen(connection.pairKey)) return;
    store.markConnectionsSeen([connection.pairKey]);
    notifyListeners();
  }
}

/// Redraws Insights after an answer.
class _RefreshingActions implements GoalCheckInActions {
  _RefreshingActions(this._actions, this._insights);

  final GoalSuggestions _actions;
  final InsightsProvider _insights;

  @override
  Future<void> apply(GoalCheckInItem item) async {
    await _actions.apply(item);
    _insights._answered(item.habit.id);
  }

  @override
  Future<void> notNow(GoalCheckInItem item) async {
    await _actions.notNow(item);
    _insights._answered(item.habit.id);
  }

  @override
  Future<void> undo(GoalCheckInItem item, GoalCardStatus from) async {
    await _actions.undo(item, from);
    _insights._answered(item.habit.id);
  }
}
