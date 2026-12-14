## 1. Localization

- [x] 1.1 Add workout-type singular/plural amount-label strings to the bottom of `lib/l10n/app_en.arb`: workout/workouts (Any), walk/walks, run/runs, ride/rides, swim/swims, hike/hikes, session/sessions (flexibility and mindfulness), dance/dances, row/rows
- [x] 1.2 Add/update tolerance-description strings for sleep ("sleeping over the goal is fine"), bedtime ("going to bed earlier is fine"), and wake time ("waking earlier is fine") — extend the existing `healthToleranceDescSleep`/`healthToleranceDescBedtime`/`healthToleranceDescWakeTime` entries
- [x] 1.3 Add workout-type picker sheet copy (sheet title, "Any" option label) to the bottom of the ARB file
- [x] 1.4 Regenerate localizations (`flutter gen-l10n` or `build_runner build --delete-conflicting-outputs`)

## 2. Health sync correctness (HabitProvider)

- [x] 2.1 In `HabitProvider.syncHabitFromHealth`, route completion by `habit.trackingType` instead of `metric.trackingType` for the Workouts/Mindfulness metrics (all other metrics keep using `metric.trackingType` unchanged)
- [x] 2.2 Add the zero-target completion rule: for Workouts/Mindfulness, when the relevant target (`habit.amount` in Amount mode, `habit.duration` in Duration mode) is 0, set `habit.completed = sessions.isNotEmpty` immediately after the normal `updateHabitAmountCompleted`/`updateHabitDurationCompleted` call
- [x] 2.3 Add/update tests for `syncHabitFromHealth`: Amount-mode workout sync writes `amountCompleted`; Duration-mode workout sync writes `durationCompleted`; zero-target with sessions completes; zero-target with no sessions stays incomplete; nonzero-target behavior is unchanged; non-dual metrics (steps, calories, sleep, bedtime, wake) are unaffected

## 3. StateProvider defaults

- [x] 3.1 Extend the `selectedHealthMetric` setter to seed `habitAmount` when it is still 0: steps → 6000, activeCalories → 230, totalCalories → 2100, bedtime → 1320 (22:00), wakeTime → 420 (07:00)
- [x] 3.2 Extend the same setter to seed sleep's `habitAmount` → 480 (8h) and `toleranceMinutes` → 30 (Regular) when both are still unset
- [x] 3.3 Verify `_setEditInitialValues` in `habit_sheet.dart` (edit-mode hydration) is unaffected — confirm loading an existing linked habit's saved nonzero values never triggers the new defaults
  - Confirmed by inspection: `habitAmount` is assigned the real saved value *before* `selectedHealthMetric` runs, so the guard sees non-zero and skips seeding; `toleranceMinutes` is assigned unconditionally *after* `selectedHealthMetric` regardless, overwriting any seeded value either way. `applyPremadeHabitTemplate` bypasses this setter entirely (writes `_selectedHealthMetric` directly), so premade flows are untouched by this change.

## 4. Collapse SelectHabitTypeWidgets

- [x] 4.1 Replace the `_fullyOwnedByHealthWidget` / `_dualModeHealthMetrics` / `isAutoSelectedMetric` logic in `select_habit_type_widgets.dart` with a single early return: `if (healthMetric != null) return const SizedBox.shrink();`
- [x] 4.2 Remove the now-dead constants/comments describing the old three-way split
- [x] 4.3 Confirm the widget is unaffected for non-Health habits (plain Amount/Duration toggle still works as before)

## 5. New shared pickers

- [x] 5.1 Add `showHealthTimeOfDayDialog({required BuildContext context, required int initialMinutes, required String title, required ValueChanged<int> onSaved})` wrapping `NumberPicker` + `NewDefaultDialog`, with no weekday/schedule chrome (new file, e.g. `lib/widgets/dialogs/health_time_of_day_dialog.dart`)
- [x] 5.2 Add `WorkoutTypePickerDialog` listing "Any" plus every `HealthWorkoutType`, mirroring `HealthMetricPickerDialog`'s sheet layout (new file, e.g. `lib/widgets/dialogs/workout_type_picker_dialog.dart`)
- [x] 5.3 Add a helper resolving a `HealthWorkoutType?` (`null` = Any) to its localized singular/plural amount-label pair from the strings added in 1.1

