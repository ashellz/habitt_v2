## Why

Google Drive and iCloud sync work on a schedule (seconds to minutes) and iCloud does not reach Android. Users with more than one device want a habit ticked on one device to show up on the others right away, on any platform. Habitt Sync adds that as a fourth, opt-in backend on Firebase, end-to-end encrypted so we can never read anyone's habits. Because it costs us money per user, it runs as a paid subscription after a free launch period.

Full research and reasoning: [`docs/realtime_sync_plan.md`](../../../docs/realtime_sync_plan.md). Owner decisions taken on 2026-12-10 are recorded in `design.md` and override the plan where they differ.

## What Changes

- New sync backend **Habitt Sync** (`BackupBackend.habittSync`) next to Google Drive, iCloud and on-device only. One backend active at a time.
- Changes reach the user's other **open** devices in about 2–3 seconds; closed devices catch up on next open. No background push in v1.
- **End-to-end encryption:** a per-user data key generated on device; new devices get it by QR code (or 8-character code + 6-digit match check); a 28-character Recovery Code restores it if every device is lost. No PIN: that stays for Drive, iCloud and local backups.
- On iOS/macOS the key also syncs through iCloud Keychain so a second Apple device unlocks without scanning (if a small amount of work, see design).
- Sign-in: Google (no Drive permission), Sign in with Apple, email + password. Same Firebase account as Drive backup.
- Storage: small changes in Cloud Firestore, full backups in Cloud Storage, region `europe-west1`. Data compressed before encryption.
- Firebase security rules, App Check, Cloud Functions for cleanup and account deletion.
- **Subscription (changed 2026-12-23, see design D15: needs Plus for everyone from the Plus release):** free for everyone during a launch period (`freeUntil`, 3–6 months after GA; Habitt Plus ships about 1 month after GA), then requires Habitt Plus (which also carries all themes, all extra sounds and new advanced stats). Old app versions show "update to continue" once the date passes. The paywall can be skipped, needs no account and offers store free trials: 1 week on both yearly and monthly. There is no advance warning: when the free period ends, the paywall asks sync users to subscribe; if they don't, server data is deleted after a grace period (30 days if they never paid, 90 days if they ever did), with email notices before and after. Local data on the device is never touched.
- In-app **Delete account**, plus a public web page for deletion requests (Google Play requirement).
- Privacy policy, terms, website and store listing updates.
- **BREAKING (policy, not code):** the app will gate a feature behind a subscription for the first time, and will store (encrypted) user data on our own Firebase project. `CLAUDE.md`, `privacy.md`, `tos.md` and the website must say so.

## Capabilities

### New Capabilities
- `habitt-sync-encryption`: key generation, device pairing, Recovery Code, iCloud Keychain convenience.
- `habitt-sync-realtime`: the Firestore/Storage sync backend, listeners, compaction, backend switching, account deletion.
- `habitt-sync-subscription`: free launch period, subscription entitlement, Habitt Plus paywall, access-ended paywall, grace period and server data deletion.

### Modified Capabilities
<!-- No existing specs in openspec/specs yet. Backup behaviour lives in docs/backup_system.md and is extended, not changed, for Drive/iCloud. -->

## Impact

- **Code:** `lib/services/cloud_storage_adapter.dart`, `lib/providers/backup_provider.dart`, `lib/pages/home_page.dart`, backup widgets/sheets, `restore_choice_dialog.dart`, `sync_settings.dart`, `profile_top_part.dart`, `SupportProvider`/RevenueCat code; new `habitt_sync_adapter.dart`, `habitt_auth_service.dart`, `habitt_key_manager.dart`, `lib/widgets/habitt_sync/*`; all 8 ARB files.
- **New dependencies:** `cloud_firestore`, `firebase_storage`, `firebase_app_check`, `sign_in_with_apple`, `qr_flutter`, `mobile_scanner` (`firebase_messaging` deferred).
- **Backend (new):** `functions/`, `firestore.rules`, `storage.rules`, `firestore.indexes.json`, `firebase.json` updates. Firebase project moves to the Blaze plan.
- **Native:** Sign in with Apple capability, camera permission strings, App Check providers.
- **Docs:** new `docs/realtime_sync.md`; update `docs/backup_system.md`, `docs/support_asks.md` (subscription), `CLAUDE.md`.
- **Legal/store:** `privacy.md`, `tos.md`, `website/index.html`, new `website/delete-account.html`, App Store privacy labels, Play Data Safety, subscription product setup in both stores and RevenueCat.
