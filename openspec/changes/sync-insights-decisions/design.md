# Design

## Context

See `proposal.md` for the motivation. What shapes the approach:

- Habits and days are in Hive and merge by time. Decisions are in SharedPreferences, spread over several keys in `InsightsStore` and `GoalCheckInStore`.
- The name and photo (`UserProfile`) already travel as an optional part of every payload, through Drive, iCloud and Habitt Sync. `BackupData.fromMap` ignores parts it doesn't know.
- Not everything the stores hold can be merged yet:

| Today | Problem |
|---|---|
| Stopping a focus removes it | the other phone brings it back |
| Undo removes a cooldown | the same |
| A cooldown saves when it **ends**, in local time | doesn't say which answer was later |
| Starting a focus deletes the list of ignored ideas | the other phone brings it back |

- A habit's id is made of the time in milliseconds and a random number. Two habits never share one, so a decision can't end up at the wrong habit when two sets of data meet.
- The goal check-in is released, the focus isn't. Only the goal check-in has real data to carry over.

## Goals / Non-Goals

**Goals:** the same outcome on every device, whatever order the data arrives in; no new files, collections or requests; a broken or unknown decision never stops habits from syncing.

**Non-Goals:** a general system for syncing settings; pushing decisions to a closed app; solving wrong clocks for habits.

## Decisions

### D1. One part in the existing payload
A new model `UserDecisions` (`lib/models/user_decisions.dart`), carried as `decisions` in full backups and deltas next to `profile`:

```
decisions:
  format: 1
  focus:    {habit, reason, start, at, stoppedAt?}
  stopped:  [{habit, reason, start, at, stoppedAt}, ...]  // newest 12
  results:  [FocusResult, ...]                      // at most 12
  notNow:   {"<habit>|<reason>": at}
  nudges:   {"<habit>": {on, at}}
  goals:    {"<habit>|<direction>": {on, at}}       // on: false after Undo
  goalSheetShown: at
  ideas:    {"<Monday>": opened}                    // the last 3 weeks
  cards:    {"<card id>": {first, closed}}          // focus ideas and results only
```

All times are UTC and say when something was **decided**. How long it counts (14 or 28 days) is worked out from that.

- **Full backups** always carry it. **Deltas** carry all of it, but only when it changed here since the last upload, like the profile (`changedSince` with a stored mark). It is a few KB at most.
- **Stopped focuses have a list of their own** (added while building). With only `focus.stoppedAt`, a stop was forgotten as soon as another focus was picked, and the other phone's result for the stopped one came back. A focus is identified by habit, reason, start and the time it was picked.
- A change calls `scheduleAutoSync`, so with Habitt Sync it goes up after 1.5 s.

*Alternatives:* fields on `Habit`, rejected because the focus, its results and the sheet's date belong to no single habit, and `Habit` has fixed Hive fields. A Firestore document of its own, rejected because it needs new rules and does nothing for Drive, iCloud or files.

### D2. One store on the device
`DecisionStore` holds one `UserDecisions` in memory and saves it as JSON under one key (`user_decisions`), plus the upload mark. `InsightsStore` and `GoalCheckInStore` keep their methods and read and write through it. There is one instance, because two copies would overwrite each other. Seen recaps and connections stay where they are.

`BackupProvider` merges into it and it tells `InsightsProvider` and `HabitProvider.refreshNudges` when a merge changed something, so an open page redraws and reminders are planned again.

**Carrying over:** on the first start the old keys are read once. For a cooldown, the time of the answer is its end minus 14 days. Everything is marked for upload. The old keys are left in place and no longer used.

### D3. Merge rules
`UserDecisions.merge` is a pure function. The order of merging and merging twice make no difference.

| What | Two devices differ | Same time |
|---|---|---|
| Focus | the one **picked later** wins. The same focus stopped on one device is stopped | higher habit id, then reason |
| Results | all of them, by start day and habit, newest 12. Same focus twice: see D4 | – |
| Not now | the later time | – |
| Remind me after a miss | the later choice | off |
| Goal answers | the later of Apply, Not now and Undo, per habit and direction | answered |
| Weekly sheet last shown | the later date | – |
| Ideas in a week | opened if opened on any device; ignored on two phones in one week counts once | – |
| Cards | closed if closed on any; first shown is the earliest | – |
| Result seen | seen if seen on any | – |

*Why the later focus and not the one further along:* the user picked it last, and it is the same rule as everywhere else. Its days are worked out from the synced history, so nothing is lost by taking it.

**Ignored ideas** no longer have to be deleted when a focus starts: only weeks after the day of the last pick count.

### D4. Focus and results without contradictions
Every device ends a focus by itself, from the same history. So "it is over" isn't a decision and isn't stored: a focus with a result for its key is over. Three rules follow. Contradicting results are hidden when reading (`UserDecisions.results`), not dropped in the merge: dropping made the outcome depend on the order of merging. Up to 24 are stored, 12 shown.

1. **Stopped before its last day:** a result for that focus is dropped. Phone B may have finished it while offline.
2. **Another focus picked during its 14 days:** its result is dropped, because only one can run. This also covers two phones that were apart for two weeks and both finished one.
3. **The same focus finished on both:** the result with more logged days is kept, then more done days, then a fixed order of the text. A phone that hadn't synced yet has fewer days, so the fuller one wins. It stays seen.

