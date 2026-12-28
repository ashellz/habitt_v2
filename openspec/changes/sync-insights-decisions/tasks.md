# Tasks

## 1. Model and merge

- [x] 1.1 Add `UserDecisions` with reading and writing (design D1, D7); verify with unit tests for a round trip, missing parts, one broken entry of each kind and an unknown reason, none of which may throw
- [x] 1.2 Add the merge (design D3, D4); verify with a unit test for each row of the table and each rule for results, and with a fixed-seed test that merges random decisions of three devices in every order, and twice, with the same outcome
- [x] 1.3 Add clean-up and the clock rules (design D9, D10); verify with unit tests for 60 days, a missing habit, a time a year ahead and a corrected clock

## 2. One store on the device

- [x] 2.1 Add `DecisionStore` with one instance and the upload mark, and let `InsightsStore` and `GoalCheckInStore` use it, with stop and Undo saved instead of removed (design D2); verify that the existing store, provider and goal check-in tests pass, apart from those that check the old keys
- [x] 2.2 Carry over the old keys once; verify with tests that a cooldown ends on the same day, that it runs only once and that a fresh install works
- [x] 2.3 Work out ignored ideas from the last pick, and "over" from the results; end a focus only for a deleted or paused habit, not a missing one; verify with tests for stopping and picking in the same week and for a focus that arrives before its habit
- [x] 2.4 Update "Local state" in `docs/advanced_stats.md` and `docs/goal_check_in.md`; verify that every key named there exists in the code

## 3. Backups and files

- [x] 3.1 Add `decisions` to `BackupData`, full payloads and deltas, with an upload for decisions alone; verify with tests that an unchanged one is in no delta and that data from an older version reads as before
- [x] 3.2 Merge after the habits in `_mergeBackupData`, send again after a full backup without them or with a lower `format`, then redraw Insights and plan reminders again; verify with `memory_cloud` tests for Drive and iCloud with two devices and with one device on the old format
- [x] 3.3 Replace instead of merge where the user keeps the other side's data (design D5); verify with a test for each row of the table, including a download that fails halfway
- [x] 3.4 Put them into local exports and automatic backups, and merge them on import; verify with tests with and without a PIN, for an old file and for an old backup against a newer decision
- [x] 3.5 Add a test that goes through every export and import path and fails if one leaves `decisions` out
- [x] 3.6 Update `docs/backup_system.md` (new section next to "Name and Photo", data models, local files); verify that it covers every row of design D5

## 4. Habitt Sync

- [x] 4.1 Pass decisions through `_HabittSyncDevice` and `combineData`; verify in `habitt_sync_two_devices_test.dart` that a pick, Not now, switch, Undo and seen result arrive on the second device, live and after being offline
- [x] 4.2 Cover first sync and replacement: keep both, synced, this phone, same data; verify with two-device tests, and that decisions alone never raise the question
- [x] 4.3 Let the compaction check see decisions (design D12); verify with a test in which only a decision changed, all deltas expired and a third device joins
- [x] 4.4 Verify that the server needs nothing: `cd functions && npm test` passes with `firestore.rules`, `storage.rules` and `functions/` unchanged
- [x] 4.5 Update `docs/realtime_sync.md`; verify that it names decisions under payloads, first sync and compaction

## 5. Ask only after the opening sync

- [x] 5.1 Let the weekly goal sheet wait for the opening sync, at most 10 seconds (design D11); verify with tests for an answer that arrives in time, no connection, no sync option turned on and a sync that hangs

## 6. Turn it on

- [x] 6.1 Run `flutter analyze` and `flutter test` with `WEEKLY_FOCUS` on and off; verify that both pass
- [ ] 6.2 Owner checks an iPhone and an Android phone with `--dart-define=WEEKLY_FOCUS=true`: pick, stop, Not now, switch and goal answers in both directions, once with Habitt Sync and once with Drive, and with one phone offline; done when nothing is asked twice
- [x] 6.3 Turn `kWeeklyFocusEnabled` on by default, and update its comment, `docs/advanced_stats.md`, `docs/habitt_plus.md` and `CLAUDE.md`; verify that a build without defines shows the focus with Plus and that `--dart-define=WEEKLY_FOCUS=false` hides it
- [x] 6.4 Add to `privacy.md` that backups and sync include choices made in Insights and the goal check-in, with a new date; verify that it contradicts neither the app nor the store texts
- [ ] 6.5 Follow the release checklist in `CLAUDE.md` together with task 9.3 of `insights-weekly-focus`, and say in the release notes that all devices need the update; verify that every locale has the text

## Workflow follow-up

- `insights-weekly-focus` has to be merged before this is built, and its owner checks (9.1, 9.2) done before 6.3.
- Archive in this order: `add-advanced-stats` and `goal-check-in`, then `insights-weekly-focus`, then this change.
