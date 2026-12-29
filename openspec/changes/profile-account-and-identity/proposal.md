# Proposal

## Why

The profile page doesn't show whether you have an account, and logging out or deleting it is spread over three places inside Backup & Sync. Accounts and sync are also tangled: disconnecting Drive logs you out, connecting Drive can swap the account you're in, and a free account without sync can't be logged out of or deleted at all. The name and photo never leave the device, and changing only the name deletes the photo.

## What Changes

**Bug fixes**
- Changing only the name no longer deletes the photo.
- The photo survives iOS app updates, and photos lost to this are found again where the file still exists.
- An empty name can't be saved, and one saved earlier no longer breaks the profile header.

**Profile page**
- The edit button becomes a profile icon and opens the same sheet.
- Logged out: no email, but a Create account button and "Already have an account? Log in" below it. Both open the account page with the transition Backup & Sync uses.
- "Logged in" means having a Habitt account, not having sync on.

**Account and sync are separate**
- Log out and Delete account live only in the profile sheet. Backup & Sync only turns sync options off, and that never logs you out.
- Logging in from the profile page doesn't turn on Habitt Sync.
- Connecting Drive while logged out logs you in with that Google account, and the app says so. Connecting it while logged in never changes the account.
- Connecting or disconnecting iCloud never changes the account.
- Logging out stops Habitt Sync and Drive. iCloud keeps going, so if it's on, the app then asks whether to turn it off too.

**Name and photo travel with the user's data**
- They are part of the encrypted data of Habitt Sync, Google Drive and iCloud. No separate upload, no Plus check, no new server storage.
- An account without any sync keeps only the name, readable by us, stored with the login. The privacy policy says so.

**Not included:** unique @handles, and names and photos in shared habits (built with shared habits, encrypted with their share key).

## Capabilities

### New Capabilities
- `user-account`: Being logged in or out, how that relates to the sync options, logging out and deleting the account.
- `user-profile`: The user's name and photo: showing, editing, storing and syncing them.

### Modified Capabilities

None. `openspec/specs/` is empty; the in-progress change `add-habitt-sync` states that Delete account is in Backup & Sync, and that line is updated as a task here.

## Impact

- **UI:** `profile_top_part.dart`, `edit_profile_sheet.dart`, `habitt_account_page.dart`, `backup_signed_in_section.dart`, `backup_migration_section.dart`, `lib/widgets/habitt_sync/` (sheet, linked options), `greeting.dart`, `main_page_top_section.dart`.
- **State:** `ProfileImageProvider` becomes a provider for name and photo. `HabittSyncProvider`, `BackupProvider` and `HabittAuthService` separate account from sync.
- **Data:** optional `profile` field in backup payloads. Older app versions ignore it.
- **Dependency:** `image`, to encode the photo as JPEG.
- **Server:** no change to rules or functions.
- **Existing Drive users:** they stay connected and logged in. Only what "Disconnect" does changes.
- **Docs:** `backup_system.md`, `realtime_sync.md`, `habitt_plus.md`, `design.md`, `CLAUDE.md`, `privacy.md`, `delete-account.md`. New strings in all languages.
