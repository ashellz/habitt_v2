# Habitt v2 — Backup & Sync System

> **Maintenance rule:** Any time you modify backup, sync, encryption, or Drive integration code, update this document to reflect the change.

---

## Overview

Habitt uses a **delta-based, client-side encrypted** backup system supporting two cloud backends: Google Drive and iCloud. No plaintext data ever leaves the device. The system is opt-in and designed around three goals: privacy, multi-device sync, and low bandwidth usage.

**Key source files:**
- `lib/services/backup_service.dart` — encryption, serialization, delta logic
- `lib/services/cloud_storage_adapter.dart` — abstract `CloudStorageAdapter` interface
- `lib/services/drive_storage_adapter.dart` — Google Drive implementation
- `lib/services/icloud_storage_adapter.dart` — iCloud Documents implementation
- `lib/providers/backup_provider.dart` — sync orchestration, timers, state management
- `lib/models/backup_data.dart` — `BackupData`, `BackupMetadata` models
- `lib/services/google_sign_in_setup.dart` — initializes Google Sign-In once, shared with Habitt Sync (the plugin allows a single `initialize`)

**Habitt Sync:** a third, realtime option behind `kHabittSyncEnabled` (on by default, off on the web; `--dart-define=HABITT_SYNC=false` turns it off), documented in [`realtime_sync.md`](realtime_sync.md), see [Habitt Sync](#habitt-sync-in-development) below. It never reads or writes the Drive/iCloud keys described here, but it shares the Firebase session with Drive backup. With the flag on, `BackupSheet` offers the three options as cards while nothing is connected (`sync_options_section.dart`), shows Habitt Sync's own state once it's linked (`habitt_sync_hero.dart`, `habitt_sync_linked.dart`), and adds a Habitt Sync card above the usual Drive/iCloud section when one of those is connected. With the flag off the screen is unchanged. Drive and iCloud are connected through `connect_cloud.dart` in both. See `openspec/changes/add-habitt-sync/design.md`.

---

## Cloud Folder Structure

All files live inside a single `habitt_backups/` folder — in Drive root for Google Drive, in the iCloud container `iCloud.com.shellz.habitt` for iCloud.

```
habitt_backups/
├── DD-MM-YY-HHMM-RANDOM-habitt-backup.habitt          ← full backups (max 3 kept)
├── DD-MM-YY-HHMM-SHORTID-RANDOM-habitt-delta.habittd  ← delta files (until a full backup has them)
├── metadata.meta                                       ← encrypted device metadata
└── key.key                                             ← Drive only; encryption key (plain or PIN-wrapped)
```

The `SHORTID` in delta filenames is the first 8 chars of the device UUID — used to identify the source device and skip re-applying your own deltas.

`RANDOM` is 6 hex digits (`_cloudNamePrefix`), shorter than a `SHORTID` so it can't be taken for one. Names used to go down to the minute only, and on iCloud the name is the file's id: the plugin's `upload` removes a file already at that path. A second delta from a device within the same minute replaced the first, whose changes were gone, and devices that had applied the first skipped the second as already applied. Two devices' full backups made in the same minute replaced each other the same way; on Drive both stayed, but the shared name could make `_rotateOldBackups` record the other device's backup as this device's own. Files with the old names are read as before: only `habitt-delta`, `habitt-backup` and the `SHORTID` are looked for in a name.

`key.key` is **not used on iCloud** — `flutter_secure_storage` with `IOSOptions(synchronizable: true)` syncs all keychain slots (encryption key, PIN data, stored PIN) via iCloud Keychain automatically.

---

## Encryption

### Algorithm
- **AES-256-GCM** with a random 12-byte nonce per file
- Authenticated encryption (MAC tag) prevents tampering and detects corruption

### Device Key
- A 256-bit key is generated once per device and stored in the platform keychain:
  - **iOS:** iCloud Keychain (`synchronizable = true`)
  - **Android:** EncryptedSharedPreferences (RSA-ECB + AES-GCM)
- This key is also uploaded to Drive as `key.key` so other devices can install it

### PIN Protection
When the user enables a PIN:
1. PBKDF2 (200 000 iterations) derives a wrapping key from the PIN + random salt
2. The device key is AES-GCM encrypted with the wrapping key → stored in Drive as `key.key` with `type: "pin"`
3. On app launch the stored PIN automatically unwraps the key (no re-entry needed after first unlock)
4. Changing or removing PIN re-uploads `key.key` immediately

### Key Sync (`_syncKeyWithDrive`)
Called at the start of every sync. Handles six states to keep all devices in agreement:

| Drive `key.key` | Local key | Action |
|---|---|---|
| Missing | Any | Upload local key |
| Plain | Missing | Install Drive key locally |
| PIN-wrapped | Missing | Prompt user for PIN |
| Plain | PIN enabled | Sync: another device disabled PIN |
| PIN-wrapped | Plain | Prompt: another device enabled PIN |
| PIN-wrapped | PIN (valid) | Install in both keychain slots + cache |

### Wire Format (v2+)
Every encrypted file is a JSON envelope:
```json
{
  "version": 2,
  "nonce": "<base64 12 bytes>",
  "ciphertext": "<base64 encrypted payload>",
  "tag": "<base64 MAC>"
}
```

### Legacy (v1)
Old passphrase-encrypted local backups are detected by `version: 1`. The user is prompted once for the passphrase; on success the data is re-encrypted with the device key and re-uploaded.

---

## Backup Versions

| Version | Type | Notes |
|---|---|---|
| 1 | Passphrase full backup | Local only, deprecated |
| 2 | Device-key full backup | Google Drive |
| 3 | Device-key delta backup | Google Drive |

---

## Full Backup vs. Delta

### Full Backup (`.habitt`)
- Contains **all** habits and days
- Used on first sync, forced syncs, after compaction, and new-device restore
- Max 3 kept on Drive; oldest deleted automatically

### Delta (`.habittd`)
- Contains **only changed** records since `_lastSyncTime`
- A habit is included if: created after `fromTime` OR any per-field timestamp is newer than `fromTime`
- A day is included if its `timestamp` is after `fromTime`
- Returns `null` (no upload) when nothing changed — unless this device changed the device list (see § Device List), which uploads a delta on its own
- Deleted once a full backup contains it, never by age alone. Compaction makes that full backup at 20 deltas, or when one is 5 days old (see § When deltas go into a full backup)

### Sync Cursor (`_lastSyncTime`)
The cursor is when the last successful sync **started** (`_syncCycleStartedAt`, set when `syncState` turns to `syncing`, saved by `_onSyncSuccess`), not when it finished. It used to be the end, which lost changes in two ways:
- **Local writes during a sync** (Health sync runs alongside the sync on app open) were older than the new cursor, so no delta ever carried them; only the next full backup did.
- **A delta or full backup another device uploaded during this sync** had a cloud modified time older than the new cursor, so the next listing (`modifiedAfter`) never returned it.

The delta export uses the cursor as is (local timestamps against the local clock). Cloud listings, the delta listing and the newer-full-backup check, use `_remoteListingCursor`. On Drive that is `_cloudListingCursor`: the cursor less `_kCloudClockSlack` (2 min), because cloud modified times come from the server's clock. Already-applied deltas are skipped by id and own deltas by device id, so the overlap costs nothing.

**No cursor on iCloud.** An iCloud file carries the content change date of the device that wrote it, not the time it reached this device. When iCloud delivered another device's delta later than the 2-minute slack, after this device had already synced past its date, the cursor filtered it out of every later listing, and the change only arrived with the next full backup. So on iCloud `_remoteListingCursor` is null: the delta listing returns every delta in the folder and skips the ones already applied by id (compaction clears them, so the list stays short; iCloud filters on the device anyway, so this costs no extra requests). The newer-full-backup check relies on `_kLastAppliedBackupIdKey` alone: the latest backup is merged unless it is the one last applied (or this device's own upload, recorded by `_rotateOldBackups`). Merging is per-field newest-wins, so merging a backup again changes nothing.

Because the cursor is earlier than this device's own full-backup upload, `_uploadBackupToCloud` records the backup it just uploaded as the last applied one (`_rotateOldBackups(uploadedName:)` → `_kLastAppliedBackupIdKey`), so the next sync's `_checkAndApplyNewerBackup` doesn't download this device's own data back.

---

## Conflict Resolution

### Per-Field Timestamps (`Habit.timestamps`)
Every editable field on a `Habit` carries its own `DateTime` modification timestamp stored in `timestamps: Map<String, DateTime>`. This enables field-level conflict resolution rather than last-write-wins at the object level.

### Merge Algorithm (`Habit.merge`)
For each **definition** field between incoming and local versions:
1. Values identical → no-op
2. One side has no timestamp → use the timestamped side
3. Both have timestamps → **the change closer to "now" wins** (most recently modified)
4. Tie → local wins (prevents oscillation between devices)

### Day-State vs. Definition Fields (important)

A habit's fields fall into two categories that sync differently:

