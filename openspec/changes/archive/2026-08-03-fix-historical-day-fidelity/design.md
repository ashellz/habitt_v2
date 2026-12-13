## Context

Every day in a user's history is materialized. `HabitProvider`'s constructor calls `init()` ([lib/providers/habit_provider.dart:93](../../../lib/providers/habit_provider.dart:93)), `main.dart` constructs it eagerly with `lazy: false`, and `init()` runs `_loadMissingDays()` ([lib/providers/habit_provider.dart:274](../../../lib/providers/habit_provider.dart:274)), which walks from `dateJoined` to today and writes a `Day` for anything missing, with `resetCompletion: true, isAutoCreated: true`. Absence therefore already registers as misses and already breaks streaks.

That was verified rather than read, in [`test/providers/absence_backfill_behaviour_test.dart`](../../../test/providers/absence_backfill_behaviour_test.dart): a real ten-day gap driven through a real provider boot is filled, the filled days carry no progress, and both the per-habit and perfect-days streaks fall to zero while the pre-absence run survives as the longest streak. An earlier version of this change assumed the opposite and was designed around adding backfill; that proposal is superseded by this one.

What is broken is the read side. `_filteredHabitsForDay` was called with two different kinds of input, and only one of them wanted the same answer:

| Called with | Question it answers | Deactivation check |
|---|---|---|
| the live habits, at write time | "what should I record for this day?" | correct — current state is the right input |
| a stored `day.habits`, at read time | "what counted on this day?" | **wrong** — the record already answered |

At read time it dropped any habit since paused or deleted, and `_appearsOnDay` repeated the check at its first line. So deactivating a habit rewrote every day it had ever appeared on.

**Which readers this actually reached** — established by test, after a first attempt claimed more than was true:

- `assignStreaks` and `recalculateLongestStreaks` iterate the *live* habits in `habitBox` and evaluate `_appearsOnDay` against their current state. This is where the defect bit: pausing a habit erased its recorded misses and revived its streak.
- The perfect-days walk was never affected. `_countingHabits` passes `day.habits` ([lib/providers/stats_provider.dart:170](../../../lib/providers/stats_provider.dart:170)) — the habit snapshots stored inside each `Day`, whose paused and deleted flags record what was true when the day was written, and which no later deactivation touches.

For the perfect-days walk this change is therefore a no-op in practice, and correct in principle: a snapshot's own stale flag should not filter it out of the day it belongs to either. The test covering it is a regression guard, not a bug reproduction, and is labelled as such.

## Goals / Non-Goals

**Goals:**

- Make a stored day's habit list authoritative, so no later settings change can rewrite what counted on it.
- Cover `isDeleted` as well as `isPaused`, since restore makes deletion reversible.
- Ensure no process drops habits from a stored day because of the live habit's *current* paused or deleted state.
- Leave write-time behaviour byte-for-byte unchanged: deactivated habits still stay out of new days.

**Non-Goals:**

- Adding or removing day materialization. `_loadMissingDays` keeps filling every missing day; only its start date changes, and only on restore and import.
- Any change to the streak walks themselves. This changes which habits reach them for a stored day, not how they interpret them.
- Partial-progress tolerance semantics, which are `unify-partial-streak-semantics` and independent.
- The returning-user experience, which is `add-welcome-back-page`.

## Decisions

### Split the filter by what it is being asked

`_habitsToRecordForDay` keeps the current `isPaused` / `isDeleted` gate and is used wherever the question is "what should be stored, or what is live today". `_recordedHabitsForDay` omits that gate and is used wherever the input is a day already in the box.

*Why not a flag on one function:* the two uses want opposite behaviour from the same argument list, which is exactly how the bug survived this long. Two named functions make each call site state which question it is asking.

*Call sites, all audited:*

