# Habitt Sync (real-time sync)

Habitt Sync keeps a user's devices in sync within a few seconds while the app is open. Habits stay end-to-end encrypted: Habitt and Google can't read them. It needs a Habitt account (Google, Apple, or email + password) and is the third option next to Google Drive and iCloud backup, which work as before (see [`backup_system.md`](backup_system.md)).

The account is separate from the sync: logging in turns nothing on (`HabittSyncProvider.logIn`), `turnOn` starts Habitt Sync for the account, and disconnecting or switching to Drive or iCloud keeps the login (`account`). After logging in from the profile, the sheet after buying Plus or the paywall, an account that has a vault and Plus is asked once whether to turn it on here (`offerHabittSync`); with Drive or iCloud on, that is the switch question. Log out and Delete account are only in the profile sheet (`lib/services/account_actions.dart`); see [`backup_system.md`](backup_system.md) § "Drive and the Account".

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
| Log out, delete, deleted elsewhere, name of an account without sync | `lib/services/account_actions.dart` |
| Engine: every rule of one sync | `lib/services/habitt_sync/habitt_sync_engine.dart` |
| Firestore/Storage access (listeners, compare-and-set, `readFreeUntil`, `readDeleteAt`) | `lib/services/habitt_sync/habitt_sync_store.dart` |
| What this device remembers (cursor, reset id...) | `lib/services/habitt_sync/habitt_sync_state.dart` |
| Comparing local vs synced data | `lib/services/habitt_sync/synced_data.dart` |
| Which step the device is at (signed out, no vault, needs key, ready, error) | `lib/providers/habitt_sync_provider.dart` |
| Runs the engine under `BackupProvider`'s sync lock, new-day check and merge | `lib/providers/backup_provider_habitt_sync.dart` |
| UI | `lib/pages/other_pages/habitt_account_page.dart`, `lib/widgets/habitt_sync/` |
| Server | `firestore.rules`, `storage.rules`, `firestore.indexes.json`, `functions/` (europe-west1) |

## Security model

- **Keys:** a key bundle (data key + keypair) is generated on the first device, stored in the platform keystore (iPhone/iPad also in iCloud Keychain, used only if it matches `users/{uid}/public/keys`) and wrapped with a **Recovery Code** (`meta/keyRecovery`). No PIN (D9). An existing vault is never overwritten; only "Start over" replaces keys (`keyVersion` + 1).
- **Payloads:** gzip, then AES-256-GCM (`compressed: true` in the envelope). Readable on the server: account ID, email, sign-in method, device IDs/platform/app version/last seen, size and time of each change, public keys.
- **Name and photo** travel inside the encrypted payloads ([`backup_system.md`](backup_system.md) § "Name and Photo"). Only for an account with no sync option on, the name is also the Firebase display name, which we can read; it is never sent while logged out or with a sync option on, and never replaces a name on the device.
- **Decisions** made in Insights and the goal check-in travel inside the encrypted payloads too ([`backup_system.md`](backup_system.md) § "Decisions"). The rules and functions don't know about them.
- **Pairing:** QR (`habitt://pair?v=1&sid&pub&s`, secret never touches the server) or an 8-character code with a commitment step and a 6-digit check that must be confirmed on both devices. Steps and fields are enforced by `firestore.rules`. Formats are pinned by `test/fixtures/habitt_sync_vectors.dart`; change one and the vectors break on purpose.
- **Removed devices:** every linked device can remove any other one from the list (there is no owner device). The removed one disconnects on its next sync. It is only removed from the list (D7) and still holds the keys.
- **App Check** is in monitor mode; `ENFORCE_APP_CHECK` in `functions/src/index.ts` and the console enforcement are flipped at GA.

## Server layout (`users/{uid}/...`)

- `sync/metadata`: the **head**, encrypted `{resetId, backupId, supersedes}`; replaced only if unchanged since read.
- `backups/*`: full backups (Storage); `deltas/*`: changes since (inline up to 750 KiB, else Storage; above 5 MiB a new full backup). Items with another `resetId` are ignored.
- `devices/*`, `public/keys`, `meta/keyRecovery`, `pairing/*` (expires after 5 min).
- `meta/access`: Habitt Plus status `{active, expiresAt, everPaid, checkedAt}`, written by the server only (`functions/src/access.ts`).
- `config/sync.freeUntil` (timestamp, set in the console): see Access.
- TTL: `deltas.expiresAt` (7 days) and `pairing.expiresAt`.
- Functions: `revenueCatWebhook` and `refreshPlusAccess` and `dailyRetention` (see [habitt_plus.md](habitt_plus.md)), `deleteUserAccount` (recent login required, revokes Sign in with Apple), `onDeltaDeleted`, `onBackupDeleted`, `cleanupDeletedUser` (1st gen). Access hook `hasSyncAccess(uid)` in both rules files gates writes only (never deletes, keys or pairing). Document IDs for deltas/backups/pairing must match `[A-Za-z0-9_-]{1,64}`.

