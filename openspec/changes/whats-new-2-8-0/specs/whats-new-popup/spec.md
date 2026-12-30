## ADDED Requirements

### Requirement: Shown once to existing users
The app SHALL show the popup once to users who finished onboarding before 2.8.0, and SHALL never show it to someone who finishes onboarding on a version that contains it.

#### Scenario: Updating
- **WHEN** a user of 2.7.1 updates and opens the app
- **THEN** the popup shows, and not again after it was closed in any way

#### Scenario: New user
- **WHEN** someone finishes onboarding on 2.8.0
- **THEN** the popup never shows

### Requirement: Two screens that fit the user
The popup SHALL have two screens: optional days, then Habitt Plus in the variant for the user's Plus and sync status.

#### Scenario: Without Plus
- **WHEN** a user without Plus who doesn't sync opens screen 2
- **THEN** it introduces Habitt Plus and says that everything else stays free

#### Scenario: Syncing without Plus
- **WHEN** a user without Plus syncs and the end of the free period is known
- **THEN** screen 2 also gives that date, and says "for now" when it isn't known

#### Scenario: With Plus
- **WHEN** a user has Plus, also through an older purchase
- **THEN** screen 2 thanks them and offers nothing to buy

### Requirement: Leads to Insights
The main button of screen 2 SHALL close the popup and open Insights. The popup SHALL NOT open the paywall or show a price.

#### Scenario: See Insights
- **WHEN** the user taps the main button on screen 2
- **THEN** Insights opens, locked without Plus

### Requirement: Waits for its moment
The popup SHALL wait for a later launch or resume while the Plus status is unknown, anything else is open, a streak celebration runs or a Habitt Sync notice is pending. Without Plus it SHALL claim the daily ask.

#### Scenario: Status unknown
- **WHEN** the store account can't be read
- **THEN** nothing shows and the popup stays due

#### Scenario: Review asked today
- **WHEN** a user without Plus was asked for a review today
- **THEN** the popup waits until another day
