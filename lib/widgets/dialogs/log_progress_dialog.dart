import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/health_metric_type.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/util/format_minutes_of_day.dart';
import 'package:habitt/util/get_duration_string.dart';
import 'package:habitt/util/health_override_notice.dart';
import 'package:habitt/util/resolve_amount_label_for_value.dart';
import 'package:habitt/widgets/default/health_override_tag.dart';
import 'package:habitt/widgets/default/value_stepper.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/habit_widget/progress_inputs/duration_progress_input.dart';
import 'package:habitt/widgets/habit_widget/progress_inputs/time_of_day_progress_input.dart';
import 'package:provider/provider.dart';
import 'package:habitt/l10n/app_localizations.dart';

enum ProgressType { amount, duration, timeOfDay }

class LogProgressDialog extends StatefulWidget {
  const LogProgressDialog({
    super.key,
    required this.progressType,
    required this.habit,
    this.onDemoSave,
  });

  final ProgressType progressType;
  final Habit habit;

  /// For a demo habit that isn't stored: gets the amount, or the duration in
  /// seconds, and nothing is saved.
  final ValueChanged<int>? onDemoSave;

  @override
  State<LogProgressDialog> createState() => _LogProgressDialogState();
}

class _LogProgressDialogState extends State<LogProgressDialog> {
  ProgressType get progressType => widget.progressType;
  Habit get habit => widget.habit;

  // the typed or stepped amount, not saved until Log
  late int _amount = widget.habit.amountCompleted;

  bool get _isAmount => progressType == ProgressType.amount;

  // sleep is an amount habit stored in minutes, so it's logged as a duration
  bool get _isSleep =>
      progressType == ProgressType.amount &&
      habit.healthMetric == HealthMetricType.sleep;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    final selectedDate = context.read<HabitProvider>().selectedDate;
    final isToday =
        selectedDate == null ||
        DateUtils.isSameDay(selectedDate, DateTime.now());

    final title =
        _isAmount
            ? habit.resolvedName(loc.localeName)
            : progressType == ProgressType.duration
            ? loc.logDuration
            : loc.logProgress;
    final desc = switch (progressType) {
      ProgressType.amount =>
        isToday ? loc.logHowMuchToday : loc.logHowMuchThatDay,
      ProgressType.duration => loc.howMuchTimeDidYouSpendOnThisHabitToday,
      ProgressType.timeOfDay => habit.healthMetric?.desc(loc),
    };

    return NewDefaultDialog(
      title: title,
      desc: desc,
      titleIcon:
          _isAmount
              ? Center(
                child: Text(
                  habit.iconPath,
                  style: const TextStyle(fontSize: 22),
                ),
              )
              : null,
      primaryButtonLabel: _isAmount ? loc.log : loc.save,
      onPrimaryButtonPressed: () {
        final habitProvider = context.read<HabitProvider>();
        final stateProvider = context.read<StateProvider>();

        if (widget.onDemoSave case final save?) {
          final value =
              progressType == ProgressType.duration
                  ? stateProvider.habitDuration.inSeconds
                  : _amount;
          Navigator.pop(context);
          save(value);
          return;
        }

        // this dialog's own context is gone once it pops, the root
        // navigator's is not
        final rootContext = Navigator.of(context, rootNavigator: true).context;
        // first hand-edit of a Health-synced day pauses Health sync for it
        final pausesHealthSync =
            habit.healthMetric != null && !habit.healthManualOverride;

        if (progressType != ProgressType.duration) {
          final value =
              _isSleep
                  ? stateProvider.habitDuration.inMinutes
                  : _isAmount
                  ? _amount
                  : stateProvider.habitAmount;

          if (habit.amountCompleted == value) {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }

            return;
          }

          habitProvider.updateHabitAmountCompleted(habit.id, value, context);
        }

        if (progressType == ProgressType.duration) {
          if (habit.durationCompleted ==
              stateProvider.habitDuration.inSeconds) {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
            ;
            return;
          }

          habitProvider.updateHabitDurationCompleted(
            habit.id,
            stateProvider.habitDuration.inSeconds,
            context,
          );
        }

        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        }
        if (pausesHealthSync) {
          unawaited(HealthOverrideNotice.showIfNeeded(rootContext));
        }
      },
      child: progress(
        context,
        cp,
        loc,
        context.read<StateProvider>().customSingulars,
      ),
    );
  }

  Widget progress(
    BuildContext context,
    ColorProvider cp,
    AppLocalizations loc,
    Map<String, String> customSingulars,
  ) {
    return Column(
      spacing: 16,
      children: [
        if (progressType == ProgressType.timeOfDay)
          TimeOfDayProgressInput(
            initialMinutes:
                habit.amountCompleted > 0
                    ? habit.amountCompleted
                    : habit.amount,
            isBedtime: habit.healthMetric == HealthMetricType.bedtime,
          )
        else if (_isSleep)
          DurationProgressInput(
            duration: habit.amount * 60,
            durationCompleted: habit.amountCompleted * 60,
            showSeconds: false,
          )
        else if (_isAmount)
          ValueStepper(
            value: _amount,
            // Health can sync more than what can be typed
            max: math.max(9999, habit.amountCompleted),
            caption: loc.logOfTarget(_amountText(loc, customSingulars)),
            onChanged: (value) => setState(() => _amount = value),
          )
        else
          DurationProgressInput(
            duration: habit.effectiveDuration,
            durationCompleted: habit.durationCompleted,
          ),
        HealthOverrideTag(
          habit: habit,
          day: context.read<HabitProvider>().selectedDate ?? DateTime.now(),
          alignment: WrapAlignment.center,
          onReset: () {
            if (context.mounted && Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
        ),
        // the stepper already says "of N unit"
        if (!_isAmount || _isSleep) target(context, cp, loc, customSingulars),
      ],
    );
  }

  String _amountText(
    AppLocalizations loc,
    Map<String, String> customSingulars,
  ) {
    final unit = resolveAmountLabelForValue(
      habit.amountLabel.isEmpty ? loc.times : habit.amountLabel,
      habit.effectiveAmount,
      loc,
      customSingulars: customSingulars,
    );
    return '${habit.effectiveAmount} $unit';
  }

  Row target(
    BuildContext context,
    ColorProvider cp,
    AppLocalizations loc,
    Map<String, String> customSingulars,
  ) {
    String getTargetText() {
      if (progressType == ProgressType.timeOfDay) {
        return formatMinutesOfDay(context, habit.amount);
      } else if (_isSleep) {
        return getDurationString(habit.amount * 60);
      } else if (_isAmount) {
        return _amountText(loc, customSingulars);
      } else {
        return getDurationString(habit.effectiveDuration);
      }
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          loc.target,
          style: TextStyle(
            color: cp.text,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            SvgPicture.asset("assets/images/new-svg/clock.svg"),
            Text(
              getTargetText(),
              style: TextStyle(
                color: cp.text,
                fontSize: 16,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