## 6. HealthWidget: steps & calories

- [x] 6.1 Add a `_stepsOrCaloriesBody` builder: inline always-visible stepper bound to `sp.habitAmount`, no amount-name field, unit resolved via `resolveAmountLabelForValue`
  - Implemented via `AmountProgressInput` directly (title "Amount", matching what already rendered above the card) rather than reimplementing the stepper — the metric context (icon + label) is already shown by the metric-picker pill above it.
- [x] 6.2 Wire `_bodyForMetric` to call it for `steps`, `activeCalories`, and `totalCalories` (replacing the current `SizedBox.shrink()` case)

## 7. HealthWidget: sleep / bedtime / wake time

- [x] 7.1 Replace the `showTimePicker` calls in `_timeOfDayBody` (bedtime/wake) with `showHealthTimeOfDayDialog` from 5.1; leave sleep's duration-shaped entry as-is (already uses the `showTimePicker`-as-duration-picker pattern — swap that one too for the same in-app picker family so nothing still calls native `showTimePicker`)
  - Sleep also switched to `showHealthTimeOfDayDialog` (hour=hours, minute=minutes) rather than a separate `CustomSpinBox` dialog — same underlying `NumberPicker` family as bedtime/wake and as `DurationProgressInput`/`log_progress_dialog.dart` (the "or" option in the original request), avoiding a third bespoke duration-picker implementation.
- [x] 7.2 Update `_toleranceDescription` to use the new copy from 1.2 for sleep/bedtime/wakeTime
  - No code change needed — `_toleranceDescription` already calls the generated loc getters; only their ARB string values changed (task 1.2).

## 8. HealthWidget: workouts & mindfulness

- [x] 8.1 Add a `_workoutOrMindfulnessBody` builder: `DualOptionSelector<HabitType>` (Amount/Duration) followed by `EnterHabitAmount`/`EnterHabitDuration`, reusing the animated-transition pattern from the old `SelectHabitTypeWidgets`
  - Simplified to a fade-only `AnimatedSwitcher`/`AnimatedSize` (no slide-direction state machine) — a deliberate scope trim from the old widget's fuller transition, noted as acceptable in design.md.
- [x] 8.2 Add the workout-type selector pill below the target widget, shown only for the Workouts metric, opening `WorkoutTypePickerDialog` from 5.2
- [x] 8.3 Wire workout-type selection to update `sp.selectedHealthWorkoutFilter` and, when tracking type is Amount, re-resolve `habitAmountLabelController` via the helper from 5.3
  - Implemented as a live resync inside `_workoutOrMindfulnessBody`'s build (post-frame callback) rather than only at selection time, so the label also stays correct as the stepper count crosses 1 ↔ 2+ — `EnterHabitAmount`'s own auto-pluralization doesn't know about workout-specific label pairs, so `HealthWidget` resolves them directly.
- [x] 8.4 Remove `_sessionList`, `_formatTimeRange`, and the now-unused `HealthSessionDetail` import from `health_widget.dart`
- [x] 8.5 Wire `_bodyForMetric` to call `_workoutOrMindfulnessBody` for `workouts`/`mindfulness`, replacing `_dualModeBody`

## 9. Docs & cleanup

- [x] 9.1 Update `docs/health_sync.md` per its maintenance rule: document the `habit.trackingType`-based routing fix and the zero-target completion rule
- [x] 9.2 Remove dead code left behind (old `_dualModeBody`, unused imports) — verified via grep, no dangling references to removed symbols anywhere in `lib/`
- [x] 9.3 Run `flutter analyze` and resolve any new warnings — 119 pre-existing issues found, zero new ones introduced by this change

## 10. Manual verification

- [ ] 10.1 Create a new habit, link each Health metric in turn; confirm defaults populate correctly and the generic Amount/Duration selector never appears above the Health card
- [ ] 10.2 Edit an existing Health-linked habit; confirm its saved target/tolerance loads correctly and is not reset to defaults
- [ ] 10.3 For a Workouts habit, toggle Amount/Duration and pick a specific workout type; confirm the amount label updates and the picker sheet behaves correctly
- [ ] 10.4 Using real or simulated Health data, confirm sync writes to the correct field (amount vs. duration) for an Amount-mode workout habit, and that a zero-target workout/mindfulness habit only completes when a session was logged that day