### D5. Replaced data
| Situation | Decisions |
|---|---|
| Keep both, same data, normal sync, Drive "Merge both" | merged (D3) |
| "Use Habitt Sync", "Use Google Drive / iCloud", another device chose "This phone" | the incoming ones **replace** those here, like the habits |
| The same, but the incoming backup has none (older app) | those here stay, for habits that exist |
| "This phone" / "Use this device" | those here are uploaded |
| Older cloud backup or local file restored by hand | merged: an old file never undoes a newer decision |

Those here are only dropped once the replacement has been read. Merging instead would let a focus from discarded data win over the one that was kept. The automatic local backup made before a replacement contains them, so going back brings them back. After a restore they are marked for upload, as the profile is (`sendAgain`), because the restore moves the upload cursor.

Decisions never cause the "Which data do you want to keep?" question. Disconnecting or logging out leaves them on the device, like habits.

### D6. Local files
Exports and automatic backups contain `decisions`; the file version stays 1. A result holds a habit's name and icon, as the habits in the same file do. A file without a PIN is readable, as before. *Unlike the profile*, which is left out because a file should bring back habits, not an old name: decisions are about these habits.

### D7. Older and newer app versions
- **Older version reads newer data:** it ignores `decisions` and syncs habits as before. It keeps asking on its own until it is updated. That can't be changed from here.
- **Older version writes a full backup:** it has no `decisions`. A device that takes such a backup marks its own for upload again, as with the profile. With Habitt Sync a device may skip a compacted backup; the one every device has to take comes at the latest after 3 days, so a new phone linked in that window may get them later. No device loses its own.
- **This version reads data from a later one:** new keys are ignored, an unknown focus reason is kept and passed on but not shown. `format` only grows and the meaning of existing fields never changes. A device that merges a full backup with a lower `format`, or one that lacks something it has, sends its own again. The second also covers decisions made before joining, which no delta would carry.
- **Broken entries** are skipped one by one. Reading `decisions` never throws, because Habitt Sync would then skip the habits in the same delta.
- **With the flag off or without Plus** decisions are still merged and passed on.

### D8. Encryption and server
`decisions` is inside the payload before it is encrypted: AES-256-GCM with the Drive or iCloud key, or the Habitt Sync key. The rules only check the envelope (size, time, device), so **no rule, index or function changes**. What the server can see grows by nothing except that a decision alone can now cause a small change with a size and time, which `privacy.md` already describes.

### D9. Deleted habits
- **In the trash:** decisions about it stay and have no effect. Restored within 30 days, its switch is on again. A focus on it was stopped for good.
- **Stopping needs a deleted or paused habit, not a missing one.** A focus can arrive before its habit. A missing habit only hides the focus. Habits are merged before decisions for the same reason.
- **Removed for good:** entries for a habit this device doesn't have go once they are 60 days old. Answers and "Not now" go after 60 days in any case, because they stopped counting after 14 and 28. An old copy from another device does no harm: it has no effect and goes again.
- **Results stay.** They have the habit's name.

### D10. Clocks
- An incoming time more than one day ahead of this device is ignored for that entry. Without this, one phone with a wrong year would block the weekly sheet everywhere.
- Times of this device that turn out to be more than one day in the future, after its clock was corrected, are set to now at app start.
- A new choice is stamped at least 1 ms after the one it replaces, so what the user just tapped always holds here.

### D11. Ask only after the opening sync
On open and resume the weekly sheet waits until the sync that this starts is through, at most 10 seconds, then goes ahead. Offline it shows as before. Cards and suggestions in Insights don't wait: they disappear when the answer arrives. Two phones opened within the same seconds can still both show the sheet.

### D12. Compaction must know about decisions
`_maybeCompact` decides from the last change of habits and days whether an old backup must be replaced after all deltas have expired. With only a decision changed it would do nothing, and a phone that was off for a week would miss it. The check also looks at the last upload mark of the decisions. `summarize`, which the user sees in the question, stays about habits. `combineData` folds `decisions` of deltas into the backup.

### D13. Turning it on
`kWeeklyFocusEnabled` becomes on by default, still switchable with `--dart-define=WEEKLY_FOCUS=false`. Last task, after the check on two real phones. Everything before can ship with the flag off and already helps the goal check-in.

## Risks / Trade-offs

- [The later focus replaces one that ran for days] → rare, needs a pick on a phone that hadn't synced. The replaced one ends without a result.
- [Second phone still on an old version asks again] → goes away with its update; the release notes say that both phones need it.
- [A closed phone still sends a reminder that was turned off on the other] → its reminders are planned up to 7 days ahead and change when it is opened. The same is true for ordinary reminders today.
- [Both phones send the reminder after a miss] → like every reminder of a habit on two phones.
- [A result's numbers can change slightly after a sync] → only towards the more complete one (D4).
- [Another optional part to forget when a new payload path is written] → a test goes through every export and import path.

## Migration Plan

1. Store, model and merge with the old keys carried over, flag off.
2. Backups, Habitt Sync and files.
3. Two-phone check, then the flag.

Rollback: turn the flag off; decisions keep syncing without being shown. Going back to an older app version works: it ignores `decisions` and finds its old keys, without the answers given since.
