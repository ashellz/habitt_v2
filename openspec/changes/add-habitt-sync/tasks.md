Owner tasks (consoles, stores, legal) are tracked in ClickUp, list "Habitt". This file is the development checklist. See `design.md` → Phases for scope and exit checks.

## 0. Infrastructure

- [x] 0.1 Add `firebase.json` blocks for Firestore, Storage, Functions, emulators; add `firestore.indexes.json`
- [x] 0.2 Write `firestore.rules` (owner-only paths, size caps, field validation, access check placeholder for Phase 5) — base on plan §8
- [x] 0.3 Write `storage.rules` (owner-only, 50 MiB backups, 10 MiB delta blobs)
- [x] 0.4 Create `functions/` (TypeScript, Node 22, `europe-west1`): `deleteUserAccount`, `onDeltaDeleted`, `onBackupDeleted`, `cleanupDeletedUser` (confirm the v2 auth-delete trigger exists; else use v1)
- [x] 0.5 Emulator test suite for rules and functions
- [x] 0.6 Configure TTL policies on `deltas.expiresAt` and `pairing.expiresAt` (declared in `firestore.indexes.json`; take effect with the 0.7 deploy)
- [x] 0.7 Deploy rules, TTL, storage rules and functions to `habit-tracker-df84b` (done 2026-12-12; all four functions live in `europe-west1`). Deleting a real account end to end is still to be checked on the live project, see 1.10

## 1. Sign-in, keys, pairing

- [x] 1.1 Add packages: `cloud_firestore`, `firebase_storage`, `firebase_app_check`, `sign_in_with_apple`, `qr_flutter`, `mobile_scanner` (check Firebase version alignment)
- [x] 1.2 `lib/services/habitt_auth_service.dart`: Google identity-only, Apple (nonce), email + password, verification, reset, linking, re-auth
- [x] 1.3 `lib/services/habitt_key_manager.dart`: key bundle generation/storage, Recovery Code encode/decode + wrap/unwrap, public keys upload
- [x] 1.4 Pairing state machine: QR flow and short code + 6-digit check
- [x] 1.5 ~~Local PIN lock for the Habitt Sync key~~ removed again, Habitt Sync has no PIN (D9)
- [x] 1.6 iCloud Keychain convenience (D3) — done for iPhone/iPad; macOS is a follow-up (needs a real Mac)
- [x] 1.7 UI: sign-in sheet, Recovery Code sheet, show QR / scan QR / enter code sheets, "Unlock Habitt Sync" prompt
- [x] 1.8 Native: camera usage strings (iOS/macOS), Android camera permission, Sign in with Apple entitlement
- [x] 1.9 Unit tests: wrap/unwrap round trip, wrong code, tampered pairing, 6-digit match
- [ ] 1.10 On the live project, delete a test account with `deleteUserAccount` (one Apple user too) and confirm its Firestore, Storage and Auth data are gone and the Apple grant is revoked. Steps in `design.md` → "Trying it on two phones"

## 2. Sync engine

Built 2026-12-14, to be confirmed by the owner on two phones. 2.1, 2.2 and 2.4 were built differently from how they are worded: there is no `HabittSyncAdapter` and no `BackupBackend.habittSync`. The engine (`lib/services/habitt_sync/`) has its own small store instead of extending `CloudStorageAdapter`, so the Drive and iCloud code stays as it was. See `design.md` → "Phase 2 notes".

