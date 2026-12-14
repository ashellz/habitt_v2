## Why

Health-linked habits currently split their target-entry UI across two places: a generic Amount/Duration block rendered *above* the "Sync with Apple Health" card in the habit sheet, and metric-specific bodies already living *inside* `HealthWidget` (sleep, bedtime, wake time). This split is inconsistent (some metrics fully own their UI, others still leak a generic widget above), shows irrelevant controls (an "Amount name" field for steps/calories that is always locked to one word), uses the OS-native time picker instead of the app's own wheel picker for bedtime/wake, and — for workouts/mindfulness — has a real sync-correctness bug: `HabitProvider.syncHabitFromHealth` routes completion by the metric's *fixed* tracking type instead of the habit's *chosen* tracking type, so a workout habit set to "Amount" mode (session count) never gets its `amountCompleted` updated from Health at all.

## What Changes

- Consolidate all target-value entry for health-linked habits inside `HealthWidget`; the generic Amount/Duration block (`SelectHabitTypeWidgets`) is hidden entirely whenever a habit is linked to any Health metric, with no per-metric exceptions.
- Steps, active calories, and total calories get an inline always-visible stepper inside `HealthWidget` (no "Amount name" field — the label is locked to steps/calories and pluralizes automatically), seeded with sensible defaults (6,000 steps / 230 active-cal / 2,100 total-cal) the first time the metric is linked.
- Sleep gets a default target of 8 hours and Regular tolerance the first time it's linked; its description explains that sleeping over the goal is fine. Bedtime/wake time get default clock times (22:00 / 07:00) the first time each is linked, and their descriptions explain that going to bed earlier / waking earlier is fine.
- Bedtime and wake-time pickers switch from the OS-native `showTimePicker` to the app's own wheel time picker (the same `NumberPicker` component powering habit notification times), via a new minimal dialog (no weekday/schedule chrome).
- Workouts and mindfulness move their Amount/Duration toggle and target widgets from above the card into `HealthWidget`, below the sync toggle. The session list previously shown for workouts is removed — this widget is for editing/configuring a habit only, never for displaying progress.
- A new workout-type selector is added below the workout target widget, defaulting to "Any," opening a sheet to pick one `HealthWorkoutType`. Picking a specific type locks the habit's amount label to that type's singular/plural noun (e.g. "run"/"runs"), visible once Amount mode makes it a countable target ("3 runs today").
- **BREAKING (sync behavior)**: `HabitProvider.syncHabitFromHealth` now routes completion by `habit.trackingType` instead of the health metric's fixed tracking type, so workout/mindfulness habits set to Amount mode correctly sync session counts into `amountCompleted` instead of writing into `durationCompleted`.
- Workout/mindfulness habits with no target set (amount or duration left at 0) are marked complete based on whether at least one matching session was logged that day, instead of the current always-true `>= 0` comparison.

## Capabilities

### New Capabilities

- `health-linked-metric-editing`: The rule that all target-value entry for a Health-linked habit lives inside `HealthWidget`, never in the generic Amount/Duration block above it; covers the steps/calories inline stepper and the removal of the workout session list from the editor.
- `health-metric-defaults`: Sensible default target values (and tolerance, for sleep) seeded the first time a habit is linked to a given Health metric, without overwriting values on an already-linked/saved habit.
- `health-time-of-day-picker`: Bedtime and wake-time entry uses the app's in-house wheel time picker instead of the OS-native one, plus the "earlier is fine" / "over goal is fine" tolerance copy for sleep, bedtime, and wake time.
- `health-workout-type-filter`: The workout-type selector (Any + specific `HealthWorkoutType`) shown below the workout target widget, and the amount-label locking that follows the selected type.
- `health-workout-tracking-sync`: Correct routing of Health-synced values by the habit's chosen tracking type (not the metric's fixed one), and the zero-target "any logged session completes" rule for workouts/mindfulness.

### Modified Capabilities

- None — no existing `openspec/specs/` capability currently documents Health sync or the habit editor's target-entry UI; `docs/health_sync.md` is a narrative doc, not a spec.

## Impact

- `lib/widgets/habit_details/health_widget.dart` — new per-metric bodies (steps/calories stepper, workout/mindfulness toggle + picker + type selector, updated sleep/bedtime/wake copy and picker), session list removed.
- `lib/widgets/habit_details/new/editable/select_habit_type_widgets.dart` — collapses to a single "hide whenever `healthMetric != null`" rule; the `_dualModeHealthMetrics`/`_fullyOwnedByHealthWidget` distinction goes away.
- `lib/providers/state_provider.dart` — default-seeding logic in the metric-link path, guarded so it never overwrites an already-set value (e.g. when hydrating an existing habit for edit).
- `lib/providers/habit_provider.dart` — `syncHabitFromHealth` routes by `habit.trackingType`; zero-target completion special-case for workouts/mindfulness.
- New dialog/widget: a minimal wheel time-of-day dialog (reusing `lib/widgets/default/number_picker.dart`) and a workout-type picker sheet (reusing the `HealthMetricPickerDialog` sheet pattern).
- `lib/l10n/*.arb` — new strings: workout-type singular/plural amount labels, updated tolerance descriptions for sleep/bedtime/wake, workout-type sheet copy. Appended at the bottom of each ARB file per project convention.
- `docs/health_sync.md` — updated per its maintenance rule to reflect the tracking-type routing fix and the zero-target completion rule.
- No changes needed in `lib/services/health_service.dart` or `lib/providers/health_provider.dart` — both already compute/pass the correct per-tracking-type raw value and session list; only the consumer of that data (`syncHabitFromHealth`) was wrong.
