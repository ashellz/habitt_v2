# Design

## Context

See proposal.md for the motivation. What shapes the approach:

- Drive backup and Habitt Sync share one Firebase session. `BackupProvider.signIn` always calls `signInWithCredential`, `signOut` always ends the session, and `isLoggedIn` and the restore at app start need a Firebase user.
- `HabittSyncProvider.signIn` logs in **and** sets `habitt_sync_uid`, which means "Habitt Sync was chosen here". With the key in iCloud Keychain that alone starts syncing.
- `BackupProvider.signOut` disposes the current adapter and stops the timers whichever backend is active, so calling it while iCloud is on would break iCloud.
- `activateICloud` calls `switchAway()`, which ends the session unless Drive is connected.
- `openHabittSync` shows the paywall for an account without a vault, before any screen with Delete account.
- `BackupData.devices` is an existing optional field that travels in full and delta payloads and is merged on its own. Name and photo can follow it.
- `HabittSyncProvider` isn't registered when `kHabittSyncEnabled` is off (always on the web).

## Goals / Non-Goals

**Goals:**
- One definition of "logged in", used everywhere.
- Every account action has one place, and every sync option can be turned off without touching the account.
- Existing Drive, iCloud and Habitt Sync users keep working with no step on their side.

**Non-Goals:**
- Live updates of the name for an account without sync.
- Name and photo in local backup files (they get shared with other people).
- Removing the unused `SetupNamePage`.

## Decisions

### D1. Logged in = a confirmed Firebase account
This is what `HabittSyncProvider.existingAccount` returns, regardless of its stage. The header, profile sheet, paywall and login page read it through one getter, renamed `account`.
*Alternative:* deriving it from Drive or Habitt Sync being on, as now. That hides accounts without sync.

### D2. Logging in and choosing Habitt Sync are two calls
`logIn(method)` only authenticates. `turnOn()` sets `habitt_sync_uid` and refreshes. `openHabittSync` calls `turnOn()` itself after a login made in that flow, so nobody has to tap "Continue as …" right after logging in. The login page only ever calls `logIn`.
Devices that have `habitt_sync_uid` but never finished setup keep it. They see "Set up" as today.

### D3. Drive doesn't depend on the Firebase session
- Connected means a saved Drive account and an adapter. `isLoggedIn` is renamed `isCloudConnected` so it can't be mistaken for D1.
- At app start Drive is restored from the saved address alone. Without a Firebase session it still syncs.
- `signIn` becomes `connectDrive`. It calls `signInWithCredential` only when no confirmed account is logged in, and returns whether it logged the user in.
- `signOut` becomes `disconnectDrive`. It ends the Google sign-in and clears Drive's state, never the Firebase session. While iCloud is the active backend it only forgets the saved Drive account and leaves the adapter, timers and sync times alone. Forgetting it matters: `deactivateICloud` falls back to Drive when one is saved.
- Drive access revoked: Drive is disconnected, the user stays logged in.
- Account deleted on another device: treated as a log out (D4).
- `activateICloud` and `connectDrive` turn Habitt Sync off without ending the session.

*Alternative:* taking Drive out of accounts completely. Someone who just picked a Google account would still see "Create account", which is more confusing, and Plus would stop following them to other devices.

### D4. One log out
A single function in `lib/services/account_actions.dart` does, in order: stop Habitt Sync (leaves the device list while still authorised, forgets the key), disconnect Drive, end the Firebase session. Each step runs even if an earlier one fails, and the session always ends.

The confirmation names what stops. If iCloud is the active backend afterwards, a second dialog explains that habits, name and photo still sync between this person's Apple devices, with **Keep on** and **Turn off**. Closing it keeps iCloud on. It also comes after deleting the account, where the same confusion applies.

*Alternative:* a switch inside the first dialog. The user asked for a separate question, and it only concerns people with iCloud on.

### D5. One delete
Always `HabittAuthService.deleteAccount` (asks to sign in again, revokes Apple, server deletes the data), then the local half of D4. Drive's own path in `BackupProvider.deleteAccount` goes away, except as the fallback when `HabittSyncProvider` isn't registered, because the server function needs App Check, which isn't started then.

