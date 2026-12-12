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

- [ ] 1.1 Add packages: `cloud_firestore`, `firebase_storage`, `firebase_app_check`, `sign_in_with_apple`, `qr_flutter`, `mobile_scanner` (check Firebase version alignment)
- [ ] 1.2 `lib/services/habitt_auth_service.dart`: Google identity-only, Apple (nonce), email + password, verification, reset, linking, re-auth
- [ ] 1.3 `lib/services/habitt_key_manager.dart`: key bundle generation/storage, Recovery Code encode/decode + wrap/unwrap, public keys upload
- [ ] 1.4 Pairing state machine: QR flow and short code + 6-digit check
- [ ] 1.5 Local PIN lock for the Habitt Sync key (no server calls)
- [ ] 1.6 iCloud Keychain convenience (D3) — only if small; else note follow-up
- [ ] 1.7 UI: sign-in sheet, Recovery Code sheet, show QR / scan QR / enter code sheets, "Unlock Habitt Sync" prompt
- [ ] 1.8 Native: camera usage strings (iOS/macOS), Android camera permission, Sign in with Apple entitlement
- [ ] 1.9 Unit tests: wrap/unwrap round trip, wrong code, tampered pairing, 6-digit match
- [ ] 1.10 On the live project, delete a test account with `deleteUserAccount` (one Apple user too) and confirm its Firestore, Storage and Auth data are gone and the Apple grant is revoked

## 2. Sync engine

- [ ] 2.1 Extend `CloudStorageAdapter` (`RemoteChangeEvent`, `watchRemoteChanges`, capability flags, `deleteBatch`, `countDeltas`); Drive/iCloud overrides
- [ ] 2.2 `lib/services/habitt_sync_adapter.dart`: listeners, in-memory delta buffer, server-time cursor, 750 KiB spill, `count()`, compaction lease, timeouts
- [ ] 2.3 Gzip-before-encrypt option in `BackupService` (`compressed` flag, backward compatible)
- [ ] 2.4 `BackupProvider`: `BackupBackend.habittSync`, `SyncMode.realtimeDelta`, remote change handling, 1.5 s debounce, no periodic timer while listener healthy, capability-driven key sync / TTL sweep / device list, compaction skip
- [ ] 2.4a Errors: a rejected write (Firestore/Storage `permission-denied`, e.g. a rules mismatch) shows the existing generic sync error and is logged; no special UI. Phase 5 adds its own "access ended" message for writes rejected by the access check
- [ ] 2.5 `home_page.dart`: detach/attach listeners on pause/resume, no overlay for live deltas
- [ ] 2.6 Backend switching flows (Drive/iCloud ↔ Habitt Sync) and restore choice dialog with backend enum
- [ ] 2.7 Backup sheet UI: Habitt Sync card (behind flag), signed-in section, paired devices, disconnect, Delete account
- [ ] 2.8 `sync_settings.dart`, `profile_top_part.dart` updates
- [ ] 2.9 Append l10n keys to all 8 ARB files, `flutter gen-l10n`
- [ ] 2.10 Tests: adapter with fake Firestore, `BackupProvider` concurrency, Drive/iCloud regression; manual two-device test

## 3. Docs, legal, beta

- [ ] 3.1 `docs/realtime_sync.md`; update `docs/backup_system.md`; add Habitt Sync section + maintenance rule to `CLAUDE.md`; fix "no server-side data collection" line
- [ ] 3.2 Feature flag (`kHabittSyncEnabled` + Remote Config rollout)
- [ ] 3.3 Draft `privacy.md`, `tos.md`, website copy and `website/delete-account.html` for owner review (owner tasks in ClickUp)
- [ ] 3.4 Beta builds to TestFlight and Play internal track; collect error rate and usage numbers

## 4. GA (free period)

- [ ] 4.1 Switch App Check to enforced
- [ ] 4.2 Set `freeUntil` in server config (about 1 month after GA); no "free until" label in the app
- [ ] 4.3 Gradual rollout 10 → 50 → 100 %

## 5. Subscription (ship ≥ 30 days before `freeUntil`)

- [ ] 5.1 RevenueCat: anonymous app user ID before sign-in, `Purchases.logIn(firebaseUid)` when signed in; `plus` entitlement check in the app
- [ ] 5.2 Cloud Function: RevenueCat webhook → `users/{uid}/access` (active, expiresAt, accessEndedAt); a lifetime purchase sets active with no expiry
- [ ] 5.3 Rules: allow Habitt Sync writes only if before `freeUntil` or access active
- [ ] 5.4 Paywall per D9 (skippable, no account, plans side by side with the trial on each: yearly 1 month, monthly 1 week, lifetime; shown once after onboarding, then only on tapping a Plus feature) and the access-ended paywall for sync users (no advance notices, see D4) — respecting the support-ask budget where it applies
- [ ] 5.5 Scheduled function: delete server data 30 days after access ended (keep Auth user)
- [ ] 5.6 Update `docs/support_asks.md`, `CLAUDE.md` (feature gating), `tos.md` auto-renew terms
- [ ] 5.7 End-to-end test in a test Firebase project with sandbox purchases
