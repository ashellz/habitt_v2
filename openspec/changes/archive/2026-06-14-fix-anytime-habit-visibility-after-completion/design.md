## Context

Habits with a weekly or monthly schedule and **no selected days** ("anytime" habits) rely on `timesCompletedThisWeek`/`timesCompletedThisMonth` counters to determine when they should appear. `_appearsOnDay` returns `true` while the counter is below the period target.

The bug is in `StateProvider`: the `set selectedDaysAWeek` and `set selectedDaysAMonth` setters (and the `toggleWeeklyDay`/`toggleMonthlyDay` helpers) unconditionally reset `weeklyTarget`/`monthlyTarget` to 1 whenever the days set becomes empty. This means any code that restores or updates `selectedDaysAWeek = {}` will silently clobber a user-set target like `weeklyTarget = 3`.

Two call sites are affected:
1. **`ScheduleDialogSnapshot.restore()`** — sets `weeklyTarget = N` then calls `sp.selectedDaysAWeek = {}` which overrides it back to 1.
2. **`WeeklyScheduleDialog._handleExitAttempt()`** — same assignment order bug.
3. **`toggleWeeklyDay`/`toggleMonthlyDay`** — removing the last selected day in the "add specific days" panel also resets the target to 1, discarding any previously user-set anytime target.

## Goals / Non-Goals

**Goals:**
- A user-set "anytime" target (e.g., "3× per week") is correctly preserved through dialog cancel/restore flows.
- Removing all specific-day selections in the schedule dialog does not silently reset the anytime target.
- Anytime habits with `target > 1` remain visible on subsequent days in the period until the full count is met.

**Non-Goals:**
- Changing the visibility behavior for habits that have already been correctly saved with `weeklyTarget = 1`.
- Adding any new UI for anytime-mode targets (the existing +/- counter already supports this).
- Touching Hive models or migration logic — this is a pure in-memory state bug.

## Decisions

### Decision 1: Fix the setters to not auto-reset when clearing days

**Chosen:** Change `set selectedDaysAWeek` and `set selectedDaysAMonth` to only auto-set the target when days are **non-empty** (i.e., copy the count from the selected days). When days become empty, leave `weeklyTarget`/`monthlyTarget` unchanged.

**Alternative considered:** Keep the setter behavior as-is and fix the two call sites (`restore()` and `_handleExitAttempt()`) by reordering assignments (set days first, then set target).

**Why chosen approach is better:** Fixing the setter is the single-source-of-truth fix. Reordering call sites patches the known paths but leaves `toggleWeeklyDay`/`toggleMonthlyDay` broken (they also call the internal set logic and would still reset the target). Fixing the setter correctly handles all callers in one place.

### Decision 2: Preserve weeklyTarget when all days are deselected via toggleWeeklyDay

When the user selects days and then removes all of them in the dialog, the target should return to the value it had **before any days were selected**, not to 1.

**Approach:** After the toggle, only auto-set `weeklyTarget = selectedDays.length` when days are non-empty. When all days are cleared, leave weeklyTarget as-is — it already reflects either the user's anytime target or the prior per-day count.

This means when the user opens a dialog with `weeklyTarget = 3, selectedDays = {}`, selects Mon (target auto-becomes 1), then deselects Mon, the target returns to whatever it was before Mon was selected (which is 3 since we don't touch it on clear).

Wait — the toggle _adds_ a day first, sets target to 1 (one day selected), then the user removes it. At that point target should stay at 1, not jump back to 3. This is acceptable because the user made an intermediate change. The key contract is: **removing all days does not reset to 1 in a way that loses information** — specifically the restore/cancel paths must be correct. For the interactive toggle-in-dialog path, the `_handleExitAttempt` cancel correctly restores all values from `initialWeeklyTarget`/`initialWeeklyDays` anyway.

## Risks / Trade-offs

- [Behavior change for `set selectedDaysAWeek = {}`] → Any code that intentionally relied on `weeklyTarget` resetting to 1 when days are cleared is now no longer auto-reset. Audited: the only intentional "reset to 1" occurs at `StateProvider.reset()` which explicitly sets `_weeklyTarget = 1` directly — not through the setter. No other callers rely on the auto-reset.
- [Cancel flow fidelity] → After the fix, `ScheduleDialogSnapshot.restore()` and `_handleExitAttempt` correctly restore all state. Verified by tracing the assignment order.