On the "unlock this device" sheet, Delete account is removed. "Use another account" stays and logs out. It's hidden while Drive is connected, as on the login step today.

### D6. "You're now logged in" after connecting Drive
Shown when `connectDrive` reports that it logged the user in: a dialog with the address, saying that log out is in the profile. The restore choice comes first if there is one, since it decides about data. It's shown from the root navigator, so closing the Backup & Sync sheet during the first sync doesn't lose it. App starts and existing users never see it.

### D7. Name and photo as an optional `profile` payload field
```
profile: { name, nameChangedAt, photo (base64 JPEG), photoChangedAt }
```
- `ProfileProvider` replaces `ProfileImageProvider`, holds both and notifies. The greeting and main page read the name from it instead of from preferences.
- Full payloads always carry it. Deltas carry it only when it changed here since the last sync, because of the photo's size.
- `combineData` merges it. `isEmptyData` and `sameData` ignore it, so a different name never triggers "Which data do you want to keep?".
- Encrypted like everything else in the payload: no rule or function changes.

*Alternatives:* an own encrypted Storage file (new rules, cleanup and a second path for Drive and iCloud), or a readable public profile (breaks the privacy promise and needs moderation).

### D8. Merging
- **Normally** the newest change wins, name and photo separately. Removing the photo is a change too (`photo: null` with a time).
- **First sync after connecting** the incoming name and photo win whatever their time, unless the user chose to keep this phone's data. An incoming empty or removed value never wipes a local one here. A persisted `profileJoining` flag marks this until the first sync is through.
- **No time** (saved before this version) counts as oldest. On a tie the greater name or photo hash wins, so two updated devices end up the same.
- **Missing field** means "sent by an older version" and changes nothing. If a full backup lacks it, this device uploads its own again.
- After updating, a device that has a name or photo uploads it once.
- Restoring an older backup from the history, or importing a file, never changes the name or photo.

### D9. Photo format and file
Square, 384 × 384, JPEG quality 80, at most 100 KB (quality is lowered until it fits). The largest preview is 140 points, so this is sharp at 3×. Decoded and scaled with `dart:ui`, which reads what the phone reads (HEIC too) and applies rotation. Encoded with `image` off the main thread. Metadata such as location is dropped. An incoming photo that is larger or doesn't decode is ignored.

The file is always `profile_picture.jpg` in the documents folder, and **the file existing is the state**. The saved path is no longer used, which fixes iOS (the folder's path can change with an update) and brings back photos whose path was already cleared. Existing photos are converted once; if that fails, the original stays on the device and isn't synced.

### D10. Name without sync
If no sync option is on, saving a name also sets the Firebase display name, and so does signing up. On login it's used only when this device has no name. It never replaces one, because for Google accounts it's the full Google name.

The header shows the user's own name, then the account's, then "Guest"; and the user's own photo, then the Google photo, then the first letter. Names are trimmed and limited to 50 characters. Letters are taken by visible character, so an emoji works.

## Risks / Trade-offs

- **Existing Drive users hit changed login code** → Own task group with tests for each row of the table in `specs/user-account`, plus a manual upgrade from the current release with Drive connected.
- **A Drive account different from the Habitt account confuses people** → Backup & Sync shows which Google address Drive uses.
- **An older version uploads a full backup without `profile`** → D8 uploads it again. Bounded, as it happens at most once per full backup.
- **The photo adds up to about 135 KB to each full backup** → Only in full backups and in the delta of a change.
- **Name set without sync stays readable after sync is turned on** → Stated in the privacy policy; deleted with the account.
- **The iOS path cause is read from the code, not reproduced** → The fix doesn't depend on it; checked with an update on a real iPhone.

## Migration Plan

1. Ship as a normal update. Photo conversion and the first profile upload happen on first start.
2. Publish the updated `privacy.md` and `delete-account.md` together with the release.
3. Rollback: older versions ignore `profile`, and use the same Drive and Habitt Sync preferences. The photo path preference is still written for them.
