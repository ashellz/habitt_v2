## ADDED Requirements

### Requirement: Backup payloads carry a duration schema version

Every backup payload the system writes SHALL include a schema version that
identifies whether embedded duration values are minutes-era or seconds-era. New
exports SHALL always write the seconds-era schema version.

#### Scenario: New export is tagged seconds-era

- **WHEN** the system creates a backup after the seconds migration
- **THEN** the payload records the seconds-era schema version

### Requirement: Restore upconverts minutes-era backups

On restore, the system SHALL branch on the payload's duration schema version. A
payload that is minutes-era (missing the version, or below the seconds-era
version) SHALL have all `duration` and `durationCompleted` values — on habits and
inside embedded `Day` snapshots — multiplied by 60 during import. A seconds-era
payload SHALL be imported without conversion.

#### Scenario: Old backup restored after migration

- **WHEN** the user restores a minutes-era backup whose habit target is `30`
- **THEN** the imported habit target is `1800`

#### Scenario: Seconds-era backup restored as-is

- **WHEN** the user restores a seconds-era backup whose habit target is `1800`
- **THEN** the imported habit target is `1800` with no further multiplication

### Requirement: Outdated peer device is surfaced to the user

The system SHALL detect when a sync applies a delta that arrived encoded in
legacy minutes, treat that as evidence that another connected device is still on
a pre-seconds app version, and SHALL show the user a one-time notice advising
them to update that other device. Detection SHALL be limited to deltas (which by
construction come from another device) and SHALL NOT trigger on full backups
(which may be the device's own pre-update history). The notice SHALL be shown at
most once.

#### Scenario: Applying a legacy delta surfaces the notice once

- **WHEN** the device applies a delta that was encoded in legacy minutes
- **THEN** a one-time notice is shown advising the user to update their other device
- **AND** the notice is not shown again on subsequent legacy deltas

#### Scenario: Legacy full backup does not trigger the notice

- **WHEN** the device restores or merges a legacy-minutes full backup (not a delta)
- **THEN** no outdated-peer notice is shown

