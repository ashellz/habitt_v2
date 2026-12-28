# Spec Delta

## Purpose

Makes an answer given in Insights or the goal check-in count on all of the user's devices, so that nothing is asked twice and there is only ever one focus.

## ADDED Requirements

### Requirement: Decisions are shared between devices
With Habitt Sync, Google Drive or iCloud backup on, the app SHALL share these decisions between the user's devices: the focus and whether it was stopped, the last 12 results, "Not now" for focus ideas, "Remind me after a miss" per habit, which focus ideas and results were seen, the answers to goal suggestions, and when the weekly goal sheet last showed.

#### Scenario: Not now on one phone
- **WHEN** the user taps Not now on a focus idea on phone A and phone B has synced
- **THEN** phone B doesn't suggest that habit for that reason for 4 weeks from the tap

#### Scenario: Live
- **WHEN** both phones are open with Habitt Sync and the user picks a focus on phone A
- **THEN** phone B shows it within seconds, without being reopened

#### Scenario: Only a decision changed
- **WHEN** the user turns on "Remind me after a miss" and changes nothing else
- **THEN** the change is uploaded

#### Scenario: Goal check-in without Plus
- **WHEN** a user without Plus who backs up to Google Drive taps Not now on a goal suggestion on one phone, and both phones have synced
- **THEN** the suggestion doesn't come back on the other phone for 14 days from the tap

### Requirement: Same outcome on every device
Merging the same decisions SHALL give the same outcome on every device, whatever order they arrive in and however often.

#### Scenario: Different order
- **WHEN** three devices receive each other's decisions in different orders
- **THEN** all three end with the same focus, results, switches and answers

### Requirement: The focus picked later wins
When devices have different focuses, the one picked later SHALL be the only one. The other SHALL end without a result.

#### Scenario: Picked on two phones
- **WHEN** Push-ups was picked on phone A on Monday, Meditation on phone B on Tuesday while offline, and both sync
- **THEN** both phones show Meditation, with its days since Tuesday

#### Scenario: Apart for more than two weeks
- **WHEN** both focuses ended on their own phone before the phones synced
- **THEN** only the result of the one picked later is kept

### Requirement: Stopping counts everywhere
A focus stopped before its last day on one device SHALL be stopped on all of them and SHALL have no result.

#### Scenario: Stopped while the other phone was offline
- **WHEN** the user stops the focus on day 10 on phone A, and phone B finishes it offline on day 14
- **THEN** after syncing neither phone shows the focus or a result for it

### Requirement: One result for each focus
When devices worked out different results for the same focus, all SHALL keep the one with more logged days. It SHALL stay seen when it was seen on any device.

#### Scenario: One phone lacked some days
- **WHEN** phone A finished the focus with 9 logged days and phone B with 12
- **THEN** both show the result with 12

#### Scenario: More than 12
- **WHEN** the devices together have 14 results
- **THEN** the newest 12 are kept on both

### Requirement: The later answer wins
For "Not now", "Remind me after a miss" and goal suggestions, the later choice for the same habit SHALL count, including turning off and Undo. If both were made at the same moment, "Remind me after a miss" SHALL be off and a goal suggestion SHALL count as answered.

#### Scenario: Switched on, then off
- **WHEN** the reminder for Meditation was turned on on phone A on Monday and off on phone B on Tuesday
- **THEN** it is off on both after syncing

#### Scenario: Undo
- **WHEN** the user taps Not now on a goal suggestion and then Undo on phone A
- **THEN** the suggestion is open on phone B too

#### Scenario: Reminders follow
- **WHEN** a sync turns the reminder after a miss off for a habit
- **THEN** the planned reminders on this phone have their usual text again and no separate one comes for it

### Requirement: Seen once is seen everywhere
A focus idea or result that was opened or whose card was closed on one device SHALL count as such on all. An idea that was ignored on several devices in the same week SHALL count as ignored once.

#### Scenario: Result opened
- **WHEN** the user opens a result on phone A and phone B has synced
- **THEN** phone B shows no card for it

#### Scenario: One week, two phones
- **WHEN** the same week's idea was ignored on both phones
- **THEN** Home may still show next week's idea

### Requirement: Weekly goal sheet once a week for the user
The weekly goal sheet SHALL count its 7 days from when it last showed on any device. When the app opens, it SHALL wait for the sync that starts then, at most 10 seconds, before it shows.

#### Scenario: Shown on the other phone
- **WHEN** the sheet showed on phone A yesterday and phone B is opened today with a connection
- **THEN** phone B shows no sheet

