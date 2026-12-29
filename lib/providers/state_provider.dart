import 'package:flutter/material.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/habit_notification_time.dart';
import 'package:habitt/models/health_metric_type.dart';
import 'package:habitt/models/health_workout_type.dart';
import 'package:habitt/models/premade_habit_template.dart';
import 'package:habitt/models/premade_habit_type.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/providers/theme_provider.dart';
import 'package:habitt/services/old_color_service.dart';
import 'package:habitt/services/emoji_service.dart';
import 'package:habitt/util/amount_label_preset.dart';
import 'package:habitt/util/custom_amount_label.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tinycolor2/tinycolor2.dart';

/// When the edited habit is optional: never, on some of its weekdays or always.
enum OptionalMode { never, some, every }

class StateProvider extends ChangeNotifier {
  SharedPreferences? _prefs;
  bool _shouldUpdateStreaks = false;
  static const String _amountLabelsPrefsKey = 'amount_labels';
  List<CustomAmountLabel> _customAmountLabels = [];

  StateProvider(SharedPreferences prefs) {
    _prefs = prefs;
    init();
  }

  void init() {
    _shouldUpdateStreaks = _prefs?.getBool('shouldUpdateStreaks') ?? false;
    _loadAmountLabels();
    notifyListeners();
  }

  List<String> get defaultAmountLabels => AmountLabelPreset.defaultLabels;

  List<CustomAmountLabel> get customAmountLabels =>
      List<CustomAmountLabel>.from(_customAmountLabels);

  Map<String, String> get customSingulars => {
    for (final label in _customAmountLabels) label.canonical: label.singular,
  };

  List<String> get allAmountLabels {
    final labels = <String>[];

    for (final label in AmountLabelPreset.defaultLabels) {
      if (!labels.contains(label)) {
        labels.add(label);
      }
    }

    for (final label in _customAmountLabels) {
      if (!labels.contains(label.canonical)) {
        labels.add(label.canonical);
      }
    }

    return labels;
  }

  String normalizeAmountLabel(String value) {
    return value.trim().toLowerCase();
  }

  String canonicalizeAmountLabel(String value) {
    return AmountLabelPreset.canonicalize(value);
  }

  bool addCustomAmountLabel(String singular, String plural) {
    final normSingular = normalizeAmountLabel(singular);
    final normPlural = normalizeAmountLabel(plural);

    if (normSingular.isEmpty || normPlural.isEmpty) {
      return false;
    }

    if (AmountLabelPreset.isPredefinedLabel(normSingular) ||
        AmountLabelPreset.isPredefinedLabel(normPlural)) {
      return false;
    }

    final existingSingulars = _customAmountLabels.map((l) => l.singular);
    final existingPlurals = _customAmountLabels.map((l) => l.plural);
    if (existingSingulars.contains(normSingular) ||
        existingSingulars.contains(normPlural) ||
        existingPlurals.contains(normSingular) ||
        existingPlurals.contains(normPlural)) {
      return false;
    }

    final entry = CustomAmountLabel(singular: normSingular, plural: normPlural);
    _customAmountLabels = [..._customAmountLabels, entry];
    _prefs?.setStringList(
      _amountLabelsPrefsKey,
      _customAmountLabels.map((l) => l.toStorageString()).toList(),
    );
    notifyListeners();
    return true;
  }

  bool removeCustomAmountLabel(String value) {
    final normalized = normalizeAmountLabel(value);
    if (normalized.isEmpty || AmountLabelPreset.isPredefinedLabel(normalized)) {
      return false;
    }

    final before = _customAmountLabels.length;
    _customAmountLabels =
        _customAmountLabels
            .where((label) => label.canonical != normalized)
            .toList();
    if (_customAmountLabels.length == before) {
      return false;
    }

    _prefs?.setStringList(
      _amountLabelsPrefsKey,
      _customAmountLabels.map((l) => l.toStorageString()).toList(),
    );
    notifyListeners();
    return true;
  }

