## 1. Investigation (do first)

- [x] 1.1 Read `docs/backup_system.md` and the delta/sync apply path; confirm whether payloads already carry a version to gate on, or whether a duration schema version must be added
      → Finding: `BackupData.version` encodes backup TYPE (2=full, 3=delta), not a schema/units version, and `BackupMetadata` has no schema field. A NEW `durationSchemaVersion` field was added to the payload (absent ⇒ minutes-era). Day-state merge happens in `backup_provider._mergeBackupData` (day loop) → normalization lives there.
- [x] 1.2 Audit every reader of `duration` / `durationCompleted` (progress rings in `new_habit_progress.dart` and `habit_primary_action_button.dart`, target labels, `habit_strength_insight_text_service.dart`, calendar widgets, stats) and list each spot that assumes minutes
      → Finding: ratio math (`durationCompleted / duration`) is unit-invariant (no change). Display chokepoint is `getDurationString(int)` — now accepts SECONDS + formats h/m/s; second formatter `_formatDuration` in the notification builder also converted. All habit-field-fed callers are then correct. Write/read boundaries assuming minutes converted (habit_sheet, edit_habit_button, old_add_habit_button, selected_habit_display, select_habit_type_widget, enter_habit_duration, edit_habit_page, duration_progress_input, old/duration_completion_dialog). Insight recommendation display label fixed. `totalDurationCompletedMinutes` renamed → `...Seconds`.

## 2. Local data migration

- [x] 2.1 Add a persisted `dataVersion` key (SharedPreferences) with a seconds-era constant and default 0
      → `kDurationSecondsDataVersion` + per-box guard keys `durationSecondsMigrated_{habits,days}_v1` in `lib/util/duration_seconds_migration.dart`.
- [x] 2.2 Implement a one-time migration that multiplies `duration` and `durationCompleted` by 60 on every habit in the habits box and every embedded habit copy in every `Day` snapshot, re-entrant so a partial run does not compound
- [x] 2.3 Wire the migration into startup before habits are read for display (`HabitProvider.init` / `main.dart`), setting `dataVersion` as the final step
      → Runs as the first step of `HabitProvider.init()`, before `_loadHabits`.
- [x] 2.4 Unit-test: fresh install (no data), minutes-era data converts once, second launch is a no-op, interrupted run re-derives from originals without compounding
      → `test/util/duration_seconds_migration_test.dart` (4 tests, passing).

## 3. Backup compatibility

- [x] 3.1 Add a duration schema version to the backup payload written by `backup_service.dart`; new exports write the seconds-era version
      → `BackupData.durationSchemaVersion`. The three data-carrying export builders (`exportDataLocally` v1, `exportDataForGoogleDrive` v2, `exportDeltaForGoogleDrive` v3) build maps manually, so each explicitly writes `durationSchemaVersion: kDurationSecondsDataVersion`.
- [x] 3.2 On restore, branch on the payload version: multiply duration fields (habits + embedded day snapshots) by 60 for minutes-era payloads, import seconds-era as-is
      → **Bug fix (found in manual test — old→new local restore turned 10m into 10s):** normalization moved into `BackupData.fromMap`, the single deserialization chokepoint EVERY ingest path funnels through. The earlier `_mergeBackupData`-only version missed `importLocalData`, which wipes-and-writes directly. Now covers local import, cloud download, replace, and delta merge alike.
- [x] 3.3 Update `docs/backup_system.md` to document the duration schema version and the restore upconversion
- [x] 3.4 Test: restore a minutes-era backup yields ×60 values; restore a seconds-era backup is unchanged
      → `test/models/backup_data_duration_version_test.dart` (legacy-detection + round-trip). Full `_mergeBackupData` upconversion is integration-level → covered by manual smoke (7.2).

## 4. Sync version gate

- [x] 4.1 Stamp sync/delta payloads with the duration schema version (or reuse an existing version per 1.1)
      → Same `durationSchemaVersion` field; delta and full payloads both carry it.
- [x] 4.2 At the delta-apply boundary, refuse to adopt incoming `durationCompleted` day-state from a peer whose duration schema version differs from local; retain local value
      → **Design change (spec + design.md updated):** implemented as **upconvert-at-boundary** (×60 normalize legacy payloads) rather than skip-and-retain-local. The day-state tuple must resolve as a unit, so a durationCompleted-only skip would produce contradictory tuples; upconversion also preserves legitimate legacy-device progress. Guarantee held: a legacy value is never stored at 1/60th.
- [x] 4.3 Keep the generic `Habit.merge()` primitive unit-agnostic (gate lives in the sync path, not in `merge()`)
      → `Habit.merge()` untouched; normalization is in `_mergeBackupData`.
- [x] 4.4 Test: seconds-era device merging a minutes-era peer snapshot retains its local duration; same-version peers merge normally
      → Behavior revised to upconvert (see 4.2); serialization/detection covered by `backup_data_duration_version_test.dart`; merge-path upconversion is integration-level → manual smoke (7.2).

## 4b. Outdated-peer notice (rollout safety)

- [x] 4b.1 Add a receive-side `wasUpconvertedFromLegacy` flag to `BackupData`, set by `fromMap` when it upconverts a legacy payload
- [x] 4b.2 In `_mergeBackupData`, set `BackupProvider._outdatedPeerVersionDetected` when an applied payload is `isDelta && wasUpconvertedFromLegacy` (deltas only)
- [x] 4b.3 Show a one-time blocking dialog on the home page (in the existing backup listener), guarded by an in-memory flag + `outdatedPeerVersionWarningShown_v1` pref; new ARB strings (`outdatedDevice*`) added at the bottom of `app_en.arb`, `flutter gen-l10n` run
      → Dialog extracted to `lib/widgets/dialogs/outdated_other_device_dialog.dart` (`OutdatedOtherDeviceDialog`) with improved styling; strings translated into all supported locales (bs/de/es/it).

## 5. Seconds input in Log Progress

- [x] 5.1 Add a seconds wheel to `DurationProgressInput` (hours / minutes / seconds), seeding from `durationCompleted` in seconds
      → Optional third column added to shared `NumberPicker` (null controllers = unchanged two-column behavior); wired into `DurationProgressInput` only.
- [x] 5.2 Change `LogProgressDialog` duration comparison from `.inMinutes` to `.inSeconds` and persist seconds
      → Also fixed the target label that decoded minutes to use `getDurationString`.
- [x] 5.3 Add new ARB strings for the seconds label at the bottom of the ARB files; run `flutter gen-l10n`
      → Not required: the picker columns are numeric with `:` separators and no header labels, so no new string is introduced.

## 6. Display/computation updates

- [x] 6.1 Update every minutes-assuming reader found in 1.2 to interpret the field as seconds (target labels, progress ratios, insight/stats text)
- [x] 6.2 Confirm progress-ring math (`durationCompleted / duration`) is unaffected (ratio is unit-invariant) and only human-readable labels change

## 7. Verification

- [x] 7.1 `flutter analyze` and `flutter test` pass
      → `flutter analyze lib/ test/`: no errors. Suite: new tests pass; the only 4 failing tests are pre-existing on the clean tree (insight/notification variant text, unrelated to duration) — verified via stash.
- [x] 7.2 Manual smoke (ask the user to test): existing duration habits show correct targets/progress post-migration; log progress with seconds; export + restore round-trips correctly
      → User-verified: same-device targets/progress correct after update, seconds logging works, and local old→new export/restore round-trips correctly (after the `fromMap` fix). Drive sync not directly tested but accepted (same deserialization chokepoint as local restore).
