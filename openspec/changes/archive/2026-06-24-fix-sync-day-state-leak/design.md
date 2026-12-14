## Context

Habitt syncs habits across devices via client-side-encrypted delta/full backups
(see `docs/backup_system.md`). Two Hive boxes hold state:

- `habits` — the live "master" habit records; the home screen reads **today's**
  completion off these.
- `days` — dated `Day` snapshots, one per calendar date, each holding a frozen
  list of habit copies with their completion state.

Completion already lands in **both** places: `HabitProvider.updateHabitInDB`
([habit_provider.dart:759](lib/providers/habit_provider.dart:759)) writes today's
completion into today's dated `Day` snapshot, and `_fillToday`
([habit_provider.dart:625](lib/providers/habit_provider.dart:625)) guarantees
that snapshot exists. So today's progress already ships as a correctly-dated day.

The defect lives in `BackupProvider._mergeBackupData`
([backup_provider.dart:2139](lib/providers/backup_provider.dart:2139)): the
"master records" loop merges incoming day-state straight onto the dateless live
habit via `Habit.merge` → `applyMerge`. Because the home screen reads today off
that live habit, a completion made on day N by another device (which has not yet
rolled over, so it still carries the completion on its dateless master record)
gets stamped onto the receiver's **today (N+1)**, while day N stays incomplete.
A secondary defect: `Habit.merge`
([habit.dart:799](lib/models/habit.dart:799)) resolves `completed`,
`amountCompleted`, `durationCompleted`, `skipped` independently, so a merge can
yield `completed = true` next to `amountCompleted = 0`.

## Goals / Non-Goals

**Goals:**
- Day-state is attributed to a calendar day and never leaks across days.
- Today's dated snapshot is the single source of truth for today's completion,
  both after a sync merge and after a full restore.
- Eliminate contradictory "completed but 0 / goal" merge results.
- Backward compatible: not-yet-updated devices keep working; no wire-format
  change, no data migration.

**Non-Goals:**
- Weekly/monthly counters (`timesCompletedThisWeek` / `timesCompletedThisMonth`)
  continue to sync via the master record — separate axis, separate follow-up.
- Physically removing day-state from the uploaded habit blob — deferred until
  all devices are updated (would break older clients that still read it).
- Reworking the launch sequence ordering unless a trace proves it is needed.

## Decisions

### 1. Master-record merge becomes definition-only (ignore-on-receive)
Add a definition-only path to `Habit` (e.g. `merge(..., {bool dayStateLocal})`
or a dedicated `mergeDefinition`) that resolves every field **except** the
day-state tuple, keeping local `completed` / `skipped` / `amountCompleted` /
`durationCompleted` untouched. The master-records loop in `_mergeBackupData`
uses it.

- *Why not strip day-state from upload instead?* Older clients still read those
  fields off the master record; stripping would make them show today as
  not-done. Ignoring on receive achieves the fix with full backward
  compatibility.
- *Why keep `Habit.merge` and add a flag rather than a whole new method?* The
  field-resolution logic is large; duplicating it risks drift. A flag/guarded
  branch keeps one source of truth. Final shape (flag vs. method) decided during
  implementation for readability.

### 2. Day-state flows only through dated `Day` snapshots
The day-merge loop ([backup_provider.dart:2182](lib/providers/backup_provider.dart:2182))
already merges by date and already has the `isAutoCreated` bypass that lets a
real incoming completion overwrite a blank rolled-over snapshot. No structural
change needed there; it simply becomes the *only* channel for day-state.

### 3. Rehydrate live "today" from today's snapshot
After the day loop in `_mergeBackupData`, before `init()` / `refreshTodaysHabits`,
copy today's snapshot habits' day-state onto the matching live habits in the
`habits` box. Apply the same step in the full-restore / new-device import path.
This keeps the live habit as a display mirror of today's authoritative snapshot.

- *Why before `init()`?* `init()` → `refreshTodaysHabits` reads the live habits;
  the rehydrate must precede it so the home screen reflects the merged result.

### 4. Resolve the completion tuple as a unit (within-day merge)
In `Habit.merge`, pick the winning side for the completion tuple once (by the
`completed` timestamp, falling back to the existing closest-to-now rule) and take
`completed` + `amountCompleted` + `durationCompleted` + `skipped` all from that
side. Removes the independent-field race that produces "done but 0 / goal".

### 5. Verify rollover ordering by test, reorder only if needed
With decisions 1–3, the day-merge plus the `isAutoCreated` bypass should heal
the previous day after the rollover freezes it. Confirm with a deterministic
test before touching the launch sequence in `update_last_date.dart` /
`home_page.dart`. Reorder only if the test shows a gap — keeps the change small.

## Risks / Trade-offs

- **Rehydrate runs at the wrong time relative to `init()`** → sequence the
  rehydrate inside `_mergeBackupData` before `init()`/`refreshTodaysHabits`, and
  cover with the regression test.
- **Stale dateless flag remains in cloud files** → harmless, since updated
  clients ignore it on receive and the restore path rehydrates today from the
  snapshot; physical removal is a tracked follow-up.
- **Definition-only flag accidentally skips a field that should sync** → enumerate
  the day-state tuple explicitly (only the four fields) and leave all other
  fields on the normal path; assert in tests that a definition edit still syncs.
- **Tuple-as-unit changes an edge that previously "worked"** → scope the unit
  resolution to the completion tuple only; other fields keep current per-field
  behavior.

## Migration Plan

No data migration and no wire-format change. The fix is receive-side behavior
plus a local rehydrate. Rollout is a normal app update; mixed-version fleets
remain correct because the dateless flag is still uploaded and simply ignored by
updated clients. Rollback is reverting the code — cloud data is unaffected.

## Open Questions

- Final API shape on `Habit`: boolean flag on `merge` vs. dedicated
  `mergeDefinition` — decide for readability during implementation.
- Whether the rehydrate should also run after the incremental delta path's
  `init()` or only inside `_mergeBackupData` — confirm there is exactly one
  rehydrate point that covers all merge entry points.
