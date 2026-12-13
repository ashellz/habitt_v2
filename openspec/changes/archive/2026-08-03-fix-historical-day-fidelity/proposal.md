## Why

Pausing or deleting a habit rewrites its entire history.

Whether a habit applied on some past day is a fact about that day, settled when the day was recorded. But reading a stored day re-filters its recorded habits against each habit's *current* `isPaused` and `isDeleted` values, so deactivating a habit today silently removes it from every day it ever appeared on. The misses it genuinely accrued disappear with it.

The consequences are live in the app today:

- **A broken streak can be revived by pausing.** A habit missed for a week has those misses erased the moment it is paused, and its streak comes back.
- **The same works by deleting**, and deletion is reversible through the deleted-habits page — so it is not even a one-way trade.

**Correction.** An earlier revision of this proposal claimed `_sanitizeDaySnapshots` destructively stripped paused and deleted habits from stored days, and removed it on that basis. That was wrong, and it was removed and then restored. The routine filters the stored *snapshots*, whose `isPaused` and `isDeleted` are carried from write time ([lib/models/habit.dart:201](../../../lib/models/habit.dart:201)) — it never read live habit state. Same underlying mistake as the scope error described next.

**Scope, established by test rather than by reading.** This affects the per-habit streak only. `assignStreaks` and `recalculateLongestStreaks` iterate the *live* habits in `habitBox` and evaluate `_appearsOnDay` against their current state, which is where deactivation rewrites history. The perfect-days walk does not: `_countingHabits` passes `day.habits` ([lib/providers/stats_provider.dart:170](../../../lib/providers/stats_provider.dart:170)), the snapshots stored inside each `Day`, whose paused and deleted flags record what was true when the day was written. Deactivating a habit today never reached that walk.

An earlier draft of this proposal claimed the defect scaled to the perfect-days streak, with a worked example about narrowing down to a single habit. That was wrong, and the test written to reproduce it passed against the unfixed code — which is how it was caught.

## What Changes

- **Reading a stored day trusts what the day records.** `_filteredHabitsForDay` was doing two incompatible jobs: deciding what to record for a day (where current state is the right input) and deciding what counted on a day already written (where the record already answered). Those split into `_habitsToRecordForDay` and `_recordedHabitsForDay`, and every call site is routed to the correct one.
- **`_appearsOnDay` gains `ignoreDeactivation`**, used by the read path so the paused/deleted gate does not apply to days already written. Its scheduling logic — weekly critical days, monthly targets, custom appearances — is unchanged and still applies.
- **`isDeleted` is treated exactly like `isPaused`**, since restore makes deletion reversible.
- **`_sanitizeDaySnapshots` is routed to the read path.** It is a one-time cleanup for day snapshots that recorded habits never scheduled for that date, and it judges each entry by the snapshot's own schedule and progress — so it does not rewrite history to match current habit state. Routing it through the read path guarantees it can never drop an entry because the *live* habit is now deactivated.
- **Restore and import stop filling holes in incoming history.** `_loadMissingDays` gains `preserveIncomingHistory`, which raises the start of its range to the day after the newest record already in the box. Holes inside restored or imported history are days this device was never present for — often days the user was active on another device — so filling them invented failures that never happened. Ordinary launches are unchanged.
- **No change to what gets written.** Paused and deleted habits are still excluded from new days, so deactivating a habit still stops it accruing misses from that point forward.

## Capabilities

### New Capabilities
- `historical-day-fidelity`: A stored day's habit list is authoritative and is not re-derived from a habit's current paused or deleted state.

### Modified Capabilities
<!-- No existing spec's requirements change. The streak walks are untouched — this change alters which habits reach them for a given stored day, not how they interpret them. -->

## Impact

**This change replaces the former `add-absence-day-backfill` proposal**, which was built on a false premise. That proposal assumed absent days are never materialized and that absence therefore could not break a streak, and specified an epoch, a fill loop, and a release ordering to add that behaviour.

Absence already breaks streaks. `HabitProvider`'s constructor calls `init()` ([lib/providers/habit_provider.dart:93](../../../lib/providers/habit_provider.dart:93)), `main.dart` constructs it eagerly with `lazy: false`, and `init()` calls `_loadMissingDays()` ([lib/providers/habit_provider.dart:274](../../../lib/providers/habit_provider.dart:274)), which materializes every missing day from `dateJoined` to today with `resetCompletion: true, isAutoCreated: true`. This is verified by [`test/providers/absence_backfill_behaviour_test.dart`](../../../test/providers/absence_backfill_behaviour_test.dart), which drives a real ten-day gap through a real provider boot and asserts the days are filled and both streaks break.

Because every day *is* materialized, the defect this change fixes is larger than it would otherwise be: there is a complete history for a deactivation to rewrite.

**`add-welcome-back-page` no longer depends on backfill or an epoch.** Its premise — that a returning user's streak has genuinely reset — is already true. It still depends on this change, because its narrowing flow bulk-pauses habits and would otherwise trigger exactly this defect.

**`unify-partial-streak-semantics` is unaffected**, and remains independent.

**Affected code:** `lib/providers/habit_provider.dart` for the filter split, the `_appearsOnDay` parameter, the call-site routing, routing the day-snapshot sanitizer through the read path, and the `preserveIncomingHistory` range floor; plus the seven restore and import call sites in `backup_provider.dart`, `backup_service.dart` and `habitkit_import_service.dart` that now pass it. No model, adapter, backup payload, or migration changes.

**Behaviour change for existing users:** a habit paused or deleted long ago now counts again on stored days that record it, so a per-habit streak that had been silently revived by deactivating the habit will read correctly — which can mean lower — on the first launch after the update. That is the defect being fixed, not a regression.
