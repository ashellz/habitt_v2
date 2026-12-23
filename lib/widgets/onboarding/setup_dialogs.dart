import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/health_metric_type.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/util/format_minutes_of_day.dart';
import 'package:habitt/util/get_duration_string.dart';
import 'package:habitt/util/onboarding_draft.dart';
import 'package:habitt/util/resolve_amount_label_for_value.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/default/multiple_option_selector.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/default/selectable_month.dart';
import 'package:habitt/widgets/default/selectable_weekdays.dart';
import 'package:habitt/widgets/default/value_stepper.dart';
import 'package:habitt/widgets/habit_details/new/editable/dialogs/day_schedule_flow.dart';
import 'package:habitt/widgets/habit_details/new/editable/dialogs/schedule_time_picker_dialog.dart';
import 'package:habitt/widgets/habit_details/new/editable/schedule_time_column.dart';
import 'package:habitt/widgets/habit_details/new/editable/schedule_time_field.dart';
import 'package:provider/provider.dart';

// which number the goal tile and dialog work on
enum _GoalKind { amount, duration, sleep, timeOfDay }

_GoalKind _goalKind(OnboardingDraft draft) {
  if (draft.isTimeOfDayTarget) return _GoalKind.timeOfDay;
  if (draft.isSleep) return _GoalKind.sleep;
  if (draft.amount == 0 && draft.durationMinutes > 0) return _GoalKind.duration;
  return _GoalKind.amount;
}

String _unit(OnboardingDraft draft, int value, AppLocalizations loc) =>
    resolveAmountLabelForValue(draft.amountLabel, value, loc);

/// The goal as the setup card shows it: "10 dl", "30 min", "22:00".
String onboardingGoalText(BuildContext context, OnboardingDraft draft) {
  final loc = AppLocalizations.of(context)!;
  switch (_goalKind(draft)) {
    case _GoalKind.timeOfDay:
      return formatMinutesOfDay(context, draft.healthAmount);
    case _GoalKind.sleep:
      final minutes = draft.health ? draft.healthAmount : draft.durationMinutes;
      return getDurationString(minutes * 60);
    case _GoalKind.duration:
      return getDurationString(draft.durationMinutes * 60);
    case _GoalKind.amount:
      final amount = draft.amount < 1 ? 1 : draft.amount;
      return '$amount ${_unit(draft, amount, loc)}';
  }
}

/// Changes the goal in place. Resolves once the dialog is gone.
Future<void> showOnboardingGoalDialog(
  BuildContext context,
  OnboardingDraft draft,
) async {
  if (_goalKind(draft) == _GoalKind.timeOfDay) {
    final loc = AppLocalizations.of(context)!;
    final minutes = await showScheduleTimePicker(
      context,
      title: loc.onboardingDailyGoal,
      initialMinutes: draft.healthAmount,
    );
    if (minutes != null && minutes != ScheduleTimePickerDialog.back) {
      draft.healthAmount = minutes;
    }
    return;
  }
  await showDialogSheet<void>(
    context: context,
    builder: (_) => _GoalDialog(draft: draft),
  );
}

class _GoalDialog extends StatefulWidget {
  const _GoalDialog({required this.draft});

  final OnboardingDraft draft;

