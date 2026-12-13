## ADDED Requirements

### Requirement: Dated day snapshots are authoritative for completion state

Completion / day-state for a calendar day (`completed`, `skipped`,
`amountCompleted`, `durationCompleted`) SHALL be attributed to a specific
calendar day exclusively through the dated `Day` snapshot for that day. The
sync merge SHALL merge each incoming `Day` snapshot into the local snapshot
keyed by its calendar date and SHALL NOT use the dateless master habit record
to determine any day's completion state.

#### Scenario: Completion made on a prior day is filed under that day

- **WHEN** Device A completes a habit on day N and Device B downloads A's data on day N+1
- **THEN** the completion is merged into Device B's day-N snapshot
- **AND** Device B's day-N snapshot shows the habit completed

#### Scenario: Prior-day completion does not touch today

- **WHEN** Device B merges Device A's day-N completion while Device B's current day is N+1
- **THEN** Device B's day-N+1 (today) live state is left reset/unchanged by that incoming completion

### Requirement: Master habit record is definition-only on receive

When merging an incoming habit into the local live ("master") habit record, the
system SHALL resolve definition fields only (including but not limited to name,
description, icon, category, order, schedule, color, paused, deleted,
notifications). The system SHALL NOT copy the incoming day-state fields
(`completed`, `skipped`, `amountCompleted`, `durationCompleted`) onto the live
habit record.

#### Scenario: Definition edit syncs, completion flag ignored

- **WHEN** an incoming master habit record carries a changed name and a dateless `completed = true`
- **THEN** the local habit adopts the new name
- **AND** the local habit's `completed` / `amountCompleted` / `durationCompleted` / `skipped` are left unchanged by the master-record merge

#### Scenario: Dateless flag is still uploaded but never acted on

- **WHEN** an updated client uploads its habit blob
- **THEN** the blob still contains the day-state fields for backward compatibility
- **AND** a receiving updated client does not apply those day-state fields from the master record

### Requirement: Live "today" state is derived from today's snapshot

After a sync merge, and after a full restore / new-device import, the system
SHALL rebuild each live habit's today state by copying `completed`, `skipped`,
`amountCompleted`, and `durationCompleted` from the matching habit in today's
dated `Day` snapshot, then refresh the visible today list.

#### Scenario: Today reflects merged dated snapshot after sync

- **WHEN** a merge updates today's dated snapshot for a habit
- **THEN** the live habit's today state matches today's snapshot for that habit
- **AND** the home screen shows the merged today state

#### Scenario: Fresh restore reads today from the dated snapshot

- **WHEN** a new device restores from a full backup whose master habit carries a stale dateless completion flag
- **THEN** the restored live today state is taken from today's dated snapshot, not from the master habit flag

### Requirement: Completion fields resolve as a single unit within a day

When merging two versions of the same habit within a single `Day` snapshot, the
system SHALL choose one winning side for the completion tuple and take
`completed`, `amountCompleted`, `durationCompleted`, and `skipped` all from that
same winning side. It SHALL NOT resolve these fields independently against each
other.

#### Scenario: No contradictory completed-with-zero-amount result

- **WHEN** two snapshots of the same habit are merged and one side wins the completion tuple
- **THEN** the merged habit's `completed`, `amountCompleted`, `durationCompleted`, and `skipped` all come from that winning side
- **AND** the result is never `completed = true` with `amountCompleted = 0` for an amount-tracked habit

### Requirement: Prior day heals after the day-rollover snapshot

When the day-rollover freezes the previous day's snapshot from local (possibly
incomplete) state before the sync downloads another device's completions for
that day, the subsequent merge SHALL still apply the incoming completions to
that previous day's snapshot.

#### Scenario: Auto-created prior-day snapshot is overwritten by incoming completion

- **WHEN** Device B's day-rollover writes an auto-created day-N snapshot, then the sync merges Device A's day-N completion
- **THEN** Device B's day-N snapshot is updated to show the habit completed