  void _loadAmountLabels() {
    final stored = _prefs?.getStringList(_amountLabelsPrefsKey) ?? [];
    final result = <CustomAmountLabel>[];
    final seenCanonicals = <String>{};

    for (final raw in stored) {
      final entry = CustomAmountLabel.fromStorageString(raw);
      if (entry.canonical.isEmpty ||
          AmountLabelPreset.isPredefinedLabel(entry.canonical)) {
        continue;
      }
      if (!seenCanonicals.contains(entry.canonical)) {
        seenCanonicals.add(entry.canonical);
        result.add(entry);
      }
    }

    _customAmountLabels = result;
  }

  bool _showAllHabits = true;

  bool get showAllHabits => _showAllHabits;

  void toggleShowAllHabits() {
    _showAllHabits = !_showAllHabits;
    notifyListeners();
  }

  int _selectedHabitId = -1;
  Map<String, String> habitLocalizedNames = {};

  /// Once the active app language's localized-name row is cleared via the clear
  /// button, it is no longer auto-filled with the habit name on expand for the
  /// rest of this habit-sheet session. Reset whenever the habit sheet opens.
  bool activeNamePrefillCleared = false;

  void notifyHabitLocalizedNamesChanged() => notifyListeners();

  int _habitCategoryId = 1;
  int _habitAmount = 0;
  Duration _habitDuration = Duration.zero;
  HabitTrackingType? _selectedHabitTrackingType;
  HealthMetricType? _selectedHealthMetric;
  HealthWorkoutType? _selectedHealthWorkoutFilter;
  bool _healthBedtimeDayBefore = false;
  int _toleranceMinutes = 0;
  TextEditingController habitAmountLabelController = TextEditingController();
  TextEditingController nameController = TextEditingController();
  TextEditingController descController = TextEditingController();
  String _iconPath = "";
  bool _isOptional = false;
  bool _optionalSome = false;
  final Set<int> _optionalDays = <int>{};
  Color? _habitColor;
  String? _habitColorName;
  ScheduleType _selectedScheduleOption = ScheduleType.daily;
  int _weeklyTarget = 1;
  int _monthlyTarget = 1;
  int _customIntervalDays = 2;
  bool _showIfMissed = false;
  final Set<int> _selectedDaysAWeek = <int>{};
  final Set<int> _selectedDaysAMonth = <int>{};
  PremadeHabitType? _selectedPremadeHabitType;

  String _alertText = "";
  bool _showAlert = false;

  String get alertText => _alertText;
  bool get showAlert => _showAlert;
  ScheduleType get selectedScheduleOption => _selectedScheduleOption;
  int get weeklyTarget => _weeklyTarget;
  int get monthlyTarget => _monthlyTarget;
  int get customIntervalDays => _customIntervalDays;
  bool get showIfMissed => _showIfMissed;
  Set<int> get selectedDaysAWeek => Set<int>.from(_selectedDaysAWeek);
  Set<int> get selectedDaysAMonth => Set<int>.from(_selectedDaysAMonth);
  PremadeHabitType? get selectedPremadeHabitType => _selectedPremadeHabitType;
  HabitTrackingType? get selectedHabitTrackingType =>
      _selectedHabitTrackingType;
  HealthMetricType? get selectedHealthMetric => _selectedHealthMetric;
  HealthWorkoutType? get selectedHealthWorkoutFilter =>
      _selectedHealthWorkoutFilter;
  bool get healthBedtimeDayBefore => _healthBedtimeDayBefore;
  int get toleranceMinutes => _toleranceMinutes;

  String get scheduleSummary {
    switch (_selectedScheduleOption) {
      case ScheduleType.daily:
        return 'Daily';
      case ScheduleType.weekly:
        return 'Weekly';
      case ScheduleType.monthly:
        return 'Monthly';
      case ScheduleType.custom:
        return 'Custom';
    }
  }

  set selectedDaysAWeek(Set<int> days) {
    _selectedDaysAWeek
      ..clear()
      ..addAll(days.where((d) => d >= 1 && d <= 7));
    weeklyTarget =
        _selectedDaysAWeek.isNotEmpty ? _selectedDaysAWeek.length : 1;
    notifyListeners();
  }

