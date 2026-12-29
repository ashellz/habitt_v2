import 'package:habitt/models/habit.dart';
import 'package:habitt/models/health_metric_type.dart';
import 'package:habitt/models/health_session_detail.dart';
import 'package:habitt/models/health_workout_type.dart';
import 'package:habitt/models/premade_habit_type.dart';
import 'package:habitt/models/schedule_type.dart';

Habit buildTestHabit({
  int id = 1,
  String name = 'Drink water',
  int amount = 10,
  int amountCompleted = 0,
  String amountLabel = 'dl',
  int duration = 0,
  int durationCompleted = 0,
  HabitTrackingType? trackingType = HabitTrackingType.amount,
  HealthMetricType? healthMetric,
  HealthWorkoutType? healthWorkoutFilter,
  bool healthBedtimeDayBefore = false,
  int toleranceMinutes = 0,
  List<HealthSessionDetail>? healthSessions,
  ScheduleType scheduleType = ScheduleType.daily,
  int weeklyTarget = 1,
  int monthlyTarget = 1,
  int timesCompletedThisWeek = 0,
  int timesCompletedThisMonth = 0,
  bool optional = false,
  List<int>? optionalDays,
  List<int>? selectedDaysAWeek,
  PremadeHabitType? premadeHabitType = PremadeHabitType.drinkWater,
  DateTime? createdAt,
  Map<String, DateTime>? timestamps,
}) {
  return Habit(
    id: id,
    name: name,
    iconPath: '📚',
    categoryId: 1,
    amount: amount,
    amountCompleted: amountCompleted,
    amountLabel: amountLabel,
    duration: duration,
    durationCompleted: durationCompleted,
    trackingType: trackingType,
    healthMetric: healthMetric,
    healthWorkoutFilter: healthWorkoutFilter,
    healthBedtimeDayBefore: healthBedtimeDayBefore,
    toleranceMinutes: toleranceMinutes,
    healthSessions: healthSessions,
    scheduleType: scheduleType,
    weeklyTarget: weeklyTarget,
    monthlyTarget: monthlyTarget,
    timesCompletedThisWeek: timesCompletedThisWeek,
    timesCompletedThisMonth: timesCompletedThisMonth,
    optional: optional,
    optionalDays: optionalDays,
    selectedDaysAWeek: selectedDaysAWeek,
    premadeHabitType: premadeHabitType,
    createdAt: createdAt,
    timestamps: timestamps,
  );
}
