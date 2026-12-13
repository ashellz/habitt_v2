## Why

Duration-tracked habits currently store `duration` (target) and `durationCompleted` (progress) as **integer minutes**. This blocks two things: logging progress with second-level precision (a long-requested improvement to the Log Progress dialog), and the upcoming habit timer feature, which is inherently a seconds instrument. Changing the storage unit touches on-device data, backups, and cross-device sync, so it must land and stabilize on its own before anything depends on it.

## What Changes

- **BREAKING (data):** `Habit.duration` and `Habit.durationCompleted` change meaning from **minutes** to **seconds**. The same applies to every `Day` snapshot that embeds habit copies.
- Introduce a one-time, idempotent local data migration that multiplies all existing `duration` / `durationCompleted` values (on habits and inside day snapshots) by 60, guarded by a persisted `dataVersion` flag so it runs exactly once.
- Backup payloads gain a schema version marker so restoring a pre-migration (minutes-era) backup multiplies duration values by 60 on import, and post-migration backups are read as seconds.
- Cross-device sync is version-gated: the delta/merge path refuses to merge duration day-state from a peer on an older (minutes-era) schema, preventing 60× data corruption during the rollout window.
- The Log Progress dialog's duration input gains **seconds** granularity (hours / minutes / seconds) in addition to the existing hours / minutes.
- Any display or computation that assumed minutes (progress circles, target labels, insight/stats text derived from duration) is updated to interpret the field as seconds.
- **Rollout safety:** the updated device detects when it applies a legacy-minutes delta from a peer (an unambiguous sign another connected device is still on the old version) and shows a one-time dialog advising the user to update that device.

## Capabilities

### New Capabilities
- `duration-seconds-storage`: Defines that duration target and progress are stored and synced in seconds, the one-time minutes→seconds local migration keyed on a data version, and the seconds-granular Log Progress input.
- `duration-backup-compat`: Defines how backup payloads are versioned so minutes-era backups are upconverted to seconds on restore and seconds-era backups are read as-is.

### Modified Capabilities
- `sync-day-state-resolution`: Merge of the duration day-state (`durationCompleted`) must be version-gated so a minutes-era peer cannot overwrite a seconds-era value (and vice versa) during the rollout window.

## Impact

- **Models:** `lib/models/habit.dart` (`duration`, `durationCompleted` semantics; `toMap`/`fromMap`), `lib/models/day.dart` snapshots.
- **Migration:** new one-time migration step in app startup (`lib/main.dart` / `HabitProvider.init`), new persisted `dataVersion` key.
- **Backup/sync:** `lib/services/backup_service.dart` (payload schema version + restore upconversion), `lib/providers/backup_provider.dart` (sync version gate), and the merge path in `lib/models/habit.dart`. Requires updating [`docs/backup_system.md`](docs/backup_system.md).
- **UI:** `lib/widgets/habit_widget/progress_inputs/duration_progress_input.dart`, `lib/widgets/dialogs/log_progress_dialog.dart`, progress rings in `lib/widgets/main_page/habits/habit_widget/new_habit_progress.dart` and `habit_primary_action_button.dart`, plus any duration-derived stats/insight text.
- **Localization:** new ARB strings for the seconds input (added at the bottom of the ARB files).
- **No new third-party dependencies.**
