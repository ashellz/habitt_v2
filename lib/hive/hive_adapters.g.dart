// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'hive_adapters.dart';

// **************************************************************************
// AdaptersGenerator
// **************************************************************************

class HabitAdapter extends TypeAdapter<Habit> {
  @override
  final typeId = 0;

  @override
  Habit read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    dynamic field0,
        field1,
        field2,
        field3,
        field4,
        field5,
        field6,
        field8,
        field9,
        field10,
        field11,
        field12,
        field13,
        field14,
        field15,
        field17,
        field18,
        field19,
        field20,
        field22,
        field23,
        field24,
        field25,
        field26,
        field27,
        field28,
        field29,
        field30,
        field31,
        field32,
        field33,
        field34,
        field35,
        field36,
        field37,
        field38,
        field39,
        field40,
        field41,
        field42,
        field43,
        field44,
        field45,
        field46,
        field47,
        field48,
        field49,
        field50,
        field51,
        field52,
        field53,
        field54,
        field55,
        field56,
        field57,
        field58;
    for (var i = 0; i < numOfFields; i++) {
      switch (reader.readByte()) {
        case 0:
          field0 = reader.read();
        case 1:
          field1 = reader.read();
        case 2:
          field2 = reader.read();
        case 3:
          field3 = reader.read();
        case 4:
          field4 = reader.read();
        case 5:
          field5 = reader.read();
        case 6:
          field6 = reader.read();
        case 8:
          field8 = reader.read();
        case 9:
          field9 = reader.read();
        case 10:
          field10 = reader.read();
        case 11:
          field11 = reader.read();
        case 12:
          field12 = reader.read();
        case 13:
          field13 = reader.read();
        case 14:
          field14 = reader.read();
        case 15:
          field15 = reader.read();
        case 17:
          field17 = reader.read();
        case 18:
          field18 = reader.read();
        case 19:
          field19 = reader.read();
        case 20:
          field20 = reader.read();
        case 22:
          field22 = reader.read();
        case 23:
          field23 = reader.read();
        case 24:
          field24 = reader.read();
        case 25:
          field25 = reader.read();
        case 26:
          field26 = reader.read();
        case 27:
          field27 = reader.read();
        case 28:
          field28 = reader.read();
        case 29:
          field29 = reader.read();
        case 30:
          field30 = reader.read();
        case 31:
          field31 = reader.read();
        case 32:
          field32 = reader.read();
        case 33:
          field33 = reader.read();
        case 34:
          field34 = reader.read();
        case 35:
          field35 = reader.read();
        case 36:
          field36 = reader.read();
        case 37:
          field37 = reader.read();
        case 38:
          field38 = reader.read();
        case 39:
          field39 = reader.read();
        case 40:
          field40 = reader.read();
        case 41:
          field41 = reader.read();
        case 42:
          field42 = reader.read();
        case 43:
          field43 = reader.read();
        case 44:
          field44 = reader.read();
        case 45:
          field45 = reader.read();
        case 46:
          field46 = reader.read();
        case 47:
          field47 = reader.read();
        case 48:
          field48 = reader.read();
        case 49:
          field49 = reader.read();
        case 50:
          field50 = reader.read();
        case 51:
          field51 = reader.read();
        case 52:
          field52 = reader.read();
        case 53:
          field53 = reader.read();
        case 54:
          field54 = reader.read();
        case 55:
          field55 = reader.read();
        case 56:
          field56 = reader.read();
        case 57:
          field57 = reader.read();
        case 58:
          field58 = reader.read();
        default:
          reader.read();
      }
    }
    return Habit(
      id: (field0 as num).toInt(),
      name: field1 as String,
      description: field2 == null ? "" : field2 as String,
      iconPath: field3 as String,
      categoryId: (field4 as num).toInt(),
      order: field36 == null ? 0 : (field36 as num).toInt(),
      optionalOrder: field53 == null ? 0 : (field53 as num).toInt(),
      amountLabel:
          field13 == null
              ? AmountLabelPreset.defaultAmountLabel
              : field13 as String,
      tag: field5 == null ? "No tag" : field5 as String,
      completed: field6 == null ? false : field6 as bool,
      skipped: field14 == null ? false : field14 as bool,
      amount: field8 == null ? 0 : (field8 as num).toInt(),
      amountCompleted: field9 == null ? 0 : (field9 as num).toInt(),
      duration: field10 == null ? 0 : (field10 as num).toInt(),
      durationCompleted: field11 == null ? 0 : (field11 as num).toInt(),
      streak: field12 == null ? 0 : (field12 as num).toInt(),
      longestStreak: field15 == null ? 0 : (field15 as num).toInt(),
      optional: field25 == null ? false : field25 as bool,
      optionalDays: (field58 as List?)?.cast<int>(),
      timeIntervalEnabled: field17 == null ? false : field17 as bool,
      timeIntervalStart: field18 == null ? 420 : (field18 as num).toInt(),
      timeIntervalEnd: field19 == null ? 450 : (field19 as num).toInt(),
      scheduleType:
          field26 == null ? ScheduleType.daily : field26 as ScheduleType,
      weeklyTarget: field27 == null ? 1 : (field27 as num).toInt(),
      monthlyTarget: field28 == null ? 1 : (field28 as num).toInt(),
      customIntervalDays: field29 == null ? 2 : (field29 as num).toInt(),
      selectedDaysAWeek: (field30 as List?)?.cast<int>(),
      selectedDaysAMonth: (field31 as List?)?.cast<int>(),
      customAppearance: (field32 as List?)?.cast<String>(),
      showIfMissed: field55 == null ? false : field55 as bool,
      timesCompletedThisWeek: field33 == null ? 0 : (field33 as num).toInt(),
      timesCompletedThisMonth: field34 == null ? 0 : (field34 as num).toInt(),
      createdAt: field37 as DateTime?,
      lastCustomUpdate: field35 as DateTime?,
      colorName: field22 as String?,
      notificationsEnabled: field40 == null ? false : field40 as bool,
      notificationTimes: (field41 as List?)?.cast<HabitNotificationTime>(),
      soundKey: field45 as String?,
      isAlarm: field54 == null ? false : field54 as bool,
      premadeHabitType: field38 as PremadeHabitType?,
      trackingType: field39 as HabitTrackingType?,
      healthMetric: field47 as HealthMetricType?,
      healthWorkoutFilter: field48 as HealthWorkoutType?,
      healthBedtimeDayBefore: field51 == null ? false : field51 as bool,
      toleranceMinutes: field49 == null ? 0 : (field49 as num).toInt(),
      healthSessions: (field50 as List?)?.cast<HealthSessionDetail>(),
      healthManualOverride: field52 == null ? false : field52 as bool,
      dayGoal: field57 == null ? 0 : (field57 as num).toInt(),
      isDeleted: field24 as bool?,
      isPaused: field43 as bool?,
      pausedRanges: (field56 as List?)?.cast<DateTime>(),
      deletedAt: field46 as DateTime?,
      timestamps: (field23 as Map?)?.cast<String, DateTime>(),
      insightPopstonedUntil: field42 as DateTime?,
      localizedNames: (field44 as Map?)?.cast<String, String>(),
    )..color = field20 as String?;
  }

  @override
  void write(BinaryWriter writer, Habit obj) {
    writer
      ..writeByte(56)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.description)
      ..writeByte(3)
      ..write(obj.iconPath)
      ..writeByte(4)
      ..write(obj.categoryId)
      ..writeByte(5)
      ..write(obj.tag)
      ..writeByte(6)
      ..write(obj.completed)
      ..writeByte(8)
      ..write(obj.amount)
      ..writeByte(9)
      ..write(obj.amountCompleted)
      ..writeByte(10)
      ..write(obj.duration)
      ..writeByte(11)
      ..write(obj.durationCompleted)
      ..writeByte(12)
      ..write(obj.streak)
      ..writeByte(13)
      ..write(obj.amountLabel)
      ..writeByte(14)
      ..write(obj.skipped)
      ..writeByte(15)
      ..write(obj.longestStreak)
      ..writeByte(17)
      ..write(obj.timeIntervalEnabled)
      ..writeByte(18)
      ..write(obj.timeIntervalStart)
      ..writeByte(19)
      ..write(obj.timeIntervalEnd)
      ..writeByte(20)
      ..write(obj.color)
      ..writeByte(22)
      ..write(obj.colorName)
      ..writeByte(23)
      ..write(obj.timestamps)
      ..writeByte(24)
      ..write(obj.isDeleted)
      ..writeByte(25)
      ..write(obj.optional)
      ..writeByte(26)
      ..write(obj.scheduleType)
      ..writeByte(27)
      ..write(obj.weeklyTarget)
      ..writeByte(28)
      ..write(obj.monthlyTarget)
      ..writeByte(29)
      ..write(obj.customIntervalDays)
      ..writeByte(30)
      ..write(obj.selectedDaysAWeek)
      ..writeByte(31)
      ..write(obj.selectedDaysAMonth)
      ..writeByte(32)
      ..write(obj.customAppearance)
      ..writeByte(33)
      ..write(obj.timesCompletedThisWeek)
      ..writeByte(34)
      ..write(obj.timesCompletedThisMonth)
      ..writeByte(35)
      ..write(obj.lastCustomUpdate)
      ..writeByte(36)
      ..write(obj.order)
      ..writeByte(37)
      ..write(obj.createdAt)
      ..writeByte(38)
      ..write(obj.premadeHabitType)
      ..writeByte(39)
      ..write(obj.trackingType)
      ..writeByte(40)
      ..write(obj.notificationsEnabled)
      ..writeByte(41)
      ..write(obj.notificationTimes)
      ..writeByte(42)
      ..write(obj.insightPopstonedUntil)
      ..writeByte(43)
      ..write(obj.isPaused)
      ..writeByte(44)
      ..write(obj.localizedNames)
      ..writeByte(45)
      ..write(obj.soundKey)
      ..writeByte(46)
      ..write(obj.deletedAt)
      ..writeByte(47)
      ..write(obj.healthMetric)
      ..writeByte(48)
      ..write(obj.healthWorkoutFilter)
      ..writeByte(49)
      ..write(obj.toleranceMinutes)
      ..writeByte(50)
      ..write(obj.healthSessions)
      ..writeByte(51)
      ..write(obj.healthBedtimeDayBefore)
      ..writeByte(52)
      ..write(obj.healthManualOverride)
      ..writeByte(53)
      ..write(obj.optionalOrder)
      ..writeByte(54)
      ..write(obj.isAlarm)
      ..writeByte(55)
      ..write(obj.showIfMissed)
      ..writeByte(56)
      ..write(obj.pausedRanges)
      ..writeByte(57)
      ..write(obj.dayGoal)
      ..writeByte(58)
      ..write(obj.optionalDays);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HabitAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class DayAdapter extends TypeAdapter<Day> {
  @override
  final typeId = 1;

  @override
  Day read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    dynamic field0, field1, field2, field3;
    for (var i = 0; i < numOfFields; i++) {
      switch (reader.readByte()) {
        case 0:
          field0 = reader.read();
        case 1:
          field1 = reader.read();
        case 2:
          field2 = reader.read();
        case 3:
          field3 = reader.read();
        default:
          reader.read();
      }
    }
    return Day(
      date: field0 as DateTime,
      habits: (field1 as List).cast<Habit>(),
      timestamp: field2 as DateTime?,
      isAutoCreated: field3 == null ? false : field3 as bool,
    );
  }

  @override
  void write(BinaryWriter writer, Day obj) {
    writer
      ..writeByte(4)
      ..writeByte(0)
      ..write(obj.date)
      ..writeByte(1)
      ..write(obj.habits)
      ..writeByte(2)
      ..write(obj.timestamp)
      ..writeByte(3)
      ..write(obj.isAutoCreated);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DayAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
