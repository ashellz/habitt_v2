# Spec Delta

## Purpose

Defines when a user counts as logged in, how the account relates to Habitt Sync, Google Drive and iCloud, and how to log out or delete the account.

## ADDED Requirements

### Requirement: Logged in means having a confirmed account
The app SHALL treat the user as logged in exactly when a Habitt account with a confirmed email address or a Google or Apple sign-in is active on the device, regardless of which sync option is on.

#### Scenario: Account without sync
- **WHEN** a user without Habitt Plus logs in and turns on no sync option
- **THEN** the profile page shows them as logged in with their email

#### Scenario: Unconfirmed email
- **WHEN** a user signs up with email and hasn't confirmed the address
- **THEN** the app shows them as logged out

#### Scenario: iCloud without an account
- **WHEN** iCloud is connected and no account is active
- **THEN** the app shows the user as logged out

### Requirement: Logging in from the profile leaves sync alone
Logging in or signing up from the profile page SHALL NOT turn any sync option on or off.

#### Scenario: Key already in iCloud Keychain
- **WHEN** a user logs in from the profile page on an iPhone that has the account's sync key
- **THEN** Habitt Sync stays off until the user turns it on

#### Scenario: Habitt Sync set up from Backup & Sync
- **WHEN** a logged-out user starts Habitt Sync and logs in on the way
- **THEN** setup continues without asking which account to use

### Requirement: Connecting Google Drive
Connecting Google Drive while logged out SHALL log the user in with the chosen Google account. Connecting it while logged in SHALL keep the current account, whichever Google account is chosen.

#### Scenario: Logged out
- **WHEN** a logged-out user connects Google Drive
- **THEN** Drive is on and the user is logged in with that Google account

#### Scenario: Another Google account
- **WHEN** a user logged in as one address connects Drive with another Google address
- **THEN** Drive uses the chosen address, the user stays logged in as before, and Backup & Sync shows which address Drive uses

### Requirement: Notice after Drive logged the user in
When connecting Google Drive logged the user in, the app SHALL tell them so, with the address and where to log out.

#### Scenario: Newly logged in
- **WHEN** connecting Drive logged the user in
- **THEN** a dialog says so, after the restore choice if there is one, even if Backup & Sync was closed meanwhile

#### Scenario: Already logged in
- **WHEN** a logged-in user connects Drive, or the app starts with Drive connected
- **THEN** no such dialog appears

### Requirement: Turning off sync keeps the account
Turning off or switching between Habitt Sync, Google Drive and iCloud SHALL NOT log the user out.

#### Scenario: Disconnect Drive
- **WHEN** a logged-in user disconnects Google Drive
- **THEN** Drive backup stops and the user stays logged in

#### Scenario: Turn off Habitt Sync
- **WHEN** a user turns off Habitt Sync on a device
- **THEN** that device stops syncing, leaves the device list, and stays logged in

#### Scenario: Switch to iCloud
- **WHEN** a user with Habitt Sync on connects iCloud
- **THEN** iCloud takes over and the user stays logged in

#### Scenario: Drive access revoked
- **WHEN** the user revoked Habitt's Drive access in their Google account
- **THEN** Drive is disconnected with a message and the user stays logged in

### Requirement: Account actions live in the profile sheet
The app SHALL offer Log out and Delete account in the profile sheet to every logged-in user, without Habitt Plus and without finishing any sync setup, and SHALL NOT offer them in Backup & Sync.

#### Scenario: Free account
- **WHEN** a logged-in user without Habitt Plus or sync opens the profile sheet
- **THEN** Log out and Delete account are there and work without a paywall

#### Scenario: Logged out
- **WHEN** a logged-out user opens the profile sheet
- **THEN** neither action nor an email field is shown

#### Scenario: Wrong account while unlocking
- **WHEN** a device asks to be unlocked for Habitt Sync and Drive isn't connected
- **THEN** the user can choose another account there, which logs them out first

### Requirement: Logging out
Logging out SHALL ask first and name what stops. It SHALL end the account session, Habitt Sync on this device and Google Drive backup, and SHALL keep habits, name and photo on the device and existing backups in the cloud.

#### Scenario: With Drive connected
- **WHEN** a user with Drive connected confirms Log out
- **THEN** they are logged out, Drive is disconnected, and local data and the files in Drive remain

#### Scenario: Offline
- **WHEN** the user logs out without a connection
- **THEN** they are logged out on this device

### Requirement: iCloud question after logging out
If iCloud is on when the user has logged out or deleted their account, the app SHALL explain that habits, name and photo still sync between their Apple devices and ask whether to turn iCloud off too.

#### Scenario: Turn off
- **WHEN** the user chooses to turn iCloud off
- **THEN** iCloud sync stops on this device, and its backups and the local data remain

#### Scenario: Keep on
- **WHEN** the user keeps it on or closes the dialog
- **THEN** iCloud keeps syncing without interruption

#### Scenario: iCloud not in use
- **WHEN** iCloud is off
- **THEN** the question doesn't appear

### Requirement: Deleting the account
Deleting the account SHALL ask first, require signing in again, delete the account and everything stored for it on Habitt's servers, and then log out this device. It SHALL keep local data and files in the user's own Drive and iCloud.

#### Scenario: Deleted
- **WHEN** the user confirms and signs in again
- **THEN** the account and its server data are gone, the user is logged out, and a message confirms it

#### Scenario: Cancelled or failed
- **WHEN** the user cancels signing in again or the deletion fails
- **THEN** the account and all sync options stay as they were, and a failure is shown

#### Scenario: Deleted on another device
- **WHEN** the app starts and finds that the account no longer exists
- **THEN** this device is logged out and its local data remains