  set selectedDaysAMonth(Set<int> days) {
    _selectedDaysAMonth
      ..clear()
      ..addAll(days.where((d) => d >= 1 && d <= 31));
    monthlyTarget =
        _selectedDaysAMonth.isNotEmpty ? _selectedDaysAMonth.length : 1;
    notifyListeners();
  }

  set selectedScheduleOption(ScheduleType option) {
    _selectedScheduleOption = option;
    notifyListeners();
  }

  set weeklyTarget(int value) {
    _weeklyTarget = value.clamp(1, 6);
    notifyListeners();
  }

  set monthlyTarget(int value) {
    _monthlyTarget = value.clamp(1, 30);
    notifyListeners();
  }

  set showIfMissed(bool value) {
    _showIfMissed = value;
    notifyListeners();
  }

  set customIntervalDays(int value) {
    _customIntervalDays = value.clamp(1, 365);
    notifyListeners();
  }

  set selectedPremadeHabitType(PremadeHabitType? value) {
    _selectedPremadeHabitType = value;
    notifyListeners();
  }

  set selectedHabitTrackingType(HabitTrackingType? value) {
    _selectedHabitTrackingType = value;
    if (_selectedHabitTrackingType == HabitTrackingType.amount &&
        _habitAmount < 1) {
      _habitAmount = 1;
    }
    notifyListeners();
  }

  void hydrateHealthMetricFromHabit(HealthMetricType? metric) {
    _selectedHealthMetric = metric;
    notifyListeners();
  }

  set selectedHealthMetric(HealthMetricType? value) {
    if (value == _selectedHealthMetric) {
      return;
    }
    _selectedHealthMetric = value;

    if (value != null) {
      if (value == HealthMetricType.workouts ||
          value == HealthMetricType.mindfulness) {
        selectedHabitTrackingType ??= HabitTrackingType.duration;
      } else {
        selectedHabitTrackingType = value.trackingType;
      }

      switch (value) {
        case HealthMetricType.steps:
          habitAmountLabelController.text = AmountLabelPreset.steps.plural;
          _habitAmount = 6000;
          break;
        case HealthMetricType.activeCalories:
          habitAmountLabelController.text = AmountLabelPreset.calories.plural;
          _habitAmount = 230;
          break;
        case HealthMetricType.totalCalories:
          habitAmountLabelController.text = AmountLabelPreset.calories.plural;
          _habitAmount = 2100;
          break;
        case HealthMetricType.sleep:
          _habitAmount = 8 * 60;
          _toleranceMinutes = 30;

          break;
        case HealthMetricType.bedtime:
          _habitAmount = 22 * 60;
          break;
        case HealthMetricType.wakeTime:
          _habitAmount = 7 * 60;
          break;
        case HealthMetricType.workouts:
        case HealthMetricType.mindfulness:
          _habitAmount = 1;
          break;
        case HealthMetricType.activity:
          _habitDuration = const Duration(minutes: 30);
          break;
      }
    }
    notifyListeners();
  }

  set selectedHealthWorkoutFilter(HealthWorkoutType? value) {
    _selectedHealthWorkoutFilter = value;
    notifyListeners();
  }

  set healthBedtimeDayBefore(bool value) {
    _healthBedtimeDayBefore = value;
    notifyListeners();
  }

  set toleranceMinutes(int value) {
    _toleranceMinutes = value.clamp(0, 24 * 60);
    notifyListeners();
  }

  void clearSelectedPremadeHabitType() {
    _selectedPremadeHabitType = null;
    notifyListeners();
  }