  @override
  State<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<_GoalDialog> {
  late final _GoalKind _kind = _goalKind(widget.draft);
  late int _value = switch (_kind) {
    _GoalKind.sleep =>
      widget.draft.health
          ? widget.draft.healthAmount
          : widget.draft.durationMinutes,
    _GoalKind.duration => widget.draft.durationMinutes,
    _ => widget.draft.amount < 1 ? 1 : widget.draft.amount,
  };

  int get _step => switch (_kind) {
    _GoalKind.sleep => 15,
    _GoalKind.duration => 5,
    _ => switch (widget.draft.healthMetric) {
      HealthMetricType.steps => 500,
      HealthMetricType.activeCalories => 50,
      _ => 1,
    },
  };

  void _save() {
    final draft = widget.draft;
    switch (_kind) {
      case _GoalKind.sleep when draft.health:
        draft.healthAmount = _value;
      case _GoalKind.sleep || _GoalKind.duration:
        draft.durationMinutes = _value;
      default:
        // "1 time" of a habit with no unit of its own is a plain check
        final plainCheck =
            _value == 1 &&
            draft.amount == 0 &&
            (draft.template?.amount ?? 0) == 0;
        if (!plainCheck) draft.amount = _value;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final isAmount = _kind == _GoalKind.amount;

    return NewDefaultDialog(
      title: loc.onboardingDailyGoal,
      desc: '${widget.draft.icon} ${widget.draft.name(loc)}',
      primaryButtonLabel: loc.done,
      onPrimaryButtonPressed: _save,
      child: ValueStepper(
        value: _value,
        min: _step > 1 ? _step : 1,
        max: _kind == _GoalKind.amount ? 99999 : 24 * 60,
        step: _step,
        editable: isAmount,
        valueText: isAmount ? null : getDurationString(_value * 60),
        caption: isAmount ? _unit(widget.draft, _value, loc) : null,
        onChanged: (value) => setState(() => _value = value),
      ),
    );
  }
}

/// Exact time, time range or a part of the day, changed in place.
Future<void> showOnboardingTimeDialog(
  BuildContext context,
  OnboardingDraft draft,
) {
  return showDialogSheet<void>(
    context: context,
    builder: (_) => _TimeDialog(draft: draft),
  );
}

class _TimeDialog extends StatefulWidget {
  const _TimeDialog({required this.draft});

  final OnboardingDraft draft;

  @override
  State<_TimeDialog> createState() => _TimeDialogState();
}

class _TimeDialogState extends State<_TimeDialog> {
  late bool _isRange = widget.draft.isRange;
  late int _start = widget.draft.reminderMinutes;
  late int _end =
      widget.draft.isRange
          ? widget.draft.endMinutes!
          : (widget.draft.reminderMinutes + 60) % (24 * 60);
  // null once a clock time is picked
  late int? _part =
      widget.draft.startMinutes == null ? widget.draft.categoryId : null;

  Future<void> _pick({required bool start}) async {
    final loc = AppLocalizations.of(context)!;
    final result = await showScheduleTimePicker(
      context,
      title: start ? loc.setStartTime : loc.setEndTime,
      initialMinutes: start ? _start : _end,
    );
    if (result == null || result == ScheduleTimePickerDialog.back || !mounted) {
      return;
    }
    setState(() {
      if (start) {
        _start = result;
      } else {
        _end = result;
      }
      _part = null;
    });
  }

  void _save() {
    final draft = widget.draft;
    final part = _part;
    if (part != null) {
      draft.setPartOfDay(part);
    } else if (_isRange) {
      draft.setRange(_start, _end);
    } else {
      draft.setExactTime(_start);
    }
    Navigator.of(context).pop();
  }

  // the fields as the habit sheet shows them: a specific time on one line, a
  // range side by side. Faded while a part of the day is picked instead
  Widget _times(AppLocalizations loc) {
    final cp = context.watch<ColorProvider>();

    return Opacity(
      opacity: _part == null ? 1 : 0.5,
      child:
          _isRange
              ? Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: ScheduleTimeColumn(
                      label: loc.startsAt,
                      minutes: _start,
                      onTap: () => _pick(start: true),
                    ),
                  ),
                  Expanded(
                    child: ScheduleTimeColumn(
                      label: loc.endsAt,
                      minutes: _end,
                      onTap: () => _pick(start: false),
                    ),
                  ),
                ],
              )
              : Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    loc.startsAt,
                    style: TextStyle(
                      color: cp.isDark ? cp.greyText : cp.lightGreyText,
                      fontSize: 13,
                    ),
                  ),
                  ScheduleTimeField(
                    minutes: _start,
                    onTap: () => _pick(start: true),
                  ),
                ],
              ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final parts = [
      (2, loc.morning),
      (3, loc.afternoon),
      (4, loc.evening),
      (1, loc.anyTime),
    ];

    Widget partButton((int, String) part) {
      final selected = _part == part.$1;
      return Expanded(
        child: NewDefaultButton(
          height: 46,
          isGradient: false,
          // a chip, not to be mistaken for the Back button
          color: selected ? cp.main : cp.field,
          borderColor: selected ? cp.main : cp.border,
          textStyle: TextStyle(
            color: selected ? cp.bg : cp.text,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
          label: part.$2,
          onPressed: () => setState(() => _part = part.$1),
        ),
      );
    }

    return NewDefaultDialog(
      title: _isRange ? loc.setTimeRange : loc.onboardingSetTime,
      primaryButtonLabel: loc.done,
      primaryButtonEnabled: _part != null || !_isRange || _start != _end,
      secondaryButtonLabel: loc.back,
      onPrimaryButtonPressed: _save,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          MultipleOptionSelector<bool>(
            labels: [loc.specificTime, loc.timeRange],
            values: const [false, true],
            selectedValue: _isRange,
            allowDeselect: false,
            onSelect:
                (value) => setState(() {
                  _isRange = value ?? _isRange;
                  _part = null;
                }),
          ),
          _times(loc),
          if (_part == null && _isRange && _start == _end)
            Text(
              loc.timeRangeSameTimes,
              style: TextStyle(color: cp.error, fontSize: 13),
            ),
          Text(
            loc.onboardingPartOfDay,
            style: TextStyle(color: cp.greyText, fontSize: 14),
          ),
          Row(
            spacing: 8,
            children: [partButton(parts[0]), partButton(parts[1])],
          ),
          Row(
            spacing: 8,
            children: [partButton(parts[2]), partButton(parts[3])],
          ),
        ],
      ),
    );
  }
}

