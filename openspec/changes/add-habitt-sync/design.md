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

**D4. Pricing — free launch period, then subscription.** Free for everyone until a server-set `freeUntil` date, about 1 month after GA (owner, 2026-12-12). After that Habitt Sync needs Habitt Plus (entitlement `plus`, see D9), which also carries other features. No advance notice and no "free until" label: the app does not announce that sync will become paid. When access ends, the app shows the paywall, which explains that real-time sync costs money to run and now needs Habitt Plus, and asks the user to subscribe to keep using it. After access ends: sync stops, server data kept 30 days, then deleted by a scheduled function. Local data never deleted. This is the first feature gate in the app: update `CLAUDE.md` ("no feature gating") and `docs/support_asks.md`.

**D5. Firebase region `europe-west1`, Blaze plan.** Done by owner (2026-12-10): project is on Blaze; Firestore `(default)` database is Native mode in `europe-west1` (an empty Datastore-mode database in `eur3` was replaced); defaults kept (no scheduled backups, PITR off, Google-managed key). Storage uses the existing `habit-tracker-df84b.appspot.com` bucket, which is in the **EU multi-region**: kept as is, no new bucket. Cloud Functions deploy to `europe-west1`. Budget alert currently $10 (alerts at $5/$9/$10) for development; raise it before the beta (Phase 3).

**D6. Pairing: QR and 8-char code + 6-digit check both in Phase 1**, so desktop and web work from day one.

**D7. Removed devices — keep it simple.** Removing a device deletes its device document (list cleanup). We do not add extra security-rule checks to block a removed device that is still signed in. Accepted trade-off for a habit tracker; revisit only if users ask. (The optional "Rotate encryption key" action from the plan is also out of v1.)

**D8. Account deletion.** In-app Delete account (callable function `deleteUserAccount`) **and** a simple public page `website/delete-account.html` (Google Play requires a web link for any app that lets users create an account; the page can just explain the in-app steps and give an email address for requests).

**D9. Habitt Plus paywall and trials (owner, 2026-12-12).** Habitt Sync is part of one paid tier, **Habitt Plus**, together with themes, extra notification sounds, advanced stats and later Shared Habits. One RevenueCat entitlement `plus` with three products: 2.99 € a month, 19.99 € a year and 24.99 € lifetime (one-time purchase).
- **Trials are store trials only:** the yearly plan has a 1-month free trial and the monthly plan a 1-week free trial (introductory offers in App Store Connect, free-trial offers on the Google Play base plans). Lifetime has none. Apple gives each person one introductory offer per subscription group, so someone who used the monthly trial gets no second trial on yearly.
- **The paywall can be skipped and needs no Habitt account.** RevenueCat uses an anonymous ID until the user signs in, then `logIn(uid)`. Plans are shown side by side with the trial written on each plan; no trial on/off toggle (Apple has rejected those since January 2026).
- **When it shows:** once at the end of onboarding, then only when the user taps a Plus feature, plus the access-ended paywall in D4. It does not reappear on its own.
- **Users who skip** keep the free app. There is no app-side free week or other trial outside the stores.
- **Existing users** get no free Plus: they see the same paywall and trials, and Plus features are locked for everyone.
- **Rollout:** real-time sync ships first, free for everyone; Habitt Plus and the paywall arrive when `freeUntil` passes, about 1 month after GA (see D4).

## Phases

Each phase ends with its exit check passed. Phases 0–2 are code/infra; the owner's console and store work is tracked in ClickUp (list "Habitt").

