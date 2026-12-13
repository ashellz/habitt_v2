## 1. Lock the bug with a failing regression test

- [x] 1.1 Add a test in `test/` replaying the scenario: build Device A state where a habit is completed on day N (present in both the master habit record and the day-N `Day` snapshot); build Device B state rolled over to day N+1 (auto-created day-N snapshot, reset live habit); run the merge with A's data as incoming.
- [x] 1.2 Assert post-merge: day-N snapshot shows the habit completed; today (N+1) live state is reset/unchanged; no habit ends up `completed == true && amountCompleted == 0` for an amount-tracked habit. Confirm the test FAILS against current code.
- [x] 1.3 Add a focused test for the within-day merge producing a contradictory `completed && amountCompleted == 0` result (partial progress on one side, full completion on the other). Confirm it FAILS.

## 2. Definition-only master-record merge

- [x] 2.1 In `lib/models/habit.dart`, add a definition-only merge path (boolean flag on `merge` or a dedicated `mergeDefinition`) that resolves all fields EXCEPT the day-state tuple (`completed`, `skipped`, `amountCompleted`, `durationCompleted`), keeping the local values for those four.
- [x] 2.2 In `lib/providers/backup_provider.dart` `_mergeBackupData`, switch the "Habits (master records)" loop ([backup_provider.dart:2152](lib/providers/backup_provider.dart:2152)) to use the definition-only path so incoming day-state no longer lands on the live habit.
- [x] 2.3 Verify a definition edit (e.g. name/schedule change) still syncs through the master record. (Covered by the definition-only merge test: name adopted while day-state preserved.)

## 3. Today is sourced from today's dated snapshot

- [x] 3.1 In `_mergeBackupData`, after the day-merge loop and before `_habitProvider?.init()`/`refreshTodaysHabits`, add a rehydrate step: for each live habit in the `habits` box, copy `completed`/`skipped`/`amountCompleted`/`durationCompleted` from the matching habit in today's `Day` snapshot (if present), then save.
- [x] 3.2 Apply the same today-rehydrate step on the full-restore / new-device import path so a fresh restore reads today from today's snapshot, not the stale dateless master flag. (All restore/replace paths wipe then call `_mergeBackupData`, so they go through the single rehydrate point.)
- [x] 3.3 Confirm there is exactly one rehydrate point covering all merge entry points (incremental delta, full sync, restore); consolidate if needed. (`_rehydrateTodayFromSnapshot` lives at the end of `_mergeBackupData`, the one merge function all paths call.)

## 4. Within-day completion tuple resolves as a unit

- [x] 4.1 In `lib/models/habit.dart` `merge`, choose one winning side for the completion tuple (by the `completed` timestamp, falling back to the existing closest-to-now rule) and take `completed` + `amountCompleted` + `durationCompleted` + `skipped` all from that side, instead of resolving them independently.
- [x] 4.2 Keep all non-completion fields on the existing per-field resolution path (no behavior change there).

## 5. Verify rollover ordering

- [x] 5.1 Make the day-N-heals-after-rollover regression test pass, relying on the existing `isAutoCreated` bypass in the day-merge loop. (Test `incoming real completion heals a reset/blank local day habit` passes: a reset local day habit with no day-state stamps loses the tuple to the incoming dated completion.)
- [x] 5.2 Only if the trace/test shows a gap: reorder the launch sequence in `lib/util/update_last_date.dart` / `lib/pages/home_page.dart` so the previous-day snapshot is not frozen before the first sync merges that day's incoming completions. Otherwise leave ordering unchanged and note why. NO REORDER NEEDED: the day-merge loop's existing `isAutoCreated` bypass plus the tuple resolution heal yesterday after the merge regardless of launch order — the rollover freezes an auto-created snapshot that the incoming dated completion overwrites. Verified on real devices in task 8.

## 6. Green tests and full-suite check

- [x] 6.1 Make all tests from section 1 pass.
- [x] 6.2 Run `flutter test` and `flutter analyze`; fix any regressions. (New + model + streak suites green; `flutter analyze` on changed files shows only pre-existing `info` lints. The 4 remaining suite failures, in habit-strength-insight and notification-text services, are pre-existing on a clean tree — verified via stash — and unrelated to this change.)

## 7. Documentation

- [x] 7.1 Update `docs/backup_system.md` Conflict Resolution section: day-state syncs via dated days only; master record is definition-only on receive; today is rehydrated from its snapshot (including on restore); within-day completion tuple resolves as a unit. Note the dateless flag is still uploaded for backward compatibility.
- [x] 7.2 Record the out-of-scope follow-ups (weekly/monthly counters via master record; physically stripping day-state from upload) in the docs or an issue.

## 8. Real-device sign-off

- [x] 8.1 With both physical devices: complete habits on Device A on day N, cross midnight on Device B, sync, and confirm day N shows completed, today is reset, and no "done but 0 / goal" appears. Use the existing `[SYNC]` trace logs to diagnose if anything is off. — Confirmed working by user.
