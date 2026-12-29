## Context

Habitt is local-first (Hive). Sync today goes through `BackupProvider` + `CloudStorageAdapter` to Google Drive or iCloud: encrypted full backups (v2) and deltas (v3) merged with `Habit.merge` / `mergeDaySnapshot`. See `docs/backup_system.md`.

The full technical design (data model, security rules text, Cloud Functions pseudo-code, cost model, the 10 `BackupProvider` assumptions that change) is in [`docs/realtime_sync_plan.md`](../../../docs/realtime_sync_plan.md). This file records **what was decided** and **what each phase must deliver**. Where this file and the plan differ, this file wins.

## Goals / Non-Goals

**Goals:**
- Changes on one open device visible on the user's other open devices in about 2–3 s, across iOS, Android, macOS and web.
- We (and Google) cannot read habit data: end-to-end encryption, keys only on the user's devices or wrapped by their Recovery Code.
- Reuse the existing sync engine and backup formats; Drive and iCloud behave exactly as before.
- Paid subscription after a free launch period, with no loss of local data.

**Non-Goals (v1):**
- Background delivery while the app is closed (no FCM push in v1, see D2).
- Shared Habits / friends (design only keeps public keys ready, plan §7).
- Changing how Drive or iCloud store their keys.
- Strict server-side blocking of a removed/stolen device (see D7).

## Decisions (owner, 2026-12-10)

**D1. Compress before encrypting — yes.** Habitt Sync payloads use gzip then AES-GCM, envelope flag `compressed: true`. Drive/iCloud stay uncompressed for compatibility. Roughly halves the bill.

**D2. FCM wake pushes — later.** Not in v1. Listeners deliver the promise while the app is open; closed devices catch up on open. Revisit with Shared Habits or if widgets need fresher data. Do not add `firebase_messaging`, `onDeltaCreated`, APNs push setup in v1.

**D3. iCloud Keychain sync of the key bundle — do it in Phase 1 if it stays small.** Assessment: small (about half a day). Store the Habitt Sync bundle with `synchronizable: true` under a uid-specific key; on a new Apple device, use a found bundle only if its public key matches `users/{uid}/public/keys`; on disconnect, delete only this device's local state, not the synced item, unless the user resets the vault. If it grows past that (e.g. keychain edge cases on macOS), ship with `synchronizable: false` and note it as a follow-up.

**D4. Pricing — free launch period, then subscription.** (Changed by D15.) Free for everyone until a server-set `freeUntil` date, set at GA to 3–6 months out (owner, 2026-12-15; it was "about 1 month after GA" on 2026-12-12). A far date is safe: Habitt Plus ships within about a month of GA, long before it, and no app version keeps free real-time sync for good. The date lives in server config and may be moved later, never earlier. **The GA build must already handle the end:** when a write is rejected because `freeUntil` has passed, it shows "Habitt Sync is now part of Habitt Plus. Update Habitt to continue using it." (no price or date, that build cannot sell Plus). After that Habitt Sync needs Habitt Plus (entitlement `plus`, see D13), which also carries other features. No advance notice and no "free until" label: the app does not announce that sync will become paid. When access ends, the app shows the paywall, which explains that real-time sync costs money to run and now needs Habitt Plus, and asks the user to subscribe to keep using it. After access ends: sync stops and server data is kept for a grace period (30 days if the user never paid, 90 days if they ever did), then deleted by a scheduled function. Notices are in D14. Local data never deleted. This is the first feature gate in the app: update `CLAUDE.md` ("no feature gating") and `docs/support_asks.md`.

**D5. Firebase region `europe-west1`, Blaze plan.** Done by owner (2026-12-10): project is on Blaze; Firestore `(default)` database is Native mode in `europe-west1` (an empty Datastore-mode database in `eur3` was replaced); defaults kept (no scheduled backups, PITR off, Google-managed key). Storage uses the existing `habit-tracker-df84b.appspot.com` bucket, which is in the **EU multi-region**: kept as is, no new bucket. Cloud Functions deploy to `europe-west1`. Budget alert currently $10 (alerts at $5/$9/$10) for development; raise it before the beta (Phase 3).

