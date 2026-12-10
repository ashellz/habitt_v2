## ADDED Requirements

### Requirement: Habitt Sync is a fourth backend
The app SHALL offer Habitt Sync alongside Google Drive, iCloud and on-device only, with exactly one backend active at a time. Switching backends SHALL never modify local Hive data unless the user picks "Replace local" in the restore choice dialog.

#### Scenario: Switch from Drive
- **WHEN** a Drive user switches to Habitt Sync
- **THEN** Drive sync stops, Drive files stay untouched, old sync cursors are cleared, and Habitt Sync uploads the local data (or shows the restore choice dialog if a vault already exists)

### Requirement: Changes reach open devices within seconds
When Habitt Sync is active, a local change SHALL be uploaded as an encrypted delta after a 1.5-second debounce (flushed immediately when the app is paused). Other devices with the app in the foreground SHALL receive it through a Firestore listener and merge it with the existing merge logic (`Habit.merge`, `mergeDaySnapshot`, `NewDayGate`).

#### Scenario: Two open devices
- **WHEN** the user completes a habit on device A while device B has the app open
- **THEN** device B shows the completion within about 3 seconds without showing the sync overlay

#### Scenario: Device B closed
- **WHEN** device B opens the app after changes were made elsewhere
- **THEN** it reattaches the listener and applies all missed deltas (or the newer full backup)

#### Scenario: Offline edits
- **WHEN** the user makes many changes offline and reconnects
- **THEN** a single delta is uploaded with all changes

### Requirement: Storage layout and limits
Deltas up to 750 KiB SHALL be stored inline in `users/{uid}/deltas`; larger deltas and all full backups SHALL be stored in Cloud Storage under `users/{uid}/`. Payloads SHALL be gzip-compressed before encryption (`compressed: true`); Drive and iCloud stay uncompressed. At most 3 full backups SHALL be kept. Deltas SHALL expire after 7 days via Firestore TTL. Firestore offline persistence SHALL be off.

#### Scenario: Large import
- **WHEN** a delta's ciphertext exceeds 750 KiB
- **THEN** it is uploaded to Cloud Storage and a small pointer document is written to Firestore

### Requirement: Compaction
When 50 or more deltas exist, one device (holding a 2-minute lease in `sync/state`) SHALL upload a full backup marked with the newest delta time it includes, then delete only deltas up to that time. Devices that already applied those deltas SHALL skip downloading that backup.

#### Scenario: Caught-up device
- **WHEN** a compaction finishes and device B had already applied every included delta
- **THEN** device B does not download the full backup

### Requirement: Server only accepts valid writes
Firestore and Storage security rules SHALL restrict every path to its owner uid, enforce size limits, and allow writes only while the user's Habitt Sync access is active (see subscription spec). App Check SHALL protect Firestore, Storage and callable functions (monitor mode in beta, enforced at GA).

#### Scenario: Another user's data
- **WHEN** a signed-in user tries to read `users/{otherUid}/...`
- **THEN** the request is denied

### Requirement: Sign-in methods
Habitt Sync SHALL support Sign in with Google (identity only, no Drive scope), Sign in with Apple (shown with equal prominence on Apple platforms, available on Android) and email + password with verification and reset. It SHALL reuse the same Firebase uid as Drive backup.

#### Scenario: Apple user on Android
- **WHEN** a user who set up with Apple installs Habitt on Android
- **THEN** they can sign in with Apple and pair the device

### Requirement: Account deletion
The app SHALL provide Delete account in Backup & Sync. It SHALL delete all Firestore documents and Storage files of the user, revoke the Sign in with Apple token, and delete the Firebase Auth user, keeping local Hive data. A public web page SHALL explain deletion and accept requests by email.

#### Scenario: Delete from app
- **WHEN** the user confirms Delete account (re-authenticating if needed)
- **THEN** all server data is gone, local habits remain, and other signed-in devices drop to on-device mode with a notice

### Requirement: Paired device management
Users SHALL see a list of paired devices (platform and an encrypted label) and remove one, which deletes its device document.

#### Scenario: Remove device
- **WHEN** the user removes a device from the list
- **THEN** it disappears from the list and stops being counted as a paired device