/// Daily, weekly or monthly with their days, changed in place.
Future<void> showOnboardingRepeatDialog(
  BuildContext context,
  OnboardingDraft draft,
) {
  return showDialogSheet<void>(
    context: context,
    builder: (_) => _RepeatDialog(draft: draft),
  );
}

class _RepeatDialog extends StatefulWidget {
  const _RepeatDialog({required this.draft});

  final OnboardingDraft draft;

  @override
  State<_RepeatDialog> createState() => _RepeatDialogState();
}

class _RepeatDialogState extends State<_RepeatDialog> {
  late ScheduleType _schedule = widget.draft.schedule;
  late final Set<int> _weekdays = {...widget.draft.weekdays};
  late final Set<int> _monthDays = {...widget.draft.monthDays};

  bool get _canSave => switch (_schedule) {
    ScheduleType.weekly => _weekdays.isNotEmpty,
    ScheduleType.monthly => _monthDays.isNotEmpty,
    _ => true,
  };

  void _toggle(Set<int> days, int day) => setState(() {
    if (!days.remove(day)) days.add(day);
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final labels = [
      loc.mon,
      loc.tue,
      loc.wed,
      loc.thu,
      loc.fri,
      loc.sat,
      loc.sun,
    ];

    return NewDefaultDialog(
      title: loc.onboardingRepeat,
      desc: '${widget.draft.icon} ${widget.draft.name(loc)}',
      primaryButtonLabel: loc.done,
      primaryButtonEnabled: _canSave,
      onPrimaryButtonPressed: () {
        widget.draft
          ..schedule = _schedule
          ..weekdays = _schedule == ScheduleType.weekly ? _weekdays : {}
          ..monthDays = _schedule == ScheduleType.monthly ? _monthDays : {};
        Navigator.of(context).pop();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          MultipleOptionSelector<ScheduleType>(
            labels: [loc.daily, loc.weekly, loc.monthly],
            values: const [
              ScheduleType.daily,
              ScheduleType.weekly,
              ScheduleType.monthly,
            ],
            selectedValue: _schedule,
            allowDeselect: false,
            onSelect: (value) => setState(() => _schedule = value ?? _schedule),
          ),
          if (_schedule == ScheduleType.weekly)
            SelectableWeekdays(
              selectedDays: {for (final day in _weekdays) labels[day - 1]},
              onDaySelected:
                  (label) => _toggle(_weekdays, labels.indexOf(label) + 1),
            ),
          if (_schedule == ScheduleType.monthly)
            SelectableMonth(
              selectedDays: _monthDays,
              onDaySelected: (day) => _toggle(_monthDays, day),
            ),
        ],
      ),
    );
  }
}
