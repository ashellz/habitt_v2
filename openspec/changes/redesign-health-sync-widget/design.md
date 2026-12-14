## Context

Health sync landed incrementally over several prior sessions: `HealthMetricType`/`HealthWorkoutType`/`HealthSessionDetail` models, `HealthService`, `HealthProvider`, `HabitProvider.syncHabitFromHealth`, a generic chip-based metric picker in `habit_sheet.dart`, then a `bedtime`/`wakeTime` `timeOfDay` tracking type with Loose/Regular/Strict tolerance, then a partial extraction into a standalone `HealthWidget` (currently mid-refactor — `habit_sheet.dart`'s `healthSyncSection` has an unreachable `return` left over from the extraction). None of that was captured as an OpenSpec change; this is the first one for this surface, and it both cleans up the accumulated UI drift and adds the two behavioral pieces (mindfulness dual-mode, sleep tolerance) that were designed but not yet built.

## Goals / Non-Goals

**Goals:**
- One coherent picker UI for Health metric selection, consistent with the app's existing pill+dialog selection pattern.
- `workouts` and `mindfulness` both support duration-or-count, chosen by the user.
- `sleep` becomes a real, usable metric: amount-tracked, with the same tolerance-preset UX already built for `bedtime`/`wakeTime`.
- Every piece of Health-linking UI lives in one place (`HealthWidget`) instead of split across two files.
- The enable-sync flow can't leave a habit half-configured: permission is resolved before metric selection is even offered.

**Non-Goals:**
- No change to how `HealthService` fetches or aggregates data beyond what dual-mode mindfulness requires (it already has the machinery for `workouts`; mindfulness reuses it).
- No change to `bedtime`/`wakeTime`'s own completion logic — `timeOfDay` already has tolerance; this change only extends the *concept* to `amount`.
- No backend/cloud changes — tolerance and the renamed metrics are local-only, same as the rest of Health sync.
- Not attempting to generalize tolerance to *duration*-tracked goals in this change — only `amount` gets it, since `sleep` is the only current motivating case and `timeOfDay` already has its own (different-direction) tolerance.

## Decisions

### 1. Fold tolerance into `updateHabitAmountCompleted` itself, defaulting to zero

`completed = amountCompleted >= amount - toleranceMinutes`, with `toleranceMinutes` defaulting to 0 for any habit that doesn't set one. This makes today's behavior a special case of the new formula rather than a parallel code path.

**Alternative considered**: a separate `updateHabitAmountCompletedWithTolerance` method, called only for `sleep`-linked habits (mirroring how `timeOfDay` got its own `updateHabitTimeOfDayCompleted` rather than overloading `updateHabitAmountCompleted`). Rejected because unlike `timeOfDay` — which is a different *tracking type* with an inverted comparison direction — sleep's tolerance is the *same* tracking type (`amount`) with the *same* comparison direction, just softened. Splitting it into two methods would mean two sources of truth for what "amount complete" means, for no behavioral reason (the zero-default makes them identical for every non-tolerance habit).

**Risk**: this touches the single most shared completion path in the model (every amount habit in the app, not just Health-linked ones, routes through it). Mitigated by the default-zero guarantee and by extending the existing test coverage (see tasks.md) to assert zero-tolerance habits are bit-for-bit unchanged.

### 2. Rename is Hive-safe; only `toMap()`/`fromMap()` (backup JSON) needs a compatibility shim

`HealthMetricTypeAdapter` (Hive) reads/writes by `.index`, not `.name` — `exerciseMinutes` and `mindfulMinutes` keep their current ordinal positions (2 and 3) under the new names `workouts`/`mindfulness`, so the live on-device Hive box needs no migration at all.

`Habit.toMap()`/`fromMap()` — used for backup export/import (`.habitt`/`.habittd` files), not live storage — serializes by `.name` (`_serializeHealthMetricType`/`_deserializeHealthMetricType`). A backup written before this change with `"healthMetric": "exerciseMinutes"` would fail to match any current member's `.name` after the rename and silently deserialize to `null` (unlinking the habit from Health on restore). `_deserializeHealthMetricType` needs a fallback: if the stored string doesn't match any current member's `.name`, check it against the old names (`exerciseMinutes` → `workouts`, `mindfulMinutes` → `mindfulness`) before giving up. This mirrors the existing precedent for handling a renamed enum value's legacy data (`LegacyHabitTrackingTypeAdapter`, typeId 34) — same problem shape, simpler fix since it's JSON text matching rather than a second Hive adapter.

### 3. New picker dialog is new construction, not a restyle

Traced the reference screenshots back to the codebase (see prior conversation) — no existing "Set day schedule"-style dialog exists to restyle. The new picker assembles from existing primitives: `NewDefaultDialog` + `showDialogSheet` for the sheet chrome (dropping its default Cancel/Done buttons for this use, since each row is its own action), the pill-trigger look already used by `SelectHabitScheduleType`, and a new row widget (icon left / label / chevron right, selected state = `main` @ 20% opacity background) — not `AnimatedRadio`, since the radio circle is explicitly replaced by the metric's icon per the design conversation.

### 4. Consolidate into `HealthWidget`; retire the split-out methods in `habit_sheet.dart`

`_healthGenericSection`, `_healthWorkoutWidget`, and `_healthTimeOfDayWidget` in `habit_sheet.dart` are superseded by `HealthWidget` (`lib/widgets/habit_details/health_widget.dart`), which becomes the single component responsible for: the connect toggle + permission sequencing, the metric picker, auto-selected vs. dual-mode value display, and the bedtime/wake target + tolerance controls. `habit_sheet.dart` keeps only the call site that places `HealthWidget` in the sheet's layout, plus the visibility rule for `SelectHabitTypeWidgets`.

**Open sub-question carried into tasks.md**: whether `HealthWidget`'s value-entry pieces reuse `EnterHabitAmount`/`EnterHabitDuration` (the existing sub-widgets `SelectHabitTypeWidgets` already uses) or render their own — deferred to implementation, doesn't affect the requirements in specs/.

### 5. `SelectHabitTypeWidgets` becomes Health-aware via `StateProvider`, not by inlining Health logic into it

`SelectHabitTypeWidgets` already listens for external `selectedHabitTrackingType` changes (added when `bedtime`/`wakeTime` first pinned tracking type from outside). Its visibility (shown/hidden, toggle-vs-value-only) is driven the same way: it reads `StateProvider.selectedHealthMetric` to decide which of the three states from the proposal it's in, rather than `HealthWidget` reaching into `SelectHabitTypeWidgets`'s internals. Keeps the dependency direction consistent with how it already reacts to tracking-type changes from elsewhere.

## Risks / Trade-offs

- **[Risk]** Generalizing tolerance into the shared `updateHabitAmountCompleted` path means any future bug in the tolerance term affects every amount habit in the app, not just Health-linked ones. → **Mitigation**: default-zero is enforced at the model constructor level (already true today — `toleranceMinutes` defaults to a non-zero 30 currently for `timeOfDay`'s sake; this change must confirm plain `amount`-tracked habits created outside the Health flow still end up with an *effective* tolerance of 0 — see tasks.md, this needs explicit verification, not just an assumption from the constructor default).
- **[Risk]** The backup-compatibility shim only helps if it's added *before* the rename ships to any real user. Since Health sync hasn't been released yet (built this session), the actual exposure window is small — but not provably zero without checking release status. → **Mitigation**: add the shim regardless; it's cheap insurance and matches the existing `Legacy*` precedent in this codebase.
- **[Trade-off]** Bundling the rename, the tolerance generalization, and the UI consolidation into one change makes for a larger diff than doing them separately. Kept together because the UI work is what surfaced the other two — building the picker without first settling the rename would mean building it twice.

## Migration Plan

1. Rename the two enum members in place (same ordinal positions).
2. Add the backward-compatible fallback in `_deserializeHealthMetricType`.
3. Land the `updateHabitAmountCompleted` tolerance change with regression tests proving zero-tolerance parity, before building any UI on top of it.
4. Build the new picker dialog and `HealthWidget` consolidation.
5. Wire the enable-sync sequencing fix last, since it depends on the picker existing.

No server/backend rollout involved — this is a client-only app update; rollback is a normal app-version rollback if needed, no data migration to reverse (the rename fallback is additive/non-destructive either direction).

## Open Questions

- Does `HealthWidget` reuse `EnterHabitAmount`/`EnterHabitDuration` for its value-entry display, or render its own? (noted in Decision 4 — resolve during implementation, doesn't change any spec requirement)
