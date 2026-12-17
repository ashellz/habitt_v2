# Habitt Sync (real-time sync)

Habitt Sync keeps a user's devices in sync within a few seconds while the app is open. Habits stay end-to-end encrypted: Habitt and Google can't read them. It needs a Habitt account (Google, Apple, or email + password) and is the third option next to Google Drive and iCloud backup, which work as before (see [`backup_system.md`](backup_system.md)).

Decisions and phase notes live in `openspec/changes/add-habitt-sync/` (`design.md` wins over `realtime_sync_plan.md`, the original plan). Owner tasks (consoles, stores, legal) are in ClickUp, list "Habitt".

**Maintenance rule:** any change to Habitt Sync (keys, pairing, server layout, rules, functions, access/free period, UI flow) must also update this file and, for Drive/iCloud-visible effects, `backup_system.md`.

## Feature flag

`kHabittSyncEnabled` (`lib/config/feature_flags.dart`, `--dart-define=HABITT_SYNC=false` turns it off, default on). Off: no Firestore/App Check start-up, the provider isn't registered, nothing shows. Web can't use it yet (`gzip` from `dart:io`).

## Code map

| Area | Where |
|---|---|
| Sign-in (Google, Apple with nonce, email), linking, re-auth | `lib/services/habitt_auth_service.dart` |
| Key bundle, Recovery Code wrap/unwrap, public keys | `lib/services/habitt_key_manager.dart`, `lib/services/habitt_sync/{habitt_crypto,habitt_key_bundle,recovery_code,key_storage,vault_store}.dart` |
| Pairing (QR, short code + 6-digit check) | `lib/services/habitt_sync/{pairing,pairing_store}.dart` |
| Engine: every rule of one sync | `lib/services/habitt_sync/habitt_sync_engine.dart` |
| Firestore/Storage access (listeners, compare-and-set, `readFreeUntil`) | `lib/services/habitt_sync/habitt_sync_store.dart` |
| What this device remembers (cursor, reset id...) | `lib/services/habitt_sync/habitt_sync_state.dart` |
| Comparing local vs synced data | `lib/services/habitt_sync/synced_data.dart` |
| Which step the device is at (signed out, no vault, needs key, ready, error) | `lib/providers/habitt_sync_provider.dart` |
| Runs the engine under `BackupProvider`'s sync lock, new-day check and merge | `lib/providers/backup_provider_habitt_sync.dart` |
| UI | `lib/pages/other_pages/habitt_account_page.dart`, `lib/widgets/habitt_sync/` |
| Server | `firestore.rules`, `storage.rules`, `firestore.indexes.json`, `functions/` (europe-west1) |

## Security model

- **Keys:** a key bundle (data key + keypair) is generated on the first device, stored in the platform keystore (iPhone/iPad also in iCloud Keychain, used only if it matches `users/{uid}/public/keys`) and wrapped with a **Recovery Code** (`meta/keyRecovery`). No PIN (D9). An existing vault is never overwritten; only "Start over" replaces keys (`keyVersion` + 1).
- **Payloads:** gzip, then AES-256-GCM (`compressed: true` in the envelope). Readable on the server: account ID, email, sign-in method, device IDs/platform/app version/last seen, size and time of each change, public keys.
- **Pairing:** QR (`habitt://pair?v=1&sid&pub&s`, secret never touches the server) or an 8-character code with a commitment step and a 6-digit check that must be confirmed on both devices. Steps and fields are enforced by `firestore.rules`. Formats are pinned by `test/fixtures/habitt_sync_vectors.dart`; change one and the vectors break on purpose.
- **Removed devices** are only removed from the list (D7); they still hold the keys.
- **App Check** is in monitor mode; `ENFORCE_APP_CHECK` in `functions/src/index.ts` and the console enforcement are flipped at GA.

## Server layout (`users/{uid}/...`)

- `sync/metadata`: the **head**, encrypted `{resetId, backupId, supersedes}`; replaced only if unchanged since read.
- `backups/*`: full backups (Storage); `deltas/*`: changes since (inline up to 750 KiB, else Storage; above 5 MiB a new full backup). Items with another `resetId` are ignored.
- `devices/*`, `public/keys`, `meta/keyRecovery`, `pairing/*` (expires after 5 min).
- `config/sync.freeUntil` (timestamp, set in the console, only ever moved later): end of the free period.
- TTL: `deltas.expiresAt` (7 days) and `pairing.expiresAt`.
- Functions: `deleteUserAccount` (recent login required, revokes Sign in with Apple), `onDeltaDeleted`, `onBackupDeleted`, `cleanupDeletedUser` (1st gen). Access hook `hasSyncAccess(uid)` in both rules files gates writes only (never deletes, keys or pairing). Document IDs for deltas/backups/pairing must match `[A-Za-z0-9_-]{1,64}`.

## One sync

1. Read deltas since the cursor (server time, 1 minute overlap), **then** the head.
2. Other `resetId`: download everything, make a local backup, replace local data.
3. Otherwise upload local changes (1.5 s debounce), take the backup if it has more than the seen deltas, merge the deltas.

While the app is open, listeners on the head and deltas start a sync (detached in the background, a full look on resume). No periodic poll while they work, no overlay for live changes. Compaction at 50 deltas or a 3-day-old backup, under a 2-minute lease; 3 backups are kept.

## First sync (which data to keep)

| Here | Habitt Sync | Result |
|---|---|---|
| anything | nothing | upload |
| empty | has data | download |
| has data | no habits/history yet | upload |
| same data | has data | join |
| different | has data | ask: keep both / Habitt Sync / this phone |

"This phone" writes a new `resetId`; other devices replace their data (unsent changes included). A local backup is written before anything is replaced (`AutoBackupService`, newest 5). A local import/restore that overwrites counts as "This phone".

## Free period and access

Free for everyone until `config/sync.freeUntil`. When a write is rejected (`permission-denied`/`unauthorized`) and `freeUntil` has passed, the app shows "Habitt Sync is now part of Habitt Plus. Update Habitt to continue using it." once as a dialog (`habitt_sync_ended_dialog.dart`) and as a line on the status card (`habitt_sync_hero.dart`); the `habitt_sync_ended` pref remembers it and clears when a write succeeds. Any other rejection shows the generic sync error. The paywall, `plus` entitlement, access rules, retention (30/90 days) and notice emails are specified in `design.md` D4/D13/D14 and openspec section 5; they ship in the next version, at least 30 days before `freeUntil`.

## Errors

Undecryptable changes are skipped and never deleted. Offline is an error with "Last synced ..." on the card; changes go up when back online (retry backoff 15 s doubling, max 7 steps). Everything else is logged by type only.

## Testing

`flutter test test/providers/habitt_sync_two_devices_test.dart` (two simulated devices), `test/services/` for crypto/pairing, and `cd functions && npm test` for rules and functions (Firebase emulator). The manual two-phone checklist is in `design.md` ("Trying the sync on two phones").