## One sync

1. Read deltas since the cursor (server time, 1 minute overlap), **then** the head.
2. Other `resetId`: download everything, make a local backup, replace local data.
3. Otherwise upload local changes (1.5 s debounce), take the backup if it has more than the seen deltas, merge the deltas.

While the app is open, listeners on the head and deltas start a sync (detached in the background, a full look on resume). No periodic poll while they work, no overlay for live changes. Compaction at 50 deltas or a 3-day-old backup, under a 2-minute lease; 3 backups are kept. With no delta left it only runs when something is newer than the backup: habits, days or decisions (`HabittSyncLocal.decisionsChangedAt`).

## First sync (which data to keep)

| Here | Habitt Sync | Result |
|---|---|---|
| anything | nothing | upload |
| empty | has data | download |
| has data | no habits/history yet | upload |
| same data | has data | join |
| different | has data | ask: keep both / Habitt Sync / this phone |

"This phone" writes a new `resetId`; other devices replace their data (unsent changes included). A local backup is written before anything is replaced (`AutoBackupService`, newest 5). A local import/restore that overwrites counts as "This phone".

Name and photo never raise the question. Habitt Sync's win when joining, except with "This phone".

Decisions never raise it either. "Keep both" merges them, "Habitt Sync" replaces those here (older data without any: those here stay for the habits there are), "This phone" uploads them. The local backup made before contains them.

## Access (Habitt Plus)

Habitt Sync is part of [Habitt Plus](habitt_plus.md). Who had it set up before keeps it without Plus until `config/sync.freeUntil`.

- **App:** starting with it (signed out or no vault, and switching from Drive/iCloud) opens the paywall first (`openHabittSync`, `switchToHabittSync`). A set-up account stays reachable without Plus, to turn it off or delete it. When the store surely reports no Plus (`SyncAccess.isLocked`), a run first looks at `freeUntil` (read at most once an hour, `_isPausedWithoutPlus`). Before that date it syncs as usual; `showHabittSyncFreeUntilDialog` says the date once (`habitt_sync_free_notice` keeps which one) and the card shows it. After it, the run stops: listeners off, state idle, `habitt_sync_ended` set. Offline or unknown never counts as "no Plus".
- **Told once:** `habitt_sync_ended_dialog.dart`, then a line on the status card (`habitt_sync_hero.dart`). Both lead to the paywall. Computers have no store, so there the text says to subscribe on the phone. The pref clears when a write succeeds.
- **Server:** `hasSyncAccess(uid)` in both rules files lets writes through while `users/{uid}/meta/access` is active (one hour of slack after `expiresAt`) **or** `config/sync.freeUntil` is missing or in the future. App versions from before Plus have no notice and show "Update Habitt to continue using it" once writes are rejected after that date. **That date is what ends free sync, and what starts the time to deletion for everyone without Plus.**
- **Just bought:** the app calls `refreshPlusAccess`, then syncs. A rejected write while the store says Plus is active does the same and retries with the usual backoff; the user only hears about it after three failures.
- **Afterwards:** the daily job `dailyRetention` deletes the synced data 30 days after access ended (90 for who ever paid) and emails about it first; see [habitt_plus.md](habitt_plus.md#deleting-synced-data-and-the-emails). The app reads the date from `users/{uid}/meta/notices` (`readDeleteAt`). A device that comes back later finds no vault and sets sync up again from its local data.

## Errors

Undecryptable changes are skipped and never deleted. Offline is an error with "Last synced ..." on the card; changes go up when back online (retry backoff 15 s doubling, max 7 steps). Everything else is logged by type only.

## Testing

`flutter test test/providers/habitt_sync_two_devices_test.dart` (two simulated devices), `test/services/` for crypto/pairing, and `cd functions && npm test` for rules and functions (Firebase emulator). The manual two-phone checklist is in `design.md` ("Trying the sync on two phones").

## Linked devices and Health

While Habitt Sync runs, `BackupProvider._followLinkedDevices` watches `users/{uid}/devices` (server-confirmed lists only) and hands the ids to `SyncDevicesProvider.setLinked`, which leaves every other device out of "Health sync from". The ids are kept on the device for offline starts and dropped when sync stops. See [`health_sync.md`](health_sync.md).
