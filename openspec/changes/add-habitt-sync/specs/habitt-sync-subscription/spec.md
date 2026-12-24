## ADDED Requirements

### Requirement: Free period for versions without Plus
The server SHALL accept Habitt Sync writes without a subscription while `config/sync.freeUntil` is unset or in the future, so people who synced before Habitt Plus came are told before it ends. The date SHALL be changeable without an app update. A version from before Habitt Plus SHALL show "Habitt Sync is now part of Habitt Plus. Update Habitt to continue using it." when a write is rejected because `freeUntil` has passed.

#### Scenario: Old version after the date
- **WHEN** a version without the paywall syncs after `freeUntil`
- **THEN** the write is rejected and it asks the user to update

### Requirement: Subscription entitlement
Versions with the paywall SHALL require an active `plus` entitlement (Habitt Plus subscription or lifetime purchase) to start with Habitt Sync, using the Firebase uid as the RevenueCat app user ID. Who has it set up already SHALL keep syncing without Plus until `config/sync.freeUntil`. Not being able to read the subscription SHALL NOT pause sync. A RevenueCat webhook SHALL write the entitlement state to the server so security rules can check it. Without Plus a set-up account SHALL stay reachable to turn sync off or delete the account.

#### Scenario: Subscribed user
- **WHEN** a user with an active entitlement uses Habitt Sync
- **THEN** sync works normally on all their devices, whichever store they bought on

#### Scenario: Starting without Plus
- **WHEN** a user without Plus taps Habitt Sync, or switches to it from Google Drive or iCloud
- **THEN** the paywall opens first, and skipping it changes nothing

#### Scenario: Subscriber is offline
- **WHEN** the app can't reach the store
- **THEN** sync is not paused

#### Scenario: Server hasn't heard of a purchase yet
- **WHEN** a write is rejected right after buying
- **THEN** the app has the server read the subscription and retries without an error message

### Requirement: Habitt Plus paywall
The paywall SHALL offer Habitt Plus as a yearly plan with a 1-week store free trial, a monthly plan and a lifetime purchase, shown side by side with the trial stated on the plan that has it. It SHALL be skippable and SHALL NOT require a Habitt account. It SHALL appear once at the end of onboarding and afterwards only when the user taps a Plus feature or when Habitt Sync access ends. A user who skips SHALL keep using the free app; there SHALL be no trial outside the stores.

#### Scenario: User skips the paywall
- **WHEN** a new user skips the paywall at the end of onboarding
- **THEN** they keep all free features, and the paywall shows again only when they tap a Plus feature

#### Scenario: User picks the yearly plan
- **WHEN** a user who has not had a Habitt Plus trial picks the yearly plan
- **THEN** the store starts a 1-week free trial and Plus features, Habitt Sync included, unlock right away

### Requirement: Notice before free sync ends
While someone syncs without Plus and `freeUntil` is in the future, the app SHALL tell them the date once, again when it moves, with a way to the paywall, and keep showing it on the Habitt Sync card.

#### Scenario: Sync user updates before the date
- **WHEN** a Habitt Sync user without Plus opens a version with the paywall before `freeUntil`
- **THEN** sync goes on and they are told until when it is free

### Requirement: Access-ended notice
When a Habitt Sync user has no Plus and `freeUntil` has passed, sync SHALL pause and the app SHALL say so once, with a way to the paywall, and keep showing it on the Habitt Sync card. It SHALL say that local data stays on the device and, once server data is deleted on a schedule, the date of that.

#### Scenario: Free period ends
- **WHEN** a Habitt Sync user without Plus opens the app after `freeUntil`
- **THEN** sync is paused, they are told once why, and buying Plus resumes it with the changes made meanwhile

### Requirement: Plus themes and sounds
Picking a theme other than Habitt green, or a numbered notification sound, SHALL need Plus. A theme or sound already in use SHALL keep working without it.

#### Scenario: Theme picked before Plus
- **WHEN** a user without Plus already uses the Ocean theme
- **THEN** it stays, the other themes but Habitt green are locked

### Requirement: Grace period and server data deletion
When access ends (sync without Plus, or subscription expired or refunded), sync SHALL stop (server rejects new writes) and the server data SHALL be kept for a grace period, then deleted by a scheduled Cloud Function: 30 days for a user who never paid, 90 days for a user who ever paid. Cancelling a subscription SHALL NOT end access before the paid period ends; lifetime SHALL NOT expire. Subscribing within the grace period SHALL resume sync with no data loss. Local Hive data SHALL never be deleted by this process, and the user SHALL be able to switch to Drive, iCloud or a local backup at any time.

#### Scenario: User never paid and does not subscribe
- **WHEN** 30 days pass after access ended without a subscription
- **THEN** all of that user's Firestore and Storage data is deleted, the Auth account is kept, and the app shows Habitt Sync as off with local data intact

#### Scenario: Former subscriber does not resubscribe
- **WHEN** 90 days pass after a subscription expired without a new one
- **THEN** the same deletion happens

### Requirement: Notice emails
A scheduled function SHALL email each affected user, once per notice, only if they have data on the server, have not subscribed, turned sync off or deleted their account, and have an email address. For the end of the free period: about 14 days before `freeUntil`, at day 0 and at day 23. For a lapsed subscription: at day 0, day 60 and day 83. Emails SHALL state the deletion date and how to keep the data. Cancelling SHALL NOT send an email. Data SHALL NOT be deleted within 7 days after the last of these emails. A subscriber with a Habitt account SHALL also get one email 2 to 3 days before a trial or period renews, unless they cancelled.

#### Scenario: Never-paid user on an old app version
- **WHEN** `freeUntil` passes and the user does not open the app
- **THEN** they get the day 0 and day 23 emails and their data is deleted on day 30

#### Scenario: User subscribes after the first notice
- **WHEN** a user subscribes between notices
- **THEN** no further notice is sent and sync resumes