  void applyPremadeHabitTemplate(
    PremadeHabitTemplate template, {
    bool overrideConfig = true,
    String? localizedName,
  }) {
    _selectedPremadeHabitType = template.type;
    if (!overrideConfig) {
      notifyListeners();
      return;
    }
    _habitCategoryId = template.categoryId;

    nameController.text = localizedName ?? template.name;
    descController.clear();
    _iconPath = template.iconPath;

    _habitAmount = template.amount;
    _habitDuration = Duration(minutes: template.durationMinutes);
    _selectedHealthWorkoutFilter = template.defaultWorkoutFilter;
    _toleranceMinutes = template.toleranceMinutes;
    if (template.defaultHealthMetric != null) {
      _selectedHealthMetric = template.defaultHealthMetric;
      _selectedHabitTrackingType = template.defaultHealthMetric!.trackingType;
    } else {
      _selectedHealthMetric = null;
      _selectedHabitTrackingType =
          template.amount >= 1
              ? HabitTrackingType.amount
              : template.durationMinutes > 0
              ? HabitTrackingType.duration
              : null;
    }
    habitAmountLabelController.text = canonicalizeAmountLabel(
      template.resolvedAmountLabel,
    );

    _isOptional = false;
    _optionalSome = false;
    _optionalDays.clear();
    _timeIntervalEnabled = false;
    _timeIntervalStart = 420;
    _timeIntervalEnd = 480;
    _habitNotificationsEnabled = false;
    _habitSoundKey = null;
    _habitIsAlarm = false;
    _habitNotificationTimes =
        template.notificationTimesMinutesOfDay.isNotEmpty
            ? _buildNotificationTimesFromMinutes(
              template.notificationTimesMinutesOfDay,
            )
            : _buildDefaultNotificationTimesForCategory(_habitCategoryId);

    _habitColor = null;
    _habitColorName = null;

    _selectedScheduleOption = template.scheduleType;
    _weeklyTarget = template.weeklyTarget.clamp(1, 6);
    _monthlyTarget = template.monthlyTarget.clamp(1, 30);
    _customIntervalDays = template.customIntervalDays.clamp(1, 365);

    _selectedDaysAWeek
      ..clear()
      ..addAll(template.selectedDaysAWeek.where((d) => d >= 1 && d <= 7));
    _selectedDaysAMonth
      ..clear()
      ..addAll(template.selectedDaysAMonth.where((d) => d >= 1 && d <= 31));

    notifyListeners();
  }

  /// Turns Health sync off after [template] was applied (the user declined it,
  /// or the OS permission was denied), leaving a manually tracked habit.
  ///
  /// Clears the metric, workout filter and tolerance, and resets the target to
  /// something that makes sense by hand: bedtime / wake time were times of day
  /// (no manual equivalent) so they become a plain done/not-done habit, sleep
  /// becomes a duration of the same length, and the rest keep their template
  /// amount or duration.
  void disablePremadeHealthSync(PremadeHabitTemplate template) {
    _selectedHealthMetric = null;
    _selectedHealthWorkoutFilter = null;
    _toleranceMinutes = 0;

    switch (template.defaultHealthMetric) {
      case HealthMetricType.bedtime:
      case HealthMetricType.wakeTime:
        _habitAmount = 0;
        _habitDuration = Duration.zero;
      case HealthMetricType.sleep:
        _habitAmount = 0;
        _habitDuration = Duration(minutes: template.amount);
      default:
        _habitAmount = template.amount;
        _habitDuration = Duration(minutes: template.durationMinutes);
    }

    _selectedHabitTrackingType =
        _habitAmount >= 1
            ? HabitTrackingType.amount
            : _habitDuration.inMinutes > 0
            ? HabitTrackingType.duration
            : null;
    notifyListeners();
  }

