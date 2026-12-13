## MODIFIED Requirements

### Requirement: Clock changes do not distort elapsed time

The system SHALL add no elapsed time for a gap where the device clock has moved
backward relative to the stored resume timestamp. The system SHALL cap the
computed elapsed gap so that total live progress — pre-existing duration already
completed for the day plus all time banked across pause/resume plus the current
running gap — never exceeds the sanity ceiling (24 hours), rather than banking
an absurd amount or letting the visible clock climb past the ceiling.

#### Scenario: Clock moved backward adds nothing

- **WHEN** the device clock is set earlier than the stored resume timestamp and the app resumes
- **THEN** no elapsed time is added for that interval

#### Scenario: Absurd forward gap is capped

- **WHEN** the computed elapsed gap on resume exceeds the remaining headroom below the sanity ceiling
- **THEN** the banked elapsed time is clamped to the remaining headroom rather than the full gap

#### Scenario: Total live progress never exceeds the ceiling

- **WHEN** a timer is left running so that pre-existing completed duration plus banked plus running time would reach the sanity ceiling
- **THEN** the live progress clock stops at the ceiling and does not climb past it by the pre-existing baseline amount
- **AND** the value committed to the habit's `durationCompleted` also does not exceed the ceiling

#### Scenario: Repeated pause/resume cannot re-add a full window

- **WHEN** a session is paused and resumed multiple times after already banking time
- **THEN** each running window can only add up to the remaining headroom below the ceiling, not a fresh full ceiling's worth