#### Scenario: Offline
- **WHEN** phone B is opened without a connection and the sheet is due there
- **THEN** it shows after at most 10 seconds

### Requirement: Choosing which data to keep
When the user keeps one side's data, its decisions SHALL replace the others, as its habits do. When both are kept, decisions SHALL be merged. Decisions alone SHALL never lead to that question.

#### Scenario: Use the synced data
- **WHEN** a phone with a focus on Reading joins and the user keeps the synced data, which has a focus on Push-ups picked earlier
- **THEN** the focus is Push-ups

#### Scenario: Only decisions differ
- **WHEN** a phone joins with the same habits and history but other decisions
- **THEN** nothing is asked and the decisions are merged

#### Scenario: Synced data from an older version
- **WHEN** the kept data contains no decisions at all
- **THEN** the phone keeps its own for the habits that exist, and uploads them

### Requirement: Backups contain decisions
Google Drive and iCloud backups, local backup files and the automatic local backups SHALL contain the decisions. Restoring an older backup or a file SHALL NOT undo a newer decision on the device.

#### Scenario: New phone from a file
- **WHEN** the user restores a local backup file on a new phone
- **THEN** the past results are there and the reminders after a miss are on for the same habits

#### Scenario: Old backup
- **WHEN** the user restores a backup from last month on a phone where they stopped the focus yesterday
- **THEN** the focus stays stopped

#### Scenario: File without decisions
- **WHEN** the user restores a file from an older app version
- **THEN** it restores as before and the decisions on the phone stay

### Requirement: Other app versions keep working
Devices with an older app version SHALL keep syncing habits with updated ones. Data they write without decisions SHALL NOT remove decisions from any device, and updated devices SHALL upload theirs again.

#### Scenario: Old and new phone
- **WHEN** phone A has the new version, phone B an older one, and both sync habits
- **THEN** habits sync both ways and phone A keeps its decisions

#### Scenario: Full backup by the old version
- **WHEN** phone A takes a full backup that phone B wrote without decisions
- **THEN** phone A keeps its own and uploads them again

#### Scenario: Update of a phone with goal answers
- **WHEN** a phone with a running goal cooldown is updated
- **THEN** the cooldown ends on the same day as before and also counts on the other updated phone

### Requirement: Unreadable decisions never block habits
A decision that can't be read, or comes from a newer app version, SHALL be left out by itself. Habits, days and all other decisions in the same data SHALL still be applied.

#### Scenario: One broken entry
- **WHEN** one result in a received change is damaged
- **THEN** the habits and the other decisions in it are applied

#### Scenario: Reason from a newer version
- **WHEN** a focus arrives with a reason this version doesn't know
- **THEN** it isn't shown, and it isn't lost for the other devices

### Requirement: Decisions are only readable on the user's devices
Decisions SHALL be encrypted together with the habits before they leave the device, with the same key. The server SHALL NOT be able to tell a decision from any other change. Local files SHALL protect them as they protect habits.

#### Scenario: Stored on the server
- **WHEN** someone with full access to the server reads a user's synced data
- **THEN** they can't see that a focus exists or which habit it is about

### Requirement: Deleted habits
Decisions about a deleted habit SHALL have no effect while it is deleted. Restoring the habit SHALL bring back its reminder switch, but not a focus that was running. Past results SHALL stay.

#### Scenario: Restored from the trash
- **WHEN** a habit with the reminder after a miss is deleted and restored a week later
- **THEN** the reminder is on again on all devices

#### Scenario: Focus habit deleted
- **WHEN** the focus habit is deleted on phone A
- **THEN** the focus ends without a result on both phones, also if the habit is restored

#### Scenario: Focus arrives before its habit
- **WHEN** a focus arrives on a device that doesn't have its habit yet
- **THEN** the focus is not stopped, and shows once the habit has arrived

### Requirement: A wrong clock doesn't block the others
A decision dated more than one day ahead of the receiving device SHALL be ignored there.

#### Scenario: A year ahead
- **WHEN** a phone whose clock is a year ahead shows the weekly goal sheet and syncs
- **THEN** the other phone still shows its sheet when it is due

### Requirement: Decisions outlast Plus
Decisions SHALL be kept and passed on while the user has no Plus or the focus is switched off in a build.

#### Scenario: Plus returns
- **WHEN** Plus ends while a focus is running and returns 3 days later
- **THEN** the focus is still running, on all devices
