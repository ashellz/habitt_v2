## ADDED Requirements

### Requirement: Overlay appears only when there is incoming sync work
The system SHALL show the sync progress overlay only when a sync cycle has real incoming work: a full backup to download OR pending deltas from other devices. Silent upload-only syncs (no incoming work) SHALL NOT trigger the overlay unless the user preference `showUploadActivity` is enabled.

#### Scenario: Overlay shown when deltas are pending
- **WHEN** `performSync` is called and preflight finds N > 0 pending deltas from other devices
- **THEN** the sync progress overlay slides in from the top of the screen

#### Scenario: Overlay shown when a full backup is available
- **WHEN** `performSync` is called and preflight finds a full backup newer than the last applied backup
- **THEN** the sync progress overlay slides in from the top of the screen

#### Scenario: Overlay suppressed for upload-only sync with preference off
- **WHEN** `performSync` is called in `SyncMode.uploadOnly` and `showUploadActivity` is false
- **THEN** no overlay is shown

#### Scenario: Overlay shown for upload-only sync with preference on
- **WHEN** `performSync` is called in `SyncMode.uploadOnly` and `showUploadActivity` is true
- **THEN** the sync progress overlay slides in showing the upload state

---

### Requirement: Progress bar uses weighted phase allocation
The progress bar SHALL fill continuously from left to right through all phases of the sync cycle using weight-based allocation: overhead = 1 unit, full backup = 10 units, each pending delta = 1 unit, upload = 2 units. The proportion of the bar assigned to each phase SHALL equal `phaseWeight / totalWeight`.

#### Scenario: Bar proportions for backup + deltas + upload
- **WHEN** preflight finds 1 backup and 3 pending deltas and upload is needed
- **THEN** totalWeight = 16, backup occupies 62.5% of the bar, each delta 6.25%, upload 12.5%

#### Scenario: Bar proportions for deltas only + upload
- **WHEN** preflight finds 0 backups and 3 pending deltas and upload is needed
- **THEN** totalWeight = 6, each delta occupies ~16.7% of the bar, upload ~33.3%

#### Scenario: Bar proportions for upload only
- **WHEN** preflight finds no incoming work and upload is needed
- **THEN** totalWeight = 3, upload occupies 66.7% of the bar after overhead

---

### Requirement: Body text counts down pending deltas
During the delta application phase, the overlay body text SHALL display the remaining delta count in the format "N updates remaining..." and SHALL decrement by 1 after each delta is applied.

#### Scenario: Countdown updates after each delta
- **WHEN** 3 deltas are pending and the first is applied
- **THEN** body text changes from "3 updates remaining..." to "2 updates remaining..."

#### Scenario: Last delta body text
- **WHEN** 1 delta remains to be applied
- **THEN** body text shows "1 update remaining..."

---

### Requirement: Title reflects current sync phase
The overlay title SHALL show "Syncing" during download phases (overhead, backup download, delta application) and SHALL switch to "Uploading" when the upload phase begins.

#### Scenario: Title during delta download
- **WHEN** the overlay is in the delta application phase
- **THEN** title shows the localized equivalent of "Syncing"

#### Scenario: Title during upload
- **WHEN** the overlay transitions to the upload phase
- **THEN** title shows the localized equivalent of "Uploading"

---

### Requirement: Upload phase uses indeterminate progress animation
During the upload phase, the progress bar segment SHALL use a pulsing/indeterminate animation rather than a determinate fill, because byte-level upload progress is not available from the cloud storage adapter.

#### Scenario: Upload bar animates indeterminately
- **WHEN** the overlay is in the upload phase
- **THEN** the upload bar segment pulses with an animated shimmer rather than filling to a fixed value

---

### Requirement: Overlay transitions to success state on completion
When sync completes successfully, the overlay SHALL transition in place to a success state showing a checkmark and "Up to date" text, remain visible for approximately 1.2 seconds, then slide out and dismiss itself.

#### Scenario: Success state shown after sync
- **WHEN** `syncState` transitions to `SyncState.success`
- **THEN** overlay content updates to success state, waits ~1.2s, then animates out

#### Scenario: Overlay dismissed on error
- **WHEN** `syncState` transitions to `SyncState.error`
- **THEN** overlay slides out without showing a success state (error handling is separate)

---

### Requirement: Overlay is non-blocking and non-dismissable by user
The overlay SHALL NOT prevent user interaction with the app while visible. The overlay SHALL NOT show a close/dismiss button — it manages its own lifecycle based on sync state.

#### Scenario: User can interact while overlay is visible
- **WHEN** the sync overlay is visible
- **THEN** taps on habit items, navigation, and other UI elements function normally

---

### Requirement: Upload activity preference toggle
The system SHALL provide a boolean preference `showUploadActivity` (default: true) that controls whether upload-only sync cycles show the overlay. The preference SHALL be accessible from the app's Preferences section.

#### Scenario: Toggle persists across app restarts
- **WHEN** user disables "Show upload activity" and restarts the app
- **THEN** upload-only syncs do not show the overlay

#### Scenario: Default value is on
- **WHEN** the app is freshly installed or the preference has never been set
- **THEN** `showUploadActivity` is true
