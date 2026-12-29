# Spec Delta

## Purpose

Covers the user's name and photo: how the profile page shows them, how they are edited and stored, and how they reach the user's other devices.

## ADDED Requirements

### Requirement: Profile header
The profile page SHALL show the user's photo and name, and a profile icon button that opens the profile sheet. When logged in it SHALL show the account's email below the name.

#### Scenario: Logged in
- **WHEN** a logged-in user opens the profile page
- **THEN** it shows photo, name, email and the profile icon button

#### Scenario: No name or photo
- **WHEN** there is no usable name or photo from the user or their account
- **THEN** the header shows "Guest" and its first letter

### Requirement: Create account and log in from the header
When logged out, the profile page SHALL show no email, but a Create account button and below it "Already have an account?" with a Log in link. They SHALL open the sign-up and log-in steps of the account page with the same transition as from Backup & Sync.

#### Scenario: Create account
- **WHEN** a logged-out user taps Create account
- **THEN** the account page opens on sign up with that transition

#### Scenario: Log in
- **WHEN** a logged-out user taps Log in and logs in
- **THEN** the page closes and the header shows their email

### Requirement: Editing name and photo independently
Saving the profile sheet SHALL change only what the user changed.

#### Scenario: Only the name
- **WHEN** a user with a photo changes only the name and saves
- **THEN** the new name is saved and the photo stays

#### Scenario: Photo removed
- **WHEN** the user removes the photo and saves
- **THEN** the photo is deleted and the name stays

#### Scenario: Nothing changed
- **WHEN** the user edits the name and types the old one again
- **THEN** there is nothing to save and closing doesn't warn

### Requirement: Names are never empty
The app SHALL NOT save a name that is empty or only spaces. It SHALL trim names and limit them to 50 characters. A stored empty name SHALL count as having no name.

#### Scenario: Empty field
- **WHEN** the name field is empty or only spaces in the profile sheet
- **THEN** Save is disabled

#### Scenario: Empty name from an older version
- **WHEN** an empty name was saved by an earlier version
- **THEN** the profile page opens normally and shows the fallback name

### Requirement: Photo survives app updates
A saved photo SHALL still be shown after an app update, including one that changes the app's folder path. A photo whose file is still on the device SHALL be shown even if an earlier version lost track of it.

#### Scenario: Folder path changed
- **WHEN** the app's folder path differs after an update
- **THEN** the photo is still shown

### Requirement: Photos are small and free of metadata
A photo SHALL be stored as a square image of at most 100 KB, without metadata such as location.

#### Scenario: Large photo
- **WHEN** the user picks a 12-megapixel photo with location data
- **THEN** the stored photo is upright, square, at most 100 KB and has no location

### Requirement: Name and photo sync encrypted
Name and photo SHALL be part of the encrypted data of whichever of Habitt Sync, Google Drive and iCloud is on, with no extra step and no Habitt Plus check of their own. They SHALL NOT be stored on Habitt's servers in readable form by these options.

#### Scenario: New device
- **WHEN** a new device finishes its first sync with any of the three
- **THEN** it shows the synced name and photo

#### Scenario: Changed on another device
- **WHEN** the name or photo changes on one device and another one syncs
- **THEN** the other device shows the change everywhere without a restart

#### Scenario: Removed on another device
- **WHEN** the photo is removed on one device and another one syncs
- **THEN** it's removed there too

### Requirement: Newest change wins
Between synced devices the newest change SHALL win, for name and photo separately. Devices without a known time of change SHALL still end up with the same name and photo.

#### Scenario: Different fields
- **WHEN** one device changes the name and another the photo while offline
- **THEN** both end up with the new name and the new photo

#### Scenario: Older app version
- **WHEN** data arrives from an app version that doesn't send name and photo
- **THEN** the local name and photo stay

### Requirement: Synced profile wins on a first sync
On the first sync after connecting an option, an existing synced name or photo SHALL replace the local one, unless the user chose to keep this device's data. A missing synced value SHALL NOT remove a local one.

#### Scenario: Name typed on the new phone
- **WHEN** a new phone with another name joins existing synced data
- **THEN** it takes over the synced name

#### Scenario: Keep this phone
- **WHEN** the user chooses to keep this phone's data
- **THEN** its name and photo stay and reach the other devices

#### Scenario: Only the name differs
- **WHEN** the habits are the same and only name or photo differ
- **THEN** the user isn't asked which data to keep

### Requirement: Restores and files leave the profile alone
Restoring an older backup from the history or importing a file SHALL NOT change the name or photo, and local backup files the user exports SHALL NOT contain them.

#### Scenario: Older backup
- **WHEN** the user restores a backup from before they changed their name
- **THEN** the current name stays

### Requirement: Name for accounts without sync
While logged in with no sync option on, a saved name SHALL be stored with the account. On login it SHALL be used only if the device has no name. The photo SHALL NOT be uploaded, but the picture of a Google account SHALL be shown when the user has none.

#### Scenario: Second device
- **WHEN** a user without sync logs in on a device without a name
- **THEN** the account's name is shown

#### Scenario: Device has a name
- **WHEN** a user logs in on a device that has a name
- **THEN** that name stays

#### Scenario: Logged out
- **WHEN** a logged-out user saves a name
- **THEN** it isn't sent to Habitt's servers