  void applyPremadeHabitTemplateSelectively(
    PremadeHabitTemplate template, {
    required Set<PremadeTemplateField> fields,
    String? localizedName,
  }) {
    _selectedPremadeHabitType = template.type;

    if (fields.contains(PremadeTemplateField.name)) {
      nameController.text = localizedName ?? template.name;
      descController.clear();
    }
    if (fields.contains(PremadeTemplateField.icon)) {
      _iconPath = template.iconPath;
      _habitColor = null;
      _habitColorName = null;
    }
    if (fields.contains(PremadeTemplateField.category)) {
      _habitCategoryId = template.categoryId;
    }

    final applyTarget = fields.contains(PremadeTemplateField.target);
    final applyHealth = fields.contains(PremadeTemplateField.healthSync);

    if (applyHealth && template.defaultHealthMetric != null) {
      _selectedHealthMetric = template.defaultHealthMetric;
      _selectedHealthWorkoutFilter = template.defaultWorkoutFilter;
      _toleranceMinutes = template.toleranceMinutes;
    }
    if (applyTarget) {
      _habitAmount = template.amount;
      _habitDuration = Duration(minutes: template.durationMinutes);
      habitAmountLabelController.text = canonicalizeAmountLabel(
        template.resolvedAmountLabel,
      );
    }

    if (applyTarget || applyHealth) {
      _selectedHabitTrackingType =
          _selectedHealthMetric != null
              ? _selectedHealthMetric!.trackingType
              : _habitAmount >= 1
              ? HabitTrackingType.amount
              : _habitDuration.inMinutes > 0
              ? HabitTrackingType.duration
              : null;
    }

    if (fields.contains(PremadeTemplateField.schedule)) {
      _selectedScheduleOption = template.scheduleType;
      _weeklyTarget = template.weeklyTarget.clamp(1, 6);
      _monthlyTarget = template.monthlyTarget.clamp(1, 30);
      _customIntervalDays = template.customIntervalDays.clamp(1, 365);
      _selectedDaysAWeek
        ..clear()
        ..addAll(template.selectedDaysAWeek.where((d) => d >= 1 && d <= 7));
      _selectedDaysAMonth
        ..clear()
        ..addAll(template.selectedDaysAMonth.where((d) => d >= 1 && d <= 31));
    }
    if (fields.contains(PremadeTemplateField.notifications)) {
      _habitNotificationsEnabled = false;
      _habitSoundKey = null;
    _habitIsAlarm = false;
      _habitNotificationTimes =
          template.notificationTimesMinutesOfDay.isNotEmpty
              ? _buildNotificationTimesFromMinutes(
                template.notificationTimesMinutesOfDay,
              )
              : _buildDefaultNotificationTimesForCategory(_habitCategoryId);
    }

    notifyListeners();
  }

  void toggleWeeklyDay(int weekday) {
    if (weekday < 1 || weekday > 7) return;
    if (_selectedDaysAWeek.contains(weekday)) {
      _selectedDaysAWeek.remove(weekday);
    } else {
      _selectedDaysAWeek.add(weekday);
    }
    weeklyTarget =
        _selectedDaysAWeek.isNotEmpty ? _selectedDaysAWeek.length : 1;
    notifyListeners();
  }

  void toggleMonthlyDay(int day) {
    if (day < 1 || day > 31) return;
    if (_selectedDaysAMonth.contains(day)) {
      _selectedDaysAMonth.remove(day);
    } else {
      _selectedDaysAMonth.add(day);
    }
    monthlyTarget =
        _selectedDaysAMonth.isNotEmpty ? _selectedDaysAMonth.length : 1;
    notifyListeners();
  }

  void setScheduleFromHabit({
    required ScheduleType scheduleType,
    required int weeklyTarget,
    required int monthlyTarget,
    required int customIntervalDays,
    required List<int> selectedDaysAWeek,
    required List<int> selectedDaysAMonth,
    bool showIfMissed = false,
  }) {
    _selectedScheduleOption = scheduleType;
    _showIfMissed = showIfMissed;
    _weeklyTarget = weeklyTarget.clamp(1, 6);
    _monthlyTarget = monthlyTarget.clamp(1, 30);
    _customIntervalDays = customIntervalDays.clamp(1, 365);
    _selectedDaysAWeek
      ..clear()
      ..addAll(selectedDaysAWeek.where((d) => d >= 1 && d <= 7));
    _selectedDaysAMonth
      ..clear()
      ..addAll(selectedDaysAMonth.where((d) => d >= 1 && d <= 31));
    notifyListeners();
  }

  set alertText(String value) {
    _alertText = value;
    notifyListeners();
  }

  void toggleAlert({bool? show}) {
    _showAlert = show ?? !_showAlert;
    notifyListeners();
  }

  bool _timeIntervalEnabled = false;
  int _timeIntervalStart = 420;
  int _timeIntervalEnd = 480;
  bool _habitNotificationsEnabled = false;
  List<HabitNotificationTime> _habitNotificationTimes = [
    HabitNotificationTime(
      id: DateTime.now().microsecondsSinceEpoch,
      minutesOfDay: 9 * 60,
    ),
  ];

