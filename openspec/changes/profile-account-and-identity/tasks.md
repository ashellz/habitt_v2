# Tasks

## 1. Name and photo on the device (bug fixes)

- [x] 1.1 Replace `ProfileImageProvider` with `ProfileProvider` (name, photo, change times, notifies); empty stored names count as none, names are trimmed and capped at 50. Verify with unit tests
- [x] 1.2 Use the fixed `profile_picture.jpg` file as the state instead of the saved path (D9). Verify with tests: stale path, cleared path with the file still there, removed photo
- [x] 1.3 Add `image` and the photo converter (384 px square, at most 100 KB, upright, no metadata) and convert existing photos once. Verify with tests on a rotated photo with location data and on a broken file
- [x] 1.4 Fix saving in `edit_profile_sheet.dart`: only what changed is saved, Save is disabled for an empty name. Verify with widget tests: only the name, only the photo, removed photo, name typed back
- [x] 1.5 Read the name from `ProfileProvider` in the header, `greeting.dart` and `main_page_top_section.dart`, with the fallbacks in D10. Verify with a widget test for an empty name and an emoji name
- [x] 1.6 Update the provider list in `CLAUDE.md` and verify it matches `lib/providers/`

## 2. Account separated from sync

- [x] 2.1 Split `HabittSyncProvider.signIn` into `logIn` and `turnOn`, add the `account` getter, and have `openHabittSync` turn it on after a login in that flow (D1, D2). Verify in `habitt_sync_provider_test.dart`, including a login with the key already in iCloud Keychain
- [x] 2.2 Make turning off Habitt Sync and switching to Drive or iCloud keep the session. Verify with provider tests
- [x] 2.3 Make Drive independent of the Firebase session: `connectDrive`, `disconnectDrive`, `isCloudConnected`, restore at app start (D3). Verify with tests for connecting logged out, logged in with the same and with another address, access revoked, and disconnecting while iCloud is active
- [x] 2.4 Add `account_actions.dart` with the one log out (D4). Verify with tests: with Habitt Sync, Drive or iCloud on, offline, and with one step failing
- [x] 2.5 Route deletion through `HabittAuthService.deleteAccount`, keep Drive's own path only without `HabittSyncProvider`, and treat a remotely deleted account as a log out (D5). Verify with tests for success, cancelled and failed
- [x] 2.6 Update `docs/backup_system.md`, `docs/realtime_sync.md` and `docs/habitt_plus.md` (accounts), and the Account deletion requirement in `openspec/changes/add-habitt-sync/specs/habitt-sync-realtime/spec.md`. Verify `openspec validate add-habitt-sync` passes

## 3. Profile page and account screens

- [x] 3.1 Let `HabittAccountPage.open` start on sign up. Verify in a widget test that both steps open through `BloomRoute`
- [x] 3.2 Header: `profile.svg` button, email when logged in, Create account and the Log in link when logged out, without them when accounts aren't available (flag off). Verify with widget tests for each state
- [x] 3.3 Profile sheet: email, Log out and Delete account only when logged in, following `docs/design.md`. Verify with widget tests, including a free account without a paywall
- [x] 3.4 Log out confirmation that names what stops, and the iCloud question after logging out or deleting. Verify with widget tests: Keep on, Turn off, closed, iCloud off
- [x] 3.5 Remove Log out and Delete account from Backup & Sync and the unlock sheet, reword the disconnect dialogs, show Drive's Google address, keep "Use another account" while Drive isn't connected. Verify in `backup_sheet_test.dart` and `habitt_sync_sheet_test.dart`
- [x] 3.6 "You're now logged in" dialog after connecting Drive (D6). Verify with widget tests: after the restore choice, sheet closed meanwhile, already logged in
- [x] 3.7 Add the strings and translate them with the `arb-translate` skill. Verify that no locale has missing keys and that the buttons fit in German at 360 px width
- [ ] 3.8 Update `docs/design.md`, and the deletion path in `privacy.md` and `delete-account.md`. Verify the described path in the running app

## 4. Name and photo in sync

- [x] 4.1 Add the optional `profile` field to `BackupData`: always in full payloads, in deltas only when changed, never in local export files. Verify with round-trip tests, including payloads without it
- [x] 4.2 Add merging per D8 (newest wins, removal, ties, missing field, too large or broken photo). Verify with unit tests, including that merging in either order gives the same result
- [x] 4.3 Drive and iCloud: send, merge, first-sync rule per restore choice, upload once after updating, upload again after a full backup without it. Verify with provider tests for each restore choice
- [x] 4.4 Habitt Sync: the same through `fullPayload`, `deltaPayload`, `combineData` and each keep choice; `sameData` and `isEmptyData` ignore it. Verify in `habitt_sync_two_devices_test.dart`
- [x] 4.5 Restoring from the history and importing leave the profile alone. Verify with tests
- [x] 4.6 Name for accounts without sync through the Firebase display name (D10). Verify with tests: nothing is sent while logged out or with sync on, and login never replaces a local name
- [x] 4.7 Document the field and its merging in `docs/backup_system.md` and `docs/realtime_sync.md`, and in `privacy.md` that name and photo sync encrypted and that the name is readable for accounts without sync. Verify the text against 4.1 to 4.6

## 5. Integration checks

- [ ] 5.1 Run `flutter analyze` and the full test suite and verify both pass
- [ ] 5.2 On Android, update from the current release with Drive connected: still connected, still logged in, name and photo kept, no new dialog
- [ ] 5.3 On an iPhone, update from the current release with a photo set: the photo is still there
- [ ] 5.4 With two devices, check name and photo through Habitt Sync, Drive and iCloud, and logging out with iCloud on
