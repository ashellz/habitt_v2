## ADDED Requirements

### Requirement: App ships a fixed set of selectable stock notification sounds

The app SHALL bundle a fixed catalog of stock notification sounds. Each sound SHALL have a stable internal key (used for the Android channel and asset path) that never changes once shipped, and a separate user-facing display name (localized) that MAY change without affecting the key. User-imported sounds are out of scope for this capability.

#### Scenario: Catalog is available at runtime
- **WHEN** the app starts
- **THEN** the full stock sound catalog (key + display name + asset reference) is available for selection in the UI

#### Scenario: Display name decoupled from key
- **WHEN** a sound's display name is changed in localization
- **THEN** the sound's stable key, channel, and stored references are unaffected

### Requirement: Each stock sound is delivered through its own notification channel

Because Android binds notification sound to the channel, the app SHALL register one notification channel per stock sound at initialization, each pointing to that sound's bundled resource. A notification SHALL produce a given sound by being posted to that sound's channel.

#### Scenario: Channels registered at init
- **WHEN** the app initializes notifications
- **THEN** one channel per catalog sound exists, each configured with that sound's resource

#### Scenario: Notification uses the selected sound's channel
- **WHEN** a habit reminder is scheduled with an effective sound key K
- **THEN** the notification is posted to the channel for K and plays sound K

### Requirement: Global default notification sound

The app SHALL provide a single app-wide default notification sound setting. This default SHALL apply to every notification that does not specify its own sound. The default SHALL be persisted across app restarts.

#### Scenario: Default applies app-wide
- **WHEN** the global sound is set to K and a notification has no per-habit override
- **THEN** that notification plays sound K

#### Scenario: Default persists
- **WHEN** the user sets the global sound and restarts the app
- **THEN** the previously selected global sound is still in effect

### Requirement: Per-habit sound override

A habit SHALL be able to specify its own notification sound that overrides the global default for that habit's reminders. An unset (null) override SHALL mean the habit inherits the global default.

#### Scenario: Override takes precedence
- **WHEN** a habit's sound override is set to K and the global default is J (K ≠ J)
- **THEN** that habit's reminders play sound K while other habits play J

#### Scenario: Null override inherits global
- **WHEN** a habit has no sound override and the global default is J
- **THEN** that habit's reminders play sound J

#### Scenario: Changing global affects only inheriting habits
- **WHEN** the global default changes from J to M
- **THEN** habits with no override switch to M and habits with an explicit override keep their own sound

### Requirement: Effective-sound resolution

The effective sound for a notification SHALL be resolved as: the habit's override if set, otherwise the global default. Newly scheduled and rescheduled notifications SHALL use the effective sound at scheduling time.

#### Scenario: Resolution order
- **WHEN** resolving the sound for a habit reminder
- **THEN** the habit override is used when present, and the global default is used when the override is null

#### Scenario: Sound change reschedules affected reminders
- **WHEN** the global default or a habit's override changes
- **THEN** that habit's (or all inheriting habits') future reminders are rescheduled onto the channel for the new effective sound

### Requirement: In-app sound preview

The sound selection UI SHALL let the user preview a stock sound by playing it in-app before choosing, independent of the notification channels.

#### Scenario: Preview plays selected sound
- **WHEN** the user focuses or taps a sound option in the picker
- **THEN** that sound plays through the in-app audio player without scheduling a notification

#### Scenario: Only one preview at a time
- **WHEN** a preview is playing and the user previews another sound
- **THEN** the first preview stops and the newly selected one plays

### Requirement: Global and per-habit selection UI

The app SHALL provide a global sound picker in the notification settings page and a per-habit sound picker in habit details. The per-habit picker SHALL offer an explicit "Use global default" choice representing the null override.

#### Scenario: Global picker reflects and updates the default
- **WHEN** the user opens the global sound picker
- **THEN** the current global default is indicated, and selecting another sound updates the global default

#### Scenario: Per-habit picker offers inherit option
- **WHEN** the user opens a habit's sound picker
- **THEN** a "Use global default" option is shown alongside the stock sounds, and choosing it clears the habit's override