  bool get timeIntervalEnabled => _timeIntervalEnabled;
  int get timeIntervalStart => _timeIntervalStart;
  int get timeIntervalEnd => _timeIntervalEnd;
  bool get habitNotificationsEnabled => _habitNotificationsEnabled;
  List<HabitNotificationTime> get habitNotificationTimes =>
      _habitNotificationTimes.map((slot) => slot.copy()).toList();

  // Per-habit notification sound override draft. null = inherit global default.
  String? _habitSoundKey;
  String? get habitSoundKey => _habitSoundKey;
  set habitSoundKey(String? value) {
    _habitSoundKey = value;
    notifyListeners();
  }

  // Per-habit alarm draft: reminders ring until dismissed instead of a normal notification.
  bool _habitIsAlarm = false;
  bool get habitIsAlarm => _habitIsAlarm;
  set habitIsAlarm(bool value) {
    _habitIsAlarm = value;
    notifyListeners();
  }

  set timeIntervalEnabled(bool value) {
    _timeIntervalEnabled = value;
    notifyListeners();
  }

  set timeIntervalStart(int value) {
    _timeIntervalStart = value;
    notifyListeners();
  }

  set timeIntervalEnd(int value) {
    _timeIntervalEnd = value;
    notifyListeners();
  }

  set habitNotificationsEnabled(bool value) {
    _habitNotificationsEnabled = value;
    notifyListeners();
  }

  void setNotificationsFromHabit({
    required bool enabled,
    required List<HabitNotificationTime> notificationTimes,
    String? soundKey,
    bool isAlarm = false,
  }) {
    _habitNotificationsEnabled = enabled;
    _habitSoundKey = soundKey;
    _habitIsAlarm = isAlarm;
    if (notificationTimes.isEmpty) {
      _habitNotificationTimes = _buildDefaultNotificationTimesForCategory(
        _habitCategoryId,
      );
    } else {
      _habitNotificationTimes =
          notificationTimes.map((slot) => slot.copy()).toList();
    }
    notifyListeners();
  }

  void addHabitNotificationTime({int? minutesOfDay, List<int>? days}) {
    final defaultMinutesOfDay = _getDefaultNotificationTimeForCategory(
      _habitCategoryId,
    );
    _habitNotificationTimes = [
      ..._habitNotificationTimes,
      HabitNotificationTime(
        id: DateTime.now().microsecondsSinceEpoch,
        minutesOfDay: (minutesOfDay ?? defaultMinutesOfDay).clamp(
          0,
          (24 * 60) - 1,
        ),
        days: days == null ? null : List<int>.from(days),
      ),
    ];
    notifyListeners();
  }

  void updateHabitNotificationTime(
    int id,
    int minutesOfDay, {
    List<int>? days,
  }) {
    _habitNotificationTimes =
        _habitNotificationTimes
            .map(
              (slot) =>
                  slot.id == id
                      ? HabitNotificationTime(
                        id: slot.id,
                        minutesOfDay: minutesOfDay.clamp(0, (24 * 60) - 1),
                        days:
                            // null shouldnt happen, but to guard it wil default to existing values
                            days == null
                                ? List<int>.from(slot.days)
                                : List<int>.from(days),
                      )
                      : slot,
            )
            .toList();
    notifyListeners();
  }

  /// Replaces every reminder with one at [minutesOfDay] (following the habit
  /// schedule) and turns reminders on. Editor state only; the sheet saves it.
  void replaceHabitNotificationTimes(int minutesOfDay) {
    _habitNotificationsEnabled = true;
    _habitNotificationTimes = [
      HabitNotificationTime(
        id: DateTime.now().microsecondsSinceEpoch,
        minutesOfDay: minutesOfDay.clamp(0, (24 * 60) - 1),
      ),
    ];
    notifyListeners();
  }

  bool removeHabitNotificationTime(int id) {
    final previousLength = _habitNotificationTimes.length;
    _habitNotificationTimes =
        _habitNotificationTimes.where((slot) => slot.id != id).toList();
    if (_habitNotificationTimes.length == previousLength) {
      return false;
    }

    notifyListeners();
    return true;
  }

