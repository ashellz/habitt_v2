## ADDED Requirements

### Requirement: Celebration dialog on streak increase
The system SHALL show a perfect-days streak celebration dialog that displays the user's current perfect-days streak when, and only when, the streak has increased to a value greater than the most recently celebrated value AND yesterday (`today − 1`) is a perfect day. The dialog SHALL be shown at most once per calendar day.

#### Scenario: Streak increases to a new uncelebrated value
- **WHEN** the trigger is evaluated and the current perfect-days streak is ≥ 1 AND greater than `celebratedPerfectStreak` AND `streakDialogShownDate` is not today AND yesterday is a perfect day
- **THEN** the system records today's date in `streakDialogShownDate`, records the current streak in `celebratedPerfectStreak`, and shows the celebration dialog displaying the current streak

#### Scenario: Streak unchanged since last celebration
- **WHEN** the trigger is evaluated and the current perfect-days streak is less than or equal to `celebratedPerfectStreak`
- **THEN** the dialog is not shown and no dedup state is modified

#### Scenario: Already celebrated today
- **WHEN** the trigger is evaluated, the streak qualifies as a new high, but `streakDialogShownDate` equals today
- **THEN** the dialog is not shown

#### Scenario: Streak of one is celebrated
- **WHEN** the perfect-days streak increases from 0 to 1 and has not been celebrated
- **THEN** the dialog is shown, consistent with the perfect-days widget which renders at streak ≥ 1

### Requirement: User can disable the celebration
The system SHALL provide a "Streak celebration" toggle in Preferences settings that is ON by default. When the toggle is OFF, the celebration dialog SHALL never be shown, regardless of streak value, and the trigger SHALL short-circuit before any dialog is presented.

#### Scenario: Toggle off suppresses the dialog
- **WHEN** the user has turned the "Streak celebration" toggle OFF and the streak increases to a new high
- **THEN** no dialog is shown

#### Scenario: Default on
- **WHEN** the user has never changed the toggle
- **THEN** the toggle reads ON and the dialog behaves per the other requirements

#### Scenario: Disabling does not corrupt dedup state
- **WHEN** the toggle is OFF and the streak increases over several days, then the user turns it back ON
- **THEN** the next qualifying increase shows the dialog once, gated normally by the once-per-day and increase-only rules

### Requirement: Celebrate only when yesterday is perfect (valid anchor)
Because the dialog always anchors on yesterday, the system SHALL show the celebration only when yesterday is a perfect day, regardless of how the streak reached its current value. A streak that rose silently from completing an older day (not yesterday) SHALL NOT produce a celebration on a later app launch/resume if yesterday is not perfect.

#### Scenario: Silent older-day increase then restart, yesterday not perfect
- **WHEN** the streak rose by completing a day older than yesterday (no dialog shown), then the app is restarted, and yesterday is not a perfect day
- **THEN** the dialog is not shown even though the current streak exceeds `celebratedPerfectStreak`

#### Scenario: Yesterday is a tolerated miss
- **WHEN** the trigger is evaluated, the streak is a new high, but yesterday is a tolerated miss (not perfect)
- **THEN** the dialog is not shown

#### Scenario: Yesterday perfect after a silent older-day increase
- **WHEN** yesterday is perfect, the current streak exceeds `celebratedPerfectStreak` (partly due to an earlier silent older-day completion), and it has not been shown today
- **THEN** the dialog is shown once, anchored on yesterday, displaying the current streak

### Requirement: Increase-only dedup, never on decrease
The system SHALL NOT show the dialog when the current streak is lower than or equal to the last celebrated value, so that a streak that drops (missed days, edited/deleted day, or restored backup) never produces a celebration.

#### Scenario: Streak drops below celebrated value
- **WHEN** the streak was previously celebrated at 9 and a later evaluation computes a current streak of 4
- **THEN** the dialog is not shown and `celebratedPerfectStreak` is left unchanged at 9

### Requirement: Evaluation at app launch and resume with fresh value
The system SHALL evaluate the celebration trigger at app launch and at app resume, and SHALL force a recomputation of the perfect-days streak before reading the value so the decision is never made on a stale or queued-but-not-yet-recomputed value.

#### Scenario: App launched on a new day after completing yesterday
- **WHEN** the user completed all required habits yesterday and opens the app today
- **THEN** the streak is recomputed before the trigger is evaluated and, if it is a new high not yet celebrated today, the dialog is shown

#### Scenario: App resumed from background
- **WHEN** the app returns to the foreground via `didChangeAppLifecycleState(resumed)`
- **THEN** the streak is recomputed and the trigger is evaluated, subject to the once-per-day gate

