## 1. Establish what the app already does

- [x] 1.1 Verify by test, not by reading, whether absent days are materialized and whether absence breaks streaks — [`test/providers/absence_backfill_behaviour_test.dart`](../../../test/providers/absence_backfill_behaviour_test.dart) drives a real ten-day gap through a real provider boot
- [x] 1.2 Record the outcome in the proposal and design: `_loadMissingDays` runs on every launch via the constructor, so backfill already exists and both streaks already break

## 2. Split the read and write paths

- [x] 2.1 Split `_filteredHabitsForDay` into `_habitsToRecordForDay` (write time, keeps the `isPaused` / `isDeleted` gate) and `_recordedHabitsForDay` (read time, trusts the stored list)
- [x] 2.2 Add `ignoreDeactivation` to `_appearsOnDay` and use it from the read path, leaving its scheduling logic untouched
- [x] 2.3 Route every call site: today's habits, `saveHabitDay`, `streakHealthFor` and the public `appearsOnDay` to the write path; `habitsCountingForDay`, `getHabitsFromDay`, `assignStreaks` and `recalculateLongestStreaks` to the read path
- [x] 2.4 Apply the same treatment to `isDeleted` as to `isPaused`
- [x] 2.5 Route `_sanitizeDaySnapshots` through the read path so it can never drop a snapshot for a live deactivation, keeping its one-time cleanup of entries the snapshot itself shows were unscheduled
- [x] 2.6 Re-check for call sites added since the audit, and confirm no remaining reader re-derives deactivation for a stored day

## 3. Verification

- [x] 3.1 Test that a habit present in a stored day still counts after it is paused — its misses stand and its streak stays broken
- [x] 3.2 Test the same for deletion, and that restoring the habit leaves its history unchanged
- [x] 3.3 Establish by test which readers the defect actually reached — per-habit streaks yes, perfect-days no, since it reads stored snapshots; correct the proposal and design accordingly and keep the perfect-days case as a labelled regression guard
- [x] 3.4 Test that days recorded while a habit was paused or deleted contribute no misses to it, and that its streak is intact when it is reactivated
- [x] 3.5 Test a pause / unpause / re-pause cycle end to end: each day resolves from its own record, with no dependence on when any transition occurred
- [x] 3.6 Test that write-time behaviour is unchanged — a paused or deleted habit is still excluded from newly written days
- [x] 3.7 Test that the day-snapshot cleanup leaves a recorded habit in place after the live habit is paused or deleted
- [x] 3.8 Confirm the four pre-existing failures in `habit_strength_insight_text_service_test.dart` and `habit_notification_text_builder_test.dart` are still the only failures
- [x] 3.8 Run `flutter analyze` and the full test suite
- [x] 3.9 Ask the user to check on device that past days render correctly, including days holding a habit that has since been paused or deleted

## 4. Restore and import preserve incoming history

- [x] 4.1 Add `preserveIncomingHistory` to `_loadMissingDays` and `init`, raising the fill range to the day after the newest record already in the box
- [x] 4.2 Pass it from all seven restore and import call sites in `backup_provider.dart`, `backup_service.dart` and `habitkit_import_service.dart`
- [x] 4.3 Test that a hole inside restored history stays a hole, that days after the backup's newest record are still filled, and that an ordinary launch still fills every hole

## 5. Follow-ups this change does not cover

- [x] 5.1 Update [`add-welcome-back-page`](../add-welcome-back-page/proposal.md): it no longer depends on backfill or an epoch, and its epoch-suppression requirement is moot — its only dependency is this change