| Path | Call sites |
|---|---|
| record / live | today's habits (×2), `saveHabitDay`, `streakHealthFor`, public `appearsOnDay` (notification scheduling, future days) |
| read stored day | `habitsCountingForDay` → `_countingHabits` and the backup merge, `getHabitsFromDay`, `assignStreaks`, `recalculateLongestStreaks` |

### Membership in the record is sufficient — no dates needed

A day written while a habit was paused never contains that habit, because the write-time filter excluded it. Both streak walks already skip a day where the habit is absent (`if (dayHabit == null) continue;`). So a deactivated period contributes nothing without any further rule, and reactivating cannot resurrect it.

Walking a pause → unpause → re-pause cycle: the first period's days hold no entry and are skipped, the middle period's days hold one and are counted, the third period's hold none again. Every case resolves from the records alone.

*Alternative considered:* dating the pause, applying `isPaused` only from `timestamps['isPaused']` forward. Rejected. That timestamp is also written during sync merge resolution ([lib/models/habit.dart:417](../../../lib/models/habit.dart:417)), so it does not reliably mean "when the user paused this locally"; it stores only the most recent transition, making repeated cycles approximate; and it needs a special case for habits paused before the change ships. Record membership has none of those problems and needs no new data.

### `isDeleted` is treated like `isPaused`

Deletion is reversible through the deleted-habits page, so letting it erase history is the same defect wearing a different flag — and the same streak-repair loophole.

*Consequence:* a habit deleted today still counts on stored days that record it, so days it was genuinely missed on stay missed. A habit created and deleted in error only affects the days it actually existed for, which is bounded and honest.

### Restore and import preserve the history they receive

`_loadMissingDays` fills from `dateJoined` to today. On an ordinary launch that is right: a hole is a day the user missed. On restore or import it is not — the hole belongs to history that just arrived, and this device has no standing to call it a failure. Most often the user was simply active on another device.

`preserveIncomingHistory` raises the range start to the day after the newest record already in the box, so incoming history is left exactly as received and only this device's own timeline is filled.

*Why the newest record rather than a stored marker:* it needs no new persisted state and is self-correcting. It also lands precisely on the boundary the user asked for — nothing from the backup, everything after it.

*Why not anchor at the restore moment instead:* that would leave the span between an old backup's last day and today unfilled. Those days are genuinely untracked — had the user been recording them anywhere that synced here, the backup would be newer — so they are ordinary missed days and should count.

*Scope:* all seven restore and import entry points pass the flag. Four of them wipe the boxes first, so it is a no-op there; the merge path at `backup_provider.dart:2300` is the one that matters.

###  is kept, routed to the read path

It is a one-time cleanup, introduced alongside a streak-calculation fix, for day snapshots that recorded habits which were never scheduled for that date. Stray entries like that make the streak walks wrong, which is precisely what it was written to repair.

It judges each entry by the snapshot's own schedule and progress, not by live habit state, so it does not rewrite history to match current settings. Routing it through  makes that guarantee explicit: it can never drop an entry because the live habit has since been paused or deleted.

*Recorded because it was got wrong:* an earlier revision of this design asserted the routine strips paused and deleted habits from stored days, and deleted it on that basis. It was restored once the snapshot-versus-live distinction was understood. The claim came from the same wrong model that produced the scope error in Context.


## Risks / Trade-offs

**Streak values shift on first launch** → A per-habit streak that had been revived by pausing or deleting the habit now reads correctly, which can mean lower. Visible, but it is the defect being fixed.

**Past-day UI now shows deactivated habits** → `getHabitsFromDay` uses the read path, so scrolling back to a day shows the habits that were actually active then, including ones since paused or deleted. This is the intended meaning of an authoritative record, but it is a visible difference and worth confirming on device.

**No test yet proves the streak behaviour under deactivation** → The characterization test covers absence, not pause and delete. Until the verification tasks land, the fix is correct by construction and by review, not by test. That is the largest remaining gap in this change.

## Open Questions

None.
