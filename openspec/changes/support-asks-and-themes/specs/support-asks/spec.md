## ADDED Requirements

### Requirement: Ask budget
The system SHALL allow at most one unprompted support or review ask per calendar day. Interruptive asks (the in-app review prompt and the milestone support card) SHALL claim the day's budget; a second interruptive ask the same day SHALL NOT be shown. The main-page banner SHALL NOT claim the budget and SHALL be hidden on any day an interruptive ask has claimed it. Surfaces the user opens themselves (the one-time support sheet, the permanent support rows, the support page) SHALL be exempt. Budget state SHALL be stored locally only.

#### Scenario: Second interruptive ask the same day is blocked
- **WHEN** the milestone support card claimed today's budget
- **THEN** the review prompt is not requested today

#### Scenario: Banner yields to an interruptive ask
- **WHEN** the main-page banner is visible and the review prompt then claims today's budget
- **THEN** the banner is hidden for the rest of that day

#### Scenario: Same ask re-evaluated the same day
- **WHEN** the same ask kind claims the budget again on the same day
- **THEN** the claim succeeds without changing state

#### Scenario: User-opened surface is exempt
- **WHEN** an ask claimed today's budget and the user opens the support page or the one-time sheet is due
- **THEN** the surface is still shown

### Requirement: Review prompt at a milestone
The in-app review prompt SHALL be requested only after the user's perfect-days streak first reaches 7, SHALL keep the existing 90-day guard, SHALL NOT be requested when the native review is unavailable, and SHALL NOT be requested on the same day as another ask. It SHALL NOT fire on an ordinary habit completion. It SHALL be requested after the celebration dialog is dismissed, never on top of it, and SHALL still be eligible when the streak-celebration preference is OFF.

#### Scenario: First 7-day streak
- **WHEN** the perfect-days streak first reaches 7, the 90-day guard allows it, the native review is available and the budget is free
- **THEN** the review is requested after the celebration is dismissed and the budget is claimed

#### Scenario: Ordinary completion
- **WHEN** the user completes a habit
- **THEN** no review is requested

#### Scenario: Review unavailable
- **WHEN** the native review reports it is unavailable
- **THEN** the budget is not claimed

#### Scenario: Budget taken at the milestone
- **WHEN** the milestone is reached on a day another ask claimed the budget
- **THEN** the review is not requested that day and stays eligible for a later free day

### Requirement: Main-page support banner
The system SHALL show a slim, dismissible support banner at the end of the habit list on the main page (list view) with the actions "See ways to support" and "I already donated", only when at least 7 days have passed since first use, at least 10 completions have been recorded, asks are not hidden, the dismiss schedule allows it, and today's budget is not claimed. Dismissing it SHALL hide it for 30 days, then 45, then 90 days, staying at 90. "See ways to support" SHALL open the support page.

#### Scenario: New user
- **WHEN** a user has used the app for fewer than 7 days or has fewer than 10 completions
- **THEN** the banner is not shown

#### Scenario: Dismiss schedule
- **WHEN** the user dismisses the banner for the first, second and third time
- **THEN** it returns after 30, 45 and 90 days respectively, and every later dismissal returns after 90 days

#### Scenario: Opens support page
- **WHEN** the user taps "See ways to support"
- **THEN** the support page opens and supporter status is refreshed when the user returns

### Requirement: I already donated
The system SHALL provide an "I already donated" action on the banner, the milestone card and the one-time sheet. Choosing it SHALL set one shared local flag that hides the main-page banner, the milestone card, the one-time sheet and the permanent support rows forever. The flag SHALL be honour-based and SHALL NOT unlock anything.

#### Scenario: Donated hides everything
- **WHEN** the user taps "I already donated" on any of the three surfaces
- **THEN** none of the banner, milestone card, one-time sheet or permanent rows is shown again

### Requirement: Subscribers see no asks
The system SHALL NOT show the banner, the milestone card, the one-time sheet or the permanent rows to a user with an active subscription. The Profile support card SHALL show a thank-you state for subscribers. Subscribers MAY still receive the review prompt.

#### Scenario: Subscriber
- **WHEN** the user has an active subscription
- **THEN** no support ask is shown and Profile shows the thank-you state

### Requirement: Milestone support card
When the perfect-streak celebration is shown for a 7-day or 30-day milestone and `milestoneBanner` claims the budget, the dialog SHALL include a support card styled differently from the main-page banner. The card SHALL NOT add an animation, extra content or an additional popup. The highest milestone crossed SHALL win when several are crossed at once. No card SHALL be shown when asks are hidden, when the budget is claimed, or when the celebration does not show.

#### Scenario: Milestone reached
- **WHEN** the celebration shows with the streak crossing 7 or 30 and the card claims the budget
- **THEN** the dialog shows the support card below the day strip

#### Scenario: Backfill jumps over a milestone
- **WHEN** the streak goes from 5 to 9 through a back-filled day
- **THEN** the 7-day milestone counts as crossed

#### Scenario: Celebration off
- **WHEN** the streak-celebration preference is OFF
- **THEN** no dialog and no card are shown

### Requirement: Support sheet, at most every 30 days
The system SHALL show a support sheet when the user picks a new theme or opens cloud backup setup, saying the feature is free for everyone and supporters keep Habitt going. Its actions SHALL be stacked vertically: "See ways to support", then "Not now", then an "I already donated" link below both. It SHALL be shown at most once every 30 calendar days, counted from the last time it was shown; between showings only the small permanent "Support Habitt" row on the theme picker and the backup sheet SHALL remain. The wording SHALL NOT call free features "premium" and SHALL NOT claim running costs. The sheet SHALL be exempt from the ask budget and SHALL NOT show to donors or subscribers.

#### Scenario: First theme pick
- **WHEN** the user selects a theme different from the current one, the sheet has never been shown and asks are not hidden
- **THEN** the theme is applied and the sheet is shown

#### Scenario: Backup setup
- **WHEN** the user opens cloud backup setup while signed out and the sheet is due
- **THEN** the sheet is shown

#### Scenario: Not again within 30 days
- **WHEN** the sheet was shown 29 days ago, however it was dismissed, and the user picks a theme
- **THEN** the sheet is not shown

#### Scenario: Again after 30 days
- **WHEN** the sheet was last shown 30 or more days ago and the user picks a theme or opens backup setup
- **THEN** the sheet is shown again and the 30 days restart

#### Scenario: Donors and subscribers
- **WHEN** the user has donated or subscribed
- **THEN** the sheet is never shown

### Requirement: Thank-you on "I already donated"
Choosing "I already donated" on any surface SHALL show a thank-you toast with confetti from the top and SHALL play the completion sound used for a fully completed day, unless the user turned completion sounds off.

#### Scenario: Sound on
- **WHEN** the user taps "I already donated" and completion sounds are on
- **THEN** the toast, the confetti and the sound all play

#### Scenario: Sound off
- **WHEN** completion sounds are off
- **THEN** the toast and confetti show and no sound plays