  bool get shouldUpdateStreaks => _shouldUpdateStreaks;

  set shouldUpdateStreaks(bool value) {
    _shouldUpdateStreaks = value;
    _prefs?.setBool('shouldUpdateStreaks', value);
    notifyListeners();
  }

  // In-memory only: true while the streak celebration dialog is being evaluated
  // or shown. Used so the insight sheet defers and never overlaps it. Not
  // persisted — it must never survive a relaunch, and intentionally does not
  // notify listeners (it is a transient coordination flag, not UI state).
  bool streakCelebrationPendingOrActive = false;

  // In-memory only: when the streak moment last asked iOS / Android for a
  // store review. The system prompt tells the app nothing about when it
  // closes, so the goal check-in sheets keep clear of it for a while
  // (GoalCheckInFlow.afterReviewPause) instead of opening under it.
  DateTime? reviewAskedAt;

  void toggleOptional() {
    _isOptional = !_isOptional;
    notifyListeners();
  }

  set isOptional(bool value) {
    _isOptional = value;
    notifyListeners();
  }

  set iconPath(String newPath) {
    if (_iconPath != newPath) {
      Future.delayed(Duration(milliseconds: 150)).then((value) {
        _iconPath = newPath;
        notifyListeners();
      });
    }
  }

  void setIconPathImmediately(String newPath) {
    if (_iconPath == newPath) {
      return;
    }
    _iconPath = newPath;
    notifyListeners();
  }

  set selectedHabitId(int id) {
    _selectedHabitId = id;
    notifyListeners();
  }

  set habitCategoryId(int id) {
    final previousCategoryId = _habitCategoryId;
    final hasCategoryDefaultNotifs = _matchesCategoryDefaultNotificationTimes(
      _habitNotificationTimes,
      previousCategoryId,
    );

    _habitCategoryId = id;

    if (hasCategoryDefaultNotifs) {
      _habitNotificationTimes = _buildDefaultNotificationTimesForCategory(id);
    }
    notifyListeners();
  }

  set habitAmount(int value) {
    _habitAmount = value;
    notifyListeners();
  }

  set habitDuration(Duration value) {
    _habitDuration = value;
    notifyListeners();
  }

  set habitColor(Color? color) {
    _habitColor = color;
    notifyListeners();
  }

  Color? get habitColor => _habitColor;

  set habitColorName(String? value) {
    _habitColorName = value;
    notifyListeners();
  }

  void reset() {
    _selectedHabitId = -1;
    _habitAmount = 0;
    _showAllHabits = true;

    _habitDuration = Duration.zero;
    _selectedHabitTrackingType = null;
    _selectedHealthMetric = null;
    _selectedHealthWorkoutFilter = null;
    _healthBedtimeDayBefore = false;
    _toleranceMinutes = 0;

    _habitCategoryId = 1;
    habitAmountLabelController.text = AmountLabelPreset.times.plural;
    nameController.clear();
    descController.clear();
    _iconPath = EmojiService.defaultEmoji;
    _isOptional = false;
    _optionalSome = false;
    _optionalDays.clear();

    _timeIntervalEnabled = false;
    _timeIntervalStart = 420;
    _timeIntervalEnd = 480;
    _habitNotificationsEnabled = false;
    _habitSoundKey = null;
    _habitIsAlarm = false;
    _habitNotificationTimes = _buildDefaultNotificationTimesForCategory(
      _habitCategoryId,
    );

    _habitColor = null;
    _habitColorName = null;
    _selectedScheduleOption = ScheduleType.daily;
    _weeklyTarget = 1;
    _monthlyTarget = 1;
    _customIntervalDays = 2;
    _showIfMissed = false;
    _selectedDaysAWeek.clear();
    _selectedDaysAMonth.clear();
    _selectedPremadeHabitType = null;
    habitLocalizedNames = {};
    activeNamePrefillCleared = false;

    notifyListeners();
  }

  int get selectedHabitId => _selectedHabitId;

  int get habitCategoryId => _habitCategoryId;