| Phase | Covers | Must deliver | Exit check |
|---|---|---|---|
| **0. Infrastructure** (~3–4 days) | Firebase project, rules, cleanup functions | Blaze + budget alerts; Firestore + Storage in `europe-west1`; `firestore.rules`, `storage.rules`, indexes, TTL on `deltas.expiresAt` and `pairing.expiresAt`; functions `deleteUserAccount`, `onDeltaDeleted`, `onBackupDeleted`, `cleanupDeletedUser`; App Check in monitor mode; Auth providers Google/Apple/Email enabled; emulator test suite for rules | Rules tests green (other user, oversized, no-access writes denied); deleting a test account removes all its Firestore and Storage data |
| **1. Sign-in, keys, pairing** (~1.5–2 wks) | `HabittAuthService`, `HabittKeyManager`, pairing UI | Google (identity only) / Apple / email sign-in, linking, password reset, re-auth; key bundle generation; Recovery Code screen, wrap/unwrap; QR pairing + short code with 6-digit check; local PIN lock; iCloud Keychain convenience (D3); crypto unit tests with fixed vectors | iPhone + Android pair by QR and by code; Recovery Code restore works; tampered pairing rejected |
| **2. Sync engine** (~2–2.5 wks) | `HabittSyncAdapter`, `BackupProvider` integration, UI | `CloudStorageAdapter` extensions (`watchRemoteChanges`, capability flags, `deleteBatch`, `countDeltas`); adapter with listeners, server-time cursor, 750 KiB spill to Storage, gzip, compaction lease + skip; `BackupBackend.habittSync`, `SyncMode.realtimeDelta`, 1.5 s debounce, no overlay for live deltas, listener detach/attach on pause/resume; backend switching; paired devices sheet; Delete account; l10n keys appended to all 8 ARB files | Toggle on iPhone shows on Android in < 3 s; offline edits merge; compaction and restore dialog verified; `flutter test` + `flutter analyze` green; Drive and iCloud regression pass |
| **3. Docs, legal, beta** (~1–1.5 wks + 2 wks beta) | Everything needed before strangers use it | `docs/realtime_sync.md` (+ maintenance rule in `CLAUDE.md`), `docs/backup_system.md`; `privacy.md`, `tos.md`, website copy, `delete-account.html`; feature flag (`kHabittSyncEnabled` + Remote Config); TestFlight + Play internal beta (50–200 testers) | 2+ weeks beta, sync error rate < 0.5 %, App Check verified traffic > 99 %, real usage close to cost estimate |
| **4. GA (free period)** (~1 wk incl. review) | Public launch | Enforce App Check; App Store privacy labels + Play Data Safety updated; set `freeUntil`; gradual rollout 10 → 50 → 100 % | Stable on iOS, Android, macOS, web; billing within alerts |
| **5. Subscription** (must ship ≥ 30 days before `freeUntil`) | Paid access | Store products + RevenueCat entitlement; `Purchases.logIn(uid)`; RevenueCat webhook → Cloud Function writes `users/{uid}/access`; rules check access; paywall (D9), shown to sync users when access ends; scheduled function deleting data 30 days after access ends; update `docs/support_asks.md`, `CLAUDE.md`, `tos.md` (auto-renew terms) | Test subscriber syncs after `freeUntil`; test non-subscriber sees the access-ended paywall, is blocked, and is deleted after grace in a test project |
| *Later* | Not v1 | FCM wake pushes (D2), Shared Habits, optional "stronger privacy" mode for Drive, key rotation, removed-device blocking (D7) | — |

## Phase 0 notes (2026-12-10)

Where the Phase 0 code differs from the plan (§4, §8, §9) beyond decisions D2/D7:

- **Access hook:** `hasSyncAccess(uid)` (in both `firestore.rules` and `storage.rules`) returns `true` today. It gates only creating/updating sync data (`sync/*`, `devices`, `deltas`, `backups`, Storage uploads). Deletes, `public/keys`, `meta/keyRecovery` and `pairing` are never gated, so a user without access can still clean up and set up keys. Phase 5 changes only that function body.
- **Stricter rules than the plan:** document IDs for `deltas`, `backups`, `pairing` must match `[A-Za-z0-9_-]{1,64}` (they become Storage file names); an inline delta's `sizeBytes` must equal its payload length; a pairing update may change only `state`, `pubA`, `nonce`, `ciphertext`, `tag`; a code-mode session needs an 8-char Crockford code and `pubB`, a QR session has neither; `devices.createdAt` is fixed after create; `sync/state` has no `lastPushSentAt` (no FCM).
- **`cleanupDeletedUser` is a 1st-gen function** (`firebase-functions/v1` `auth.user().onDelete`): 2nd gen still has only blocking `before*` auth triggers, no "user deleted" event.
- **Apple revocation:** the app passes a fresh `appleAuthCode` (from re-auth) to `deleteUserAccount`; the function swaps it for a refresh token and revokes it. On Android/web the app also passes `appleWebFlow: true`, because Apple issues that code for the Services ID instead of the bundle ID. Credentials come from one JSON secret `APPLE_SIGN_IN` (`teamId`, `keyId`, `clientId` = bundle ID, `servicesId`, `privateKey`); `{}` means "skip". Revocation failures never block the deletion. `deleteUserAccount` requires a sign-in within the last 5 minutes (`requires-recent-login`).
- **App Check:** `deleteUserAccount` checks and consumes App Check tokens (`consumeAppCheckToken`, so Phase 2 should call it with a limited-use token) but only rejects missing tokens once the `ENFORCE_APP_CHECK` constant in `functions/src/index.ts` is `true` (`false` now; flip and redeploy at GA, task 4.1).
- **TTL policies** are declared in `firestore.indexes.json` (`fieldOverrides` with `ttl: true`, indexing off for `expiresAt`), so they deploy with `firebase deploy --only firestore:indexes`; no separate `gcloud` step.

## Risks / Trade-offs

- `backup_provider.dart` (~3,000 lines) is the core state machine → keep Drive/iCloud paths behind capability flags with defaults that change nothing; run existing tests on every step.
- Key loss = data loss on the server → mandatory Recovery Code step; local data is always kept, so the worst case is re-uploading from a device.
- Costs grow with users → budget alerts, compression, single region, subscription after launch period, Remote Config kill switch.
- Firebase prices may change → recheck before GA.
- Store review: Sign in with Apple prominence, account deletion, privacy labels, subscription metadata → checklist in ClickUp.

## Open Questions

- Exact `freeUntil` date: about 1 month after GA, set once the release date is known. (Name, prices and features: D9.)
- Whether the existing Drive users' Firebase accounts already need the Play web deletion page today (likely yes — Drive sign-in already creates Firebase accounts).