**D6. Pairing: QR and 8-char code + 6-digit check both in Phase 1**, so desktop and web work from day one.

**D7. Removed devices — keep it simple.** Removing a device deletes its device document (list cleanup). We do not add extra security-rule checks to block a removed device that is still signed in. Accepted trade-off for a habit tracker; revisit only if users ask. (The optional "Rotate encryption key" action from the plan is also out of v1.)

**D8. Account deletion.** In-app Delete account (callable function `deleteUserAccount`) **and** a simple public page `website/delete-account.html` (Google Play requires a web link for any app that lets users create an account; the page can just explain the in-app steps and give an email address for requests).

**D9. No PIN for Habitt Sync (2026-12-12).** Linking by QR or code, the Recovery Code and the phone's own lock are enough for habit data, and a PIN adds a step on every app start. The PIN stays for Google Drive, iCloud and local backups, unchanged.

**D10. Phase 1 screens are placeholders (2026-12-12).** The owner's Figma designs for login, sign up and forgot password replace the sign-in sheets, and the rest gets redesigned with the app's default components. Full list of screens, Figma nodes and rules: [`ui.md`](ui.md). Password reset stays in the browser (Firebase's page behind the emailed link) in v1.

**D11. Backup & Sync becomes a choice between three options (2026-12-13).** Habitt Sync is the attractive card on top, Google Drive and iCloud are simpler cards below. Little text, each card explains itself. Each card shows what it needs: Habitt Sync needs an account, the others only a connected Google Drive or iCloud. Choosing Habitt Sync opens the login page. Details: `ui.md` → "Choosing a sync option".

**D12. First sync: the user picks what to keep (owner, 2026-12-13).** Same three choices as Drive and iCloud: merge, use the synced data, use this phone's data. Phase 1 only links devices, no habits are sent yet; this is built in Phase 2 (tasks 2.6, 2.6a, 2.6b).

| Habitt Sync has | This phone has | What happens |
|---|---|---|
| Nothing | Nothing or data | No question. Uploads a full backup right after set-up |
| Data | Nothing | No question. Downloads everything |
| Data | The same data | No question. Starts syncing |
| Data | Different data | Asks "Which data do you want to keep?". Nothing syncs until the user answers, and it asks again on the next app open |

- **Keep both** (preselected): existing merge logic, then a full upload.
- **Habitt Sync:** replaces the data on this phone, after a confirmation.
- **This phone:** replaces the synced data, after a confirmation that says the other linked devices change too.
- **"This phone" must not be undone by the other device.** With Drive, the other devices merge the new backup, so their old habits can come back. Here the replacement writes a new random `resetId` into the encrypted `sync/metadata` payload (no rules change needed). A device that sees an unknown `resetId` drops its unsent changes and replaces its data with that backup instead of merging.
- Before a phone's data is replaced, on either side, the app saves a local backup file, so a wrong choice can be undone from Local Backups.
- The habit count and last change of the synced data also go into the encrypted metadata, so the question can show them without downloading the backup.

**D13. Habitt Plus paywall and trials (owner, 2026-12-12).** Habitt Sync is part of one paid tier, **Habitt Plus**, together with **all themes**, **all extra notification sounds**, **new advanced stats** (only new ones, current stats stay free) and later Shared Habits. One RevenueCat entitlement `plus` with three products: 2.99 € a month, 19.99 € a year and 39.99 € lifetime (one-time purchase; owner 2026-12-15, replaces the 49.99 € one-time support product, was 24.99 €).
- **Always free:** core habit tracking, widgets, local export/backup, Drive and iCloud backup/sync, the tutorial and deleted-habits restore.
- **Trials are store trials only:** both the yearly and the monthly plan have a 1-week free trial (introductory offers in App Store Connect, free-trial offers on the Google Play base plans). Lifetime has none. Apple gives each person one introductory offer per subscription group, so someone who used one trial gets no second trial on the other plan. A 1-week trial is long enough to feel the value of Plus without delaying revenue by a month, and a reminder email goes out before it ends (owner, 2026-12-18).
- **The paywall can be skipped and needs no Habitt account.** RevenueCat uses an anonymous ID until the user signs in, then `logIn(uid)`. Plans are shown side by side with the trial written on each plan; no trial on/off toggle (Apple has rejected those since January 2026).
- **When it shows:** once at the end of onboarding, then only when the user taps a Plus feature, plus the access-ended paywall in D4. It does not reappear on its own.
- **Users who skip** keep the free app. There is no app-side free week or other trial outside the stores.
- **Nobody gets free Plus**, existing users included: they see the same paywall, the only trials are the store trials for people who choose to subscribe, and the existing themes and extra sounds are locked for everyone too (owner 2026-12-15).
- **Rollout:** real-time sync ships first, free for everyone; Habitt Plus and the paywall ship in the next version, about 1 month after GA, well before `freeUntil` (3–6 months after GA, see D4).

**D14. Notices and retention (owner, 2026-12-15).** Access ends either when `freeUntil` passes without a subscription or when a subscription expires (RevenueCat `EXPIRATION` or `REFUND`; cancelling only turns off auto-renew and changes nothing until the paid period ends; billing retries keep access until the store reports expiry; lifetime never expires).
- **Retention:** server data is kept 30 days after access ended for users who never paid, 90 days for users who ever paid (`everPaid` on `users/{uid}/access`). Server data is only a copy: every device keeps its local data, Drive/iCloud/local backup stay free, and resubscribing before deletion resumes sync with nothing lost.
- **Emails** are transactional account notices, sent from a scheduled Cloud Function through Resend, once each (the sent notices are recorded on `users/{uid}/access`), only to users who have data on the server, and never after they subscribed, turned sync off or deleted the account. The function skips accounts with no email. Sign in with Apple relay addresses may not receive them; the in-app paywall covers those users.
  - **End of the free period (never paid):** about 14 days before `freeUntil` (heads-up, active sync users only); day 0 (access ended, deletion date, update or subscribe); day 23 (7 days before deletion).
  - **Lapsed subscription (ever paid):** day 0 (Plus ended, deletion date, resubscribe); day 60 (30 days before deletion); day 83 (7 days before deletion).
  - Cancelling sends no email: the stores already do, and the app shows "Plus ends on DATE" in the subscription area.
- The privacy policy, terms and store disclosures say the account email is used for these notices.

**D15. Habitt Sync needs Plus from the Plus release, with a notice (owner, 2026-12-23).** Replaces "free until `freeUntil`" in D4. Starting with Habitt Sync needs Plus right away. Who has it set up already keeps syncing without Plus until `freeUntil`, in the new version as well as in older ones; first this was "locked as soon as the app is updated", changed the same day because people should be told first. The app says it once in a dialog (again when the date moves), shows "Free until DATE" on the Habitt Sync card, and the 14-day email goes out too.
- **The date:** April 30, 2027 is what the published texts name as the end. With the Plus release the owner moves `freeUntil` to 15 to 20 days later. This goes back on the published date, not on the promised notice; `tos.md`, `privacy.md`, the README and the website are changed on the same branch and go live with it.
- **Themes and sounds (owner, 2026-12-23):** picking a theme other than Habitt green or a numbered sound needs Plus. One that is already in use keeps working, also after Plus ends. Replaces "the existing themes and extra sounds are locked for everyone too" in D13.
- **Access document:** `users/{uid}/meta/access` `{active, expiresAt, everPaid, checkedAt}` (D14 and the tasks said `users/{uid}/access`). When access ended is `expiresAt`; the retention job also has to cover people who never had Plus.

**D17. Trial on the yearly plan only (owner, 2026-12-23).** 1 week on yearly, none on monthly and lifetime. Replaces the trial on both plans in D13. The paywall shows the trial as a pill on the plan that has one.

**D18. Emails through Gmail for now (owner, 2026-12-23).** Habitt has no domain and Resend needs one, so the emails in D14 go out through a free Gmail account of Habitt's own. Replaces Resend in D14 until there is a domain. The sender address is a Gmail one and there is a daily limit; what doesn't fit goes out the next day.

**D16. Deletion and emails as built (2026-12-23).** `dailyRetention` (`functions/src/retention.ts`), rules in `docs/habitt_plus.md`. Where it differs from D14:
- The days count from when the job first saw that access ended (`users/{uid}/meta/notices` `endedAt`), and never before `freeUntil` has passed. A wrong or back-dated `freeUntil` can't delete anything at once.
- The last email always goes out at least 7 days before the deletion; if emails fail, the deletion waits. Accounts we don't email (sync turned off, no confirmed address) are deleted on time without one.
- Sent notices are on `meta/notices`, not on the access document.
- **Renewal email** (owner's ClickUp task, 48 hours before a trial or period ends): 2 to 3 days before, as the job runs once a day; not for cancelled, lifetime or billing-problem subscriptions, nor for people who bought Plus without a Habitt account, whose address we don't have.
- Emails are plain text and English only: the server doesn't know the language.

## Phases

Each phase ends with its exit check passed. Phases 0–2 are code/infra; the owner's console and store work is tracked in ClickUp (list "Habitt").

| Phase | Covers | Must deliver | Exit check |
|---|---|---|---|
| **0. Infrastructure** (~3–4 days) | Firebase project, rules, cleanup functions | Blaze + budget alerts; Firestore + Storage in `europe-west1`; `firestore.rules`, `storage.rules`, indexes, TTL on `deltas.expiresAt` and `pairing.expiresAt`; functions `deleteUserAccount`, `onDeltaDeleted`, `onBackupDeleted`, `cleanupDeletedUser`; App Check in monitor mode; Auth providers Google/Apple/Email enabled; emulator test suite for rules | Rules tests green (other user, oversized, no-access writes denied); deleting a test account removes all its Firestore and Storage data |
| **1. Sign-in, keys, pairing** (~1.5–2 wks) | `HabittAuthService`, `HabittKeyManager`, pairing UI | Google (identity only) / Apple / email sign-in, linking, password reset, re-auth; key bundle generation; Recovery Code screen, wrap/unwrap; QR pairing + short code with 6-digit check; iCloud Keychain convenience (D3); crypto unit tests with fixed vectors | iPhone + Android pair by QR and by code; Recovery Code restore works; tampered pairing rejected |
| **2. Sync engine** (~2–2.5 wks) | `HabittSyncAdapter`, `BackupProvider` integration, UI | `CloudStorageAdapter` extensions (`watchRemoteChanges`, capability flags, `deleteBatch`, `countDeltas`); adapter with listeners, server-time cursor, 750 KiB spill to Storage, gzip, compaction lease + skip; `BackupBackend.habittSync`, `SyncMode.realtimeDelta`, 1.5 s debounce, no overlay for live deltas, listener detach/attach on pause/resume; backend switching; paired devices sheet; redesign of the Phase 1 screens (D10, `ui.md`); Delete account; l10n keys appended to all 8 ARB files | Toggle on iPhone shows on Android in < 3 s; offline edits merge; compaction and restore dialog verified; `flutter test` + `flutter analyze` green; Drive and iCloud regression pass |
| **3. Docs, legal, beta** (~1–1.5 wks + 2 wks beta) | Everything needed before strangers use it | `docs/realtime_sync.md` (+ maintenance rule in `CLAUDE.md`), `docs/backup_system.md`; `privacy.md`, `tos.md`, website copy, `delete-account.html`; feature flag (`kHabittSyncEnabled` + Remote Config); TestFlight + Play internal beta (50–200 testers) | 2+ weeks beta, sync error rate < 0.5 %, App Check verified traffic > 99 %, real usage close to cost estimate |
| **4. GA (free period)** (~1 wk incl. review) | Public launch | Enforce App Check; App Store privacy labels + Play Data Safety updated; set `freeUntil` 3–6 months out; ship the "update to continue" message for rejected writes after it; gradual rollout 10 → 50 → 100 % | Stable on iOS, Android, macOS, web; billing within alerts |
| **5. Subscription** (must ship ≥ 30 days before `freeUntil`) | Paid access | Store products + RevenueCat entitlement; `Purchases.logIn(uid)`; RevenueCat webhook → Cloud Function writes `users/{uid}/access`; rules check access; paywall (D13), shown to sync users when access ends; scheduled function deleting data 30 days after access ends; update `docs/support_asks.md`, `CLAUDE.md`, `tos.md` (auto-renew terms) | Test subscriber syncs after `freeUntil`; test non-subscriber sees the access-ended paywall, is blocked, and is deleted after grace in a test project |
| *Later* | Not v1 | FCM wake pushes (D2), Shared Habits, optional "stronger privacy" mode for Drive, key rotation, removed-device blocking (D7) | — |

## Phase 0 notes (2026-12-10)

Where the Phase 0 code differs from the plan (§4, §8, §9) beyond decisions D2/D7:

- **Access hook:** `hasSyncAccess(uid)` (in both `firestore.rules` and `storage.rules`) returns `true` today. It gates only creating/updating sync data (`sync/*`, `devices`, `deltas`, `backups`, Storage uploads). Deletes, `public/keys`, `meta/keyRecovery` and `pairing` are never gated, so a user without access can still clean up and set up keys. Phase 5 changes only that function body.
- **Stricter rules than the plan:** document IDs for `deltas`, `backups`, `pairing` must match `[A-Za-z0-9_-]{1,64}` (they become Storage file names); an inline delta's `sizeBytes` must equal its payload length; a pairing update may change only `state`, `pubA`, `nonce`, `ciphertext`, `tag`; a code-mode session needs an 8-char Crockford code and `pubB`, a QR session has neither; `devices.createdAt` is fixed after create; `sync/state` has no `lastPushSentAt` (no FCM).
- **`cleanupDeletedUser` is a 1st-gen function** (`firebase-functions/v1` `auth.user().onDelete`): 2nd gen still has only blocking `before*` auth triggers, no "user deleted" event.
- **Apple revocation:** the app passes a fresh `appleAuthCode` (from re-auth) to `deleteUserAccount`; the function swaps it for a refresh token and revokes it. On Android/web the app also passes `appleWebFlow: true`, because Apple issues that code for the Services ID instead of the bundle ID. Credentials come from one JSON secret `APPLE_SIGN_IN` (`teamId`, `keyId`, `clientId` = bundle ID, `servicesId`, `privateKey`); `{}` means "skip". Revocation failures never block the deletion. `deleteUserAccount` requires a sign-in within the last 5 minutes (`requires-recent-login`).
- **App Check:** `deleteUserAccount` checks and consumes App Check tokens (`consumeAppCheckToken`, so Phase 2 should call it with a limited-use token) but only rejects missing tokens once the `ENFORCE_APP_CHECK` constant in `functions/src/index.ts` is `true` (`false` now; flip and redeploy at GA, task 4.1).
- **TTL policies** are declared in `firestore.indexes.json` (`fieldOverrides` with `ttl: true`, indexing off for `expiresAt`), so they deploy with `firebase deploy --only firestore:indexes`; no separate `gcloud` step.

## Phase 1 notes (2026-12-12)

Everything is behind the compile-time flag `kHabittSyncEnabled` (`lib/config/feature_flags.dart`), on by default since the owner's test week, always off on the web (2.18). Leave it out with `--dart-define=HABITT_SYNC=false`. With it off, no Firestore / App Check start-up runs, the provider isn't registered and nothing shows in the app.

**Where things are:** `lib/services/habitt_auth_service.dart`, `lib/services/habitt_key_manager.dart`, `lib/services/habitt_sync/` (crypto, Recovery Code, vault and pairing stores, pairing roles), `lib/providers/habitt_sync_provider.dart` (which step this device is at), `lib/widgets/habitt_sync/` (sheets). Entry point: a row in the Backup & Sync sheet.

### Pairing protocol (replaces the plan's short-code flow)

**Short code: problem in the plan.** The new device (B) published its public key right away and only six digits were compared. A dishonest server sitting in between could try about a million keys of its own, in seconds, until both screens showed the same digits. The fix is a commitment, so the server has to choose its keys before it can know the digits:

| Step | Who | Writes (`state`) |
|---|---|---|
| 1 | B | `waiting`: `code`, `commitB` = SHA-256 of (uid, session id, pubB). Not pubB itself |
| 2 | A (has the keys, typed the code) | `joined`: `pubA` |
| 3 | B | `revealed`: `pubB`. A checks it against `commitB`, or stops |
| 4 | both | show the six digits; the user confirms on **both** devices |
| 5 | A, after its confirmation | `delivered`: `nonce`, `ciphertext`, `tag` |

An attacker gets one blind 1-in-a-million try per session, and a miss shows as different digits. B has to be confirmed too: with only A confirming, the server could hand B a vault of its own making. B also refuses a session that skips a step or changes a key, and installs nothing unless the bundle matches `public/keys`.

**QR: rechecked, not affected.** `pubB` and a 128-bit secret go from B's screen to A's camera and never touch the server; nothing short is compared. The steps are `waiting` → `delivered`.

`firestore.rules` enforces exactly these steps and fields (34 emulator tests pass). **Deployed by the owner and checked on 2026-12-13:** the live rules match this file.

### Formats (fixed by `test/fixtures/habitt_sync_vectors.dart`, computed independently with Node)

`F[...]` = each field as UTF-8 or raw bytes, prefixed with its length (4 bytes, big endian). AES-256-GCM with a random 12-byte nonce everywhere.

- Recovery Code: 16 random bytes + check byte `SHA256("habitt-recovery-check-v1" ‖ entropy)[0]`, Crockford Base32, 7×4 characters. Wrap key: `HKDF(entropy, salt, "habitt-recovery-v1:" + uid)`; AAD `F[uid, "keyRecovery", keyVersion]`.
- `keySig`: Ed25519 over `F["habitt-public-keys-v1", uid, keyVersion, pubEnc]`.
- Pairing: commitment `SHA256(F["habitt-pair-commit-v1", uid, sid, pubB])`; transcript `SHA256(F["habitt-pair-v1", mode, uid, sid, pubA, pubB])`; digits `HKDF(ecdh, transcript, "habitt-pair-digits-v1", 8 bytes) mod 10^6`; key `HKDF(ecdh ‖ qrSecret, transcript, "habitt-pair-key-v1")`; AAD = transcript.
- QR content: `habitt://pair?v=1&sid=…&pub=…&s=…`.

### Other decisions

- **An existing vault is never overwritten.** Creating a vault is a transaction that fails when other keys are there (writing the same keys again is fine, for a retry). Replacing the Recovery Code checks that the vault is still the same. Only "Start over", after a warning and a newly saved Recovery Code, replaces keys, with `keyVersion` + 1.
- **The Recovery Code stays with the key bundle** on linked devices, so it can be shown again (spec). It isn't inside the copy it unlocks. If it was replaced on another device, this device says so instead of showing an old one.
- **D3 done for iPhone and iPad.** A copy in iCloud Keychain (slot `habitt_sync_keys_icloud_<uid>`) is used only if it matches `public/keys`. macOS left out: it needs the app's keychain group checked on a real Mac. Follow-up. Disconnecting leaves the iCloud copy; deleting the account or starting over removes or replaces it.
- **PIN:** built at first, then removed (D9).
- **One Firebase session for Drive and Habitt Sync.** Habitt Sync never signs in over an existing session, it offers to continue with that account. The pref `habitt_sync_uid` marks that the user turned Habitt Sync on here. Disconnecting keeps the session while Drive uses it. Connecting Drive with a different Google account, or disconnecting Drive, still changes the shared session (`BackupProvider` is unchanged) and turns Habitt Sync off on that device until the user signs in again.
- **Apple revocation:** on iOS/macOS as planned (`appleAuthCode`). On Android/web the Firebase SDK hands the app an access token and not a code, so the app revokes it itself with `FirebaseAuth.revokeAccessToken` before calling `deleteUserAccount`. `appleWebFlow` stays supported by the function but isn't used.
- **Firestore transactions return a conflict instead of throwing it.** On Android the plugin can replace an exception thrown inside a transaction with an "unknown" error (seen against the emulator). Do the same in Phase 2.
- **Not in Phase 1:** writing `devices` documents (2.7) and the "Unlock Habitt Sync" prompt on the home page (2.5); the same prompt is the Habitt Sync sheet itself for now.

### Trying it on two phones (and task 1.10)

1. Build for both phones (Habitt Sync is on by default).
2. Phone 1: profile → Backup & Sync → Habitt Sync → sign in with a **test** account → Set up → save the Recovery Code.
3. Phone 2: sign in with the same account → Link with another device (shows a QR code).
4. Phone 1: Link another device → scan it (the QR code is right on "Unlock Habitt Sync"). Both say "Device linked". For the short code, choose "Use a code instead" on both.
5. Account deletion (1.10): on one phone, Delete account. In the Firebase console check that the user is gone from Authentication, `users/<uid>` from Firestore and `users/<uid>/` from Storage. Repeat with an Apple account on an iPhone, and check that Habitt is gone from iPhone Settings → your name → Sign in with Apple.

## Phase 2 notes (2026-12-14)

Code: `lib/services/habitt_sync/` (`HabittSyncEngine` = all rules, `HabittSyncStore` = Firestore and Storage, `HabittSyncState` = what this device remembers, `synced_data.dart` = comparing data) and `lib/providers/backup_provider_habitt_sync.dart`, which runs the engine under `BackupProvider`'s existing sync lock, new-day check and merge.

**Not an adapter.** The plan wanted `HabittSyncAdapter` behind `CloudStorageAdapter`. That interface is about files with names; Habitt Sync needs listeners, compare-and-set and server times. `_performSync` branches off early when Habitt Sync is on, so Drive and iCloud run the same code as before.

### What is on the server

- `sync/metadata`, the **head**: encrypted `{resetId, backupId, supersedes}`. It alone decides what is valid. It is only replaced if it is still the one that was read (compare-and-set).
- The full backup the head names, plus the deltas written since. Both carry the `resetId` inside the encryption; anything with another `resetId` is ignored.
- All payloads are gzipped, then encrypted with the data key from the key bundle (`compressed: true` in the envelope). Up to 750 KiB a delta is in the document, above that in Storage, above 5 MiB a new full backup is made instead.

### One sync

1. Read the deltas since the cursor (server time, one minute of overlap, known ids skipped), **then** the head. A delta is only deleted after the head points to a backup that has it, so this order can't miss one.
2. Another `resetId`: download everything, back up locally, replace the local data.
3. Otherwise upload local changes, take the backup if it holds more than deltas this device has seen, merge the deltas.

Local changes go up after 1.5 s. While the app is open, listeners on the head and the deltas start a sync; they are detached when it goes to the background and attached on return, with a full look at the server. There is no periodic poll while the listeners work, and no sync pill for live changes.

**Compaction:** at 50 deltas, or when the backup is older than 3 days (deltas expire after 7), one device takes a 2-minute lease, publishes a new full backup and deletes the deltas that are in it. 3 backups are kept.

### First sync (D12)

| Here | Habitt Sync | What happens |
|---|---|---|
| anything | nothing yet | Upload |
| empty | has data | Download, no question |
| has data | set up, but no habits or history yet | Upload, no question |
| same habits and history | has data | Joins, no question |
| different | has data | Asks. Nothing syncs until answered |

- **Keep both** merges and publishes the result. **Habitt Sync** replaces this device. **This phone** publishes a new `resetId`, and every other device replaces its data with it, its changes that weren't uploaded yet included.
- The question is asked once per app start and from the status card. Closing it leaves syncing paused.
- Restoring a local backup, or an import that overwrites, counts as "This phone" (owner, 2026-12-14): it replaces the synced data and every other device follows, without another question. The dialog before the import says so. Only an import that breaks off halfway leads to the question.

### Safety copies

Before habits on a device are replaced, and before either side is dropped or merged after the question, a local backup is written (`AutoBackupService`, app support folder, newest 5 kept). They are listed under Local Backups → "Automatic backups". If it can't be written, nothing is replaced.

### Removing a device, switching

- Removing a device deletes its entry in `devices`. At its next full sync the device notices, turns Habitt Sync off and keeps its habits. This is a courtesy, not a lock (D7): it still has the keys.
- Drive/iCloud → Habitt Sync: the old option is turned off only once this device is linked. Habitt Sync → Drive/iCloud: Habitt Sync is turned off once the new sign-in is authorised. The keys stay on the device, so coming back needs no code.
- Connecting Drive with another Google account still changes the shared Firebase session. Habitt Sync is off by then, so nothing is lost.

### Errors

A change that can't be decrypted is skipped and never deleted by this device. Everything else, `permission-denied` included, shows the generic sync error, is logged by its type and tried again. Offline is an error too, with "Last synced …" on the card; local changes go up when the connection is back. The one exception: a rejected write after `config/sync.freeUntil` has passed shows the "update to continue" message instead (dialog once, then on the card). It is remembered in the `habitt_sync_ended` pref and cleared when a write goes through again.

### Trying the sync on two phones

Build both as usual (Habitt Sync is on by default), use a **test** account and make a local backup first.

1. Phone 1: set up Habitt Sync. The card says "Everything is up to date".
2. Phone 2, no habits: log in, scan its QR code with phone 1 ("Link another device"). The habits appear without a question.
3. Check off a habit on one phone: it shows on the other within about 3 seconds. Then the other way.
4. Airplane mode on phone 2, change something on both, airplane mode off: both end up with both changes.
5. Disconnect phone 2 (Account → Disconnect), add a different habit, link again: "Which data do you want to keep?". Try all three answers.
6. Remove phone 2 from the list on phone 1, reopen Habitt on phone 2: Habitt Sync is off there, its habits are still there.
7. "Switch sync option" → Google Drive and back.

## Risks / Trade-offs

- `backup_provider.dart` (~3,000 lines) is the core state machine → keep Drive/iCloud paths behind capability flags with defaults that change nothing; run existing tests on every step.
- Key loss = data loss on the server → mandatory Recovery Code step; local data is always kept, so the worst case is re-uploading from a device.
- Costs grow with users → budget alerts, compression, single region, subscription after launch period, Remote Config kill switch.
- Firebase prices may change → recheck before GA.
- Store review: Sign in with Apple prominence, account deletion, privacy labels, subscription metadata → checklist in ClickUp.

## Open Questions

- Exact `freeUntil` date: 3–6 months after GA, set once the release date is known. (Name, prices and features: D13.)
- Whether the existing Drive users' Firebase accounts already need the Play web deletion page today (likely yes — Drive sign-in already creates Firebase accounts).
