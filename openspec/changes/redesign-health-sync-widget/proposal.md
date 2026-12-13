## Why

The Health-linking UI in the habit sheet was built incrementally across several passes: a generic metric picker (a `Wrap` of chips), then bolted-on tailored widgets for workout and bedtime/wake habits, split across `habit_sheet.dart` and a newer `HealthWidget`. The result has drifted from the rest of the app's selection UI (which uses a pill-trigger + sheet-dialog pattern elsewhere, e.g. schedule selection), doesn't let a user choose between duration and count for workout/mindfulness habits from one consistent place, and has no forgiving-tolerance option for goals where hitting the number exactly isn't realistic (sleep duration, in particular). This change consolidates everything into one widget with a coherent picker UI, extends the count-vs-duration choice to mindfulness, adds tolerance-based completion for sleep, and fixes the permission-request/metric-selection sequencing so a user isn't left in a half-configured state.

## What Changes

- **BREAKING (internal only, no persisted-data impact)**: rename `HealthMetricType.exerciseMinutes` → `workouts` and `mindfulMinutes` → `mindfulness`, since both metrics now support two aggregation modes (not just minutes). Enum member rename only — Hive serializes by `.name`, so any already-synced habit referencing the old names needs a compatible migration path (see design.md).
- Extend the duration-vs-count dual mode (already shipped for `workouts`) to `mindfulness`.
- Add tolerance-based completion to `HabitTrackingType.amount` itself: `completed = amountCompleted >= amount - toleranceMinutes`, defaulting to 0 for every existing amount habit (steps, drink water, etc.) so today's behavior is unchanged unless a habit explicitly sets a tolerance. `HealthMetricType.sleep` is the first (and for now, only) metric that sets one, via the same Loose/Regular/Strict presets already used by `bedtime`/`wakeTime`.
- Replace the metric-picker `Wrap`-of-chips with a pill trigger + sheet-dialog list (icon left, label, chevron right, tap-to-select-and-close, selected row tinted `main` @ 20% opacity, no Cancel/Done) — a new component, not a restyle of an existing one.
- Consolidate all Health-linking UI (connect toggle, metric picker, auto-selected target display, dual-mode toggle + value display, bedtime/wake target + tolerance) into `HealthWidget`, replacing the split-out logic in `habit_sheet.dart`.
- Change how `SelectHabitTypeWidgets` (the original amount/duration selector) behaves once Health sync is on: hidden entirely for auto-selected metrics except the matching value entry, shown in full for dual-mode metrics, and fully restored the moment sync is turned back off.
- Fix the enable-sync sequencing: turning sync on requests permission if not yet granted; a denial turns sync back off; success (whether permission was already granted or just accepted) opens the metric-picker dialog — never before the OS permission prompt has been resolved.

## Capabilities

### New Capabilities
- `health-sync-widget`: the full Health-linking experience inside the habit sheet — connect/permission flow and its sequencing, the metric-picker dialog, auto-select vs. dual-choice value display, and tolerance-based completion for goals that support it (sleep now, `bedtime`/`wakeTime` already do).

### Modified Capabilities
- none (no existing spec currently covers Health sync — it was built prior to this being tracked as an OpenSpec change)

## Impact

- **Models**: `HealthMetricType` (rename two members), `Habit.updateHabitAmountCompleted` (tolerance term), `HealthWorkoutType`/`HealthSessionDetail` unaffected.
- **Services**: `HealthService` (`_iosTypes`/`_androidTypes` keys, dual-mode aggregation for mindfulness), `PremadeHabitCatalog` (`defaultHealthMetric` values for the 9 workout templates).
- **Providers**: `StateProvider` (mindfulness carve-out mirroring `workouts`; sleep tolerance draft field, already has `toleranceMinutes`), `HealthProvider` (no structural change, consumed differently by the new widget).
- **Widgets**: `HealthWidget` (lib/widgets/habit_details/health_widget.dart) becomes the sole owner of this UI; `habit_sheet.dart` loses `_healthGenericSection`/`_healthWorkoutWidget`/`_healthTimeOfDayWidget`; a new metric-picker dialog widget is added; `SelectHabitTypeWidgets` gains Health-aware visibility rules.
- **Data migration**: any habit already persisted with `healthMetric: exerciseMinutes` or `mindfulMinutes` needs to still deserialize correctly after the rename (see design.md for the approach).
- **Localization**: ARB keys for the renamed metric labels, new tolerance-preset copy for sleep (reusing existing Loose/Regular/Strict strings), picker dialog copy.
