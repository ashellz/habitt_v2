## ADDED Requirements

### Requirement: Free launch period
Habitt Sync SHALL be usable without a subscription until a server-configured date (`freeUntil`, set at launch to 3–6 months out). The date SHALL be changeable without an app update and SHALL only be moved later. The launch build SHALL show "Habitt Sync is now part of Habitt Plus. Update Habitt to continue using it." when a write is rejected because `freeUntil` has passed.

#### Scenario: During launch period
- **WHEN** a user without a subscription turns on Habitt Sync before `freeUntil`
- **THEN** sync works fully and the app does not show an end date

### Requirement: Subscription entitlement
After `freeUntil`, Habitt Sync SHALL require an active `plus` entitlement (Habitt Plus subscription or lifetime purchase) from RevenueCat, using the Firebase uid as the RevenueCat app user ID. A RevenueCat webhook SHALL write the entitlement state to the server so security rules can check it. The subscription MAY include other features.

#### Scenario: Subscribed user
- **WHEN** a user with an active entitlement uses Habitt Sync after `freeUntil`
- **THEN** sync works normally on all their devices, whichever store they bought on

### Requirement: Habitt Plus paywall
The paywall SHALL offer Habitt Plus as a monthly plan with a 1-week store free trial, a yearly plan with a 1-month store free trial, and a lifetime purchase, shown side by side with the trial stated on each plan. It SHALL be skippable and SHALL NOT require a Habitt account. It SHALL appear once at the end of onboarding and afterwards only when the user taps a Plus feature or when Habitt Sync access ends. A user who skips SHALL keep using the free app; there SHALL be no trial outside the stores.

#### Scenario: User skips the paywall
- **WHEN** a new user skips the paywall at the end of onboarding
- **THEN** they keep all free features, and the paywall shows again only when they tap a Plus feature

#### Scenario: User picks the yearly plan
- **WHEN** a user who has not had a Habitt Plus trial picks the yearly plan
- **THEN** the store starts a 1-month free trial and Plus features, Habitt Sync included, unlock right away

### Requirement: Access-ended paywall
The app SHALL NOT announce the end of the free period in advance. When access ends, a Habitt Sync user without a subscription SHALL see the paywall, which explains that real-time sync costs money to run and now needs Habitt Plus, states the date server data will be deleted, and says that local data stays on the device.

#### Scenario: Free period ends
- **WHEN** an unsubscribed Habitt Sync user opens the app after `freeUntil`
- **THEN** they see the paywall with that explanation, the deletion date and the Plus plans

### Requirement: Grace period and server data deletion
When access ends (free period over or subscription expired or refunded), sync SHALL stop (server rejects new writes) and the server data SHALL be kept for a grace period, then deleted by a scheduled Cloud Function: 30 days for a user who never paid, 90 days for a user who ever paid. Cancelling a subscription SHALL NOT end access before the paid period ends; lifetime SHALL NOT expire. Subscribing within the grace period SHALL resume sync with no data loss. Local Hive data SHALL never be deleted by this process, and the user SHALL be able to switch to Drive, iCloud or a local backup at any time.

#### Scenario: User never paid and does not subscribe
- **WHEN** 30 days pass after access ended without a subscription
- **THEN** all of that user's Firestore and Storage data is deleted, the Auth account is kept, and the app shows Habitt Sync as off with local data intact

#### Scenario: Former subscriber does not resubscribe
- **WHEN** 90 days pass after a subscription expired without a new one
- **THEN** the same deletion happens

### Requirement: Notice emails
A scheduled function SHALL email each affected user, once per notice, only if they have data on the server, have not subscribed, turned sync off or deleted their account, and have an email address. For the end of the free period: about 14 days before `freeUntil`, at day 0 and at day 23. For a lapsed subscription: at day 0, day 60 and day 83. Emails SHALL state the deletion date and how to keep the data. Cancelling SHALL NOT send an email.

#### Scenario: Never-paid user on an old app version
- **WHEN** `freeUntil` passes and the user does not open the app
- **THEN** they get the day 0 and day 23 emails and their data is deleted on day 30

#### Scenario: User subscribes after the first notice
- **WHEN** a user subscribes between notices
- **THEN** no further notice is sent and sync resumes
