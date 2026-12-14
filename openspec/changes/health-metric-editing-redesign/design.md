## Context

`HealthWidget` (`lib/widgets/habit_details/health_widget.dart`) already fully owns target entry for sleep, bedtime, and wake time — `SelectHabitTypeWidgets` (`lib/widgets/habit_details/new/editable/select_habit_type_widgets.dart`) hides itself for those three via a `_fullyOwnedByHealthWidget` set. Steps/active-calories/total-calories only hide the Amount⇄Duration *toggle* (`_dualModeHealthMetrics`/`isAutoSelectedMetric` logic) but still render the generic `EnterHabitAmount()` widget — Amount stepper plus an "Amount name" dropdown that's always locked to one word — above the health card. Workouts/mindfulness render the full toggle and `EnterHabitAmount()`/`EnterHabitDuration()` above the card, unrestricted.

Health data flow is already correct end-to-end for arbitrary tracking-mode/filter combinations: `HealthService.fetchValueForDay(metric, day, {trackingType, workoutFilter})` returns a session count when `trackingType == amount` and summed duration otherwise, already filtered by `workoutFilter`; `HealthProvider.syncNow` already passes `habit.trackingType` and `habit.healthWorkoutFilter` into that call. The only broken link is `HabitProvider.syncHabitFromHealth`, which re-derives which field to update from `metric.trackingType` (the *fixed* per-metric mapping, always `duration` for workouts/mindfulness) instead of trusting `habit.trackingType` (the user's actual toggle choice) — so an Amount-mode workout habit's session count silently never reaches `amountCompleted`.

Two picker precedents already exist in the app that this change reuses rather than re-invents: `NumberPicker` (`lib/widgets/default/number_picker.dart`) — the wheel hour/minute picker already used for habit notification times via `showNotificationTimeDialog` — and `CustomSpinBox`-based duration entry (`SelectAmountDurationDialog`, `DurationProgressInput`) already used for plain duration habits.

## Goals / Non-Goals

**Goals:**
- One rule for where target entry lives: inside `HealthWidget`, always, for every Health-linked habit — no per-metric carve-outs in `SelectHabitTypeWidgets`.
- Reuse existing app-native pickers (`NumberPicker` for clock time, the existing duration-entry pattern for sleep) instead of the OS-native `showTimePicker`.
- Fix the tracking-type routing bug so Amount-mode workout/mindfulness habits sync correctly, and make a 0-target habit's completion depend on whether anything was logged, not on a vacuous `>= 0` comparison.
- Seed sensible first-link defaults (target values, tolerance, clock times) without ever clobbering a value the user has already set or saved.

**Non-Goals:**
- No changes to `HealthService` or `HealthProvider` data-fetching — both already compute the right raw values; this change only fixes how `HabitProvider` consumes them.
- No progress/completion display inside `HealthWidget` — it remains editing-only (the session list is removed, not relocated).
- No "hint if you didn't sleep enough" surface — explicitly deferred to a future habit-details info widget, per the original request.
- No changes to non-Health amount/duration habits or to `EnterHabitAmount`/`EnterHabitDuration` themselves; they stop being reachable for Health-linked habits but are otherwise untouched.

## Decisions

**1. Collapse `SelectHabitTypeWidgets`'s health-awareness to one condition.**
Replace the `_fullyOwnedByHealthWidget` / `_dualModeHealthMetrics` / `isAutoSelectedMetric` three-way logic with a single early return: if `sp.selectedHealthMetric != null`, render `SizedBox.shrink()`. Every metric's target entry — including workouts/mindfulness's Amount⇄Duration toggle — moves inside `HealthWidget`. This is strictly a simplification of existing conditionals, not new state.

**2. Reuse `EnterHabitAmount`'s stepper/dialog pieces, not `EnterHabitAmount` itself.**
Steps/calories need a stepper without the amount-name field; workouts/mindfulness need the existing Amount⇄Duration toggle (`DualOptionSelector`) plus their respective entry widgets, just relocated. Rather than reusing `EnterHabitAmount`/`EnterHabitDuration` wholesale (they're `StatelessWidget`s reading `StateProvider` directly, so they're relocatable as-is) or `SelectHabitTypeWidgets` (whose animation/slide-transition state is tied to a *toggle interaction* that no longer needs to live there), `HealthWidget` gets new small private builder methods per metric group:
- `_stepsOrCaloriesBody`: inline `AmountProgressInput`-equivalent stepper (no name field), label resolved via `resolveAmountLabelForValue` against the locked preset (steps/calories).
- `_workoutOrMindfulnessBody`: `DualOptionSelector<HabitType>` (same widget `SelectHabitTypeWidgets` already uses) + `EnterHabitAmount`/`EnterHabitDuration` reused directly (they already read `StateProvider` and need no props), followed by the workout-type selector pill for `workouts` only.
This avoids duplicating the stepper/duration-dialog logic while keeping `HealthWidget` in control of layout and metric-specific extras (workout-type pill, locked labels).

**3. New minimal time-of-day dialog wrapping `NumberPicker`, not `showNotificationTimeDialog`.**
`showNotificationTimeDialog` bundles weekday/"follow schedule" UI that's meaningless for bedtime/wake targets. Add a small `showHealthTimeOfDayDialog({initialMinutes, title, onSaved})` (co-located with `HealthWidget` or in `lib/widgets/dialogs/`) that wraps `NumberPicker` + `NewDefaultDialog` with none of the day-selection chrome — mirroring `showNotificationTimeDialog`'s wheel-setup code (controllers, dispose) without its habit-schedule branch.

**4. Default-seeding lives in `StateProvider.selectedHealthMetric`, guarded by "value still at its unset sentinel."**
The setter already special-cases label text per metric; extend the same switch to seed `habitAmount`/`toleranceMinutes` (steps: 6000 if `habitAmount == 0`; activeCalories: 230; totalCalories: 2100; sleep: 480 + toleranceMinutes 30 if both are unset; bedtime: 1320 if `habitAmount == 0`; wakeTime: 420 if `habitAmount == 0`). Guarding on "still 0" (the value `StateProvider.reset()` and a fresh `TextEditingController` start at) is safe because edit-mode hydration (`_setEditInitialValues` in `habit_sheet.dart`) always assigns a real saved value *before* nothing else touches it — and because a real saved amount/tolerance of exactly 0 isn't a reachable state once these defaults exist (every path that sets `selectedHealthMetric` on a fresh link now seeds a nonzero value first). No new "was this freshly linked vs. hydrated from an existing habit" flag is needed.

**5. Workout-type selector as a new `WorkoutTypePickerDialog`, mirroring `HealthMetricPickerDialog`.**
Same sheet shape (icon + label list, one selection, dismiss on tap) as the existing metric picker, but listing `HealthWorkoutType.values` plus a leading "Any" entry mapped to `null`. Selecting a value sets `sp.selectedHealthWorkoutFilter` and, only when the habit is currently in Amount mode, re-resolves `habitAmountLabelController` to the new type's singular/plural pair (new `AmountLabelPreset`-style entries or a small dedicated map, since these are workout-specific and not general-purpose amount labels).

**6. `HabitProvider.syncHabitFromHealth` routes by `habit.trackingType`, with a `metric.trackingType` fallback only for metrics that don't offer a choice.**
```
final effectiveTrackingType = metric.trackingType == HabitTrackingType.duration &&
        _dualModeMetrics.contains(metric)  // workouts, mindfulness
    ? habit.trackingType ?? metric.trackingType
    : metric.trackingType;
```
This keeps every non-dual metric (steps, calories, sleep, bedtime, wake) exactly as-is — only workouts/mindfulness, which are the only metrics where `habit.trackingType` can legitimately diverge from `metric.trackingType`, change behavior.

**7. Zero-target completion is computed in `syncHabitFromHealth`, not in `Habit.updateHabitAmountCompleted`/`updateHabitDurationCompleted`.**
Those two methods are shared with plain (non-Health) manual/timer habits, where a 0 target is an unreachable degenerate state through the UI today; changing their shared `>=` semantics would risk that broader surface for no benefit. Instead, immediately before calling `updateHabitAmountCompleted`/`updateHabitDurationCompleted` in `syncHabitFromHealth`, special-case: if the metric is workouts/mindfulness and the relevant target (`habit.amount` in Amount mode, `habit.duration` in Duration mode) is `0`, pass through the normal update call but then override `habit.completed = sessions.isNotEmpty` immediately after (sessions already fetched and passed into this method for `healthSessions`, no new Health read needed).

## Risks / Trade-offs

- **[Risk]** Seeding defaults inside the `selectedHealthMetric` setter means any future code path that reassigns the same metric (not just a fresh link) with a genuinely-zero amount would incorrectly get re-defaulted. → **Mitigation**: the only two call sites are the metric picker (fresh link, value is 0) and `_setEditInitialValues` (hydration, value is never 0 for a previously-saved health-linked habit); no other call site exists today, and `docs/health_sync.md`'s maintenance rule means any new call site must be reviewed against this doc anyway.
- **[Risk]** Collapsing `SelectHabitTypeWidgets` removes its slide/fade transition state for the workout/mindfulness toggle (previously a `StatefulWidget` with `AnimatedSwitcher`/slide logic keyed off toggle changes). If `HealthWidget`'s own `AnimatedSwitcher` (keyed on `metric.name`) doesn't reproduce an equivalent transition when the user flips Amount⇄Duration *within* the same metric, the toggle may feel abrupt. → **Mitigation**: reuse `DualOptionSelector` + the same `AnimatedSwitcher`/`AnimatedSize` pattern already in `SelectHabitTypeWidgets`'s build method inside the new `_workoutOrMindfulnessBody`, rather than inventing new transition logic.
- **[Risk]** New ARB strings (workout-type singular/plural labels, updated tolerance descriptions) must be appended at the bottom of every locale's `.arb` file per project convention, and only the base (`en`) file will have real translations initially. → **Mitigation**: acceptable/expected — matches how other recent English-only additions have landed in this repo; not a blocker for this change.
- **[Trade-off]** `_workoutOrMindfulnessBody` reuses `EnterHabitAmount`/`EnterHabitDuration` as-is (including `EnterHabitAmount`'s own Amount-name-picker sheet), even though workouts should have their label locked. → Handled by relying on the amount-label being set by the workout-type selector/`selectedHealthMetric` default rather than by hiding the field inside `EnterHabitAmount` — acceptable since `EnterHabitAmount`'s label field, while technically still editable, is immediately below the "locking" selector and reflects the same controller; a follow-up could hide that field specifically for Health-linked habits if this proves confusing in practice.

## Migration Plan

Purely additive/UI-relocation plus one bug fix — no data migration. Existing saved habits are unaffected: `habit.amount`/`habit.duration`/`habit.toleranceMinutes`/`habit.healthWorkoutFilter` already exist on the model and keep their current values; the sync routing fix only changes *which* field gets written to going forward, for the (currently broken/no-op) Amount-mode workout/mindfulness case. No rollback concerns beyond a normal revert.

## Open Questions

None outstanding — defaults, picker choice, wording direction, and sync-routing/zero-target behavior were all confirmed during exploration (see conversation leading to this change). Exact ARB string values for the workout-type label pairs and tolerance-description copy are finalized during implementation (tasks.md), using the pairs already agreed: workout/workouts (Any), walk/walks, run/runs, ride/rides, swim/swims, hike/hikes, session/sessions (flexibility and mindfulness), dance/dances, row/rows.
