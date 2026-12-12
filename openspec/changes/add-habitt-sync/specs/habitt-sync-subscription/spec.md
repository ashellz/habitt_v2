## ADDED Requirements

### Requirement: Free launch period
Habitt Sync SHALL be usable without a subscription until a server-configured date (`freeUntil`, set about 1 month after launch). The date SHALL be changeable without an app update.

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
When access ends (free period over or subscription lapsed), sync SHALL stop (server rejects new writes) and the server data SHALL be kept for a 30-day grace period, then deleted by a scheduled Cloud Function. Subscribing within the grace period SHALL resume sync with no data loss. Local Hive data SHALL never be deleted by this process, and the user SHALL be able to switch to Drive, iCloud or a local backup at any time.

#### Scenario: User does not subscribe
- **WHEN** 30 days pass after access ended without a subscription
- **THEN** all of that user's Firestore and Storage data is deleted, the Auth account is kept, and the app shows Habitt Sync as off with local data intact

#### Scenario: User subscribes during grace
- **WHEN** the user subscribes 10 days after access ended
- **THEN** sync resumes from the existing vault
