import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/habit_notification_time.dart';
import 'package:habitt/models/health_metric_type.dart';
import 'package:habitt/models/premade_habit_template.dart';
import 'package:habitt/models/premade_habit_type.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/util/amount_label_preset.dart';
import 'package:habitt/util/category_for_minutes.dart';
import 'package:habitt/util/custom_appearance.dart';
import 'package:habitt/widgets/sheets/habit_sheet.dart' show getUniqueId;

/// A habit picked during onboarding, edited on the setup step and turned into
/// a [Habit] once the flow reaches the first completion.
class OnboardingDraft {
  OnboardingDraft._({
    required this.key,
    required this.template,
    required this.customName,
    required this.icon,
    required this.categoryId,
    required this.amount,
    required this.amountLabel,
    required this.durationMinutes,
    this.startMinutes,
    this.endMinutes,
  });

  factory OnboardingDraft.fromTemplate(PremadeHabitTemplate template) {
    final start = _prefillStart(template);
    final draft = OnboardingDraft._(
      key: template.type.name,
      template: template,
      customName: '',
      icon: template.iconPath,
      categoryId:
          start == null ? template.categoryId : categoryIdForMinutes(start),
      amount: template.amount,
      // the catalog leaves these as "times", the metric says what they count
      amountLabel: switch (template.defaultHealthMetric) {
        HealthMetricType.steps => AmountLabelPreset.steps.plural,
        HealthMetricType.activeCalories => AmountLabelPreset.calories.plural,
        _ => template.resolvedAmountLabel,
      },
      durationMinutes: template.durationMinutes,
      startMinutes: start,
      endMinutes: start,
    );

    // by hand these have no amount to reach (same as declining Health on a
    // premade habit)
    switch (template.defaultHealthMetric) {
      case HealthMetricType.sleep:
        draft
          ..amount = 0
          ..durationMinutes = template.amount;
      case HealthMetricType.bedtime || HealthMetricType.wakeTime:
        draft.amount = 0;
      default:
        break;
    }

    if (template.type == PremadeHabitType.workoutCombined) {
      draft
        ..schedule = ScheduleType.weekly
        ..weekdays = {1, 3, 5};
    } else {
      draft
        ..schedule = template.scheduleType
        ..weekdays = {...template.selectedDaysAWeek}
        ..monthDays = {...template.selectedDaysAMonth};
    }
    return draft;
  }

  factory OnboardingDraft.custom({
    required int number,
    required String name,
    required String icon,
  }) => OnboardingDraft._(
    key: 'custom$number',
    template: null,
    customName: name,
    icon: icon,
    categoryId: 1,
    amount: 0,
    amountLabel: AmountLabelPreset.defaultAmountLabel,
    durationMinutes: 0,
  );

  final String key;
  final PremadeHabitTemplate? template;
  final String customName;
  final String icon;

  int categoryId;
  int amount;
  String amountLabel;
  int durationMinutes;

  ScheduleType schedule = ScheduleType.daily;
  Set<int> weekdays = {};
  Set<int> monthDays = {};

  /// Null when the habit has no time of its own, only a part of the day.
  int? startMinutes;
  int? endMinutes;

  bool health = false;
  bool remind = false;
  bool alarm = false;

  // the Health target while Health is on: minutes of sleep, or a time of day
  int? _healthAmount;

  static int? _prefillStart(PremadeHabitTemplate template) {
    return switch (template.type) {
      PremadeHabitType.read => 17 * 60,
      PremadeHabitType.workoutCombined => 18 * 60,
      _ => template.notificationTimesMinutesOfDay.firstOrNull,
    };
  }

  HealthMetricType? get healthMetric => template?.defaultHealthMetric;

  String name(AppLocalizations loc) =>
      template?.localizedName(loc) ?? customName;

  bool get isSleep => healthMetric == HealthMetricType.sleep;

  bool get isTimeOfDayTarget =>
      health &&
      (healthMetric == HealthMetricType.bedtime ||
          healthMetric == HealthMetricType.wakeTime);

  bool get isRange => startMinutes != null && endMinutes != startMinutes;

  /// Minutes of sleep or the wake / bed time, while Health is on.
  int get healthAmount => _healthAmount ?? template?.amount ?? 0;
  set healthAmount(int value) => _healthAmount = value;

  int get reminderMinutes =>
      startMinutes ??
      switch (categoryId) {
        3 => 14 * 60,
        4 => 21 * 60,
        _ => 9 * 60,
      };

  void setExactTime(int minutes) => setRange(minutes, minutes);

  void setRange(int start, int end) {
    startMinutes = start;
    endMinutes = end;
    categoryId = categoryIdForMinutes(start);
  }

  void setPartOfDay(int category) {
    startMinutes = null;
    endMinutes = null;
    categoryId = category;
  }

  HabitTrackingType? get _trackingType {
    if (health) return healthMetric!.trackingType;
    if (amount >= 1) return HabitTrackingType.amount;
    if (durationMinutes > 0) return HabitTrackingType.duration;
    return null;
  }

  /// The habit this draft describes, with a new id unless [id] is given.
  Habit toHabit(AppLocalizations loc, {int? id}) {
    final timeOfHealth = health && (isSleep || isTimeOfDayTarget);
    final start = startMinutes;

    return Habit(
      id: id ?? getUniqueId(),
      name: name(loc),
      iconPath: icon,
      categoryId: categoryId,
      tag: loc.noTag,
      amount: timeOfHealth ? healthAmount : amount,
      amountLabel: AmountLabelPreset.canonicalize(amountLabel),
      duration: timeOfHealth ? 0 : durationMinutes * 60,
      trackingType: _trackingType,
      healthMetric: health ? healthMetric : null,
      healthWorkoutFilter: health ? template?.defaultWorkoutFilter : null,
      toleranceMinutes: health ? template?.toleranceMinutes ?? 0 : 0,
      timeIntervalEnabled: start != null,
      timeIntervalStart: start ?? 420,
      timeIntervalEnd: endMinutes ?? 480,
      scheduleType: schedule,
      weeklyTarget: weekdays.isEmpty ? 1 : weekdays.length,
      monthlyTarget: monthDays.isEmpty ? 1 : monthDays.length,
      selectedDaysAWeek: weekdays.toList()..sort(),
      selectedDaysAMonth: monthDays.toList()..sort(),
      customAppearance: buildCustomAppearanceFromToday(2),
      createdAt: DateTime.now().toUtc(),
      lastCustomUpdate: DateTime.now().toUtc(),
      notificationsEnabled: remind || alarm,
      notificationTimes: [
        HabitNotificationTime(
          id: DateTime.now().microsecondsSinceEpoch,
          minutesOfDay: reminderMinutes,
        ),
      ],
      isAlarm: alarm,
      premadeHabitType: template?.type,
    );
  }
}
