## ADDED Requirements

### Requirement: A stored day's habit list is authoritative

The habits recorded on a stored `Day` SHALL determine which habits counted on that day. The system SHALL NOT re-derive that membership from a habit's current paused or deleted state when reading a day that has already been written.

Whether a habit applied on a past day is a fact about that day, established when the day was recorded. A setting the user changes afterwards SHALL NOT alter it.

#### Scenario: Habit present in a stored day

- **WHEN** a stored day records a habit, and that habit is paused or deleted afterwards
- **THEN** the habit still counts as having applied on that day
- **AND** the day's classification is unchanged by the pause or deletion

#### Scenario: Habit absent from a stored day

- **WHEN** a stored day does not record a habit, because the habit was paused, deleted, or unscheduled when the day was written
- **THEN** that habit contributes nothing to the day, regardless of its current state

#### Scenario: Deciding what to record is unaffected

- **WHEN** a new day is written for today
- **THEN** the habits recorded are those active and scheduled at that moment, so paused and deleted habits are correctly excluded from it

### Requirement: Changing a habit's state cannot revive a broken streak

Pausing, deleting, or otherwise deactivating a habit SHALL NOT remove misses already recorded against it, and SHALL NOT alter any streak derived from days recorded before the change.

#### Scenario: Pausing after an absence

- **WHEN** a user returns from an absence that broke their streaks, then pauses five habits through the focus-selection sheet
- **THEN** the paused habits' streaks remain broken
- **AND** the perfect-days streak remains broken

#### Scenario: Deleting after an absence

- **WHEN** a user returns from an absence that broke their streaks, then deletes a habit that was missed during it
- **THEN** the perfect-days streak remains broken

#### Scenario: Absence days keep their required habits

- **WHEN** habits are paused or deleted after an absence whose days have already been materialized
- **THEN** those days still count them as required
- **AND** the days remain classified as misses rather than becoming days with nothing required

### Requirement: Deactivated habits stop accruing misses

A habit SHALL NOT accrue misses for days on which it was paused or deleted, so that deactivating a habit deliberately does not itself break its streak. This follows from those days being recorded without it.

#### Scenario: Streak is held during a pause

- **WHEN** a habit with an active streak is paused for three weeks and then unpaused
- **THEN** the paused days contributed no misses
- **AND** the habit's streak is what it was when the pause began

#### Scenario: Absence taken while already paused

- **WHEN** a habit is paused and the user is then away long enough for those days to be materialized
- **THEN** the materialized days do not record that habit
- **AND** it accrues no misses for them

#### Scenario: Repeated pause and unpause

- **WHEN** a habit is paused, unpaused a month later, then paused again a month after that
- **THEN** each day counts the habit exactly as its own record shows, with no dependence on when any pause was applied

### Requirement: Restoring a deleted habit preserves its history

Deletion is reversible through the deleted-habits page. Restoring a habit SHALL return it to the state its recorded history describes, neither inventing misses for the deleted period nor discarding the record that preceded it.

#### Scenario: Restore after deletion

- **WHEN** a habit is deleted, left deleted for two weeks, then restored
- **THEN** the deleted days contributed no misses
- **AND** the days recorded before the deletion still count exactly as they did

### Requirement: Stored history is never rewritten to match live habit state

No process SHALL remove a habit from a stored `Day` because the live habit has since been paused or deleted. A process that cleans stored days SHALL judge each entry by that snapshot's own recorded schedule and progress.

#### Scenario: Snapshot cleanup ignores live deactivation

- **WHEN** a routine cleans stored day snapshots and a habit recorded on one of them has since been paused or deleted
- **THEN** that habit is left on the day, because its presence is judged by the snapshot's own data

#### Scenario: Entries the snapshot itself shows were unscheduled

- **WHEN** a stored day records a habit that its own snapshot shows was neither scheduled for that date nor carrying progress
- **THEN** that entry may be removed, because the snapshot itself is what identifies it as stray

### Requirement: Restore and import do not fill holes in incoming history

Missing-day materialization SHALL NOT reach back into history that has just arrived from a backup or another app. When restoring or importing, only dates after the newest record already present SHALL be materialized.

A hole inside incoming history is a day this device was never present for — frequently a day the user was active on another device. Filling it would record a failure that never happened.

#### Scenario: Hole inside a restored backup

- **WHEN** a backup is restored whose history has no record for some days in the middle
- **THEN** those days are left with no record
- **AND** no streak is affected by them

#### Scenario: Days after the backup ends

- **WHEN** a backup is restored whose newest record is some days old
- **THEN** the days after that newest record are materialized as normal, because they belong to this device's own timeline

#### Scenario: Import from another app

- **WHEN** history is imported from another app and contains gaps
- **THEN** those gaps are left alone

#### Scenario: An ordinary launch is unaffected

- **WHEN** the app launches normally, outside restore or import
- **THEN** every missing day is materialized as before, because those are the user's own missed days