- **Definition fields** (name, icon, schedule, color, order, paused, deleted, notifications, notification sound (`soundKey`), …) — global properties of the habit. Resolved per-field by the rule above. (`soundKey` is serialized in `toMap`/`fromMap`, merged via `resolve('soundKey', …)`, and timestamped under the `soundKey` key.) `isAlarm` (alarm-style reminders, see [`habit_alarms.md`](habit_alarms.md)) follows the same pattern: serialized in `toMap`/`fromMap`, merged via `resolve('isAlarm', …)`, timestamped under `isAlarm`; backups made before it existed read as `false`. `optionalOrder` (global order of optional habits when they are shown separately; `0` = not arranged yet) follows the same pattern as `order`: serialized in `toMap`/`fromMap`, merged via `resolve('optionalOrder', …)`, timestamped under `optionalOrder`; backups made before it existed read as `0`. `showIfMissed` (custom-interval habits keep showing daily after a missed scheduled day until completed) is a definition field in the same way: serialized in `toMap`/`fromMap`, merged via `resolve('showIfMissed', …)`, timestamped under `showIfMissed`; backups made before it existed read as `false`.
- **Day-state / completion tuple** — `completed`, `skipped`, `amountCompleted`, `durationCompleted`, `dayGoal`. These belong to a **specific calendar day**, not to the habit globally (`Habit.dayStateKeys`). `dayGoal` is a lighter goal for that day only (0 = none, see `goal_check_in.md`).

**Day-state flows only through dated `Day` snapshots.** Completing a habit writes into that day's dated snapshot (`updateHabitInDB` → today's `Day`), and the snapshot is what merges across devices, keyed by date. The dateless live ("master") habit record is **definition-only on receive**: `_mergeBackupData`'s master-record loop calls `existing.merge(incoming, preserveLocalDayState: true)`, so an incoming completion never lands on the live habit. (The completion flag is still *uploaded* inside the habit blob for backward compatibility with not-yet-updated clients — updated clients simply never *act* on it.)

Without this, a completion made on day *N* by a device that has not yet rolled over still carries `completed = true` on its dateless master record; the receiver, now on day *N+1*, would stamp it onto **today**, while day *N* stayed incomplete. Routing day-state exclusively through dated snapshots removes that leak.

**Today is a mirror of today's snapshot.** Because the home view reads today's completion off the live habit, `_mergeBackupData` ends with `BackupService.rehydrateTodayFromSnapshot()`: after the day loop it copies the day-state of each habit in **today's** dated snapshot back onto the matching live habit (`Habit.adoptDayState`). The same path runs after a full restore / new-device import (all cloud restore/replace paths wipe then call `_mergeBackupData`), so a fresh restore reads today from today's dated snapshot rather than the stale dateless master flag.