- [x] 2.1 Extend `CloudStorageAdapter` (`RemoteChangeEvent`, `watchRemoteChanges`, capability flags, `deleteBatch`, `countDeltas`); Drive/iCloud overrides
- [x] 2.2 `lib/services/habitt_sync_adapter.dart`: listeners, in-memory delta buffer, server-time cursor, 750 KiB spill, `count()`, compaction lease, timeouts
- [x] 2.3 Gzip-before-encrypt option in `BackupService` (`compressed` flag, backward compatible)
- [x] 2.4 `BackupProvider`: `BackupBackend.habittSync`, `SyncMode.realtimeDelta`, remote change handling, 1.5 s debounce, no periodic timer while listener healthy, capability-driven key sync / TTL sweep / device list, compaction skip
- [x] 2.4a Errors: a rejected write (Firestore/Storage `permission-denied`, e.g. a rules mismatch) shows the existing generic sync error and is logged; no special UI. Phase 5 adds its own "access ended" message for writes rejected by the access check
- [x] 2.5 `home_page.dart`: detach/attach listeners on pause/resume, no overlay for live deltas
- [x] 2.6 Backend switching flows (Drive/iCloud ↔ Habitt Sync) and restore choice dialog with backend enum
- [x] 2.6a First sync after set-up or linking (D12): first upload, silent download on an empty phone, "Which data do you want to keep?" when both differ, nothing syncs until answered
- [x] 2.6b "This phone" replaces the data everywhere: `resetId` and habit count in the encrypted metadata, other devices replace instead of merge, automatic local backup before any replacement. Tests with two devices for all three choices
- [x] 2.7 Backup sheet UI: Habitt Sync card (behind flag), signed-in section, paired devices, disconnect, Delete account
- [x] 2.8 `sync_settings.dart`, `profile_top_part.dart` updates
- [x] 2.9 Append l10n keys to all 8 ARB files, `flutter gen-l10n`
- [ ] 2.10 Tests: two simulated devices (`test/providers/habitt_sync_two_devices_test.dart`), screens, Drive/iCloud regression: done. The Firestore/Storage client code was run once on an Android emulator against the real rules in the Firebase emulator. Owner's test on two real devices, 2026-12-14: live sync, linking by code, keeping Habitt Sync's data on the new device and deleting the account all work. **Still open:** iPhone, offline on both, removing a device, switching, the other two answers (steps in `design.md`)
- [x] 2.11 Login, sign up and forgot password page, light and dark: `lib/pages/other_pages/habitt_account_page.dart` (done 2026-12-13). Replaced `habitt_sync_sign_in.dart`. No "confirm your email" page: after signing up, the login page opens filled in, with a dialog over it (owner, 2026-12-14). To be confirmed by the owner on a phone
- [ ] 2.12 Redesign the other Phase 1 sheets and dialogs listed in `ui.md` with the app's default components, light and dark, together with the new Phase 2 screens. **At the end of Phase 2**, before the beta. Needs the owner's designs or OK
- [x] 2.13 New device: QR code directly on "Unlock Habitt Sync"
- [x] 2.14 Cancelling Apple sign-in showed an error (owner's test, 2026-12-13). Android reports "Cancel" on Apple's page as `user-cancelled`; now treated as cancelled. To be confirmed by the owner on the phone
- [x] 2.15 Logos in front of the Google and Apple buttons (done with 2.11). `mail.svg` isn't used: email is a form, not a button
- [x] 2.16 New Backup & Sync screen with the three sync options (D11, `ui.md`), built 2026-12-14 in style B. Replaces the plain card in 2.7. With the flag off the current screen stays. To be confirmed by the owner on a phone
- [x] 2.16a Parts of the mockup that need the sync itself: "Everything is up to date" / "last synced" instead of "This device is linked" (2.4), the list of devices (2.7), "Switch sync option" (2.6)
- [x] 2.17 Removed "Add Google / Apple sign-in" and "Add a password" (owner, 2026-12-13): confusing and not needed. Signing in with a second method that has the same email still connects it by itself
- [ ] 2.18 Web: `gzip` from `dart:io` does not work in a browser, so Habitt Sync can't sync there yet. Needed before the web version gets it (4)
- [x] 2.19 Drive's "Delete account" deletes the shared Firebase account and with it the Habitt Sync data: the dialog says so now (only with the flag on)
- [x] 2.20 After the owner's test (2026-12-14): loading circle inside the dialog buttons (delete, import, PIN, Recovery Code), no separate "Set up" step after logging in, a local import replaces the synced data instead of asking
- [x] 2.21 Sync speed setting removed (owner, 2026-12-14): Drive and iCloud always upload 5 s after a change and check every 30 s. This one is not behind the flag
- [x] 2.22 "Last seen" in the device list is updated by every sync, not only when the app is opened

## 3. Docs, legal, beta

- [x] 3.1 (done 2026-12-17) `docs/realtime_sync.md`; update `docs/backup_system.md`; add Habitt Sync section + maintenance rule to `CLAUDE.md`; fix "no server-side data collection" line
- [ ] 3.2 Feature flag (`kHabittSyncEnabled` + Remote Config rollout)
- [ ] 3.3 Draft `privacy.md`, `tos.md`, website copy and `website/delete-account.html` for owner review (owner tasks in ClickUp)
- [ ] 3.4 Beta builds to TestFlight and Play internal track; collect error rate and usage numbers

## 4. GA (free period)

- [ ] 4.1 Switch App Check to enforced
- [ ] 4.2 Set `freeUntil` (timestamp field on Firestore `config/sync`, set in the console; deploy the rules first) in server config (3–6 months after GA, only ever moved later); no "free until" label in the app
- [x] 4.2a In the GA build, show "Habitt Sync is now part of Habitt Plus. Update Habitt to continue using it." when a write is rejected because `freeUntil` has passed (replaces the generic error of 2.4a for that case). Add the string to the ARB files (one-time dialog with "Update Habitt", and the same line on the Habitt Sync card)
- [ ] 4.3 Gradual rollout 10 → 50 → 100 %

## 5. Subscription (timing changed by D15)

- [x] 5.1 RevenueCat: anonymous app user ID before sign-in, `Purchases.logIn(firebaseUid)` when signed in; `plus` entitlement check in the app
- [x] 5.2 Cloud Function: RevenueCat webhook → `users/{uid}/access` (active, expiresAt, accessEndedAt); a lifetime purchase sets active with no expiry (built as `users/{uid}/meta/access`, D15; the secret and the webhook are set up by the owner, `docs/habitt_plus.md`)
- [x] 5.3 Rules: allow Habitt Sync writes only if before `freeUntil` (`config/sync`, allowed when unset) or access active (tested on the emulators, not deployed)
- [x] 5.4 Paywall per D13 (skippable, no account, plans side by side: yearly with a 1-week trial, monthly and lifetime 39.99 € without (D17); shown once after onboarding, then only on tapping a Plus feature) and the access-ended paywall for sync users — respecting the support-ask budget where it applies (who syncs already keeps it until `freeUntil` and is told, D15)
- [x] 5.5 Scheduled function: delete server data after access ended, 30 days if never paid, 90 days if `everPaid` (keep Auth user); `everPaid` set by the webhook on the first paid event; resubscribing clears `accessEndedAt` (needs a rule for people who never had Plus: there is no `expiresAt`, count from when `freeUntil` ended or access was first missing. `tos.md` promises 30/90 days, so this must run within 30 days after sync stops for old versions) (built as in D16, tested on the emulators, not deployed)
- [x] 5.6 Update `docs/support_asks.md`, `CLAUDE.md` (feature gating), `tos.md` auto-renew terms
- [ ] 5.7 End-to-end test in a test Firebase project with sandbox purchases
- [x] 5.8 Lock all themes and all extra notification sounds behind `plus` (tapping one opens the paywall); update `docs/themes.md`, `docs/notification_sounds.md`, `CLAUDE.md`. Decide what happens to a theme or sound already picked when Plus is not active (what is in use stays, D15)
- [ ] 5.9 Define and build the new advanced stats (Plus only; current stats stay free). Specified in `openspec/changes/add-advanced-stats`, tick this when its release group is done (locked behind the paywall; open until its own checks on phones are done)
- [ ] 5.10 Play: attach the existing monthly donation subscription to `plus`, add the yearly base plan, replace the 49.99 € one-time support product with the 39.99 € lifetime; one-time thank-you screen for current subscribers (the thank-you dialog is built; the store products are the owner's)
- [x] 5.11 Notice emails per D14 from the scheduled function via Resend (key as a Function secret, SPF/DKIM on the sending domain): free period ~14 days before `freeUntil`, day 0, day 23; lapsed subscribers day 0, day 60, day 83. Record each sent notice on `users/{uid}/access` so it is never sent twice; skip users who subscribed, turned sync off, deleted the account or have no email. Emulator tests for the schedule and the skips (D15 changes the first notice: sync stops with the update, not on a date) (built as in D16, sent through Gmail instead of Resend as in D18, tested on the emulators, not deployed)
- [x] 5.12 "Plus ends on DATE" line in the app's subscription area after cancelling (no email); localized
- [ ] 5.13 Mention the account-email notices in `privacy.md`, `tos.md`, the App Store privacy labels and the Play Data safety form (privacy.md and tos.md done; store forms are the owner's)