### Requirement: Evaluation after completing yesterday only
The celebration's anchor day is always yesterday (`today − 1`). The system SHALL evaluate the celebration trigger after a habit completion that completes **yesterday**, but SHALL NOT trigger it from completing any older past day. This keeps the "a day just ticked over" animation coherent — only the most recent day can be the freshly-earned streak day.

#### Scenario: Back-filling yesterday triggers the dialog
- **WHEN** yesterday was not perfect originally and the user completes its remaining required habits today, bumping the streak to a new uncelebrated value
- **THEN** the dialog is shown in the same session (anchored on yesterday), subject to the once-per-day and increase-only gates

#### Scenario: Completing an older day does not trigger the dialog
- **WHEN** the user completes a past day older than yesterday (e.g. three days ago), even if the perfect-days streak increases
- **THEN** the dialog is not shown

#### Scenario: Filling several days ending on yesterday
- **WHEN** today is the 27th and the user completes the 23rd, 24th, 25th, then the 26th in one session
- **THEN** the dialog is shown only when the 26th (yesterday) is completed

### Requirement: Local-only dedup state
The system SHALL persist celebration dedup state exclusively in local `SharedPreferences` using `celebratedPerfectStreak` (int) and `streakDialogShownDate` (date), and SHALL NOT write this state to the cloud/backup or modify the habit-strength insight sheets.

#### Scenario: Dedup state is not synced
- **WHEN** the dialog is shown and dedup state is written
- **THEN** only local `SharedPreferences` keys are updated and no backup/delta upload is triggered for this state

### Requirement: Precedence over insight sheet, no overlap
The streak celebration dialog SHALL take precedence over the habit-strength insight sheet. The two SHALL never be presented at the same time, and when both would qualify in the same launch/resume cycle, the streak dialog SHALL be shown first while the insight sheet defers.

#### Scenario: Both qualify on the same resume
- **WHEN** a launch/resume would both increase the streak to a new high and surface an insight
- **THEN** the streak dialog is shown first and the insight evaluation defers while the streak dialog is pending or open

#### Scenario: Insight defers while streak dialog open
- **WHEN** the streak celebration dialog is currently presented
- **THEN** the insight sheet does not open over it; insight dedup/recommendation logic is otherwise unchanged

### Requirement: Day strip centered on the celebrated day
The celebration dialog SHALL display a non-interactive 7-day strip whose hero day is the celebrated day (yesterday), shown in the middle with three days on each side. The hero day SHALL use a solid orange fill (distinct from the streak calendar, where only today is solid-filled); all other perfect days SHALL use the orange ring styling. Connectors SHALL follow the same tolerated-miss runs as the streak calendar (a non-perfect bridged day still connects). The strip SHALL NOT respond to taps.

#### Scenario: Strip centers on yesterday with a solid hero
- **WHEN** the dialog is shown
- **THEN** yesterday is in the middle with a solid orange fill, other perfect days show the orange ring, bridged days connect via run-based connectors, and taps are ignored

### Requirement: Animated reveal of the new streak day
When motion is enabled, the strip SHALL animate the streak ticking up: it starts centered one day further back (so the hero day sits just right of center, unlit), then slides left by one cell so the hero day lands in the middle. During the slide the hero's solid orange fill SHALL grow as a circle from the center outward, the hero's connector(s) SHALL fade in, and the streak count in the pill SHALL increment to its new value. Haptic ticks SHALL accompany the slide with a slow → fast → slow cadence. The hero circle (and strip) SHALL size responsively to screen width, capped so it does not grow excessively on tablets/foldables.

#### Scenario: Tick-up animation on show
- **WHEN** the dialog opens with motion enabled
- **THEN** the strip begins centered one day back with the hero unlit, slides one cell left, and concurrently grows the hero's solid fill, fades in its connectors, increments the pill count, and emits haptic ticks that accelerate then decelerate

#### Scenario: Reduce motion disables the animation
- **WHEN** the platform "reduce motion" / disable-animations setting is on
- **THEN** the strip is shown directly in its final state (hero centered, solid-filled, connectors present, final count) without the slide or the haptic ramp

#### Scenario: Initial center day is not the hero
- **WHEN** the animation begins (centered one day back)
- **THEN** the initial middle day (the day before the hero) renders with normal perfect-day ring styling and no solid fill; only the hero day gains the solid fill as it lands in the middle

### Requirement: Dedup state written before showing
The system SHALL write `streakDialogShownDate` (and `celebratedPerfectStreak`) before presenting the dialog, so that backgrounding the app while the dialog is open cannot cause a duplicate celebration for the same day.

#### Scenario: App backgrounded while dialog open
- **WHEN** the dialog is presented and the user backgrounds the app before dismissing it
- **THEN** because the dedup state was already written, a subsequent resume on the same day does not show the dialog again
