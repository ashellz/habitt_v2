## ADDED Requirements

### Requirement: Free launch period
Habitt Sync SHALL be usable without a subscription until a server-configured date (`freeUntil`, set 1–3 months after launch). The date SHALL be changeable without an app update.

#### Scenario: During launch period
- **WHEN** a user without a subscription turns on Habitt Sync before `freeUntil`
- **THEN** sync works fully and the app shows when the free period ends

### Requirement: Subscription entitlement
After `freeUntil`, Habitt Sync SHALL require an active `plus` entitlement (Habitt Plus subscription or lifetime purchase) from RevenueCat, using the Firebase uid as the RevenueCat app user ID. A RevenueCat webhook SHALL write the entitlement state to the server so security rules can check it. The subscription MAY include other features.

#### Scenario: Subscribed user
- **WHEN** a user with an active entitlement uses Habitt Sync after `freeUntil`
- **THEN** sync works normally on all their devices, whichever store they bought on

### Requirement: Habitt Plus paywall
The paywall SHALL offer Habitt Plus as a monthly plan with a 1-week store free trial, a yearly plan with a 1-month store free trial, and a lifetime purchase, shown side by side with the trial stated on each plan. It SHALL be skippable and SHALL NOT require a Habitt account. It SHALL appear once at the end of onboarding and afterwards only when the user taps a Plus feature or in the access notices. A user who skips SHALL keep using the free app; there SHALL be no trial outside the stores.

#### Scenario: User skips the paywall
- **WHEN** a new user skips the paywall at the end of onboarding
- **THEN** they keep all free features, and the paywall shows again only when they tap a Plus feature

#### Scenario: User picks the yearly plan
- **WHEN** a user who has not had a Habitt Plus trial picks the yearly plan
- **THEN** the store starts a 1-month free trial and Plus features, Habitt Sync included, unlock right away

### Requirement: Advance notice
Users without a subscription SHALL be told about the end of the free period in the app (banner/sheet in Backup & Sync and on the main page) at least 30 days, 7 days and 1 day before `freeUntil`, and again when access ends. The notice SHALL state the date server data will be deleted and that local data stays on the device.

#### Scenario: 7 days left
- **WHEN** an unsubscribed Habitt Sync user opens the app 7 days before `freeUntil`
- **THEN** they see a notice with the end date, the deletion date and a subscribe button

### Requirement: Grace period and server data deletion
When access ends (free period over or subscription lapsed), sync SHALL stop (server rejects new writes) and the server data SHALL be kept for a 30-day grace period, then deleted by a scheduled Cloud Function. Subscribing within the grace period SHALL resume sync with no data loss. Local Hive data SHALL never be deleted by this process, and the user SHALL be able to switch to Drive, iCloud or a local backup at any time.

#### Scenario: User does not subscribe
- **WHEN** 30 days pass after access ended without a subscription
- **THEN** all of that user's Firestore and Storage data is deleted, the Auth account is kept, and the app shows Habitt Sync as off with local data intact

#### Scenario: User subscribes during grace
- **WHEN** the user subscribes 10 days after access ended
- **THEN** sync resumes from the existing vault