**A tap made while a merge runs is kept.** The merge calls it as `rehydrateTodayFromSnapshot(keepNewerLocal: true, adoptAlways: <habits the merge added>)`: a live habit whose day state is newer than its entry in today's snapshot (`Habit.hasNewerDayStateThan`, the newest of the `dayStateKeys` timestamps, the same ones `Habit.merge` compares) keeps it. That only happens when the user completes / undoes a habit while the merge is running: `completeHabit` changes the live habit, and `updateHabitInDB` awaits its save before writing today's snapshot, while the rehydrate loop reads today's snapshot once and awaits a save per habit. Without the guard the loop could copy the older snapshot state over the tap, and the tap's own snapshot write would then store the undone state, losing it for good. Otherwise the snapshot state is always at least as new as the live one (the day loop already merged it newest-wins, and the new-day reset doesn't touch day-state timestamps), so this changes nothing. Habits the merge just added are always adopted: their live state is the other device's dateless value, not a local change. The local file restore (below) calls it without the guard and takes the file's state as is.

**After a merge: a light reload, and `init()` once per flow.** `_mergeBackupData` ends with `HabitProvider.reloadAfterMerge()`: the habit list is reloaded from the box (so habits the merge added are in it), today's list rebuilt, `dataVersion` bumped (cached day progress recomputes) and listeners notified. The redraw isn't deferred: a screen left stale for a whole sync invites a tap on a habit the merge already completed, which toggles it back off. The full `HabitProvider.init()` (the walk over every day since joining, `_fillToday`, the startup repairs, the daily notification sync) is put off (`_pendingHabitReload`) and run once by `_reloadAfterMerges()` when the flow's merges are done: in `_onSyncSuccess` (before the streak recalculation, which needs it), in `performSync`'s `finally` (a sync that failed after merging some deltas) and in the failure paths of the other merging flows (`confirmReplace`, `replaceFromBackupFile`, `retryRestoreWithPassphrase`, `migrateFromLegacy`). It never throws, since it runs in `finally` blocks that still have to release the sync lock. Before, every merge ran `init()`, so a sync applying 20 delta files ran it 20 times. If the app is killed mid-sync, each applied merge has already rehydrated today and resynced reminders; `init()` runs at the next launch anyway.

**Reminders follow merged completions and definitions.** A completion or habit edit that arrives through a merge never passes through the local completion / edit paths, and `init()` skips the daily notification sync once it already ran that day. So `_mergeBackupData` takes `HabitProvider.reminderStateSnapshot()` before merging (per habit: today's `completed`, the effective `timesCompletedThisWeek` / `timesCompletedThisMonth`, and `NotificationService.reminderDefinitionKey`) and, after the light reload, calls `resyncRemindersAfterMerge` with it, after every merge (each delta file), so a reminder a delta cancelled is cancelled right away rather than at the end of the sync.

*Definition changes* come first: the definition key is every field the scheduler or reminder text reads apart from day state (reminder slots with their ids, times and weekdays, `notificationsEnabled`, `isAlarm`, `soundKey`, `isPaused`, the schedule fields, `createdAt`, name / localized names / icon / premade type, tracking type, amount / label / duration, `healthMetric`; a deleted habit collapses to a single `deleted` key). If any habit's key differs, or a habit appeared on or disappeared from this device (`NotificationService.reminderDefinitionsChanged`), the merge runs one forced full `_syncAllHabitNotifications(force: true)`: `scheduleAllHabitNotifications` wipes every pending habit reminder first, so slots removed or moved on the other device and habits paused or deleted there stop firing, and new habits get theirs. The full sync also covers any completion change in the same merge (see the scheduler rule below), so the per-habit pass is skipped. A merge that changes no definition never pays for a full reschedule.

*Otherwise*, per habit: a habit whose today completion flipped goes through `_syncNotificationsOnCompletionChange`, the same reminder update a local completion runs (cancel today's slots on completion; weekly/monthly reschedule from the merged period counters; restore on un-completion). A weekly/monthly habit whose period count moved without today changing (a past day of the current week/month completed elsewhere) is rescheduled. Separately, the notification scheduler never schedules today's slots for a habit completed today (`NotificationService.isCompletedToday`, which also requires the completion to be stamped today so a stale pre-rollover flag can't swallow today's reminders), so no reschedule can bring back reminders a completion cancelled.

**Local file restore applies the same rule.** `importLocalData` bypasses `_mergeBackupData` (it is a direct wipe-and-replace), so it enforces the rule itself: each habit from the file is written with `Habit.clearDayState()` applied (values zeroed, day-state timestamps dropped), and today is then rebuilt by `rehydrateTodayFromSnapshot()` after the days are restored. The file's dateless day-state is therefore never used at all — no progress is lost by dropping it, because every completion is written into that day's dated `Day` snapshot as it happens (including the day the file was exported on), so the restored days already carry the full history.

Without this, importing a file exported on day *N* onto a device now on day *N+1* pre-filled today with day *N*'s progress: the file has no snapshot for day *N+1*, but every master habit record still carried day *N*'s `completed`/`amountCompleted`/`durationCompleted`.

**Today's goal (`dayGoal`).** A lighter goal set for one day only (goal check-in, see `goal_check_in.md`). Unlike the companion fields below it is in `dayStateKeys` and has its own timestamp (`timestamps['dayGoal']`, stamped by `Habit.setDayGoal`), so it takes part in picking the side that wins the tuple: setting a lighter goal is a day-state change like logging progress. It travels with the tuple (`pickDayState`), is copied by `adoptDayState` and `copy`/`forDay`, and is reset by `clearDayProgress` / `clearDayState`. A backup or older app version without the key reads it as 0 (no lighter day); an older app keeps the field it doesn't know about out of its writes, so that day then shows as partial there.

**Companion day-state fields.** `healthSessions` and `healthManualOverride` (Health sync, see `health_sync.md`) are not in `dayStateKeys` and have no timestamp of their own; they follow whichever side wins the completion tuple (`pickDayState`), and `adoptDayState` / `clearDayState` copy / reset them with the tuple. A backup written before `healthManualOverride` existed reads it as `false`. Because the flag has no timestamp, clearing it ("Use Apple Health / Health Connect values", `HabitProvider.clearHealthManualOverride`) stamps `timestamps['completed']`; otherwise the cleared flag would lose the tuple tie to the other device's identical day-state and never reach it.

**Completion tuple resolves as a unit.** Within a single day's per-habit merge, the five day-state fields are resolved together: the side whose day-state was modified most recently (latest timestamp among the tuple keys; tie → local) wins all five. They are never resolved independently, so a merge can no longer produce a contradictory `completed = true` with `amountCompleted = 0`.

**Known follow-ups (not yet done):**
- Weekly/monthly counters (`timesCompletedThisWeek`, `timesCompletedThisMonth`) still sync via the master record on the per-field path — a separate week/month-bound axis not covered by the day-state routing above.
- The dateless day-state fields are still physically present in the uploaded habit blob (kept for backward compatibility). Stripping them from the upload is deferred until all devices are on the definition-only-on-receive version.

### Day Merge
Days are keyed by ISO 8601 date string (`YYYY-MM-DD`). Every incoming day is merged **habit by habit** (`mergeDaySnapshot`, [`lib/util/day_merge.dart`](../lib/util/day_merge.dart)), using the per-habit rules above (completion tuple as a unit, newest wins, tie → local). The two days' own timestamps never decide anything; the stored day keeps the later of the two.

**Why not by day timestamp.** A day's `timestamp` moves on *any* write to that day (`updateHabitInDB`), whichever habit changed. The merge used to skip a whole incoming day when the local day's timestamp was the same or newer. So if one device completed habit A on a day (the iPhone's Health sync), and the other device then edited habit B on that day before it received the change, the second device dropped the whole incoming day, including A's newer completion. Merging the other way gave both devices the same day timestamp, so every later delivery was skipped too and the devices stayed different for good (a streak that differed between the two phones). With the per-habit merge, any later delivery of the day fixes it, including the full backup merged on every app launch. That launch-time merge is what keeps past days reconciled between devices.

**Unchanged days aren't rewritten.** `mergeDaySnapshot` returns `null` when the merged habit copies equal the local ones (`sameDayHabits`: the `toMap(forDay: true)` maps, in any order), so merging a full backup only writes the days that actually changed. The loop yields every 25 unchanged days so a full-backup merge doesn't block the UI.

**Schedule filtering of the merged snapshot (important).** The per-habit merge takes the **union** of habit IDs present in either device's snapshot of a day. A union can pull in habits that aren't scheduled on that day and are left incomplete (e.g. a habit the other device materialised into its snapshot at a different time, or a paused habit). The home "last week" view filters these out by schedule, but the raw streak/consistency stats would otherwise count them as unmet requirements — silently breaking streaks and dimming calendar days even though the home view shows the day complete. To keep all read paths consistent, the merged habit list is collapsed back through the same schedule filter the app uses when it writes a snapshot natively (`HabitProvider.habitsCountingForDay` → `_filteredHabitsForDay`, which keeps habits that are scheduled-or-completed, not paused, not deleted) before the `Day` is stored. Completed habits always survive the filter, so no real completion is ever dropped.

**A copy only counts on days the live habit existed and wasn't paused.** A day snapshot copy only records what the habit was like *when the copy was written*. Copies are also written later: the rollover filling the days the app wasn't opened, a past day created on demand (`getHabitsFromDay(hydrateMissing: true)`), `_loadMissingDays` after an earlier `dateJoined` arrives, or the other device's snapshot of those days. Such a copy can look active on days the habit was paused, or on days before it existed, and each of them then counted as a miss (an unpaused habit broke the perfect-day streak back to the unpause after a sync). So the filter asks the **live** habit, on past days only (`HabitProvider.inactiveOnPastDay`, used by `_filteredHabitsForDay`, `_scheduledHabitsForDaySnapshot`, the per-habit streak's `_appearedOnPastDay` and `HabitStatsProvider`):
- **Before `createdAt`:** the copy doesn't count.
- **Paused that day:** going by the habit's pause history (`Habit.pausedOnDay`), the copy doesn't count.

A copy with real progress on that day always stays. Because the merge writes through the same filter, an already affected day is cleaned the next time it merges.

**Pause history (`Habit.pausedRanges`).** A definition field: closed pause stretches as flat `[from, to, from, to, …]` UTC pairs (Hive field 56, `pausedRanges` in `toMap`/`fromMap`, left out when empty). The current pause isn't in it, it starts at `timestamps['isPaused']`. A day counts as paused when the habit was paused at its end: the pause's local day ≤ the day < the unpause's local day, so the day of a pause is paused and the day of an unpause counts.
- **Recording:** unpausing (`unpauseHabit`, or an edit through `updateHabit`) closes the current pause into a stretch before stamping `isPaused`.
- **Merge:** the union of both sides' stretches (`Habit.unionPauseRanges`), not a timestamp resolve, so no stretch is ever lost and both devices converge. When the merged habit is unpaused but no stretch ends at the merged `isPaused` time (the unpause came from an app version from before pause history), the side that still had it paused adds the stretch from its pause start to that unpause (`_mergePauseRanges`).
- **Never in day snapshots:** only the habit holds it, like the other habit-only fields (see "Day snapshot copies are slim" below).
- **Seeding (one time, `pauseHistorySeeded_v1`):** habits unpaused before the history existed only know when they were last unpaused. `_seedPauseHistory` walks back from the unpause to the last day with progress; the earliest day in that walk the habit was scheduled on but left out of the day's record is the pause start (a paused habit is left out of a snapshot, a missed one is kept as a miss). Without such a day nothing is recorded, so a habit that only carries an `isPaused` stamp from an edit keeps its misses. The seeded stretch is stamped under `timestamps['pausedRanges']` so the next delta carries it; a device that has the bad copies but not the evidence gets the stretch from the one that has it.

**Optional on some weekdays (`Habit.optionalDays`).** A definition field: the weekdays (1 = Monday) on which a habit that isn't always `optional` is (Hive field 58, `optionalDays` in `toMap`/`fromMap`). Everything asks `Habit.isOptionalOn(day)`, never `optional` alone.
- **Only planned weekdays:** `Habit.resolveOptional` runs before a save: days the schedule doesn't plan are dropped, all planned days become `optional = true`, and a schedule without fixed weekdays keeps none. `isOptionalOn` ignores the days on such a schedule too, in case an older version changed it.
- **Past days** keep the days their copy was saved with, so editing the setting never changes an old day.
- **Merge:** resolved per field, but `updateHabit` stamps `optional` and `optionalDays` together, so the newer edit wins both.
- **Older app versions** see the habit as not optional on those days. They pass on `timestamps['optionalDays']` without the value; a copy without the value drops that timestamp (constructor), so it can't clear the days on an updated device.

**Day snapshot copies are slim (`Habit.forDay`, `Habit.habitOnlyKeys`).** A day keeps a copy of every habit on it, so the habit's own details used to be repeated once per day, on the device and in every backup. A day copy now leaves out what belongs to the habit, not the day, along with those fields' timestamps: `localizedNames`, `notificationsEnabled`, `notificationTimes`, `soundKey`, `isAlarm`, `streak`, `longestStreak`, `insightPopstonedUntil`, `deletedAt`, `pausedRanges`.
- **Kept in copies:** the day-state; everything that decides whether the habit was due that day (schedule, `timesCompletedThisWeek/Month` for weekly/monthly targets, `lastCustomUpdate`, `optional`, `optionalDays`, `isPaused`, `isDeleted`, `createdAt`); goals and tracking; Health links. Also kept: what an older app version needs to read and show the copy (`name`, `iconPath`, `categoryId` are required by its `fromMap`; colour, time, order and tag are cheap and keep its past days looking right). The notes (`description`) stay too, so a day keeps the notes it had. The timestamps of kept fields stay, because day copies merge per field like habits do.
- **Writing:** every day writer stores `forDay()` copies (`saveHabitDay`, `updateHabitInDB` (for the whole day's list, not only the edited habit), `_fillToday`, `_syncTodaySnapshotSchedule`, `_sanitizeDaySnapshots`, `_mergeBackupData`'s day loop, the HabitKit import). `copyResetCompletion` leaves the pause history out. A local file restore clears them in place (`clearHabitOnlyFields`). `Day.toMap` serializes its habits with `toMap(forDay: true)`, which leaves the keys out, so an older app version reads them as their defaults. On an older version that means past days synced from an updated device show the base-language name until it updates.
- **Reading:** a past day's copies are handed out with those fields filled in from the live habit (`HabitProvider._withLiveDetails`, in `getHabitsFromDay`, `habitForDay` and `otherHabitsForDay`). That happens in memory only, and every write stores slim copies again.
- **Existing days (one time, `daySnapshotsSlimmed_v1`):** `_slimDaySnapshots` rewrites every day still holding full copies, keeping its `timestamp` and `isAutoCreated`, so nothing is re-uploaded and the merge rules don't change, then compacts the box. Each device slims its own days, and the next full backup is written slim.

**`createdAt` only moves on proof (`HabitProvider._repairHabitCreatedAt`, every load).** It used to be pulled back to the oldest snapshot holding *any* copy of the habit, stamped `now` so it won the merge. A copy written before the habit existed then made the next fill reach further back, until a new habit was "created" on the first day ever and missed on all of them.
- **Earlier:** only to a day with real progress on the habit. Old habits from before `createdAt` existed read it as "now" and are repaired by their completions.
- **Later:** back to the id's creation time when `createdAt` sits before it and nothing was logged before it, undoing an earlier pull-back. Habit ids are the creation time in microseconds (`getUniqueId`, the HabitKit importer); ids outside 2020 to now aren't read as one. Imported habits get their id at import time but have progress before it, so they're left alone.

The merge still resolves `createdAt` by timestamp, so a repair reaches the other device. A device on an older app version can pull it back again until it updates.

**Rollover never rewrites a synced gap day.** `checkForNewDay` fills the days the app wasn't opened on from the live habits. A gap day that already has a snapshot (synced in from another device) is left alone (`HabitProvider.hasRecordedDay`). Rewriting it would have wiped the other device's completions for that day and put in habits as they are now rather than as they were then.

**Syncs and the new-day check never overlap (`NewDayGate`, `update_last_date.dart`).** The check fills the gap days, writes today's record and resets the week/month counters and streaks. A sync merging days in at the same time could have its changes overwritten, and a sync before the check merges today's data into habits still holding the last opened day's progress.

**The check waits for the habits to load.** `updateLastOpenedDate` first awaits `HabitProvider.firstLoadDone`. At a cold start the home page runs the check right after the first frame, while `HabitProvider.init` (started by the provider's constructor) may still be loading the habits; the reset then cleared an empty list, saved `lastOpenedDate` as today, and the habits loaded right after kept the last opened day's progress on today, through restarts, while syncs had nothing to change (today's record only held what was touched that day, so the rehydrate never reached those habits). If the first load takes longer than `NewDayGate.firstLoadLimit` (30 s) the call returns without doing anything and the next one (resume, `readyForSync`) runs the check.

**Today is cleared right away; only what writes day records waits.** Before waiting for any running sync, the check runs `HabitProvider.startNewDay(lastOpenedDate)` (a forward new day only; the clock-moved-backwards path is unchanged):
- The last opened day's record is **never rebuilt from the live habits** (it used to be, `saveHabitDay(lastOpenedDate)`): every progress change already writes that day's record as it happens (`updateHabitInDB`, including the timer, health sync and notification actions), and the rebuild overwrote what a merge or a queued notification completion had just put there, or, when a reset was cut short by the app being killed, wiped the day from half-reset habits on the next open. Only live habits missing from the record are added (`_addMissingHabitsToDay`, e.g. a habit created that day and never touched, so it still counts as a miss); with no record at all the day is saved from the live habits as before.
- The live habits are cleared (`Habit.clearDayProgress`, no stamps, so the reset never wins a merge), except a habit whose entry in today's record was **changed today** (`Habit.dayStateChangedOn`: its newest day-state timestamp is on today's date): a completion from another device merged in before the check, taken as is. Then the home screen is redrawn and reminders rescheduled.
- No `await` between reading a record and writing it, so a merge can't land in between.

**A same-day check returns right away.** When `lastOpenedDate` is still today the check does nothing and doesn't wait for a running sync. It used to wait anyway: a check started before midnight, waiting on a sync stuck in the background, woke after midnight, skipped `startNewDay` (decided when it started, still the same day) but went on to save the new day from the uncleared live habits and set `lastOpenedDate` to today. The app then showed the previous day's progress on today, through restarts. As a safety net, if the day still changes while the check waits (the clock was set back), `startNewDay` runs after the wait, before today is saved.

Then, after any running sync, `HabitProvider.saveNewDayToday()` writes today's record from the live habits, keeping every entry changed today as it is: a merge that landed after the reset (its rehydrate already put it on the live habit), or a tap / health sync since the reset. So whichever order the sync and the reset run in, today's merged progress survives, and both parts can run again after a kill (`lastOpenedDate` is saved last).
- `performSync` first calls `NewDayGate.readyForSync()`: it waits for a running check; when the check is due (`lastOpenedDate` is not today) it runs it first through the runner `updateLastOpenedDate` registers on its first call (covers the app kept open past midnight); with no runner yet (`initialize()`'s startup sync can run before the home page did the check) the sync is skipped, and the home page syncs right after its check anyway.
- The running sync is registered (`NewDayGate.syncStarted`, with how long it has shown no activity and a way to abandon it), and the check waits for it before it starts (`NewDayGate.waitForRunningSync`).
- **A stuck sync can't hold the new day back.** The check waits only while the sync shows activity: every `stuckSyncPoll` (10 s) it reads the sync's idle time, and once that reaches `stuckSyncLimit` (2 min) it abandons the sync (`BackupProvider._abandonRun`) and goes on. Activity is `_lastSyncActivity`: any cloud call (the `_adapter` getter), any `notifyListeners` (all progress goes through it), each merged day. Idle time is wall-clock, so after a night in the background a sync stuck since then is abandoned at the first poll. Before this a sync waiting on a request that never answered (a connection Android dropped in the background) held the check forever: the app opened on a new day with yesterday's completions on today, the resume handler (health sync, sync) waited behind it, **Sync now** stayed disabled, and only killing the app helped. The cloud calls have time limits of their own (see Time Limits), so this is a safety net for anything else that never answers.
- `updateLastOpenedDate` awaits the whole check now, and overlapping calls share the running one.

**A habit edit stores the persisted habit in today's snapshot.** `HabitProvider.updateHabit` passes the persisted habit to `updateHabitInDB`, not the edited copy from the habit sheet. Only the persisted habit carries the edit's timestamps. With the copy, today's snapshot held the new values under the pre-edit timestamps, so the other device's identical-timestamp copy won the tie and the edit (e.g. switching to optional) was lost from that day's snapshot there.

This invariant must be read consistently on the stats side too: `StatsProvider` schedule-filters every day snapshot via `habitsCountingForDay` before counting required/completed habits (`getDayProgress`, `_isPerfectDay`, `refreshPerfectStreak`, `recalculateLongestPerfectDaysStreak`, and the last-week rate methods). A one-time migration (`HabitProvider._sanitizeDaySnapshots`, guarded by the `daySnapshotsSanitized_v1` pref) rewrites any pre-existing snapshots that were poisoned by the old unfiltered union merge.

**`Day.isAutoCreated`** — a local-only boolean (never serialised to backup files) that is set to `true` when a day is created by the day-rollover logic (`checkForNewDay`), the missing-day backfill (`_backfillMissingDays`), or the on-demand hydration path. It used to exempt such days from the day-timestamp skip. Since the merge no longer looks at day timestamps (see Day Merge), nothing reads it any more; it stays in the Hive layout.

### Duration Schema Version (minutes → seconds)

A habit's `duration` / `durationCompleted` are stored in **seconds** (they were
minutes before the seconds migration). `BackupData` carries a
`durationSchemaVersion` (see `kDurationSecondsDataVersion`) so payloads self-describe their unit:

- **New exports** always write `durationSchemaVersion = kDurationSecondsDataVersion` (seconds).
- **Legacy payloads** — a pre-seconds client writes no such field; `BackupData.fromMap` defaults it to `0` (minutes).

`BackupData.fromMap` normalizes at the boundary: a legacy payload
(`durationSchemaVersion` absent/below the seconds version) has every `duration` /
`durationCompleted` (habits and embedded day snapshots) multiplied by 60 during
deserialization, and the resulting object reports the seconds-era version. This is the
**single chokepoint every ingest path funnels through** — local file import
(`importLocalData`, a direct wipe-and-replace that bypasses `_mergeBackupData`), cloud
download, replace, and delta merge all deserialize via `fromMap` — so a deserialized
`BackupData` is always seconds regardless of which restore/merge path consumes it.
Re-uploading the DB afterwards writes a seconds-era payload, healing the cloud copy over time.

**Export paths must tag their payload.** The export builders in `backup_service.dart`
(`exportDataLocally` v1, `exportDataForGoogleDrive` v2, `exportDeltaForGoogleDrive` v3)
build the payload map manually rather than via `BackupData.toMap`, so each explicitly
includes `'durationSchemaVersion': kDurationSecondsDataVersion`. Any new export path
carrying habits/days MUST include it, or its output would be misread as legacy minutes
and inflated 60× on restore. (The metadata-only wrapper carries no habits/days and omits it.)

Local device Hive data is migrated once on first launch of the seconds build by
`migrateDurationToSeconds` (`lib/util/duration_seconds_migration.dart`), guarded by
per-box `durationSecondsMigrated_*_v1` prefs.

**Rollout note:** while a user still has a not-yet-updated device, a habit *completed*
on that legacy device echoes its target-in-minutes, which upconverts to an over-target
seconds value on updated devices — visually over 100% but still `completed`,
non-destructive, and self-heals on the next write. The window closes once all devices update.

**Outdated-peer notice.** `BackupData.fromMap` sets a receive-side `wasUpconvertedFromLegacy`
flag when it upconverts a legacy payload. In `_mergeBackupData`, an applied **delta** with
that flag (`isDelta && wasUpconvertedFromLegacy`) sets `BackupProvider._outdatedPeerVersionDetected`
— deltas skip the local device, so this unambiguously means another connected device is still
on the pre-seconds version (full backups are excluded; they may be this device's own history).
`home_page.dart`'s backup listener shows a **one-time** dialog (`outdatedDevice*` strings) advising
the user to update the other device, guarded by an in-memory flag and the
`outdatedPeerVersionWarningShown_v1` pref.

### Deletion
`isDeleted = true` on a habit acts as a tombstone, and deleted habits are recoverable via the Deleted Habits / trash page (`lib/pages/other_pages/deleted_habits_page.dart`), so the tombstone itself must sync like any other field.

- **Export** (`exportDataForGoogleDrive`, `exportDeltaForGoogleDrive`, `exportDataLocally`) never filters by `isDeleted` — deleted habits are included in every backup exactly like active ones.
- **Incremental merge** (`_mergeBackupData`, existing local record found): `deleted` is a definition field, resolved by the normal per-field timestamp rule like any other (§ Merge Algorithm) — whichever side deleted/restored most recently wins. `deletedAt` (see below) rides along on the same `isDeleted` timestamp key (`Habit.merge`), so it always tracks whichever side's `isDeleted` value wins and can never disagree with it.
- **New-to-this-device merge** (`_mergeBackupData`, no local record): the incoming habit — deleted or not — is always added as-is. A deleted habit lands as a tombstone rather than being skipped. This matters most right after a full wipe (cloud "Replace" via `_replaceFromCloud`, or a fresh device's first merge), where every incoming habit looks "new": if the tombstone were skipped there, a later delta/backup from a stale device that never learned about the deletion would re-add the habit as active with no local tombstone to out-rank it.
- **Local file restore** (`importLocalData`) is a full wipe-and-replace: every habit in the file — including deleted ones — is re-added verbatim (only the day-state is rebuilt from today's snapshot, see § Day-State vs. Definition Fields), so the trash list survives a restore intact.

**Deletion timestamp (`Habit.deletedAt`).** A dedicated `DateTime?` field, set by `Habit.deleteHabit()` and cleared by `Habit.restore()`. It exists separately from the generic `timestamps['isDeleted']` conflict-resolution stamp because that map is overwritten on every delete/restore toggle and keeps no history — `deletedAt` is what the trash UI (`HabitCard`'s "deleted N days ago" line) and the purge sweep below actually read. Habits deleted before this field existed have it backfilled once from `timestamps['isDeleted']` by `HabitProvider._seedDeletedAtTimestamps()`, guarded by the `deletedAtSeeded_v1` pref.

**Purge sweep (local-only).** `HabitProvider._purgeExpiredDeletedHabits()` runs on every app init and permanently removes (`habit.delete()` on the Hive box) any habit that has been deleted for ≥ `HabitProvider.deletedHabitPurgeDays` (30) days. This is a **hard delete**, not a tombstone update — the record is gone from `habitBox` entirely, and nothing about the purge itself is written to `timestamps` or synced.

**Known follow-ups (not yet done):**
- The purge above is local-only and does not propagate to other synced devices. If a second device was offline for 30+ days and still holds the habit as an active (non-deleted) record, a later sync could re-introduce it here as a "new" habit, since there is nothing in the incoming payload marking it as deleted and no local record left to out-rank it (the same shape of problem the "new-to-this-device" tombstone rule above solves for normal deletes, but the tombstone itself is gone once purged). Closing this gap needs a synced `purgedHabitIds: {habitId: purgedAt}` set — uploaded like any other field, checked on every "new-to-this-device" merge before adding an incoming habit, and used to propagate the purge to any device that syncs in later still holding the habit active. Scoped as a dedicated follow-up rather than bundled with the purge sweep itself, since it touches `BackupData`, full/delta export, and `_mergeBackupData` directly.

### Device List (Google Drive only)
Every Drive backup and delta also carries `devices`: the phones syncing this account and which one reads Health (`SyncDeviceList`, [`lib/models/sync_device.dart`](../lib/models/sync_device.dart)). Health sync uses it so two Health stores (iPhone + Android, or two Androids) never overwrite each other's values — the rules and UI are in [`health_sync.md`](health_sync.md) § "Several devices". It adds no cloud requests: it rides inside files that are uploaded and downloaded anyway.

- **Owner:** `SyncDevicesProvider` ([`lib/providers/sync_devices_provider.dart`](../lib/providers/sync_devices_provider.dart)), shared by `BackupProvider` (fills it) and `HealthProvider` (follows it). Stored in `SharedPreferences` (`syncDevices`, `syncDevicesChangedAt`), not Hive: it is sync bookkeeping.
- **Entry:** `{id, model, os, platform, firstSeen, lastSeen, healthAvailable?}`. `id` is `DeviceIdentity.getOrCreateId()` (the same UUID as delta filenames); `model` is the marketing name (`DeviceIdentity.deviceInfo()['name']`, e.g. "iPhone 17", "Samsung SM-S921B"); `firstSeen` is the app's install time on that device (`PackageInfo.installTime`). Only iOS / Android list themselves; web and desktop pass the list on untouched. `healthAvailable` says whether Health can be read on that phone (HealthKit, or Health Connect installed; `HealthProvider` feeds it via `SyncDevicesProvider.healthAvailability`). It is optional and backward compatible: it is written only when known, older app versions don't send it and their parser ignores it, and a missing or malformed value reads as `null` = unknown, which counts as able to read. Which metrics a phone can read follows from `platform` (`SyncDevice.canReadMetric`), so it isn't stored.
- **Upload:** `listForUpload()` refreshes this device's own entry when it is missing, its name/OS or Health availability changed, or it is ~20 h old, then `_uploadBackupToCloud` / `_uploadDeltaToCloud` pass the list to `exportDataForGoogleDrive` / `exportDeltaForGoogleDrive`. A delta is uploaded for the list alone only when this device changed it after `_lastSyncTime` (`changedSince`): the daily refresh or a new Health pick. So an idle day costs at most one tiny delta.
- **Merge:** `_mergeBackupData` calls `mergeIncoming` before the habits. Union by id; per device the entry with the later `lastSeen` gives name/OS/platform/`healthAvailable` and the earliest `firstSeen` is kept; when the later entry has no `healthAvailable` (an older app version), the known value from the other side is kept. The Health pick (`healthSource: {deviceId, changedAt}`) goes to the latest `changedAt`. A payload without `devices` (older app version) lists its sender from `metadata` instead, iOS / Android only.
- **Pruning:** devices not seen for `kSyncDeviceActiveDays` (60) are dropped on every merge/refresh, except the picked Health device.
- **Restore hook:** every successful restore (Drive / iCloud auto-restore into an empty app, Merge / Start fresh, restore or replace from a backup file incl. the passphrase retry, the first sync after an interrupted sign-in, and `BackupService.importLocalData`) calls `BackupProvider.markRestored()`. `HomePage` takes it once (`takeHealthRestoreNotice`) and compares the restored Health habits with this phone (`health_sync.md` § "After a restore"). It changes no backup data.
- **Cleared** (`SyncDevicesProvider.clear()`) on `disconnectDrive`, `_clearLocalAuthState` (account deletion, revoked scope) and `activateICloud`: off Drive the device is on its own again. iCloud never carries or merges the list — iCloud devices share one Apple ID, so one Apple Health.

### Name and Photo
Drive, iCloud and Habitt Sync payloads carry an optional `profile` (`UserProfile`, [`lib/models/user_profile.dart`](../lib/models/user_profile.dart)): the name and the photo (JPEG, 384 px, at most 100 KB, no location data), each with the time it was last changed. It is encrypted with the rest of the payload. `ProfileProvider` owns it on the device.

- **Upload:** always in full backups; in deltas only when it changed after the cursor. A changed name alone uploads a delta. After the first sync with a full backup that has none (an older app version wrote it), this device sends it again.
- **Merge:** name and photo separately, the later change wins, a removal counts as a change, a tie gives the same result on every device. A missing field changes nothing; a photo that is broken or too large is ignored.
- **First sync:** the synced name and photo win over what is on this device (`startJoining`), whatever their times, for *Merge both* and *Use Google Drive / iCloud*. *Use this device* sends this device's own as the newest (`finishJoining`). They never cause the "which data" question on their own.
- **Left alone** by restoring an older backup and by importing. Local files (export and the automatic backups) don't contain them.

### Decisions
All payloads and local files carry an optional `decisions` (`UserDecisions`, [`lib/models/user_decisions.dart`](../lib/models/user_decisions.dart)): what the user decided in Insights and the goal check-in. It is encrypted with the rest of the payload. `DecisionStore` ([`lib/services/decision_store.dart`](../lib/services/decision_store.dart)) owns it on the device, under one key. "New" on recaps and connections is not in it.

- **Upload:** always in full backups; in deltas all of it, but only when something was decided here after the cursor (`changedSince`). A decision alone uploads a delta, and calls `scheduleAutoSync`.
- **Merge** (`UserDecisions.merge`, after the habits and days): order and repetition make no difference.

| What | Two devices differ |
|---|---|
| Focus | the one picked later. Stopped on one is stopped, also after another was picked (`stopped`, the last 12) |
| Results | all, newest 12. The same focus finished on both: the one with more logged days. Hidden when that focus was stopped before its last day or another was picked during it |
| Not now, Remind me after a miss, goal answers, weekly sheet | the later one |
| Ideas in a week | opened if opened on any device |
| Home cards, result seen | closed or seen if so on any device |

- **Which data to keep:**

| Situation | Decisions |
|---|---|
| Normal sync, *Merge both*, *Keep both*, same data | merged |
| *Use Google Drive / iCloud*, *Use Habitt Sync*, another device chose *This phone* | the incoming ones replace those here, once the backup was read (`_KeptDecisions`) |
| The same, but the backup has none (older app version) | those here stay, for habits that exist |
| *Use this device*, *This phone* | those here are uploaded |
| An older cloud backup or a local file restored by hand | merged: an old file never undoes a newer decision |

- **Sent again:** when a full backup was merged that lacks something of this device's, and after every restore, because that moves the cursor.
- **They never** cause the "which data" question, and reading them never throws: a broken entry is left out, the habits next to it still arrive. An unknown reason or a newer format is passed on.
- **Clean-up** at app start (`tidy`): answers and *Not now* after 60 days, and what belongs to a habit that is gone. Times more than a day ahead are ignored when they arrive, and set to now when this device wrote them with a wrong clock.
- **Older app versions** ignore `decisions` and sync habits as before.

---

## Sync Modes

### `SyncMode` enum

| Mode | Trigger | What it does |
|---|---|---|
| `full` | App launch, every resume, periodic timer, iCloud file change, "Back Up Now" | Check remote → download deltas/full backup → upload delta or full |
| `uploadOnly` | Auto-sync after local change | Skip remote check, only upload delta |
| `syncOnly` | "Sync Now" button | Download deltas + upload delta, no compaction |
| `realtimeDelta` | Habitt Sync only: a remote change, or 1.5 s after a local one | See [Habitt Sync](#habitt-sync-in-development) |

### Timing

Changes upload 5 s after the last one, and other devices' changes are checked every 30 s while the app is open. A poll that finds nothing costs a few listing calls and shows no progress overlay (`_maybeShowSyncOverlay` only shows for incoming work or uploads). There used to be a "Sync speed" setting with a slower default (15 s, 2 min); the old `backup_sync_speed` preference is ignored.

---

## Sync Lifecycle

**Only one sync runs at a time.** `performSync` sets `_activeRun` (a `_SyncRun`) before its first `await` and clears it when the run ends. `syncState` only becomes `syncing` after `NewDayGate.readyForSync()`, `_ensureKeySync()` (a network call) and `_getKey()`, so on its own it left a gap: two syncs asked for together (launch / resume plus the periodic timer or a debounced upload) both got through and ran the whole cycle twice: double merges, each one's `_onSyncSuccess` flipping the state to `success` while the other still ran, one clearing the applied-delta tracking under the other, and both optimizing over the one shared counter (which went negative). A `performSync` called while another runs (`_isSyncBusy`: `_activeRun` set or `syncState == syncing`) is dropped; nothing is lost, since the running sync's cursor is its own start time, so the next sync still picks up anything changed after it started. A dropped `uploadOnly` sets `_uploadRequestedDuringSync`, and `scheduleAutoSync()` is called once the running sync ends, so a change made mid-sync goes up within the debounce delay rather than at the next periodic sync. The periodic timer and the user-started cloud replace paths (`replaceFromBackupFile`, `confirmReplace`, `confirmUploadMine`) check `_isSyncBusy` too. `confirmReplace` also takes `_activeRun` itself before its key sync: it only turns `syncing` after that network call, and a sync starting in between would have run alongside the replace (wiping local data while the sync merged into it or uploaded from it). The other two turn `syncing` right after the check.

**Abandoning a sync.** `_abandonRun` (called by the new-day check, see Day Merge) marks the run abandoned, releases `_activeRun`, and fails the sync (`error`, `lastError` "Sync stopped: no progress", backoff, progress reset). The stuck call may still return later, so the sync body runs in a zone carrying its `_SyncRun` (`runZoned` in `performSync`), and `_ensureRunActive()` throws `_SyncAbandoned` from an abandoned run at its checkpoints: every `_adapter` access, the start of `_mergeBackupData` and `_onSyncSuccess`, after the key sync and key read in `_performSync`, and before `_deleteMergedDeltas` updates the applied-delta tracking. `_performSync`'s catch returns quietly for it. So an abandoned sync can't merge, touch the cloud, move the cursor or change the sync state; `performSync` itself returns as soon as its run is abandoned (`_SyncRun.gaveUp`), so a caller awaiting it (the **Back up now** spinner, the resume handler) isn't left waiting on the stuck call, and its `finally` only releases the lock when it still holds it.

Every `performSync` goes through `NewDayGate.readyForSync()` first (see Day Merge): it waits for, or runs, a due new-day check, and is skipped if the check is due and nothing has registered it yet.

### Time Limits

Every cloud call has a time limit (`lib/services/cloud_stall.dart`); a call over it throws `CloudStallException`, which the adapters never swallow, so it ends the sync:
- **Drive requests** go through `StallGuardClient`: no response within 30 s, plus time for the request body at 20 KB/s (an upload of a few MB on slow mobile data isn't cut off; googleapis sends its upload length as the `content-length` header), or a response body that delivers nothing for 30 s. On a stall the client is closed, which drops the connection, so the request can't still finish later.
- **The Drive token** (`driveAccessToken`) gets 20 s.
- **iCloud** plugin calls (`gather`, `delete`, starting a transfer) get 60 s, and a transfer whose progress stream stays quiet for 60 s stalls (`ProgressWatch`); an offline iCloud transfer used to wait on that stream forever.

`_performSync` treats a stall like any failure (error state, backoff) but without the "sync failed" popup: it is usually a connection the OS dropped while the app sat in the background. Startup's cloud data check (`_checkDataExistsAtStartup`) counts a stall or any other error as "no data", so the periodic sync still gets started.

Errors that end a sync instead of being skipped:
- the Drive adapter's `_getDrive`, folder lookup, `delete` and `deleteAll` used to catch every error and carry on, so with a dead connection each following call (23 deletes when optimizing) waited out its own limit; they rethrow now (see § Failed lookups); only `delete` still logs errors other than stalls.
- `DriveStorageAdapter.upload` throws when Drive or the backup folder can't be reached. It used to return quietly: the sync then counted the upload as done and moved its cursor past changes that never went up, so other devices only got them with the next full backup.

### 1. App Launch (`initialize()`)
1. Restore the Google Drive account from local state, **never by authenticating again**: email + id from prefs (`backup_user_email` / `backup_user_id`). The account and Drive adapter are published (`notifyListeners`) before any network call, so `isDriveConnected` — and the settings page's sync section — is true almost immediately.
   - Why: on Android `attemptLightweightAuthentication()` goes through Credential Manager, which falls back to a "sign in with Google" account sheet whenever it can't auto-select; dismissing it left the app signed out. Drive tokens don't need authentication — `driveAccessToken()` (`drive_storage_adapter.dart`) calls the platform interface's `clientAuthorizationTokensForScopes` with the saved email (Android's `AuthorizationClient` + `setAccount`), with no UI.
   - iOS / web still run `attemptLightweightAuthentication()` (silent there; their token APIs need an authenticated session) and swap in the real account when it matches.
   - It doesn't depend on being logged in (see § Drive and the Account).
2. Check if Drive scope was revoked (`driveAccessToken` returns null) → Drive is disconnected and `driveRevokedNotice` tells the user once; the login stays. Errors (offline etc.) keep Drive; sync retries later.
3. Call `_syncKeyWithDrive()` to ensure encryption key is consistent
4. If connected: `performSync(force: true)` → forced full sync
5. Start periodic timer (30 s) and, on iCloud, the file watcher (below)

### 2. User Makes a Change (`scheduleAutoSync()`)
1. Start debounce timer (5 s)
2. If app goes to background before timer fires → flush immediately
3. On timer fire: `performSync(false, SyncMode.uploadOnly)`

### 3. Periodic Timer
- Fires every 30 s when there are no failures
- Backs off exponentially on consecutive `performSync` failures (doubles each time, max 30 min), resets to normal interval on next success
- Skipped if: a sync is running (`_isSyncBusy`), pending upload in queue, nothing connected
- Calls `performSync(false, SyncMode.full)`

### 4. App Resume (`didChangeAppLifecycleState(resumed)`)
- Always `performSync()`: a full cycle, which also uploads anything pending here.

It used to only flush the pending upload when the last sync was under 5 minutes old (`isSyncStale`, removed). Switching from the phone to the tablet and back within those minutes then showed nothing new until the next periodic check. With nothing new, the full cycle is a few listing calls.

### 4b. iCloud File Watcher
While iCloud is the backend, `_startPeriodicSync` also starts `ICloudStorageAdapter.watchRemoteChanges` (once per adapter; `dispose` stops it). It keeps an `NSMetadataQuery` running through the plugin's `gather(onUpdate:)` and calls `_onRemoteFilesChanged` 2 s after the set of backup / delta file names in `habitt_backups/` changes. Updates that only change attributes (download or upload progress) and this device's own deltas don't count. `_onRemoteFilesChanged` runs a full cycle; if a sync is running or an upload is pending it tries again 5 s later. The periodic timer is the fallback. Drive has no equivalent without a server (its change notifications go to a webhook), so Drive relies on the poll.

The local `icloud_storage` copy's update handler uses `guard let` for its stream handler: an update queued on the main queue before the listener cancelled could run after the handler was removed and crash on the force unwrap.

### 5. Manual Actions
- **"Back Up Now"** → `backupNow()` → `performSync(force: true)` + UI spinner
- **"Sync Now"** → `performSync(false, SyncMode.syncOnly)`

---

## `performSync` Decision Tree

```
performSync(force, mode)
│
├─ force=true OR _lastSyncTime=null
│   └─ _fullSyncPath()
│       ├─ List all delta files
│       ├─ Not forced, last backup from this device, no deltas → stop
│       ├─ Download latest full backup, merge into local Hive DB
│       │   └─ There is one but it can't be read → the sync fails (see below)
│       ├─ Download and merge every listed delta
│       ├─ Re-upload entire DB as new full backup
│       └─ Delete the deltas merged above, nothing else
│
└─ Incremental path
    ├─ _ensureKeySync()
    ├─ Check if Drive has a newer full backup (compaction recovery)
    │   └─ If yes → download and merge it
    ├─ _downloadAndApplyPendingDeltas()
    │   ├─ Drive query filtered by modifiedTime > _lastSyncTime − 2 min slack (server-side),
    │   │   plus the deltas whose download failed before, however old
    │   ├─ If returned IDs == cached IDs → early return (nothing new)
    │   ├─ Skip already-applied (SharedPrefs set)
    │   ├─ Skip own device's deltas (SHORTID in filename)
    │   ├─ Apply each: merge habits+days using timestamp logic
    │   └─ Update cached file ID set in SharedPrefs
    ├─ _uploadDeltaToCloud()
    │   ├─ exportDeltaForGoogleDrive(fromTime: _lastSyncTime = start of last sync)
    │   ├─ Skip if null (no changes)
    │   └─ _rotateDeltaFiles() — only deltas this device can't read, 30 days old;
    │       at most once per 24 h
    └─ If ≥ 20 deltas or one is ≥ 5 days old (unread ones not counted) → _fullSyncPath(force: true), as above
```

### Which deltas a full sync deletes
`_fullSyncPath` only deletes deltas whose changes are in the full backup it just uploaded. It used to merge the latest full backup alone and then delete every delta, so another device's change this device hadn't applied yet disappeared from the cloud. The device that made it only sent it again when the change was newer than the start of its last sync, when that same habit or day changed again, or with its own next full backup; otherwise no other device ever got it, and it was gone if that device was lost first.

- **Every listed delta is read again** (`_mergeDeltas`), including this device's own (a reinstalled app doesn't have them) and those applied before. Merging twice changes nothing, and it is the only proof a delta is in the new backup. The path runs rarely: first sync, "Back Up Now", joining, compaction.
- **The deltas are listed before the full backup is downloaded.** If another device compacts in between, its new backup is the one downloaded, and it contains them.
- **A delta that can't be downloaded or decrypted stays**, and its id is kept in `backup_unread_delta_ids`. A failed download is retried on every sync, also when the file is older than the cursor. One that can't be decrypted also counts as applied, so only the next full sync reads it again. Unread deltas don't count towards the 20 for compaction, which would otherwise start every cycle. They are deleted when they are 30 days old.
- **A delta uploaded meanwhile stays**, and the next sync applies it. `_deleteMergedDeltas` lists the folder again and deletes only files with the id *and* modified time that were merged: on iCloud a file's id is its path, older app versions name files down to the minute, and there a second upload within the minute replaces the first.
- **Nothing is deleted when the upload fails** or the export returned nothing.

Deleting the delta files after a full sync (`_deleteMergedDeltas`) is what the pill shows as **Optimizing** with "N remaining": `_syncOptimizingRemaining` is set from that call's own file list and count of deleted files (clamped at 0), so it only ever counts down to 0.

### When deltas go into a full backup
Deltas used to be deleted 7 days after they were made, whether or not a full backup had their changes. With fewer than 20 deltas in a week nothing made a new full backup (it takes 20 deltas, "Back Up Now" or a first sync), so the cloud lost those changes: a new or reinstalled phone, or one offline for over a week, never got them.

- **`_shouldCompact`** (every full cycle) also compacts when a delta is 5 days old (`_kDeltaCompactionAge`). That is before the 7 days after which older app versions still delete any delta. For age it is tried at most once per 24 h (`backup_last_age_compaction_time`), in case the old delta can't be deleted or the compaction is put off. In normal use this uploads one full backup every 5 days at most.
- **`_rotateDeltaFiles`** deletes only deltas this device can't read (`backup_unread_delta_ids`), after 30 days (`_kUnreadDeltaExpiry`): another device may still read them, or the right key may arrive. Every other delta only goes through `_deleteMergedDeltas`. While the latest full backup can't be read, compaction is put off and the deltas stay.

### When the full backup can't be read
A new full backup becomes the one every other device reads, so uploading one without the contents of the latest hides those. `_fullSyncPath` used to do that whenever the download failed (the iCloud adapter returns null on errors) or the file didn't decrypt, so a joining device could put its own few habits in front of the whole history. Now `_readBackup` throws `_UnreadableBackup` and nothing is uploaded or deleted:

- **Can't be downloaded:** the sync fails and is retried with backoff.
- **Can't be decrypted** (another key, or a damaged file): fails too. The usual reason is that the right key hasn't arrived yet (`key.key` could not be read, or iCloud Keychain is late), and then a later sync works. The exception is a backup this device uploaded or merged itself (`_kLastAppliedBackupIdKey`, with a sync cursor): its data is here, so a new full backup replaces it and a damaged file heals itself. If neither happens, turning the option off and on again and choosing **Use this device** replaces the cloud backup.
- **No backup in the listing** is an empty cloud: this device's data is the first upload. Only the listing decides that, so a listing that fails has to throw (see § Failed lookups). `metadata.meta` just says which device uploaded last; when it is missing or unreadable the backup is still merged. It used to make the backup look absent.
- **Until the first full sync succeeds** (`_lastSyncTime` null) every sync is a full one, also `uploadOnly` and `syncOnly`. They used to upload nothing and still set the cursor, after which the full sync was never retried.
- **Compaction** is put off instead of failing the sync: the changes are already uploaded as deltas, and a failed sync would upload them again every cycle.
- **`_checkAndApplyNewerBackup`** skips it and the deltas still sync. On iCloud it is tried again every sync. On Drive a failed download fails the sync, or the cursor would move past the backup.
- **Replacing local data with the cloud's** (`_replaceFromCloud`) reads the backup before it clears anything. When that fails, local data stays and the restore choice is asked again. It used to clear first and report success.
- **`migrateFromLegacy`** fails when the old backup can't be downloaded, and keeps the passphrase.

`confirmUploadMine()` never reads the backup, so it works in all of these cases.

### Failed lookups
The adapters throw when a lookup fails; null or an empty list means nothing is there. `DriveStorageAdapter` used to log a failed token or folder lookup and answer as if Drive were empty. When the connection came back a moment later, `_fullSyncPath` uploaded this device's data in front of the existing backup, and `_syncKey` took `key.key` as missing and uploaded the local key over the account's.

- `DriveStorageAdapter`: every call throws on a failed lookup or missing Drive access, except `delete`, which logs. `deleteAll` also throws when a file can't be deleted. iCloud's `listFiles` throws too; its downloads still return null, which `_readBackup` turns into an error.
- **Startup's data check** counts a failure as no data; the periodic sync takes over.
- **`connectDrive()`** disconnects again when it can't check for a backup, as there may be one to ask about. The user connects again.
- **`confirmUploadMine()`** asks the restore choice again when the old files can't be deleted. Otherwise the next sync would merge what was to be replaced.

---

## Initial Connection Behavior

When the user connects Drive or iCloud for the first time (no prior sync history) or again after disconnecting, `performSync(force: true)` is always called. `force=true` sets `useDelta = false` regardless of `_lastSyncTime`, so the full-backup path is guaranteed:

- **Cloud empty + local data** — full backup uploaded immediately (else branch in `connectDrive()`).
- **Cloud has data + local data** — `RestoreChoiceDialog` is shown (`pendingRestoreDecision`), for **both** Google Drive (`connectDrive()`) and iCloud (`activateICloud()`); with an empty local DB, or an empty cloud, the dialog is skipped and `performSync(true)` runs straight away. Three choices, shown as option cards (`ChoiceOption`, shared with the Habitt Sync "Which data do you want to keep?" dialog) with **Continue** below; **Merge both** is preselected. The two that overwrite something ask for confirmation first:
  - **Use this device** (`confirmUploadMine()`, behind `ReplaceCloudBackupDialog`, which warns the existing cloud backup is permanently deleted): the found backup is never downloaded or decrypted. `adapter.deleteAll()` removes everything in `habitt_backups/` (full backups, deltas, `metadata.meta`, Drive `key.key`), the applied-delta / unread-delta / last-applied-backup / last-sync cursors are cleared, `_ensureKeySync()` re-uploads the local key (Drive; iCloud's key already lives in the synced keychain), and this device's data is uploaded as a new full backup. Local data is untouched. If the delete fails, nothing is uploaded and the choice is asked again. If the upload fails after the delete, the cloud is simply empty and the next sync cycle uploads the local DB (cursor is null → full path).
  - **Use Google Drive / iCloud** (`confirmReplace()`, behind `OverwriteLocalDataDialog`): wipes local data and restores from the cloud (`_replaceFromCloud`). The confirmation names how recent that backup is: when the decision is raised, `_latestCloudChangeTime()` stores the newest modified time across `habitt-backup*` and `habitt-delta*` files in `restoreDecisionBackupTime` (falls back to the undated text if the listing fails).
  - **Merge both** (`confirmMerge()`): `performSync(true)` downloads and merges the full backup and every delta, re-uploads the entire DB, then starts the periodic sync timer so future cross-device changes are polled.
  - Other devices that were syncing against the replaced backup pick up the new full backup via the normal compaction-recovery check (`_checkAndApplyNewerBackup`) and merge it by timestamp.
  - iCloud previously merged silently on connect; it now asks, same as Drive.
  - **Dismissing the dialog** (it stays dismissible) leaves the choice pending: `_pendingRestoreDecision` is persisted under `backup_pending_restore_decision` (via `_setPendingRestoreDecision`), and while it is set **nothing syncs** — `performSync`, `scheduleAutoSync` and `_startPeriodicSync` all return early, and `initialize()` skips its first-sync auto-merge and the periodic timer. The dialog text says so. It is asked again on every app open (`HomePage`, after `initializationDone`, with a refreshed backup date) and whenever the user taps **Backup now** / **Sync now**. The flag is cleared by any of the three choices, by `disconnectDrive()` / `_clearLocalAuthState`, and by switching off iCloud (`deactivateICloud`, `_silentlyDeactivateICloud`); `connectDrive()` / `activateICloud()` set or clear it for the new backend.

This guarantees Device B can always download a complete snapshot containing all changes made before and after it was connected.

`disconnectDrive()` clears `_lastSyncTime` from both memory and SharedPreferences so that re-connection always starts from a clean cursor. It also cancels all pending timers and resets `_hasPendingSync`. While iCloud is the active option it only forgets the saved Google account and leaves iCloud's sync alone.

**In-flight sync safety:** if a periodic or auto-sync is already in progress when the user disconnects, `_adapter` is set to `null` by `disconnectDrive()`. `_onSyncSuccess()` checks for a null adapter at its entry point and aborts without persisting a sync timestamp or broadcasting `SyncState.success`, so no stale state is left behind. The sync overlay dismisses as soon as it observes `SyncState.idle` with no active backend.

---

## Drive and the Account

Google Drive and the account (the Firebase session) are two things:

- **Connecting** (`connectDrive()`) logs in with the Google account only when nobody is logged in; then it returns true and `showNowLoggedIn` says so, after the restore choice. Someone already logged in keeps their account, also when Drive uses another Google address (`driveAccount`, shown as "Connected as").
- **Turning off** Drive, iCloud or Habitt Sync never logs out. The confirmation says so.
- **Logging out** (`logOut` in `account_actions.dart`, the only one) turns off Habitt Sync, disconnects Drive and ends the session. Each step runs even if another fails or the phone is offline. iCloud needs no account and stays on, so the app asks afterwards whether to turn it off too.
- **Deleting the account** goes through the server (`HabittSyncProvider.deleteAccount`), then disconnects Drive. Only without Habitt accounts (flag off) `deleteAccountFromDrive()` deletes the Firebase user itself. Backup files in Drive and iCloud stay. An account deleted on another device is logged out at the next start (`logOutIfDeletedElsewhere`).

---

## New Device Setup

| Drive state | Local state | Behavior |
|---|---|---|
| Empty | Empty | Proceed, nothing to do |
| Empty | Has data | Upload full backup immediately |
| Has backups | Empty | Auto-merge (safe, merging into nothing) |
| Has backups | Has data | Show merge / replace local / ignore-backup-and-upload-mine dialog to user |
| Has PIN-wrapped key | No key | Prompt for PIN before proceeding |

---

## Error Handling

| Failure | Behavior |
|---|---|
| Network error during download | Not marked applied, kept as unread → retried next cycle, never deleted by a full sync |
| Full backup can't be downloaded or decrypted | Sync fails and is retried, nothing uploaded over it (see § When the full backup can't be read) |
| Decryption failure (delta) | Marked applied and unread → skipped by ordinary syncs, never deleted by a full sync |
| Scope revoked | Silent sign-out + user notification |
| Transient errors during upload | Silent failure → retried on next timer tick |
| User disconnects mid-sync | `_onSyncSuccess` aborts (adapter null); no sync cursor persisted; overlay dismisses immediately |

---

## Sync Progress UI

Sync progress is surfaced two ways, and they are **mutually exclusive** by construction:

- **Sync pill** (`SyncProgressOverlay`, `lib/util/sync_progress_overlay.dart`) — a floating banner inserted into the root overlay while a meaningful sync is running (incoming work, visible upload activity, or optimizing). Shows title, status text, and a determinate/indeterminate progress bar.
- **Thin top indicator** (`ThinSyncIndicator`, `lib/widgets/home_page/thin_sync_indicator.dart`) — a hairline `LinearProgressIndicator` pinned just below the status bar on the home page. It is the "minimized" form of the pill.

### Dismissal model (single source of truth)

`BackupProvider` owns one flag, `_syncPillDismissed` (getter `syncPillDismissed`):

- Reset to `false` at the **start of every sync cycle** (`performSync`, where `syncState` becomes `syncing`). This is the only reset point, so a dismissal lasts for the current cycle and the pill returns on the next sync.
- Set to `true` via `dismissSyncPill()` when the user swipes the pill away.

Visibility is **derived**, never separately stored:

| Condition | Shows |
|---|---|
| `syncState == syncing && !syncPillDismissed` (+ pill gating) | Sync pill |
| `syncState == syncing && syncPillDismissed` | Thin top indicator |
| otherwise | neither |

Because both views read the same reactive state, there is no race between them: when the sync ends, `syncState` leaves `syncing` and whichever view was showing fades out on its own (no timers/guards needed). `_maybeShowSyncOverlay` in `home_page.dart` also early-returns when `syncPillDismissed`, so a dismissed pill is never re-inserted mid-cycle.

### Swipe-to-dismiss

Both the pill and the hold-to-complete tip wrap their content in `SwipeUpToDismiss` (`lib/widgets/default/swipe_up_to_dismiss.dart`): upward drag translates the banner, a release past the distance/velocity threshold dismisses it (with a light haptic), and a release below the threshold springs it back smoothly (honoring reduce-motion). The pill's swipe path calls `dismissSyncPill()` before animating out; its auto-close paths (success/error/sign-out) do not.

---

## Data Models

### `BackupData`
```dart
int version               // 1=legacy, 2=full, 3=delta
String? type              // "delta" or null (full)
int durationSchemaVersion // 0=minutes (legacy), >=1=seconds
DateTime? fromTime        // Delta start time
BackupMetadata metadata
List<Habit> habits
List<Day> days
DateTime? dateJoined
SyncDeviceList? devices   // Drive only; null from older app versions
UserProfile? profile      // name and photo; null from older app versions and in local files
UserDecisions? decisions  // Insights and goal check-in; null from older app versions and in most deltas
```

### `BackupMetadata`
```dart
String deviceId      // UUID, stable per install
String model         // e.g. "iPhone12,1"
String os            // e.g. "iOS 17.5"
DateTime createdAt   // UTC creation time
```

### `Habit.timestamps`
```dart
Map<String, DateTime>  // e.g. {"name": ..., "completed": ..., "amount": ...}
```

---

## Habitt Sync (in development)

Realtime sync between linked devices through Firestore and Cloud Storage, end-to-end encrypted with its own key (never `key.key`). Only with `kHabittSyncEnabled`. The protocol, the first sync and the reasons are in `openspec/changes/add-habitt-sync/design.md` → "Phase 2 notes"; this is how it sits in the code described above.

- **Engine:** `lib/services/habitt_sync/` (`HabittSyncEngine`, `HabittSyncStore`, `HabittSyncState`, `synced_data.dart`). It doesn't implement `CloudStorageAdapter`.
- **Wiring:** `lib/providers/backup_provider_habitt_sync.dart`, a part of `BackupProvider`. `main.dart` attaches it with the flag on. `_performSync` branches off at the start when `isHabittSyncActive`, so Drive and iCloud run unchanged code. It shares `_activeRun` / `_abandonRun`, `NewDayGate` and `_mergeBackupData` with them.
- **`SyncMode.realtimeDelta`:** started by a listener or 1.5 s after a local change, shows no sync pill. `pauseRealtime()` / `resumeRealtime()` detach and attach the listeners with the app's lifecycle. The timing under "Timing" doesn't apply.
- **Last seen:** every finished sync, live ones included, sets the device's `lastSeenAt` (`touchDevice`, at most once a minute, nothing waits for it). It only updates an existing entry, so a removed device stays removed. The name and app version are written on a full sync, at most once an hour.
- **Payloads** are the same full (v2) and delta (v3) maps, gzipped before encryption (`BackupService.sealPayload` / `openPayload`, `compressed: true` in the envelope). Drive and iCloud files are still written uncompressed.
- **One option at a time:** `connectDrive()` and `activateICloud()` turn Habitt Sync off once authorised; `switchToHabittSync()` turns Drive or iCloud off once the device is linked.
- **Replacing local data:** always after a local backup in `auto_backups` (`AutoBackupService`, newest 5). A restore or import runs inside `BackupProvider.importingData(action, replaced:)`; when it replaced the data, that data then replaces the synced data on every device (`KeepChoice.thisDevice`, set only once `action` is through: one that throws leads to "Which data do you want to keep?"). `ConfirmRestoreBackupDialog` and `ImportFromAppChoiceDialog` warn about it. Without Habitt Sync `importingData` only runs the action.
- **Log out and Delete account** are only in the profile sheet (`lib/services/account_actions.dart`), see § Drive and the Account. Backup & Sync only turns options off.

---

## Summary

The system achieves low-bandwidth multi-device sync by:
1. Uploading only changed fields (delta files) rather than the full DB on every change
2. Resolving conflicts at the per-field level using modification timestamps
3. Compacting automatically when deltas accumulate (≥20 files → new full backup, then the deltas it contains are deleted)
4. Skipping redundant uploads (null delta when nothing changed) and redundant downloads (skipping own device's deltas)
