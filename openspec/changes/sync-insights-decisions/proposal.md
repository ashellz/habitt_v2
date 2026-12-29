# Proposal

## Why

What the user decides in Insights and in the goal check-in is kept on one phone. Someone with two phones is asked again on the second one: a "Not now" comes back, a focus is missing, a result is new twice. The goal check-in already has this problem in released versions. The focus and the reminder after a miss are switched off until it is solved.

## What Changes

- **These decisions travel with the habits** through Habitt Sync, Google Drive and iCloud:
  - the running focus, and that it was stopped;
  - the last 12 focus results;
  - "Not now" for a focus idea;
  - "Remind me after a miss", per habit;
  - which focus ideas and results were already seen;
  - the answers to goal suggestions (Apply, Not now, Undo) and the date the weekly sheet last showed.
- **Clear rules when two phones decided differently.** In short: the later decision wins, seen on one phone is seen on all, and there is only ever one focus.
- **Local backup files** contain them too, so moving to a new phone with a file keeps them.
- **The weekly goal sheet waits for the sync** that runs when the app opens, for at most 10 seconds, so it doesn't ask something that was answered on the other phone a minute ago.
- **The focus and the reminder after a miss are turned on** (`kWeeklyFocusEnabled`) as the last step.

**Not included**
- "New" on recaps and connections stays per phone.
- The evening offer for a lighter day can still show on both phones on the same evening. The lighter goal itself already syncs.
- Notification settings stay per phone, including the switch that turns off all reminders after a miss.
- No new screens or texts in the app, and no change to what Insights suggests.

## Capabilities

### New Capabilities
- `decision-sync`: which decisions are shared between devices and stored in backups, how two different ones are merged, and what happens with older app versions, replaced data and deleted habits.

### Modified Capabilities
- `weekly-focus` (added by `insights-weekly-focus`, not archived yet): results are no longer kept on one device only, and the rule that holds the focus back until sync exists is removed.

## Impact

- **App:** `InsightsStore` and `GoalCheckInStore` get one shared store for decisions; `BackupData`, `BackupService`, `BackupProvider` (Drive, iCloud, Habitt Sync), `synced_data.dart`, `HabittSyncEngine`, `GoalCheckInFlow`, `feature_flags.dart`.
- **Backup format:** one new optional part, `decisions`. The version numbers stay as they are. Older app versions ignore it.
- **Server:** no change to `firestore.rules`, `storage.rules` or `functions/`, and nothing to deploy. The decisions are inside the encrypted content.
- **Privacy:** nothing new is readable for us. `privacy.md` gets one sentence that backups and sync include these choices.
- **Free and Plus:** goal check-in answers sync for everyone who syncs, also with free Drive or iCloud backup. The focus still needs Plus.
- **Docs:** `backup_system.md`, `realtime_sync.md`, `advanced_stats.md`, `goal_check_in.md`, `habitt_plus.md`, `CLAUDE.md`.
- **Depends on** `insights-weekly-focus` being merged.