  int get habitAmount => _habitAmount;

  Duration get habitDuration => _habitDuration;

  String get iconPath => _iconPath;

  bool get isOptional => _isOptional;

  // ─── Optional on some weekdays ────────────────────────

  /// The weekdays the edited schedule plans, empty when it has no fixed ones.
  List<int> get plannedWeekdays =>
      Habit.fixedWeekdays(_selectedScheduleOption, _selectedDaysAWeek.toList());

  OptionalMode get optionalMode =>
      _isOptional
          ? OptionalMode.every
          : _optionalSome
          ? OptionalMode.some
          : OptionalMode.never;

  set optionalMode(OptionalMode mode) {
    _isOptional = mode == OptionalMode.every;
    _optionalSome = mode == OptionalMode.some;
    notifyListeners();
  }

  /// The picked days, also those the schedule doesn't plan right now: they
  /// come back when it does again. [resolvedOptional] is what gets saved.
  Set<int> get optionalDays => Set<int>.of(_optionalDays);

  void toggleOptionalDay(int weekday) {
    if (weekday < 1 || weekday > 7) return;
    if (!_optionalDays.remove(weekday)) _optionalDays.add(weekday);
    notifyListeners();
  }

  void setOptionalFromHabit(Habit habit) {
    _isOptional = habit.optional;
    _optionalSome = !habit.optional && habit.optionalDays.isNotEmpty;
    _optionalDays
      ..clear()
      ..addAll(habit.optionalDays);
    notifyListeners();
  }

  ({bool optional, List<int> days}) get resolvedOptional =>
      Habit.resolveOptional(
        optional: _isOptional,
        days: _optionalSome ? _optionalDays : const [],
        scheduleType: _selectedScheduleOption,
        selectedDaysAWeek: _selectedDaysAWeek.toList(),
      );

  Color? getHabitColor(ThemeProvider tp) {
    if (_habitColorName != null) {
      final spec = OldColorService.habitColorSpecs[_habitColorName!];
      if (spec != null) {
        return tp.isDark ? spec.dark : spec.light;
      }
    }
    return null;
  }

  Color? getHabitTextColor(ThemeProvider tp) {
    if (_habitColorName != null) {
      final spec = OldColorService.habitColorSpecs[_habitColorName!];
      if (spec != null) {
        return tp.isDark ? spec.darkText : spec.lightText;
      }
    }
    if (_habitColor != null) {
      // provide minimal contrast by flipping toward darker tone for text
      return tp.isDark ? _habitColor!.lighten(35) : _habitColor!.darken(35);
    }
    return null;
  }

  String? get habitColorName => _habitColorName;

  int _getDefaultNotificationTimeForCategory(int categoryId) {
    switch (categoryId) {
      case 2:
        return 9 * 60; // Morning 09:00
      case 3:
        return 14 * 60; // Afternoon 14:00
      case 4:
        return 21 * 60; // Evening 21:00
      case 1:
      default:
        return 9 * 60; // Any time 09:00
    }
  }

  List<HabitNotificationTime> _buildDefaultNotificationTimesForCategory(
    int categoryId,
  ) {
    return [
      HabitNotificationTime(
        id: DateTime.now().microsecondsSinceEpoch,
        minutesOfDay: _getDefaultNotificationTimeForCategory(categoryId),
      ),
    ];
  }

  List<HabitNotificationTime> _buildNotificationTimesFromMinutes(
    List<int> minutesOfDay,
  ) {
    final baseId = DateTime.now().microsecondsSinceEpoch;
    return minutesOfDay
        .asMap()
        .entries
        .map(
          (entry) => HabitNotificationTime(
            id: baseId + entry.key,
            minutesOfDay: entry.value.clamp(0, (24 * 60) - 1),
          ),
        )
        .toList();
  }

  bool _matchesCategoryDefaultNotificationTimes(
    List<HabitNotificationTime> notificationTimes,
    int categoryId,
  ) {
    if (notificationTimes.length != 1) {
      return false;
    }

    return notificationTimes.first.minutesOfDay ==
        _getDefaultNotificationTimeForCategory(categoryId);
  }
}
