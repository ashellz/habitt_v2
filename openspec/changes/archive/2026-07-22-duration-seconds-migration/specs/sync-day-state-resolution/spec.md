## ADDED Requirements

### Requirement: Legacy-minutes payloads are normalized before merge

The system SHALL upconvert every incoming `duration` and `durationCompleted`
value — on habits and inside embedded `Day` snapshots — from minutes to seconds
(×60) before the values touch local state, whenever an incoming backup/delta
payload declares a duration schema version below the seconds-era version
(including pre-seconds payloads that declare no version). A seconds-era payload
SHALL be merged without conversion. A legacy value SHALL NEVER be stored at
1/60th of its intended magnitude, and the day-state completion tuple SHALL
continue to resolve as a single unit.

#### Scenario: Legacy peer duration is upconverted, not adopted at 1/60th

- **WHEN** a seconds-era device merges a `Day` snapshot from a legacy-minutes peer whose `durationCompleted` is `30`
- **THEN** the incoming value is upconverted to `1800` seconds before merging
- **AND** the merged `durationCompleted` is never `30` seconds

#### Scenario: Same-version peers merge normally

- **WHEN** two seconds-era devices merge the same habit's `Day` snapshot
- **THEN** no upconversion is applied
- **AND** the duration day-state resolves by timestamp exactly as the existing day-state tuple rules require

#### Scenario: Normalization preserves the day-state tuple

- **WHEN** a legacy-minutes payload is upconverted and merged
- **THEN** `completed`, `skipped`, `amountCompleted`, and `durationCompleted` still resolve together from one winning side
- **AND** the result is never a contradictory `completed = true` with a stale duration value
