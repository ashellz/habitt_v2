## Why

When a habit is completed on Device A during day N, that completion currently
syncs to Device B through **two** channels: the correctly-dated `Day` snapshot
*and* the dateless live "master" habit record. After Device B crosses midnight
to day N+1, the dateless copy is applied straight onto B's live habit, so the
completion lands on **today (N+1)** while **day N stays uncompleted**.
Separately, the per-field merge resolves completion fields independently, so a
merge can pick `completed = true` from one device and `amountCompleted = 0` from
the other, leaving habits shown as "done but 0 / goal". These are the last
remaining cross-device sync defects.

## What Changes

- On receive, the master-habit merge resolves **definition fields only** (name,
  schedule, color, order, paused, deleted, notifications, etc.). It no longer
  copies day-state fields (`completed`, `skipped`, `amountCompleted`,
  `durationCompleted`) onto the live habit.
- Day-state for a calendar day flows **only** through the dated `Day` snapshots,
  which are already merged by date. Today's dated snapshot becomes the single
  source of truth for today's completion.
- After a merge, the live habit's **today** state is rebuilt from today's dated
  snapshot. The same rebuild runs on the full-restore / new-device path so a
  fresh restore never reads the stale dateless flag.
- The within-day per-habit merge resolves the completion tuple
  (`completed` + `amountCompleted` + `durationCompleted` + `skipped`) as a
  **single unit** from one winning side, eliminating "done but 0 / goal".
- The dateless completion flag is still **uploaded** inside the habit blob
  (backward compatible with older clients) — the change is purely that updated
  clients no longer **act** on it.

## Capabilities

### New Capabilities
- `sync-day-state-resolution`: How completion / day-state is attributed to a
  calendar day across devices — dated `Day` snapshots are authoritative,
  the master habit record is definition-only on receive, today's live state is
  derived from today's snapshot (on merge and on restore), and within a day the
  completion fields resolve as one unit.

### Modified Capabilities
<!-- None: no existing spec captures sync merge / conflict-resolution behavior. -->

## Impact

- `lib/providers/backup_provider.dart` — `_mergeBackupData` (master-record merge
  becomes definition-only; new post-merge today-rehydrate step) and the
  full-restore / new-device merge path.
- `lib/models/habit.dart` — add a definition-only merge mode/method; make
  `merge` resolve the completion tuple as a unit.
- `docs/backup_system.md` — Conflict Resolution section (repo maintenance rule).
- `test/` — new regression test replaying the A-completes-N / B-rolls-to-N+1
  scenario; test confirming yesterday heals post-merge.
- No data migration; no wire-format change; backward compatible with
  not-yet-updated devices.
- **Out of scope (follow-up):** weekly/monthly counters
  (`timesCompletedThisWeek` / `timesCompletedThisMonth`) still sync via the
  master record; physically stripping day-state from the uploaded habit blob is
  deferred until all devices are updated.
