# Habitt Sync — Real-Time Firebase Sync Design Plan

> **Scope:** Design plan only (no code changes). Target repository: `habitt_v2` (v2.6.1+122, Firebase project `habit-tracker-df84b`).
> **Status:** Owner decisions taken 2026-12-10. The implementation plan, decisions and phases live in [`openspec/changes/add-habitt-sync/`](../openspec/changes/add-habitt-sync/design.md) and override this document where they differ. Summary: gzip yes; FCM pushes deferred; iCloud Keychain key sync in Phase 1 if small; free launch period (1–3 months) then subscription with 30-day grace and server data deletion; `europe-west1`; QR + short code both in Phase 1; no server-side blocking of removed devices; in-app deletion plus a public deletion page; no PIN for Habitt Sync.

> **Platforms:** Habitt is iPhone and Android only. Wherever this plan mentions web, macOS, Windows or Linux, read it as a possible far-future version, not something that exists.

---

## 1. Summary and Recommendation

**Goal.** Add an opt-in fourth sync backend — **Habitt Sync** — built on Firebase (Cloud Firestore, Cloud Storage, Cloud Functions v2, Firebase Auth, FCM, and App Check). Google Drive, iCloud, and on-device-only remain intact, and only one backend is active at a time (`BackupBackend.habittSync` alongside `googleDrive` and `iCloud`).

**Product promise.** Changes made on one device appear on the user's other open devices within **~2–3 seconds**, and sync on next app open otherwise. We do not promise background delivery on iOS or Android (OS throttling makes that unreliable); FCM silent data pushes act only as an opportunistic best-effort warm-up.

**Core architectural recommendations:**

1. **Zero-knowledge E2EE via Device Pairing + Recovery Code (PIN stays local).** Never store an unwrapped or PIN-wrapped data key on Firebase. Each user generates a 256-bit Personal Data Key (`DK`) and an asymmetric identity pair (`X25519` for key agreement + `Ed25519` for signing, using the existing `cryptography: ^2.7.0` package). New devices receive the Key Bundle via **QR code + ephemeral ECDH** (with a short-code + 6-digit SAS fallback for desktop/camera-less setups). A 128-bit **Recovery Code** wraps the Key Bundle in Firestore for all-devices-lost recovery. The PIN remains a local device lock.
2. **Reuse the existing sync engine (`BackupProvider`, `BackupService`, `Habit.merge`, `mergeDaySnapshot`, `NewDayGate`).** Add a `HabittSyncAdapter` implementing a small, backward-compatible extension of `CloudStorageAdapter` (`watchRemoteChanges`, server-timestamp cursor, `deleteBatch`, capability flags). Existing v2 full-backup and v3 delta AES-256-GCM envelopes are reused verbatim.
3. **Hybrid storage:** Deltas (≤ 750 KiB; typical delta is 15–25 KiB) live inline as a `Blob` in Firestore `users/{uid}/deltas/{deltaId}` for instant `snapshots()` delivery. Full backups (2–15 MiB) and rare > 750 KiB spillover deltas live in **Cloud Storage for Firebase**, referenced by Firestore metadata docs.
4. **Disable Firestore offline persistence.** Hive is already the offline source of truth; disabling Firestore's local cache prevents duplicate offline delta storms, ghost writes after `CloudStallException`, and redundant disk storage.
5. **Accounts:** Firebase Auth with **Google** (identity scopes only — no `drive.file` scope), **Sign in with Apple** (mandatory under App Store Guideline 4.8), and **Email + Password**, reusing the same Firebase UID across Drive and Habitt Sync.
6. **Future-proof for Shared Habits:** Publishing `X25519`/`Ed25519` public keys on day one lets a later Shared Habits feature mint per-habit symmetric keys wrapped to each member's public key, with rotation on member removal and zero data migration.
7. **Cost & region:** Deploy in a single EU region (`europe-west1` — GDPR-friendly for Italy-based ThinkingApp and half the Firestore op price of multi-region `eur3`). With a compaction-skip optimization for caught-up devices and optional gzip-before-encrypt, Blaze costs stay around **$2–$4/mo at 1k users**, **$30–$65/mo at 10k users**, and **$350–$700/mo at 100k users** (~$0.004–$0.007 per active user/month).

---

## 2. Threat Model and What the Server Can and Cannot See

### Security goals & adversaries

| Adversary | Capabilities | Guarantee |
|---|---|---|
| **Passive network observer / MITM** | Sees TLS traffic | Protected by TLS 1.3 + AES-256-GCM E2EE + App Check |
| **Database / bucket breach (read-only dump)** | Full dump of Firestore, Cloud Storage, Auth DB | Cannot read any habit name, description, completion, streak, schedule, health value, or note. Cannot brute-force `meta/keyRecovery` (2¹²⁸ space). |
| **Malicious or compelled operator (us / Firebase admin / subpoena)** | Full read/write access to Firestore, Cloud Storage, Auth, Cloud Functions | **Cannot decrypt** existing personal habit data, full backups, deltas, or `meta/keyRecovery`. **Could** attempt an active MITM during device pairing or friend-key lookup — mitigated by out-of-band QR secret / 6-digit SAS verification on pairing, and Ed25519 key fingerprints for future shared habits. **Could** delete or withhold ciphertexts (availability, not confidentiality). |
| **Compromised Firebase Auth account (password/OAuth stolen)** | Can sign in as `uid` and read Firestore/Storage | Cannot decrypt without pairing an existing device or possessing the Recovery Code. Could overwrite/delete cloud data (`confirmUploadMine` / account delete) — mitigated by local-first Hive copies on the user's devices. |
| **Lost / stolen unlocked device** | Physical access to Hive + keychain | Local PIN lock + OS device passcode + remote OS wipe protect local data. Revoking the device in Habitt removes its FCM token and blocks further server writes. |

### What the server CANNOT see

- Habit names, localized names, descriptions/notes, emojis/icons, colors, categories, schedules, goals, amounts, durations, time-of-day targets, reminders/alarms, pause history, streaks, completion timestamps, `dateJoined`, `Health` progress values, or device marketing names/Health-device picks inside `SyncDeviceList`.
- The Personal Data Key (`DK`), private `X25519` / `Ed25519` keys, Recovery Code, or local PIN.

### Complete inventory of metadata the server CAN see (and why)

| Metadata | Where stored | Why it is needed |
|---|---|---|
| **Account ID (`uid`)** | Firebase Auth, Firestore/Storage paths | Partition user data and enforce Security Rules. |
| **Sign-in identifier (`email`, provider IDs, optional display name)** | Firebase Auth | Authentication, account linking, password reset, Sign in with Apple relay handling. |
| **Device ID (`deviceId`, UUID v4 per install)** | `users/{uid}/devices/{id}`, `deltas/{id}.deviceId` | Identify sender so a device skips its own deltas and `onDeltaCreated` skips pushing back to the writer; lets user see/revoke devices. |
| **Device platform (`ios`/`android`/`web`/`macos`/`windows`) & optional user-assigned label** | `users/{uid}/devices/{id}` | APNs vs Android FCM payload formatting; human-readable device list for revocation. (Do not store detailed OS build or model in plaintext — keep only coarse platform or encrypt label under `DK`.) |
| **FCM registration token** | `users/{uid}/devices/{id}` | Send silent wake pushes to the user's other devices. |
| **Server timestamps (`createdAt`, `serverTime`, `lastSeenAt`, `expiresAt`)** | Deltas, backups, devices, `sync/state` | Ordering deltas, server-timestamp cursor queries, 7-day TTL expiry, compaction leases, FCM push rate-limiting. |
| **Ciphertext byte sizes (`sizeBytes`) & object/doc counts** | Deltas, backups, Storage metadata | Enforce 750 KiB Firestore inline vs Storage spillover, enforce Security Rules size caps, trigger compaction at threshold. |
| **Payload kind (`delta` vs `full`, envelope `version`, `storagePath`)** | Subcollection placement & fields | Route small deltas inline vs large blobs to Storage; manage 3-backup rotation. |
| **Activity cadence (when syncs happen)** | Implicit from `serverTime` | Inherent to real-time push sync; cannot be hidden without cover traffic. |
| **User public keys (`pubEnc`, `pubSig`, `keyVersion`)** | `users/{uid}/public/keys` | Key agreement and signature verification for future Shared Habits. |
| **Pairing session state & ephemeral public keys (`pubA`, `pubB`, `expiresAt`)** | `users/{uid}/pairing/{sid}` (5-min TTL) | Relay ephemeral ECDH handshake + encrypted Key Bundle between two devices. |
| **IP address & App Check attestation** | Transient in Firebase/Cloud logs | Transport networking, DDoS/abuse protection; not stored in app documents. |
| ***(Future: Shared Habits)*** **Share ID, member `uid` list (friend graph), role, event timestamp & actor `uid`** | `shares/{shareId}`, `members/{uid}`, `events/{id}` | Enforce membership in Security Rules and fan out friend completion notifications via Cloud Functions. |

---

## 3. Key Management

### Why a 4–6 digit PIN wrapping a server-stored key is NOT enough

Today, `BackupService._deriveKey` uses PBKDF2-HMAC-SHA256 with **200,000 iterations** (`lib/services/backup_service.dart:554-564`), and `PinDialog` accepts any string of length ≥ 4 (`lib/widgets/dialogs/pin_dialog.dart:42`).

If a PIN-wrapped key envelope (`salt`, `nonce`, `ciphertext`, `tag`) is stored on Firebase and leaked in a database breach — or read by an operator — an attacker performs **offline brute force** with zero rate limits:

- **Keyspace:** 4 digits = 10⁴ guesses; 6 digits = 10⁶ guesses.
- **Offline speed:** One consumer GPU (e.g., NVIDIA RTX 4090) computes ~10–15 GH/s of SHA-256 (~25,000–35,000 PBKDF2-HMAC-SHA256 200k-iteration derivations/sec).
  - **4-digit PIN:** cracked in **< 0.5 seconds** on a single GPU.
  - **6-digit PIN:** cracked in **~30–40 seconds** on a single GPU (or < 5 seconds on a rented 8-GPU cloud node costing ~$10/hour).
- Even switching KDF to Argon2id (tuned to ~500 ms on a phone) cannot rescue a 4–6 digit space against an attacker with modest cloud CPU/GPU budget: 10⁴ guesses is still minutes to hours across a small cluster.

### Option comparison

| Option | Server-breach resistance | Operator resistance | UX friction | Verdict |
|---|---|---|---|---|
| **(a) Device pairing (QR / short code + ECDH) + 128-bit Recovery Code + local PIN** | **Full** (2¹²⁸ recovery key; DK never exposed) | **Full** (QR secret / SAS stops MITM) | **Low** (scan QR on new device; save recovery code once) | **Chosen (Owner decision)** |
| **(b) PIN + server-side pepper via Cloud Function with attempt limit** | **Good** (DB-only leak lacks pepper; function locks after e.g. 5–10 bad tries) | **Fails Hard Constraint #2** — operator controls both the pepper/Cloud Function and the DB, so operator (or a subpoena / compromised admin) can extract the pepper and brute-force the 4–6 digit PIN in seconds | Low | **Rejected** |
| **(c) Long passphrase instead of PIN** | **Good** (if ≥ 4–5 Diceware words / ≥ 16 random chars) | **Full** | **High** — typing long passphrases on mobile causes abandonment and forgotten passphrases (Habitt already had to build `discardLegacyBackup()` for forgotten v1 passphrases) | **Rejected** |

### Key hierarchy (chosen design — option (a))

Every Habitt Sync user has a **Key Bundle** generated client-side using `Random.secure()` and `cryptography: ^2.7.0`:

```json
{
  "bundleVersion": 1,
  "keyVersion": 1,
  "dk": "<base64 32-byte AES-256 Personal Data Key>",
  "ikEncPriv": "<base64 32-byte X25519 private seed>",
  "ikSigPriv": "<base64 32-byte Ed25519 private seed>"
}
```

- **`DK` (256-bit):** Encrypts all personal v2 full backups, v3 deltas, and `metadata.meta` via existing `BackupService._encryptWithKey` (AES-256-GCM, 12-byte random nonce). Never shared with other users.
- **`IK_enc` (X25519):** Asymmetric key agreement for future Shared Habits (and optional device-to-device wrapping). Public key published to `users/{uid}/public/keys`.
- **`IK_sig` (Ed25519):** Signs `IK_enc` binding (`pubSig` signs `uid || keyVersion || pubEnc`) and future share invites/membership changes. Public key published to `users/{uid}/public/keys`.
- **Storage on device:** Stored in `FlutterSecureStorage` under **dedicated Habitt Sync keys** (separate from Drive/iCloud's `habitt_backup_key`), with **`IOSOptions(synchronizable: false)`** on iOS and `AndroidOptions` AES-GCM/RSA-OAEP on Android so the Habitt Sync bundle never leaks silently through iCloud Keychain behind the user's back (unless the owner later opts in to iCloud Keychain as an extra convenience; see Section 14).
- **Recovery Code (`RK`):** 128 bits of CSPRNG entropy, encoded in Crockford Base32 (no ambiguous `0/O/1/I/L`) with a 1-byte check value → **28 characters** formatted as 7 groups of 4 (e.g., `K4M9-P2Q7-W8R3-X5T2-V9H6-N4B8-C7F2`), plus an optional printable/saveable PDF or password-manager copy button.
  - Wrapping: `wrapKey = HKDF-SHA256(ikm: RK, salt: recoverySalt, info: "habitt-recovery-v1:" + uid)`.
  - AES-256-GCM encrypts the JSON Key Bundle with AAD `uid || "keyRecovery" || keyVersion` and stores `{version: 1, keyVersion, salt, nonce, ciphertext, tag, updatedAt}` at `users/{uid}/meta/keyRecovery`.
  - Why wrap instead of deriving `DK` directly from `RK`: one 28-char code recovers all three keys (`DK`, `IK_enc`, `IK_sig`) and allows rotating the Recovery Code without re-encrypting backups.
- **Local PIN:** Strictly a local device lock. On a device where the user turns on PIN lock, the Key Bundle in `FlutterSecureStorage` is wrapped with PBKDF2(PIN) and requires PIN/biometric entry to unlock the app (or unlock sync on launch). Unlike Drive's `key.key`, changing or disabling PIN never touches Firebase. *(Note: On Drive today, `BackupService.storePin` writes the raw PIN to keychain so startup sync runs unattended. For Habitt Sync, if the user wants a true local lock, the raw PIN must NOT be stored alongside the wrapped bundle; instead, OS biometrics/Face ID/Touch ID can unlock the keychain slot, or PIN is entered on app open.)*

### Device pairing protocol (zero server trust)

**Primary flow — QR code (mobile-to-mobile / mobile-to-desktop):**

1. **New Device B** (already signed into Firebase Auth as `uid`) generates:
   - Ephemeral X25519 pair `(ephB_priv, ephB_pub)`
   - 128-bit random `qrSecret`
   - Random `sessionId` (UUID v4)
2. **Device B** creates `users/{uid}/pairing/{sessionId}` with `{state: "waiting", createdAt: serverTimestamp, expiresAt: now + 5 min}` and attaches a Firestore listener to that single doc.
3. **Device B** renders a QR code containing compact JSON/URI (~115 bytes):
   `habitt://pair?v=1&sid=<sessionId>&pub=<ephB_pub_b64url>&s=<qrSecret_b64url>`
   Because `ephB_pub` and `qrSecret` travel visually (screen → camera), **Firebase never sees `qrSecret` and cannot swap `ephB_pub`**.
4. **Existing Device A** scans the QR code, generates ephemeral X25519 `(ephA_priv, ephA_pub)`, computes:
   - `ecdh = X25519(ephA_priv, ephB_pub)`
   - `pairKey = HKDF-SHA256(ikm: ecdh || qrSecret, salt: utf8(sessionId), info: "habitt-pair-v1:" + uid)`
   - Encrypts the Key Bundle with AES-256-GCM (`pairKey`, random 12-byte nonce, AAD `uid || sessionId`).
5. **Device A** updates `users/{uid}/pairing/{sessionId}` with `{state: "delivered", pubA: ephA_pub, nonce, ciphertext, tag}`.
6. **Device B** receives the update, computes the same `pairKey` using `ephB_priv`, `pubA`, and its local `qrSecret`, decrypts & verifies the GCM tag (proving the sender knew `qrSecret` — any server MITM fails authentication), stores the Key Bundle in local secure storage, and deletes `users/{uid}/pairing/{sessionId}`.

> **Superseded:** as written below, a dishonest server could try keys until the digits match. The built flow adds a commitment step and confirmation on both devices, see `openspec/changes/add-habitt-sync/design.md` → Phase 1 notes.

**Fallback flow — Short code + 6-digit SAS (desktop without camera, or remote devices):**

1. **Device B** writes `{state: "waiting", code: "<8-char Crockford Base32>", pubB: ephB_pub, expiresAt: now + 5 min}` to `users/{uid}/pairing/{sessionId}` and displays the 8-char code.
2. **Device A** looks up the active pairing doc matching `code`, writes `{state: "confirming", pubA: ephA_pub}`.
3. Both devices independently compute `ecdh = X25519(eph_priv, peer_pub)` and derive a **6-digit Short Authentication String (SAS)**: `HKDF-SHA256(ikm: ecdh, salt: sessionId, info: "habitt-sas-v1:" + uid)` → 6 decimal digits (e.g., `482 917`).
4. Both screens display the 6 digits. The user confirms they match and taps **"Approve"** on Device A.
5. Only after approval does Device A derive `pairKey` and write `{state: "delivered", nonce, ciphertext, tag}`. Device B decrypts, installs the bundle, and deletes the pairing doc. A server MITM faces a 1-in-10⁶ chance per 5-minute single-use session.

### User flows (step by step)

1. **First device setup:**
   - User opens Backup & Sync → taps **Habitt Sync** → signs in (Google, Apple, or Email+Password).
   - App checks `users/{uid}/public/keys` and `users/{uid}/backups`: none exist (fresh account).
   - App generates `DK`, `IK_enc`, `IK_sig`, and `RK`.
   - **Recovery Code screen (mandatory gate):** displays the 28-char Recovery Code with "Copy", "Save to Password Manager / Files", and a quick confirmation check (e.g. confirm the last 4 characters or tick "I've saved it" after copying).
   - App uploads `users/{uid}/public/keys`, `users/{uid}/meta/keyRecovery` (bundle wrapped by `RK`), registers `users/{uid}/devices/{deviceId}`, and runs `performSync(true)` to upload the initial full backup to Cloud Storage + `users/{uid}/backups/{id}` + `users/{uid}/sync/metadata`.
2. **Adding a second device:**
   - User installs Habitt on Device B → taps **Habitt Sync** → signs into the same account.
   - App sees `users/{uid}/public/keys` exists, but local secure storage has no Habitt Sync Key Bundle.
   - App presents **"Unlock Habitt Sync"** with two choices:
     - **"Scan QR code on another device"** (primary — walks user to Settings → Backup & Sync → Link a device on Device A; includes "Enter code instead" fallback).
     - **"Use Recovery Code"** (for when Device A isn't nearby).
   - Once the Key Bundle is installed locally, app registers `users/{uid}/devices/{deviceId}` and checks `Hive.box<Habit>('habits').isEmpty`:
     - If empty → auto-restores latest full backup + pending deltas (`performSync(true)` + `markRestored()`).
     - If non-empty → raises existing `RestoreChoiceDialog` (Merge / Replace local / Ignore backup & upload mine).
   - Starts Firestore real-time listener.
3. **Losing a device:**
   - On another device, user opens Backup & Sync → **Paired Devices** → taps **Remove** on the lost device.
   - App deletes `users/{uid}/devices/{lostDeviceId}` (stopping FCM pushes and blocking future writes from that device if we check `exists(/databases/$(database)/documents/users/$(uid)/devices/$(deviceId))` in Firestore rules) and optionally calls a Cloud Function `revokeRefreshTokens` (note: revoking refresh tokens signs out *all* devices, so use device-doc removal in rules instead to kick only the lost device without disrupting other devices!).
   - Because the lost phone has local Hive data and `DK` in its keychain, OS passcode + Find My / Find My Device remain the defense for local data. If the user fears the device was stolen *unlocked*, offer an advanced **"Rotate encryption key"** action: generates new `DK'`, re-wraps `meta/keyRecovery`, uploads a fresh full backup under `DK'`, wipes old backups/deltas, and re-pairs remaining devices (or pushes `DK'` wrapped to each remaining device's per-device public key if desired later).
4. **Losing all devices:**
   - User installs Habitt on a fresh device → signs into their account → taps **"Use Recovery Code"** → enters the 28-char Recovery Code.
   - App fetches `users/{uid}/meta/keyRecovery`, derives `wrapKey`, unwraps and installs `{DK, IK_enc, IK_sig}`.
   - App auto-restores the latest full backup + deltas from Habitt Sync.
   - App prompts user to confirm they still have their Recovery Code stored safely (or offers "Generate new Recovery Code", which re-wraps `meta/keyRecovery` in place).
   - **If the user lost BOTH all devices AND their Recovery Code:** data on Firebase is mathematically unrecoverable. App shows a clear warning and offers **"Reset Habitt Sync vault"** (wipes old unreadable cloud vault and starts fresh with new keys — mirroring `confirmUploadMine()`).
5. **Changing the PIN:**
   - Purely local on the device: user enters current PIN → app unwraps local keychain slot → re-wraps with new PIN → saves locally. Zero Firestore/Storage calls; other devices keep their own local lock settings.
6. **Turning Habitt Sync off:**
   - User taps **Disconnect Habitt Sync** in `BackupSignedInSection`:
     - Cancels Firestore listener, cancels debounce timer, deletes this device's doc `users/{uid}/devices/{deviceId}` (removing its FCM token), signs out of Firebase Auth, wipes Habitt Sync Key Bundle from secure storage *only if user confirms or keeps a prompt* — **recommended:** keep the local Hive database 100% untouched, remove the local sync cursors (`_lastSyncTime`, `_appliedDeltaIds`, server cursor, `_syncDevices`), and ask whether to also delete cloud data or leave it encrypted on Habitt Sync for other devices.
   - User is now back in on-device-only mode (and free to enable Drive or iCloud).
7. **Deleting the account:**
   - Triggered in-app (**Backup & Sync → Delete Account**) OR via the public web deletion page (required by Google Play).
   - In-app flow: confirmation dialog warning that Habitt Sync cloud data will be permanently erased (local on-device habits remain unless user also wipes local data) → re-authenticate if Firebase throws `requires-recent-login` (Google, Apple, or Password) → call HTTPS Callable Function `deleteUserAccount` → function deletes all Firestore subcollections (`deltas`, `backups`, `devices`, `pairing`, `sync`, `meta`, `public`), deletes all Cloud Storage objects under `users/{uid}/`, revokes Sign in with Apple refresh token via Apple's REST API if linked, and deletes the Firebase Auth user.
   - Client clears local auth state, cursors, and Habitt Sync keychain slots; local Hive habits stay intact.
   - Other devices see `permission-denied` on their Firestore listener / `user-not-found` on `firebaseUser.reload()`, silently clear local Habitt Sync auth state, and notify the user (keeping local Hive data safe).
8. **Account vs. encryption key independence:**
   - **Password reset** (Email+Password): handled purely by Firebase Auth; does NOT derive, change, or expose `DK` or `meta/keyRecovery`.
   - **Account lockout / lost email:** local Hive data and `DK` remain intact on the user's device; the user can export a local backup file or switch to Drive/iCloud with zero data loss.

---

## 4. Data Model

### Firestore collections & documents

All paths live under `users/{uid}/` (single-region database, recommended `europe-west1`).

```text
users/{uid}                                 (parent container; no sensitive fields)
│
├── public/keys                             (singleton — readable by authenticated users for future sharing)
│   ├── pubEnc: String                      // base64 X25519 public key (32 bytes)
│   ├── pubSig: String                      // base64 Ed25519 public key (32 bytes)
│   ├── keySig: String                      // Ed25519 signature over (uid || keyVersion || pubEnc)
│   ├── keyVersion: int                     // starts at 1, increments on rotation
│   └── updatedAt: Timestamp (server)
│
├── meta/keyRecovery                        (singleton — owner-only)
│   ├── version: int                        // 1
│   ├── keyVersion: int
│   ├── salt: String                        // base64 16 bytes
│   ├── nonce: String                       // base64 12 bytes
│   ├── ciphertext: String                  // base64 AES-256-GCM encrypted Key Bundle
│   ├── tag: String                         // base64 16 bytes
│   └── updatedAt: Timestamp (server)
│
├── sync/metadata                           (singleton — replaces metadata.meta)
│   ├── payload: Blob                       // AES-256-GCM encrypted BackupMetadata (v2 JSON bytes)
│   ├── deviceId: String                    // sender UUID (for fast same-device check)
│   └── serverTime: Timestamp (server)
│
├── sync/state                              (singleton — compaction lease & push throttle)
│   ├── compactingBy: String?               // deviceId currently compacting
│   ├── compactingUntil: Timestamp?         // lease expiry (now + 2 min)
│   ├── lastPushSentAt: Timestamp?          // written by Cloud Function to coalesce FCM pushes
│   └── latestBackupId: String?             // pointer to newest full backup doc ID
│
├── devices/{deviceId}                      (one doc per active install; max ~20 per user)
│   ├── deviceId: String                    // matches doc ID (DeviceIdentity UUID)
│   ├── platform: String                    // "ios" | "android" | "web" | "macos" | "windows"
│   ├── encryptedLabel: Blob?               // AES-256-GCM encrypted marketing name (e.g. "iPhone 17")
│   ├── fcmToken: String?                   // null on platforms without FCM or if user disabled push
│   ├── appVersion: String                  // e.g. "2.7.0+130" (support diagnostics)
│   ├── createdAt: Timestamp (server)
│   └── lastSeenAt: Timestamp (server)
│
├── deltas/{deltaId}                        (auto-ID or UUID; TTL policy on expiresAt)
│   ├── name: String                        // "DD-MM-YY-HHMM-SHORTID-habitt-delta.habittd"
│   ├── deviceId: String                    // full sender device UUID
│   ├── shortDeviceId: String               // first 8 chars of deviceId
│   ├── version: int                        // 3 (matches v3 delta format)
│   ├── compressed: bool                    // false initially; true if gzip-before-encrypt enabled
│   ├── sizeBytes: int                      // ciphertext byte length
│   ├── payload: Blob?                      // inline encrypted bytes (when sizeBytes <= 750 KiB)
│   ├── storagePath: String?                // "users/{uid}/delta_blobs/{deltaId}.habittd" (> 750 KiB)
│   ├── serverTime: Timestamp (server)      // authoritative ordering & listener cursor
│   └── expiresAt: Timestamp                // client sets now + 7 days; Firestore TTL target
│
├── backups/{backupId}                      (max 3 retained; metadata index for Cloud Storage)
│   ├── name: String                        // "DD-MM-YY-HHMM-habitt-backup.habitt"
│   ├── deviceId: String
│   ├── version: int                        // 2
│   ├── compressed: bool
│   ├── sizeBytes: int
│   ├── storagePath: String                 // "users/{uid}/backups/{backupId}.habitt"
│   ├── supersedesUpToServerTime: Timestamp?// max delta serverTime folded into this compaction
│   └── serverTime: Timestamp (server)
│
└── pairing/{sessionId}                     (ephemeral; deleted by Device B; TTL on expiresAt)
    ├── state: String                       // "waiting" | "confirming" | "delivered"
    ├── mode: String                        // "qr" | "code"
    ├── code: String?                       // 8-char Crockford Base32 (code mode only)
    ├── pubB: String?                       // base64 ephemeral X25519 (code mode only)
    ├── pubA: String?                       // base64 ephemeral X25519 (set by Device A)
    ├── nonce: String?                      // base64 12 bytes
    ├── ciphertext: String?                 // base64 AES-256-GCM encrypted Key Bundle
    ├── tag: String?                        // base64 16 bytes
    ├── createdAt: Timestamp (server)
    └── expiresAt: Timestamp                // now + 5 minutes (Firestore TTL target)
```

### Cloud Storage paths

Default bucket (`habit-tracker-df84b.firebasestorage.app` or existing `habit-tracker-df84b.appspot.com` — see Owner Question #2):

- `users/{uid}/backups/{backupId}.habitt` — Full encrypted backups (v2 envelope bytes; max 3 retained; hard limit 50 MiB in Storage rules).
- `users/{uid}/delta_blobs/{deltaId}.habittd` — Spillover deltas whose ciphertext exceeds 750 KiB (hard limit 10 MiB in Storage rules; cleaned up automatically when the corresponding Firestore delta doc is deleted).

### Document size analysis (1 MiB Firestore limit)

Firestore's hard document limit is **1,048,576 bytes (1 MiB)** including field names, paths, and metadata overhead.

- **Single `Habit.toMap()`:** ~1.2–2.0 KiB JSON (40+ fields + `timestamps` map).
- **Single slim `Day.toMap()`** (`Habit.forDay()`, 10–15 habits): ~8–15 KiB JSON.
- **Typical real-time delta** (1–3 habits toggled today → 1–3 `Habit` + 1 `Day`): ~12–20 KiB plaintext → **~16–27 KiB** encrypted v3 JSON envelope stored as raw UTF-8 `Blob` (1.5–2.5% of the 1 MiB limit).
- **Large delta** (e.g., offline for 30+ days or HabitKit bulk import of 500 days): ~500 KiB – 6 MiB → crosses the **750 KiB inline threshold**. `HabittSyncAdapter.upload()` automatically writes the ciphertext to `users/{uid}/delta_blobs/{deltaId}.habittd` and writes a ~350-byte pointer doc to `users/{uid}/deltas/{deltaId}` with `payload: null, storagePath: ...`.
- **Full backups** (1–5 years of daily snapshots): ~2–20 MiB → **always** stored in Cloud Storage, never inline in Firestore.

### Firestore indexes & TTL policies

- **Single-field automatic indexes** cover almost all queries:
  - `users/{uid}/deltas` ordered by `serverTime ASC` (real-time listener & delta list).
  - `users/{uid}/backups` ordered by `serverTime DESC` (latest backup & 3-backup rotation).
  - `users/{uid}/pairing` queried by `code == X` (short-code fallback lookup).
- **Composite indexes (`firestore.indexes.json`):** None required for v1! (We filter `deviceId != self` client-side on the small listener delta batch, avoiding multi-inequality composite indexes. If we later optimize reads by adding `where('deviceId', isNotEqualTo: selfId)` + `where('serverTime', isGreaterThan: cursor)`, add one composite index on `deltas (deviceId ASC, serverTime ASC)`.)
- **Firestore TTL policies** (configured via Firebase Console / `gcloud firestore fields ttls update`):
  - Collection group `deltas`, field `expiresAt` (7-day safety net in case compaction hasn't run).
  - Collection group `pairing`, field `expiresAt` (cleans up abandoned 5-minute pairing sessions).

---

## 5. Sync Flow

### Reusing the sync engine — Adapter design

`BackupProvider` (`lib/providers/backup_provider.dart`) already isolates all cloud I/O behind `CloudStorageAdapter` (`lib/services/cloud_storage_adapter.dart`), while keeping encryption (`BackupService`), per-field merge (`Habit.merge`), day snapshot merge (`mergeDaySnapshot`), today rehydration (`rehydrateTodayFromSnapshot`), reminder resync (`resyncRemindersAfterMerge`), `NewDayGate`, and `_SyncRun` locking in one place.

**Note on current codebase:** On the current `main` branch, `ICloudStorageAdapter` does not yet implement `watchRemoteChanges` and `BackupProvider` does not yet have `_onRemoteFilesChanged`. Extending `CloudStorageAdapter` with an optional `watchRemoteChanges` stream now establishes the clean pattern for `HabittSyncAdapter` and can be adopted by `ICloudStorageAdapter` later with zero friction.

**Recommended small, backward-compatible extension of `CloudStorageAdapter`:**

```dart
class RemoteChangeEvent {
  const RemoteChangeEvent({
    this.hasNewDeltas = false,
    this.hasNewBackup = false,
    this.serverCursor,
  });
  final bool hasNewDeltas;
  final bool hasNewBackup;
  final DateTime? serverCursor;
}

abstract class CloudStorageAdapter {
  // ... existing upload / download / downloadById / delete / deleteAll / listFiles / key helpers ...

  /// Optional real-time change stream. Null for poll-only backends (Drive).
  Stream<RemoteChangeEvent>? watchRemoteChanges() => null;

  /// Capability flags (defaults preserve existing Drive / iCloud behavior).
  bool get managesKeyExternally => false;      // true: iCloud, Habitt Sync
  bool get supportsServerManagedTtl => false;  // true: Habitt Sync (Firestore TTL)
  bool get sharesDeviceList => false;          // true: Drive, Habitt Sync
  int get compactionThreshold => 20;           // 50 for Habitt Sync
  Duration? get autoSyncDebounceOverride => null; // 1500ms for Habitt Sync

  /// Batch delete (default falls back to sequential delete(id)).
  Future<void> deleteBatch(List<String> ids) async {
    for (final id in ids) {
      await delete(id);
    }
  }

  /// Fast count of pending deltas (default falls back to listFiles().length).
  Future<int> countDeltas() async =>
      (await listFiles(nameContains: 'habitt-delta')).length;
}
```

### `BackupProvider` assumptions that break on Firestore (and how to handle each)

| Assumption in `BackupProvider` today | Why it breaks on Firestore | How we handle it |
|---|---|---|
| **1. `listFiles(nameContains:)` substring filter & filenames as IDs** (`backup_provider.dart:488, 2221, 2383`) | Firestore has no substring queries; deltas, backups, and metadata live in separate collections. | `HabittSyncAdapter` dispatches on `nameContains`: `'habitt-delta'` → `deltas/`, `'habitt-backup'` → `backups/`, `'metadata.meta'` → `sync/metadata`. Each doc preserves the `name` field so `f.name.contains(shortMyId)` and `_rotateOldBackups(uploadedName:)` work unchanged. |
| **2. `_cloudListingCursor = _lastSyncTime - 2 min` clock slack** (`backup_provider.dart:179-182`) | Device clock skew > 2 min misses deltas; re-querying a 2-min window on every real-time event re-reads recent docs repeatedly. | Keep `_lastSyncTime` (local clock) strictly for **local delta export** (`exportDeltaForGoogleDrive(fromTime: _lastSyncTime)`). `HabittSyncAdapter` persists its own **`habitt_sync_server_cursor_ms`** from Firestore's `serverTime` and queries `serverTime >= serverCursor` (exact, zero clock skew, deduped by `_kAppliedDeltaIdsKey`). |
| **3. `_computeSyncComposition` double-lists files** (`backup_provider.dart:454-538`) | Preflighting `listFiles` before `_downloadAndApplyPendingDeltas` doubles Firestore read costs on every sync. | For listener-triggered syncs (`SyncMode.realtimeDelta`) and fast Habitt Sync incremental cycles, `HabittSyncAdapter` buffers the already-received `QuerySnapshot` delta docs in memory so `listFiles` + `downloadById` consume the snapshot with **0 extra Firestore reads**, and `_computeSyncComposition` skips remote preflight. |
| **4. Compaction at 20 deltas (`_kDeltaCompactionThreshold`) + naive `_clearAllDeltaFiles()`** (`backup_provider.dart:119, 1615, 2533`) | At 25–50 deltas/day, threshold 20 compacts 1–2.5×/day; `_countDeltaFiles()` reads all 20 docs; `_clearAllDeltaFiles()` deletes sequentially and can race with a concurrent delta from Device B. | Raise `compactionThreshold` to **50** for Habitt Sync. Use Firestore `count()` aggregation (1 read). Acquire a 2-min lease in `sync/state` via transaction before compacting. Delete only deltas with `serverTime <= compactionCutoff` via `deleteBatch()` (`WriteBatch`). |
| **5. Compaction forces Device B to download the full backup** (`_checkAndApplyNewerBackup`, `backup_provider.dart:2244`) | Downloading a 3–5 MiB full backup every compaction even when Device B already applied all 50 deltas wastes huge Cloud Storage egress (~$600+/mo at 100k users). | Store `supersedesUpToServerTime` on the compaction's `backups/{id}` doc. If Device B's `serverCursor >= supersedesUpToServerTime`, Device B already has every delta in that compaction — mark `lastAppliedBackupId = latest.id` and **skip downloading** the full backup! |
| **6. `_rotateDeltaFiles()` client 24h TTL sweep** (`backup_provider.dart:2499`) | Unnecessary client query on Firestore. | Skip when `adapter.supportsServerManagedTtl == true`; Firestore native TTL policy on `deltas.expiresAt` handles stragglers. |
| **7. `metadata.meta` delete-then-upload** (`_replaceMetadataFile`, `backup_provider.dart:2568`) | Wastes a list + delete + create on Drive. | `HabittSyncAdapter.upload('metadata.meta', bytes)` overwrites singleton doc `users/{uid}/sync/metadata` with `set()` (1 write). |
| **8. `key.key` sync & PIN key wrapping** (`_syncKey`, `enablePin`, `disablePin`, `backup_provider.dart:680, 1805`) | Hardcoded `if (_activeBackend == BackupBackend.googleDrive)` and uploading PIN-wrapped `key.key` would break zero-knowledge guarantees. | Replace backend check with `adapter.managesKeyExternally`. On Habitt Sync, key file methods are no-ops and PIN is strictly local. |
| **9. Periodic timer & 5 s / 15 s debounce** (`scheduleAutoSync`, `_startPeriodicSync`, `backup_provider.dart:552, 598`) | 15 s debounce violates the "within a couple of seconds" goal; 30 s / 2 min polling wastes reads while listeners are active. | Use `autoSyncDebounceOverride` = **1.5 s** on Habitt Sync. Do NOT run `_periodicSyncTimer` while the Firestore listener is healthy (keep a fallback timer only if the listener errors out). |
| **10. Floating `SyncProgressOverlay` on every sync** (`home_page.dart:217`) | Flashing a banner on every habit tap is disruptive. | Suppress `SyncProgressOverlay` for silent real-time delta uploads/downloads; show it only for initial full sync, compaction, manual "Back Up Now", and restores. |

### Write path (Device A makes a change)

1. User completes/edits a habit on Device A → `HabitProvider` writes Hive immediately (updates `Habit.timestamps` and today's `Day.timestamp`), redraws UI, updates watch/widget snapshot, and calls `BackupProvider.scheduleAutoSync()`.
2. `scheduleAutoSync()` arms a **1.5-second** debounce timer (batches rapid multi-habit taps into a single delta; flushed immediately on `AppLifecycleState.paused`).
3. Timer fires → `performSync(false, SyncMode.uploadOnly)` acquires `_SyncRun` lock, passes `NewDayGate.readyForSync()`.
4. `BackupService.exportDeltaForGoogleDrive(fromTime: _lastSyncTime, devices: ...)` builds the encrypted v3 payload (with `durationSchemaVersion = kDurationSecondsDataVersion`). If `null`, returns without writing.
5. `HabittSyncAdapter.upload(fileName, bytes)`:
   - If `bytes.length <= 750 * 1024`: writes single doc to `users/{uid}/deltas/{autoId}` with `payload: Blob(bytes)`, `serverTime: FieldValue.serverTimestamp()`, `expiresAt: now + 7d`.
   - Else: uploads `bytes` to Cloud Storage `users/{uid}/delta_blobs/{autoId}.habittd`, then writes Firestore doc with `payload: null, storagePath: ...`.
6. `_onSyncSuccess()` advances `_lastSyncTime = _syncCycleStartedAt`.
7. **End-to-end latency:** ~1.5 s debounce + ~200–500 ms Firestore write + ~200–500 ms listener push to Device B = **~2–2.5 seconds**.

### Listener path (Device B is open)

1. When Habitt Sync is active and app is in the foreground, `HabittSyncAdapter.watchRemoteChanges()` maintains two lightweight Firestore listeners:
   - **Deltas listener:** `users/{uid}/deltas.where('serverTime', isGreaterThanOrEqualTo: serverCursor).orderBy('serverTime')`
   - **Latest backup listener:** `users/{uid}/backups.orderBy('serverTime', descending: true).limit(1)` (catches compactions or `confirmUploadMine` resets immediately).
2. On `AppLifecycleState.paused`, `BackupProvider` **detaches both listeners** (saving battery and avoiding stale background sockets); on `AppLifecycleState.resumed`, it **re-attaches** them and runs a catch-up sync if stale.
3. When a new delta doc arrives from another `deviceId` (and `doc.id` not in `_kAppliedDeltaIdsKey` and `serverTime != null`):
   - `HabittSyncAdapter` caches the doc bytes (or fetches `storagePath` if spilled) in an in-memory queue and emits `RemoteChangeEvent(hasNewDeltas: true)`.
   - `BackupProvider._onRemoteFilesChanged(event)` triggers `performSync(false, SyncMode.realtimeDelta)` (respecting `_SyncRun` and `NewDayGate.readyForSync()` — if a sync is already running, sets `_remotePullRequestedDuringSync = true` and runs right after `_endRun()`, mirroring `_uploadRequestedDuringSync`).
   - `_downloadAndApplyPendingDeltas` decrypts the buffered bytes with `DK` and calls the **exact existing `_mergeBackupData`** → `Habit.merge(incoming, preserveLocalDayState: true)` → `mergeDaySnapshot` → `BackupService.rehydrateTodayFromSnapshot(keepNewerLocal: true, adoptAlways: ...)` → `HabitProvider.reloadAfterMerge()` → `resyncRemindersAfterMerge()` → `_reloadAfterMerges()` + streak recalc.
   - Advances `habitt_sync_server_cursor_ms` to the applied delta's `serverTime`.

### FCM path (Device B is backgrounded / closed)

1. Device A's delta write triggers Cloud Function `onDeltaCreated`.
2. Function checks `users/{uid}/sync/state.lastPushSentAt`: if < 60 s ago, exits early (avoids push floods during rapid logging).
3. Otherwise reads `users/{uid}/devices` where `deviceId != sourceDeviceId` and `fcmToken != null`, updates `lastPushSentAt`, and sends an FCM **data-only** message (`{type: "habitt_sync"}`, APNs `content-available: 1`, `apns-priority: 5`, `apns-push-type: background`; Android normal priority) — **zero habit content**.
4. **Device B behavior:**
   - **App in foreground:** ignored (Firestore listener already delivers faster).
   - **Android background (if OS grants wake):** `FirebaseMessaging.onBackgroundMessage` may run a quick delta pull or simply let next open sync; to avoid Hive multi-isolate box corruption (Hive CE is **not** multi-isolate safe!), **do NOT open Hive boxes from a background Dart isolate while the main isolate may be alive**. Instead, only trigger a sync if the main isolate is active, or record a flag in `SharedPreferences` (`fcm_sync_hint`) and rely on **next app open** for Hive merges.
   - **iOS background / terminated:** iOS frequently throttles or drops silent pushes (especially in Low Power Mode or after force-quit). Next app open re-attaches the listener and pulls all missed deltas (or the latest compacted backup) cleanly in the main isolate.

### Compaction path

1. After an upload (or on resume/launch), if `deltasSinceLastCountCheck >= 10`, check `adapter.countDeltas()` (1 Firestore read).
2. When `count >= 50`:
   - Attempt a Firestore transaction on `users/{uid}/sync/state`: proceed only if `compactingUntil == null || compactingUntil < now`, setting `compactingBy = myDeviceId, compactingUntil = now + 2 min`.
   - Record `compactionCutoff = latestDeltaServerTime` (and apply any remaining remote deltas first so the compacted backup is complete).
   - Upload a fresh v2 full backup to Cloud Storage `users/{uid}/backups/{backupId}.habitt`, create `users/{uid}/backups/{backupId}` with `supersedesUpToServerTime = compactionCutoff`, update `sync/metadata`, rotate to keep max 3 backups.
   - Batch-delete all deltas with `serverTime <= compactionCutoff` (`deleteBatch()` in chunks of 450; never delete deltas written *after* `compactionCutoff`!).
   - Clear compaction lease on `sync/state`.

### Conflict handling

Unchanged — 100% reused from `docs/backup_system.md`:
- Definition fields: `Habit.merge` per-field newest-wins, tie → local, `preserveLocalDayState: true`.
- Day-state tuple (`completed`, `skipped`, `amountCompleted`, `durationCompleted`, `dayGoal` + companion `healthSessions`, `healthManualOverride`): flows strictly through dated `Day` snapshots via `mergeDaySnapshot` + schedule filtering (`habitsCountingForDay`).
- Pause history: `Habit.unionPauseRanges`.
- Today mirror: `BackupService.rehydrateTodayFromSnapshot(keepNewerLocal: true, adoptAlways: addedHabitIds)`.
- Midnight safety: `NewDayGate.readyForSync()` prevents merges overlapping with `updateLastOpenedDate`.

### Offline behaviour — Firestore offline cache: **OFF**

**Recommendation: Explicitly disable Firestore offline persistence** (`FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false)`).

Why:
1. **Hive is already the local-first database.** Users can log, edit, and view full history offline indefinitely with zero Firestore dependency.
2. **Avoids duplicate offline delta storms.** If a user logs 30 changes on a flight, Hive + `BackupProvider` exports **1 single delta** upon reconnect. With Firestore persistence ON, Firestore would queue 30 separate delta documents (30 redundant copies of today's `Day`) and flush all 30 writes/reads/pushes on reconnect.
3. **Avoids ghost writes after `CloudStallException`.** `BackupProvider` expects failed uploads to throw and NOT secretly succeed later; Firestore's offline queue silently retries stale writes after the sync lock has already moved on.
4. **No double disk storage of encrypted blobs** and no need to `clearPersistence()` on account switch/sign-out.
5. **Minimal read penalty:** Firestore's 30-minute listener reconnect rule mainly hurts apps that listen to large collections. Our listener queries `deltas.where('serverTime', isGreaterThan: serverCursor)`, which returns **0 documents** when caught up — costing at most 1 minimum query read per reconnect.

### Migration, backend switching, and first-sync flows

Only one backend is active at a time (`_activeBackend`). Switching backends never touches local Hive data unless the user explicitly chooses "Replace local data" in `RestoreChoiceDialog`.

| Transition | Flow |
|---|---|
| **On-device → Habitt Sync (Device 1)** | Sign in → generate Key Bundle → confirm Recovery Code → upload `public/keys` + `meta/keyRecovery` → `performSync(true)` uploads full backup → start listener. |
| **Habitt Sync Device 2 (empty local DB)** | Sign in → pair via QR (or short code / Recovery Code) → install Key Bundle → auto-restore full backup + deltas (`performSync(true)` + `markRestored()`) → start listener. |
| **Habitt Sync Device 2 (non-empty local DB)** | Sign in → pair → install Key Bundle → `RestoreChoiceDialog` (**Merge** / **Replace local** / **Ignore backup & upload mine**, reusing `confirmMerge`, `confirmReplace`, `confirmUploadMine`). |
| **Google Drive / iCloud → Habitt Sync** | User disconnects Drive/iCloud first (or taps "Switch to Habitt Sync" with confirmation that Drive/iCloud sync will pause; existing Drive/iCloud backups are left intact as an archive). Local Hive DB already has the user's latest merged habits. App clears old backend cursors (`_lastSyncTime`, `_appliedDeltaIds`, `_lastAppliedBackupId`), signs into Habitt Sync (reusing the same Firebase UID if signing in with the same Google account — without requesting `drive.file` scope), sets up Key Bundle + Recovery Code, and uploads full backup (or shows `RestoreChoiceDialog` if a Habitt Sync vault already exists). |
| **Habitt Sync → Google Drive / iCloud** | Detach Firestore listeners, remove `users/{uid}/devices/{id}` (FCM token), clear Habitt Sync cursors, keep local Hive DB intact, activate Drive (`_ensureDriveAuthorization` requests `drive.file` scope) or iCloud (`activateICloud`). Existing Drive/iCloud `RestoreChoiceDialog` handles any prior backup there. |

---

## 6. Changes to Existing Code (File by File)

### New dependencies (`pubspec.yaml`)

| Package | Purpose | Risk / Platform Notes |
|---|---|---|
| `cloud_firestore` | Firestore queries & real-time listeners | Verify version alignment with `firebase_core: ^4.3.0` / `firebase_auth: ^6.1.3` (BoM match!). Increases iOS binary size (~10–15 MB via gRPC/BoringSSL); check iOS Podfile deployment target (already 15.6+). |
| `firebase_storage` | Full backups & > 750 KiB delta blobs | Same Firebase SDK BoM alignment. |
| `firebase_messaging` | Silent data pushes (FCM/APNs) | Requires Push Notifications + Background Modes (`remote-notification`) entitlements on iOS and APNs Auth Key uploaded to Firebase Console. |
| `firebase_app_check` | Protect Firestore/Storage/Functions from abuse | Must roll out in monitor mode first; debug provider tokens needed for dev/CI builds. |
| `sign_in_with_apple` | App Store Guideline 4.8 compliance | Requires Sign in with Apple capability in Apple Developer Portal + Service ID for Android/Web. |
| `qr_flutter` | Render pairing QR code | Pure Dart, low risk. |
| `mobile_scanner` | Scan pairing QR code on iOS/Android/macOS/Web | Needs `NSCameraUsageDescription` (iOS) and `CAMERA` permission (Android); desktop Windows/Linux fall back to short code. |

*(No new crypto packages needed — `cryptography: ^2.7.0` already ships `X25519`, `Ed25519`, `Hkdf`, `AesGcm`, `Pbkdf2`, `Sha256`.)*

### Existing & new files

| File | Change | Key Risks |
|---|---|---|
| `lib/services/cloud_storage_adapter.dart` | Add `RemoteChangeEvent`, `watchRemoteChanges()`, `deleteBatch()`, `countDeltas()`, and capability getters (`managesKeyExternally`, `supportsServerManagedTtl`, `sharesDeviceList`, `compactionThreshold`, `autoSyncDebounceOverride`). | Low — default implementations preserve Drive & iCloud untouched. |
| `lib/services/drive_storage_adapter.dart` | Override `sharesDeviceList => true`. | Negligible. |
| `lib/services/icloud_storage_adapter.dart` | Override `managesKeyExternally => true`. | Negligible. |
| `lib/services/habitt_sync_adapter.dart` *(new)* | Implement `CloudStorageAdapter` over Firestore + Cloud Storage: snapshot listeners, in-memory delta buffer, server-timestamp cursor (`habitt_sync_server_cursor_ms`), 750 KiB spillover to Storage, `count()` aggregation, compaction lease transaction, `WriteBatch` deletes, `withStallLimit` timeouts on all calls. | **High** — listener error/reconnect edge cases, `serverTime == null` on local echo, spillover orphan cleanup. Mitigate with thorough unit tests using fake Firestore/Storage + emulator integration tests. |
| `lib/services/habitt_auth_service.dart` *(new)* | Encapsulate Firebase Auth sign-in for Google (identity scopes only, no Drive scope), Sign in with Apple (nonce + SHA-256), Email+Password, provider linking (`linkWithCredential`, `account-exists-with-different-credential`), password reset, and re-authentication for account deletion. | **Medium** — Apple Hide My Email & `requires-recent-login` reauth flows; keeping Android Credential Manager silent on cold start (do not call `attemptLightweightAuthentication()` on Android startup, same lesson as `BackupProvider.initialize`). |
| `lib/services/habitt_key_manager.dart` *(new)* | Generate/store Key Bundle (`DK`, `IK_enc`, `IK_sig`) in `FlutterSecureStorage` (`synchronizable: false`), Crockford Base32 128-bit Recovery Code encode/decode + wrap/unwrap `meta/keyRecovery`, QR ECDH + short-code SAS pairing state machine, local-only PIN lock for Habitt Sync. | **High** — cryptographic correctness & key loss prevention. Must have deterministic test vectors (round-trip wrap/unwrap, wrong recovery code, MITM `qrSecret` tamper rejection, SAS match). |
| `lib/services/fcm_sync_service.dart` *(new)* | Request/refresh FCM token, upsert to `users/{uid}/devices/{id}`, handle incoming data-only messages without touching Hive from a background isolate. | **Medium** — iOS APNs token timing (APNs token may not be ready immediately on launch); Hive isolate safety. |
| `lib/services/backup_service.dart` | Optional: add `compress: bool` parameter (gzip before `_encryptWithKey`, gunzip before JSON decode when envelope has `'compressed': true`) while keeping v2/v3 default uncompressed for Drive/iCloud compatibility. Keep all existing methods intact. | **Low** — must preserve backward compatibility with v1/v2/v3 and `durationSchemaVersion`. |
| `lib/providers/backup_provider.dart` | Add `BackupBackend.habittSync`, `SyncMode.realtimeDelta`, `_remoteChangeSub` + `_onRemoteFilesChanged`, `_remotePullRequestedDuringSync`, `activateHabittSync` / `deactivateHabittSync`, server-cursor & `supersedesUpToServerTime` compaction skip, capability-driven `_syncKey` / `_sharesDevices` / `_rotateDeltaFiles` / debounce / periodic timer, quiet-pill flag for real-time deltas, callable-function `deleteAccount`, `restoreDecisionBackend` enum (replacing `restoreDecisionIsICloud` bool). | **High** — largest file (3,093 lines) and core state machine. Keep Drive/iCloud code paths guarded by capability flags and cover with existing + new `BackupProvider` tests (`_SyncRun`, `NewDayGate`, concurrent listener + upload). |
| `lib/pages/home_page.dart` | Detach/re-attach Habitt Sync listener on `paused`/`resumed` lifecycle transitions; skip `_maybeShowSyncOverlay` for quiet real-time delta syncs; show "Unlock Habitt Sync" prompt if `pendingKeyPairing` is true. | **Medium** — ensure `flushPendingSyncIfNeeded()` finishes uploading before listener teardown on pause. |
| `lib/widgets/sheets/backup_sheet.dart` | Pass active `BackupBackend` (not just `bool isICloud`) to `BackupSignedInSection`; surface pairing/recovery unlock flow when signed in without local keys. | Low. |
| `lib/widgets/backup/backup_signed_out_section.dart` | Add **Habitt Sync** option card (gated by feature flag during rollout) alongside Google Drive and iCloud. | Low. |
| `lib/widgets/backup/backup_signed_in_section.dart` | Handle `BackupBackend.habittSync`: show "Real-time sync active" status, "Link another device", "View Recovery Code", "Paired Devices", "Account & Sign-in Methods", local-only PIN wording, "Disconnect Habitt Sync", and "Delete Account" (calls Cloud Function). | Medium — clear copy so users understand local PIN vs Recovery Code. |
| `lib/widgets/dialogs/restore_choice_dialog.dart` | Support 3 backend names (`Google Drive`, `iCloud`, `Habitt Sync`) instead of `bool isICloud`. | Low. |
| `lib/widgets/settings/sync_settings.dart` | Hide `SyncSpeedSetting` when `BackupBackend.habittSync` is active (real-time has no speed toggle); keep `HealthDeviceSetting` visible (`SyncDevicesProvider` works across iOS & Android on Habitt Sync!). | Low. |
| `lib/widgets/profile/profile_top_part.dart` | Display signed-in Firebase Auth email/name for Habitt Sync (not just `bp.currentUser != null` Google identity). | Low. |
| `lib/widgets/habitt_sync/*` *(new folder)* | Dedicated widgets per `CLAUDE.md` / folder conventions: `habitt_sign_in_sheet.dart`, `recovery_code_sheet.dart`, `pair_device_qr_sheet.dart`, `scan_pair_qr_sheet.dart`, `paired_devices_sheet.dart`, `account_linking_sheet.dart`. | Medium — camera permissions & responsive layouts across mobile/web/desktop. |
| `lib/l10n/app_{en,bs,de,es,fr,it,pt,tr}.arb` | **Append all new localization keys at the bottom of each of the 8 ARB files** (never reorder or insert in the middle, per repo rule), then run `flutter gen-l10n`. Roughly ~45–60 new keys (sign-in, recovery code, QR pairing, short code/SAS, paired devices, errors, deletion warnings). | Low — run `flutter_arb_translator` / review translations for all 8 locales. |
| `functions/` *(new)*, `firestore.rules`, `storage.rules`, `firestore.indexes.json`, `firebase.json` | Cloud Functions v2 (TypeScript), Security Rules, indexes, and Firebase CLI config blocks. | Medium — test rules thoroughly with Firebase Emulator Suite before deploying. |
| `ios/Runner/*`, `android/app/*` | Capabilities/entitlements (Sign in with Apple, Push Notifications, Background Remote Notification, Camera usage description, App Attest / Play Integrity). | Medium — Apple Developer Portal & Play Console configuration must match bundle ID `com.shellz.habitt`. |
| `docs/realtime_sync.md` *(new)*, `docs/backup_system.md`, `CLAUDE.md` | Create `docs/realtime_sync.md` documenting the shipped implementation; update `docs/backup_system.md` (per its maintenance rule); update `CLAUDE.md` Project Overview, Third-Party Integrations, and add a **Habitt Sync** section with `**Maintenance rule:** Any change to Habitt Sync, its key scheme, pairing, rules or Cloud Functions must also update docs/realtime_sync.md.` | Low. |
| `privacy.md`, `tos.md`, `website/index.html`, `website/delete-account.html` *(new)* | Update privacy claims & legal disclosures; add public web account-deletion page for Google Play compliance. | **High (Store Review)** — missing web deletion link or outdated privacy labels will cause Play/App Store rejection. |

---

## 7. Shared Habits — Future Architecture (Not Built Now)

> **Future work:** None of the collections, rules, or functions below are deployed in Phase 1–4. The current design ensures **zero migration** when Shared Habits ships because every Habitt Sync user already has `users/{uid}/public/keys` (`pubEnc`, `pubSig`, `keySig`) and a synced Key Bundle (`IK_enc`, `IK_sig`).

### Key wrapping & member removal

1. **Personal data isolation:** Personal habits and days remain encrypted strictly under the user's `DK` in `users/{uid}/`. Sharing one habit never touches or exposes `DK`.
2. **Creating a shared habit:**
   - Creator mints a random 256-bit **Share Key** `SK_1` (`epoch: 1`).
   - Creator encrypts the shared habit definition (name, icon, schedule, tracking target) with `SK_1` (AES-256-GCM).
   - For each invited member `M` (creator fetches `users/{M}/public/keys` and verifies `keySig` with `M.pubSig`):
     - Creator generates ephemeral X25519 `(eph_priv, eph_pub)`, computes `shared = X25519(eph_priv, M.pubEnc)`, derives `wrapKey = HKDF-SHA256(shared, salt: shareId || epoch, info: "habitt-share-wrap-v1")`.
     - Wraps `SK_1` with AES-256-GCM and signs the envelope with creator's `IK_sig` so `M` knows the key came from the real inviter (not a forged server doc).
     - Stores the wrapped key in `shares/{shareId}/members/{M}`.
   - Optional anti-MITM verification: friends can compare a 6-digit safety number derived from `SHA-256(sort(pubSig_A, pubSig_B))` (in person or over another channel), just like Signal/WhatsApp.
3. **Logging shared progress:**
   - When member `M` completes or updates the shared habit locally, the app writes an encrypted event/snapshot under `SK_epoch` to `shares/{shareId}/progress/{M}_{YYYY-MM-DD}` (or appends to `shares/{shareId}/events/{eventId}`), containing only that habit's day-state and optional short note.
   - Other members' real-time listeners on `shares/{shareId}/progress` decrypt using their cached `SK_epoch` and render friends' progress cards.
4. **Removing a member (key rotation):**
   - Owner deletes `shares/{shareId}/members/{removedUid}` (immediately cutting off Firestore read/write access via Security Rules).
   - Owner mints `SK_{epoch+1}`, wraps it to every *remaining* member's `pubEnc`, updates `shares/{shareId}.epoch = epoch + 1` and each remaining `members/{uid}.wrappedKey`, and re-encrypts the shared habit definition under `SK_{epoch+1}`.
   - All future progress writes use `SK_{epoch+1}` (forward secrecy from removal onward). The removed member retains only whatever historical data they had already seen while a member.

### Future Firestore data model sketch

```text
shares/{shareId}
├── ownerUid: String
├── epoch: int                              // current SK epoch
├── encryptedDef: Blob                      // habit definition encrypted with SK_epoch
├── createdAt / updatedAt: Timestamp
│
├── members/{memberUid}
│   ├── role: "owner" | "member"
│   ├── epoch: int
│   ├── ephPub: String                      // ephemeral X25519 pub used to wrap SK_epoch
│   ├── wrappedKey: Blob                    // SK_epoch wrapped to member's pubEnc
│   ├── keySig: String                      // owner Ed25519 signature over envelope
│   ├── notifyOnCompletion: bool            // opt-in preference for friend pushes
│   └── joinedAt: Timestamp
│
└── events/{eventId}                        // TTL 30 days
    ├── actorUid: String                    // plaintext routing metadata
    ├── epoch: int
    ├── kind: "completion" | "progress" | "def_update"
    ├── payload: Blob                       // encrypted with SK_epoch (date, day-state, optional display name)
    └── serverTime: Timestamp
```

### Future friend notifications (E2EE-preserving)

When `shares/{shareId}/events/{eventId}` is created, a Cloud Function `onShareEventCreated` checks `members/` where `uid != actorUid && notifyOnCompletion == true` and fans out an FCM push:
- **Zero-metadata fallback:** Generic notification ("A friend made progress on a shared habit") — server sees zero habit names.
- **Rich local-decryption notification (recommended for Shared Habits):** Send the small `payload` ciphertext + `shareId` + `epoch` in the FCM data payload. On Android (`onMessageReceived`) and iOS (**Notification Service Extension**, sharing the cached `SK_epoch` via App Group Keychain — Habitt already has an App Group for `HabittWidgets`!), the device decrypts `payload` locally and displays `"Alex completed Morning Run"` while Firebase/APNs/FCM still see only ciphertext! *(Note: avoid gzip compression on shared payloads to eliminate any length-based compression oracle across multi-user messages.)*

---

## 8. Security Rules & App Check

### `firestore.rules` (full text)

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function isSignedIn() {
      return request.auth != null;
    }

    function isOwner(uid) {
      return isSignedIn() && request.auth.uid == uid;
    }

    // Active device check: ensures a revoked/lost device cannot keep writing deltas.
    function isRegisteredDevice(uid, deviceId) {
      return deviceId is string
        && deviceId.size() >= 8
        && deviceId.size() <= 64
        && exists(/databases/$(database)/documents/users/$(uid)/devices/$(deviceId));
    }

    function validBlobOrNull(field, maxBytes) {
      return field == null || (field is bytes && field.size() <= maxBytes);
    }

    // Deny everything by default
    match /{document=**} {
      allow read, write: if false;
    }

    match /users/{uid} {
      // Public keys: owner writes, any authenticated user can read (for future sharing)
      match /public/keys {
        allow read: if isSignedIn();
        allow write: if isOwner(uid)
          && request.resource.data.keys().hasOnly([
            'pubEnc', 'pubSig', 'keySig', 'keyVersion', 'updatedAt'
          ])
          && request.resource.data.pubEnc is string
          && request.resource.data.pubEnc.size() <= 128
          && request.resource.data.pubSig is string
          && request.resource.data.pubSig.size() <= 128
          && request.resource.data.keySig is string
          && request.resource.data.keySig.size() <= 256
          && request.resource.data.keyVersion is int
          && request.resource.data.keyVersion >= 1
          && request.resource.data.updatedAt == request.time;
      }

      // Recovery-code-wrapped Key Bundle: strictly owner-only
      match /meta/keyRecovery {
        allow read: if isOwner(uid);
        allow write: if isOwner(uid)
          && request.resource.data.keys().hasOnly([
            'version', 'keyVersion', 'salt', 'nonce', 'ciphertext', 'tag', 'updatedAt'
          ])
          && request.resource.data.version == 1
          && request.resource.data.keyVersion is int
          && request.resource.data.salt is string && request.resource.data.salt.size() <= 64
          && request.resource.data.nonce is string && request.resource.data.nonce.size() <= 64
          && request.resource.data.ciphertext is string && request.resource.data.ciphertext.size() <= 4096
          && request.resource.data.tag is string && request.resource.data.tag.size() <= 64
          && request.resource.data.updatedAt == request.time;
        allow delete: if isOwner(uid);
      }

      // Encrypted sync metadata (replaces metadata.meta)
      match /sync/metadata {
        allow read, delete: if isOwner(uid);
        allow write: if isOwner(uid)
          && request.resource.data.keys().hasOnly(['payload', 'deviceId', 'serverTime'])
          && request.resource.data.payload is bytes
          && request.resource.data.payload.size() <= 16384
          && isRegisteredDevice(uid, request.resource.data.deviceId)
          && request.resource.data.serverTime == request.time;
      }

      // Compaction lease & sync state (lastPushSentAt is server-managed; client may not fake it)
      match /sync/state {
        allow read, delete: if isOwner(uid);
        allow write: if isOwner(uid)
          && request.resource.data.keys().hasOnly([
            'compactingBy', 'compactingUntil', 'latestBackupId', 'lastPushSentAt'
          ])
          && (
            !('lastPushSentAt' in request.resource.data)
            || (resource != null && request.resource.data.lastPushSentAt == resource.data.lastPushSentAt)
          );
      }

      // Registered devices (for FCM & revocation)
      match /devices/{deviceId} {
        allow read, delete: if isOwner(uid);
        allow write: if isOwner(uid)
          && deviceId.size() >= 8 && deviceId.size() <= 64
          && request.resource.data.keys().hasOnly([
            'deviceId', 'platform', 'encryptedLabel', 'fcmToken',
            'appVersion', 'createdAt', 'lastSeenAt'
          ])
          && request.resource.data.deviceId == deviceId
          && request.resource.data.platform in ['ios', 'android', 'web', 'macos', 'windows', 'linux']
          && validBlobOrNull(request.resource.data.get('encryptedLabel', null), 1024)
          && (request.resource.data.get('fcmToken', null) == null
              || (request.resource.data.fcmToken is string && request.resource.data.fcmToken.size() <= 512))
          && request.resource.data.appVersion is string && request.resource.data.appVersion.size() <= 32
          && request.resource.data.lastSeenAt == request.time;
      }

      // Encrypted deltas (<= 750 KiB inline Blob, or Storage spillover path)
      match /deltas/{deltaId} {
        allow read, delete: if isOwner(uid);
        allow create: if isOwner(uid)
          && request.resource.data.keys().hasOnly([
            'name', 'deviceId', 'shortDeviceId', 'version', 'compressed',
            'sizeBytes', 'payload', 'storagePath', 'serverTime', 'expiresAt'
          ])
          && request.resource.data.name is string && request.resource.data.name.size() <= 128
          && isRegisteredDevice(uid, request.resource.data.deviceId)
          && request.resource.data.shortDeviceId is string && request.resource.data.shortDeviceId.size() <= 16
          && request.resource.data.version == 3
          && request.resource.data.compressed is bool
          && request.resource.data.sizeBytes is int
          && request.resource.data.sizeBytes > 0
          && request.resource.data.sizeBytes <= 10485760
          && validBlobOrNull(request.resource.data.get('payload', null), 768000)
          && (
            (request.resource.data.payload != null && request.resource.data.storagePath == null)
            || (request.resource.data.payload == null
                && request.resource.data.storagePath == 'users/' + uid + '/delta_blobs/' + deltaId + '.habittd')
          )
          && request.resource.data.serverTime == request.time
          && request.resource.data.expiresAt is timestamp
          && request.resource.data.expiresAt > request.time
          && request.resource.data.expiresAt <= request.time + duration.value(8, 'd');
        allow update: if false; // Deltas are immutable once written
      }

      // Full backup metadata index (ciphertext lives in Cloud Storage)
      match /backups/{backupId} {
        allow read, delete: if isOwner(uid);
        allow create: if isOwner(uid)
          && request.resource.data.keys().hasOnly([
            'name', 'deviceId', 'version', 'compressed', 'sizeBytes',
            'storagePath', 'supersedesUpToServerTime', 'serverTime'
          ])
          && request.resource.data.name is string && request.resource.data.name.size() <= 128
          && isRegisteredDevice(uid, request.resource.data.deviceId)
          && request.resource.data.version == 2
          && request.resource.data.compressed is bool
          && request.resource.data.sizeBytes is int
          && request.resource.data.sizeBytes > 0
          && request.resource.data.sizeBytes <= 52428800
          && request.resource.data.storagePath == 'users/' + uid + '/backups/' + backupId + '.habitt'
          && request.resource.data.serverTime == request.time;
        allow update: if false;
      }

      // Ephemeral device pairing sessions (5-min max TTL)
      match /pairing/{sessionId} {
        allow read, delete: if isOwner(uid);
        allow create: if isOwner(uid)
          && request.resource.data.keys().hasOnly([
            'state', 'mode', 'code', 'pubB', 'createdAt', 'expiresAt'
          ])
          && request.resource.data.state == 'waiting'
          && request.resource.data.mode in ['qr', 'code']
          && request.resource.data.createdAt == request.time
          && request.resource.data.expiresAt is timestamp
          && request.resource.data.expiresAt > request.time
          && request.resource.data.expiresAt <= request.time + duration.value(10, 'm');
        allow update: if isOwner(uid)
          && request.resource.data.keys().hasOnly([
            'state', 'mode', 'code', 'pubB', 'pubA', 'nonce', 'ciphertext', 'tag',
            'createdAt', 'expiresAt'
          ])
          && request.resource.data.state in ['confirming', 'delivered']
          && resource.data.expiresAt > request.time
          && (!('ciphertext' in request.resource.data)
              || request.resource.data.ciphertext == null
              || (request.resource.data.ciphertext is string
                  && request.resource.data.ciphertext.size() <= 4096));
      }
    }

    // ─── FUTURE WORK: Shared Habits (disabled until Phase 5+) ───────────────
    // match /shares/{shareId} {
    //   function isMember() {
    //     return isSignedIn()
    //       && exists(/databases/$(database)/documents/shares/$(shareId)/members/$(request.auth.uid));
    //   }
    //   function isShareOwner() {
    //     return isSignedIn() && resource.data.ownerUid == request.auth.uid;
    //   }
    //   allow read: if isMember();
    //   allow create: if isSignedIn() && request.resource.data.ownerUid == request.auth.uid;
    //   allow update, delete: if isShareOwner();
    //
    //   match /members/{memberUid} {
    //     allow read: if isMember();
    //     allow create, update: if isShareOwner();
    //     allow delete: if isShareOwner() || (isSignedIn() && request.auth.uid == memberUid);
    //   }
    //   match /events/{eventId} {
    //     allow read: if isMember();
    //     allow create: if isMember()
    //       && request.resource.data.actorUid == request.auth.uid
    //       && request.resource.data.payload is bytes
    //       && request.resource.data.payload.size() <= 16384
    //       && request.resource.data.serverTime == request.time;
    //     allow update, delete: if false;
    //   }
    // }
  }
}
```

### `storage.rules` (full text)

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /{allPaths=**} {
      allow read, write: if false;
    }

    // Full encrypted backups (max 50 MiB)
    match /users/{uid}/backups/{fileName} {
      allow read, delete: if request.auth != null && request.auth.uid == uid;
      allow create: if request.auth != null
        && request.auth.uid == uid
        && fileName.matches('^[a-zA-Z0-9_-]{1,64}\\.habitt$')
        && request.resource.size > 0
        && request.resource.size <= 50 * 1024 * 1024;
      allow update: if false;
    }

    // Spillover delta blobs > 750 KiB (max 10 MiB)
    match /users/{uid}/delta_blobs/{fileName} {
      allow read, delete: if request.auth != null && request.auth.uid == uid;
      allow create: if request.auth != null
        && request.auth.uid == uid
        && fileName.matches('^[a-zA-Z0-9_-]{1,64}\\.habittd$')
        && request.resource.size > 0
        && request.resource.size <= 10 * 1024 * 1024;
      allow update: if false;
    }
  }
}
```

*(Note: Verify `exists()` rule cost in `deltas` create — each `exists()` in Firestore Security Rules counts as 1 document read. At 25 deltas/day that adds 750 reads/user/month = $0.00022/user/month in `europe-west1`, which is trivial for the security benefit of instantly blocking writes from a revoked device!)*

### Firebase App Check

- **Providers:** App Attest (iOS/macOS, DeviceCheck fallback for older iOS if needed), Play Integrity (Android), reCAPTCHA Enterprise (Web).
- **Protected services:** Cloud Firestore, Cloud Storage, and Callable Cloud Functions (`enforceAppCheck: true`).
- **Rollout:** Ship SDK in monitoring-only mode during beta; inspect Firebase Console verified-request ratio across all platforms (including Android sideloaded/debug builds via debug tokens); enforce only once verified traffic exceeds 99%.

---

## 9. Cloud Functions

All functions use **Cloud Functions for Firebase (2nd gen, Node.js 22 / TypeScript)** deployed in **`europe-west1`** (same region as Firestore to avoid cross-region egress and latency).

| Function | Trigger | Purpose |
|---|---|---|
| `onDeltaCreated` | Firestore `onDocumentCreated('users/{uid}/deltas/{deltaId}')` | Send rate-limited silent FCM wake push to the user's other devices; prune dead FCM tokens. |
| `onDeltaDeleted` | Firestore `onDocumentDeleted('users/{uid}/deltas/{deltaId}')` | If `storagePath != null`, delete the spilled blob from Cloud Storage (covers TTL expiry & compaction). |
| `onBackupDeleted` | Firestore `onDocumentDeleted('users/{uid}/backups/{backupId}')` | Delete the corresponding `.habitt` file from Cloud Storage so Storage never leaks orphans. |
| `deleteUserAccount` | HTTPS Callable (`enforceAppCheck: true`, auth required) | Wipe all Firestore subcollections (`recursiveDelete`), delete `users/{uid}/` prefix in Cloud Storage, revoke Sign in with Apple refresh token (Apple REST API), and delete Firebase Auth user. |
| `cleanupDeletedUser` | Auth user-deleted trigger (`beforeUserDeleted` / v1 `auth.user().onDelete` — verify v2 availability in Firebase docs) | Safety net if an admin or external web tool deletes an Auth user directly: runs `recursiveDelete` + Storage prefix delete. |

### Pseudo-code

```typescript
// 1. onDeltaCreated — rate-limited silent FCM wake push (zero habit content)
export const onDeltaCreated = onDocumentCreated(
  { document: "users/{uid}/deltas/{deltaId}", region: "europe-west1", memory: "256MiB" },
  async (event) => {
    const uid = event.params.uid;
    const data = event.data?.data();
    if (!data) return;

    const stateRef = db.doc(`users/${uid}/sync/state`);
    const shouldPush = await db.runTransaction(async (tx) => {
      const snap = await tx.get(stateRef);
      const lastPush = snap.get("lastPushSentAt")?.toMillis() ?? 0;
      if (Date.now() - lastPush < 60_000) return false; // 60s coalesce window
      tx.set(stateRef, { lastPushSentAt: FieldValue.serverTimestamp() }, { merge: true });
      return true;
    });
    if (!shouldPush) return;

    const devicesSnap = await db.collection(`users/${uid}/devices`).get();
    const targets = devicesSnap.docs
      .filter((d) => d.id !== data.deviceId && typeof d.get("fcmToken") === "string")
      .map((d) => ({ ref: d.ref, token: d.get("fcmToken") as string }));
    if (targets.length === 0) return;

    const resp = await messaging.sendEachForMulticast({
      tokens: targets.map((t) => t.token),
      data: { type: "habitt_sync" }, // NO habit content, NO notification block
      apns: {
        headers: { "apns-push-type": "background", "apns-priority": "5" },
        payload: { aps: { "content-available": 1 } },
      },
      android: { priority: "normal" },
    });

    // Prune invalid tokens
    const batch = db.batch();
    resp.responses.forEach((r, i) => {
      if (!r.success && r.error?.code === "messaging/registration-token-not-registered") {
        batch.update(targets[i].ref, { fcmToken: FieldValue.delete() });
      }
    });
    await batch.commit();
  }
);

// 2. onDeltaDeleted & onBackupDeleted — prevent Storage orphans
export const onDeltaDeleted = onDocumentDeleted(
  { document: "users/{uid}/deltas/{deltaId}", region: "europe-west1", memory: "256MiB" },
  async (event) => {
    const path = event.data?.get("storagePath");
    if (typeof path === "string" && path.startsWith(`users/${event.params.uid}/delta_blobs/`)) {
      await bucket.file(path).delete({ ignoreNotFound: true });
    }
  }
);

export const onBackupDeleted = onDocumentDeleted(
  { document: "users/{uid}/backups/{backupId}", region: "europe-west1", memory: "256MiB" },
  async (event) => {
    const path = event.data?.get("storagePath");
    if (typeof path === "string" && path.startsWith(`users/${event.params.uid}/backups/`)) {
      await bucket.file(path).delete({ ignoreNotFound: true });
    }
  }
);

// 3. deleteUserAccount — full GDPR/App Store/Play erasure
export const deleteUserAccount = onCall(
  { region: "europe-west1", enforceAppCheck: true, memory: "512MiB", timeoutSeconds: 120 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign-in required.");
    const uid = request.auth.uid;

    // Optional: require auth_time within last 5 minutes for sensitive deletion
    const authTime = request.auth.token.auth_time ?? 0;
    if (Date.now() / 1000 - authTime > 300) {
      throw new HttpsError("failed-precondition", "requires-recent-login");
    }

    // 1. Revoke Sign in with Apple refresh token if caller passed fresh appleAuthCode
    if (typeof request.data?.appleAuthCode === "string") {
      await revokeAppleToken(request.data.appleAuthCode); // Apple /auth/revoke REST API
    }

    // 2. Recursively delete Firestore tree users/{uid}
    await db.recursiveDelete(db.doc(`users/${uid}`));

    // 3. Delete all Cloud Storage objects under users/{uid}/
    await bucket.deleteFiles({ prefix: `users/${uid}/` });

    // 4. Delete Firebase Auth account
    await auth.deleteUser(uid);
    return { deleted: true };
  }
);
```

*(Note on Sign in with Apple token revocation: App Store Guideline 5.1.1(v) requires revoking the user's Sign in with Apple token upon account deletion. Passing a fresh `authorizationCode` obtained during the re-authentication step into `deleteUserAccount` lets the server exchange it for a refresh token and call `https://appleid.apple.com/auth/revoke` without ever storing Apple refresh tokens in Firestore!)*

---

## 10. Cost Estimate (Blaze Plan)

### Assumptions

- **Activity:** 20–50 raw changes/day/user → modeled at **35 raw changes/day**, batched by the 1.5 s debounce into **25 delta uploads/day** (**750 deltas/month/user**). A high-activity sensitivity column (50 deltas/day) is included below.
- **Devices:** 2 active devices per user.
- **Payload sizes:** Uncompressed delta ≈ **20 KiB** (or **~5 KiB** with gzip-before-encrypt); full backup ≈ **3 MiB** (3 retained = 9 MiB/user uncompressed; **~2.25 MiB/user** gzipped).
- **Compaction:** Every 50 deltas = 15 compactions/month/user. With the `supersedesUpToServerTime` skip optimization, caught-up devices skip downloading compacted full backups, keeping Storage egress to **~8 MiB/user/month** (new devices, offline catch-up, manual restore).
- **Region & rates:** Single-region **`europe-west1`** (verify current unit prices at `https://firebase.google.com/pricing` and `https://cloud.google.com/firestore/pricing` before launch; prices below reflect published Standard Edition Tier-1 single-region rates):
  - Firestore: reads $0.03 / 100k (50k/day free), writes $0.09 / 100k (20k/day free), deletes $0.01 / 100k (20k/day free for manual/batch; $0 free for TTL), storage $0.15 / GiB/mo (1 GiB free), network egress $0.12 / GiB (10 GiB/mo free).
  - Cloud Storage (`europe-west1`, no US Always-Free tier on new `*.firebasestorage.app` buckets): storage $0.026 / GB/mo, egress ~$0.12 / GB, Class A ops $0.005 / 1k, Class B ops $0.0004 / 1k.
  - Cloud Functions v2: $0.40 / M invocations (2M/mo free), $0.0000025 / GB-sec (400k free), $0.00001 / GHz-sec (200k free).
  - FCM & standard Firebase Auth (Google, Apple, Email/Password): **$0** (free; do not upgrade Auth to paid Identity Platform unless needed).

### Per-user monthly workload (25 deltas/day, 2 devices)

| Resource | Operations / Volume per Active User / Month | Breakdown |
|---|---|---|
| **Firestore reads** | ~2,750 | 1,500 listener deliveries (both devices; client skips self) + 750 Security Rules `exists(device)` checks + 480 app-launch/resume reconnects & backup checks + 20 `count()` / `sync/state` reads |
| **Firestore writes** | ~1,100 | 750 delta writes + 45 compaction meta/lease writes + ~275 `lastPushSentAt` updates (coalesced) + 30 device heartbeats |
| **Firestore deletes** | ~765 | 750 batch-deleted deltas + 15 rotated backup metadata docs |
| **Firestore storage** | ~0.5 MiB | Avg 25 pending deltas × 20 KiB + small metadata docs |
| **Firestore egress** | ~29 MiB uncompressed (~7.5 MiB gzipped) | 1,500 delta reads × 20 KiB (or 5 KiB gzipped) |
| **Cloud Storage stored** | 9 MiB uncompressed (~2.3 MiB gzipped) | 3 retained full backups |
| **Cloud Storage egress** | ~8 MiB uncompressed (~2 MiB gzipped) | Offline catch-up + new devices (thanks to compaction-skip) |
| **Cloud Functions** | ~765 invocations | 750 `onDeltaCreated` + 15 `onBackupDeleted` (~256 MiB × 100 ms each) |

### Monthly cost projection (`europe-west1`, Blaze plan)

| Component | 1,000 active users | 10,000 active users | 100,000 active users |
|---|---:|---:|---:|
| Firestore reads | $0.38 | $7.80 | $82.05 |
| Firestore writes | $0.45 | $9.36 | $98.46 |
| Firestore deletes | $0.02 | $0.71 | $7.59 |
| Firestore storage | $0.00 | $0.60 | $7.35 |
| Firestore network egress *(uncompressed)* | $2.28 | $33.60 | $346.80 |
| Cloud Storage (storage + egress + ops) | $1.20 | $12.10 | $121.00 |
| Cloud Functions (`onDeltaCreated` + cleanup) | $0.00 *(in free tier)* | $2.30 | $45.00 |
| FCM + Firebase Auth | $0.00 | $0.00 | $0.00 |
| **Total (uncompressed payloads)** | **~$4.33 / mo** | **~$66 / mo** | **~$708 / mo** |
| **Per active user / month (uncompressed)** | **~$0.0043** | **~$0.0066** | **~$0.0071** |
| **Total WITH gzip-before-encrypt (~4× smaller)** | **~$1.35 / mo** | **~$31 / mo** | **~$357 / mo** |
| **Per active user / month (gzipped)** | **~$0.0014** | **~$0.0031** | **~$0.0036** |
| *Sensitivity: 50 deltas/day (gzipped)* | *~$3.50 / mo* | *~$60 / mo* | *~$680 / mo* |

**Three high-leverage cost takeaways:**
1. **Gzip-before-encrypt cuts total bills almost in half at scale** (saves ~$350/mo at 100k users because Firestore network egress is the single largest cost driver!).
2. **The `supersedesUpToServerTime` compaction-skip optimization saves ~$620/mo at 100k users** in Cloud Storage egress alone.
3. **Multi-region `eur3` vs single-region `europe-west1`:** Multi-region doubles Firestore op costs (+$188/mo at 100k users) with minimal user-visible benefit for a local-first habit app. Stick to single-region `europe-west1`.
4. **Optional Phase-1 savings:** If `onDeltaCreated` (FCM wake push) is omitted or deferred to Phase 2 (remember: open-app real-time sync works 100% via Firestore listeners without FCM!), Cloud Functions invocations drop by 98% (~$45/mo + ~$25/mo in `lastPushSentAt` writes saved at 100k users).

---

## 11. Privacy and Compliance Checklist

### Repository & marketing copy changes

- [ ] **`CLAUDE.md` (line 7):** Replace *"No analytics or server-side data collection"* with *"No analytics or ads. Local-first by default; optional Google Drive, iCloud, and zero-knowledge E2EE Habitt Sync (Firebase) backends."*
- [ ] **`website/index.html`:**
  - Update `<meta name="description">` (line 7) and Privacy section (lines 180–232), especially the SVG flow diagram crossing out *"Our servers"* (line 232) and FAQ answers (lines 621–637).
  - Reframe clearly: local-only by default (no account, no server); opt-in Habitt Sync relays only end-to-end encrypted data that ThinkingApp cannot read.
- [ ] **`website/delete-account.html` (new):** Publicly accessible, unauthenticated webpage explaining how to delete a Habitt Sync account (in-app path + web deletion request form/email processed within 30 days) and exactly what is deleted vs retained. Required by Google Play User Data Policy.
- [ ] **`privacy.md`:**
  - **Section 2 (Data Controller):** ThinkingApp (Ibrahim Bećirović, Italy) remains Data Controller. Under GDPR, **client-side encrypted data is still personal data** (pseudonymized/encrypted, decryptable by the user), and Auth emails/UIDs/device IDs/FCM tokens are plaintext personal data.
  - **Section 3 & 4:** Document Habitt Sync clearly: what is stored encrypted (habits, completions, notes, health progress), what routing metadata is stored in plaintext (table from Section 2), and that keys never leave user devices except wrapped by the user's Recovery Code.
  - **Section 5 (Health Data):** State explicitly that if the user enables both Health sync and Habitt Sync, Health-derived habit progress values travel inside the E2EE sync payload (matching existing Drive wording in line 45), unreadable by ThinkingApp and never shared/sold/used for ads or AI. Verify compliance with Apple HealthKit Guidelines (5.1.3) and Google Health Connect Limited Use policy.
  - **Section 6 (Legal Basis):** Art. 6(1)(b) Contract / Art. 6(1)(a) Consent for optional Habitt Sync; Art. 9(2)(a) explicit consent for Health-derived progress.
  - **Section 7 (Retention & Deletion):** Deltas auto-expire after 7 days (or earlier on compaction); max 3 full backups retained until account deletion or disconnect-with-wipe; inactive accounts policy (optional: document whether untouched accounts persist until user deletes); full deletion via in-app button or `https://habitt.app/delete-account`.
  - **Section 8 (Processors & Data Residency):** List Google Cloud / Firebase (`europe-west1`, EU) under Google's Cloud Data Processing Addendum (CDPA), plus Apple (APNs / Sign in with Apple) and Google (FCM).
  - **GDPR Rights (Art. 15–20):** Access & Data Portability fulfilled via Habitt's existing **Local Backup (plain JSON export)**; Erasure fulfilled via **Delete Account** (`deleteUserAccount`).
- [ ] **`tos.md`:** Add acceptable-use clause for Habitt Sync (fair usage, no abuse of Firebase storage/API, zero-knowledge recovery code disclaimer that ThinkingApp cannot recover lost keys).

### App Store & Google Play disclosures

- [ ] **App Store Privacy Nutrition Labels (App Store Connect):**
  - *Contact Info → Email Address* (Linked to user, App Functionality — optional, only if using Habitt Sync / Drive).
  - *Identifiers → User ID, Device ID* (Linked to user, App Functionality — optional).
  - *User Content → Other User Content* (Linked to user, App Functionality — encrypted sync payloads; Apple requires declaring user content hosted on developer servers even when E2EE).
  - *Not Used for Tracking* remains true across all items.
- [ ] **App Store Guideline 4.8 & 5.1.1(v):**
  - Sign in with Apple displayed with equal visual prominence alongside Google Sign-In.
  - In-app Account Deletion revokes Sign in with Apple token via Apple's REST API and warns active voluntary subscribers that deleting the Habitt account does not cancel App Store / Play subscriptions (link to Apple/Google subscription settings).
- [ ] **Google Play Data Safety Form:**
  - Declare Email address, User IDs, Device or other IDs, and User Content (optional, encrypted in transit, user can request deletion).
  - Register `https://habitt.app/delete-account` as the required Account Deletion URL (`Policy > App content > Data safety`).
- [ ] **Export Compliance (iOS `ITSAppUsesNonExemptEncryption`):**
  - Verify whether adding X25519/Ed25519 + AES-256-GCM requires updating the annual French/US encryption export self-classification in App Store Connect (standard mass-market authentication/data-protection encryption generally qualifies for the BIS encryption exemption, but verify during App Store Connect submission).

---

## 12. Rollout Plan

### Feature flag & gating

- Gate the Habitt Sync entry point in `BackupSignedOutSection` behind a compile-time/Remote-Config flag (`kHabittSyncEnabled` + Firebase Remote Config `habitt_sync_rollout_pct`, or an internal "Labs / Beta" toggle in Settings during early testing).
- Existing Drive, iCloud, and local-only users see zero UI changes until rollout reaches them.
- Set **Google Cloud Billing budget alerts** at $10, $50, $150, and $500/month before inviting the first external tester!

### Phased delivery

| Phase | Scope | Rough Size | Exit Criteria |
|---|---|---|---|
| **Phase 0: Infrastructure & Rules** | Upgrade Firebase project to Blaze; provision `europe-west1` Firestore & Cloud Storage; deploy `firestore.rules`, `storage.rules`, TTL policies, `deleteUserAccount`, `onDeltaDeleted`, `onBackupDeleted`; enable App Check (monitor mode); configure Sign in with Apple + billing alerts. | ~3–4 days | Emulator rules test suite green (all unauthorized/oversized/revoked-device writes denied); deletion wipes Firestore + Storage cleanly. |
| **Phase 1: Auth + Key Manager + Pairing** | `HabittAuthService` (Google identity-only, Apple, Email+Password, linking, password reset); `HabittKeyManager` (`DK`, `IK_enc`, `IK_sig`, Recovery Code wrap/unwrap, QR ECDH + short-code SAS pairing); unit tests with crypto vectors. | ~1.5–2 weeks | Two physical devices (iOS + Android) pair via QR and via short-code SAS; all-devices-lost Recovery Code restore succeeds; MITM test fails GCM auth. |
| **Phase 2: `HabittSyncAdapter` + `BackupProvider` Integration** | Extend `CloudStorageAdapter`; build `HabittSyncAdapter` (listeners, server cursor, 750 KiB spillover, `count()`, compaction lease, `supersedesUpToServerTime` skip, `WriteBatch`, optional gzip); integrate into `BackupProvider` & `HomePage`; build Habitt Sync UI sheets & append l10n keys to all 8 ARB files. | ~2–2.5 weeks | Habit toggle on iPhone appears on Android in < 3 s while open; offline edits merge cleanly; compaction + rotation + `RestoreChoiceDialog` + `SyncDevicesProvider` Health pick all verified; `flutter test` & `flutter analyze` green. |
| **Phase 3: FCM Wake Pushes + Privacy/Web + Beta** | Deploy `onDeltaCreated` + `FcmSyncService`; update `privacy.md`, `tos.md`, `website/index.html`, `website/delete-account.html`, `docs/realtime_sync.md`, `docs/backup_system.md`, `CLAUDE.md`; release to TestFlight & Play Internal Track beta (50–200 testers). | ~1–1.5 weeks | 2+ weeks beta with < 0.5% sync error rate; verified App Check ratio > 99%; measured per-user Firestore/Storage usage matches Section 10 estimates. |
| **Phase 4: General Availability** | Enforce App Check; update App Store Privacy Labels & Play Data Safety form; enable Habitt Sync publicly (gradual 10% → 50% → 100%); monitor billing & crash/error telemetry. | ~1 week (incl. store reviews) | Public release stable on iOS, Android, macOS, Web. |
| *(Future Phase 5)* | Shared Habits (friend invites, `shares/` collection, per-share `SK` wrapping & rotation, E2EE Notification Service Extension). | Separate project | Built on existing `users/{uid}/public/keys` with zero migration. |

---

## 13. Answers to Owner Questions

### Q1. Drive and iCloud key protection today — and should we apply Device Pairing to them?

**Current security posture (based on `backup_service.dart`, `backup_provider.dart`, `drive_storage_adapter.dart`, `icloud_storage_adapter.dart`):**

| Backend | Where the key lives today | Who can decrypt |
|---|---|---|
| **Google Drive (PIN off — default)** | `habitt_backups/key.key` as plaintext base64 (`{"type":"plain","key":"..."}`) sitting right next to the encrypted backups. | **Google** (holds both ciphertext and key), **anyone with Google account / Drive access**. **We (Habitt)** cannot decrypt (we never hold user Drive tokens or files). |
| **Google Drive (PIN on)** | `habitt_backups/key.key` wrapped via PBKDF2-HMAC-SHA256 (200,000 iterations) + AES-256-GCM. *(Locally, `storePin()` also saves the raw PIN in keychain so auto-sync runs unattended.)* | **Anyone with `key.key` who runs offline brute force against a 4–6 digit PIN:** < 0.5 seconds for 4 digits, ~30–40 seconds for 6 digits on a single RTX 4090 GPU. Strong only if the user typed a long passphrase into `PinDialog`. **We** still cannot access Drive files. |
| **iCloud (iOS/macOS)** | `key.key` is **never uploaded** (`ICloudStorageAdapter` key methods are no-ops). All keychain slots sync via **iCloud Keychain** (`IOSOptions(synchronizable: true)`). | **Neither Apple nor Habitt.** Per Apple's *iCloud data security overview*, iCloud Keychain is end-to-end encrypted by default (even under Standard Data Protection, without Advanced Data Protection enabled) using keys held only on the user's trusted Apple devices. Only someone with the user's Apple Account *and* a trusted device passcode / iCloud Security Code can decrypt. |

**Can Device Pairing be applied to Drive and iCloud?**

- **iCloud: Do NOT apply it.** iCloud Keychain already gives true zero-knowledge E2EE key sync with seamless lone-device recovery (Apple's Keychain recovery flow). Replacing it with manual QR pairing + Recovery Codes would significantly hurt UX for zero security gain.
- **Google Drive: Technically feasible, but high UX & migration cost.**
  - *UX cost:* A single-phone Drive user who loses or breaks their phone can currently sign into Google on a new phone and restore automatically. Removing `key.key` from Drive breaks lone-device recovery unless the user diligently saved a Recovery Code beforehand — leading to permanent data loss for casual users who expected "Google Drive backup just works."
  - *Migration cost:* Every existing Drive user already has `key.key` in Drive and would need an explicit migration prompt to save a Recovery Code before deleting `key.key`, plus backward compatibility for older app versions expecting `key.key`.
- **Recommendation:** **Do NOT change Drive or iCloud right now.** Ship Device Pairing + Recovery Code cleanly in **Habitt Sync** first. Once that UX is proven and battle-tested, you can optionally offer an **opt-in "Enhanced Privacy" toggle for Google Drive** (removes `key.key` from Drive and replaces it with the same Recovery Code + QR pairing flow) for power users who want zero-trust Drive backups without breaking existing users.

---

### Q2. Is Cloud Storage for Firebase paid? What are the alternatives?

**Current Firebase pricing & plan rules** *(verified against Firebase pricing & Storage docs — re-verify at `https://firebase.google.com/pricing` and `https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024` before enabling)*:

- **Blaze plan required:** Yes. Since late 2024, Cloud Storage for Firebase **requires the pay-as-you-go Blaze plan** (Spark projects cannot access Cloud Storage buckets). Note that **Habitt Sync already requires Blaze** anyway for Cloud Functions (`deleteUserAccount`, `onDeltaCreated`) and Firestore beyond Spark limits.
- **Free tier nuance (check your bucket!):**
  - `lib/firebase_options.dart` currently lists `storageBucket: 'habit-tracker-df84b.appspot.com'`. Legacy `*.appspot.com` buckets provisioned before Oct 30, 2024 keep Firebase's historical no-cost allowance on Blaze (5 GB stored, 1 GB/day download, 20k uploads/day, 50k downloads/day).
  - Newly provisioned default buckets use `*.firebasestorage.app` and follow Google Cloud Storage's "Always Free" rules — **5 GB/mo free storage and free ops apply ONLY in `us-central1`, `us-west1`, `us-east1`**. In EU regions like `europe-west1`, usage is billed from GB 1 (verify bucket status in Firebase Console → Storage).
- **Cloud Storage cost for full backups** (3 retained backups × 3 MiB = 9 MiB/user uncompressed, ~8 MiB/user/mo egress with compaction-skip; EU `europe-west1` rates, assuming no free tier):
  - **1k users:** ~$1.20/mo (~$0.30/mo gzipped)
  - **10k users:** ~$12.10/mo (~$3.00/mo gzipped)
  - **100k users:** ~$121/mo (~$30/mo gzipped)

**Comparison of alternatives to avoid Cloud Storage:**

| Approach | Estimated Cost at 100k Users (Full Backups) | Complexity & Engine Impact | Privacy / Metadata |
|---|---|---|---|
| **1. Cloud Storage for Firebase (Recommended)** | **~$121/mo** (~$30/mo gzipped) | **Lowest.** Reuses v2 full backups, `BackupService`, and `BackupHistorySheet` unchanged. | Minimal (1 opaque blob per backup). |
| **2. Chunking full backups across Firestore docs** (e.g. 500 KiB chunks) | **~$250–$300/mo** (Firestore storage $0.15/GiB is **6× pricier** than Storage $0.026/GB, plus chunk read/write/delete ops & same egress rate) | **Medium-High.** Needs multi-doc manifest, partial-upload orphan cleanup, parallel chunk fetch/reassembly. | Reveals approximate backup size via chunk count. |
| **3. Deltas-only / per-habit + per-month Firestore docs (no full backups)** | **~$40–$80/mo** (small storage, no compaction uploads) | **Very High — violates Hard Constraint #4.** Forks the sync engine completely (`BackupData`, export/import, version history restore), adds migration risk between engines. | **Worse privacy:** leaks exact habit count, which habit ID changed, and which calendar month was edited. |
| **4. Hybrid: Firestore deltas + full backups on user's Drive / iCloud** | **$0/mo** for Storage | **High & poor UX.** Forces every user to connect two accounts, breaks iOS↔Android users who don't want Google Drive, reintroduces `drive.file` OAuth scope and split-brain failures (Drive quota/revoked token breaks Habitt Sync compaction). | Splits metadata across two providers. |

**Recommendation:** **Use Cloud Storage for Firebase.** It is the cheapest, simplest, and most private option, adds negligible per-user cost (~$0.0003–$0.0012/user/mo), and keeps the entire sync engine unified.

---

### Q3. Which sign-in methods to offer, store rules, and how existing Drive Google Sign-In fits?

- **Recommended sign-in methods for Habitt Sync:**
  1. **Sign in with Google** (identity scopes only: `openid`, `email`, `profile` — do **not** request `drive.file`).
  2. **Sign in with Apple** (native on iOS/macOS via `sign_in_with_apple`, OAuth web flow on Android/Web so an Apple user can still sign in on an Android second phone!).
  3. **Email + Password** (with Firebase email verification + password reset, for users who want neither Google nor Apple).
  - **Do NOT offer Anonymous Auth with later upgrade** for Habitt Sync: local-only mode already lets users use the entire app without an account; real-time cross-device sync fundamentally needs a cross-device identity on day one; anonymous accounts create orphaned Auth records and complicate device pairing/recovery.
- **App Store & Play Store requirements:**
  - **Apple Guideline 4.8:** Because Habitt Sync offers Google Sign-In (a third-party login service) to create/access a primary Habitt account, **Sign in with Apple is mandatory** on iOS/macOS with equal prominence.
  - **Apple Guideline 5.1.1(v):** In-app account deletion is mandatory, must delete all server-side user data, and must revoke Sign in with Apple tokens via Apple's REST API.
  - **Google Play User Data Policy:** Requires both an in-app deletion option AND a public **web URL** (`https://habitt.app/delete-account`) for account/data deletion, declared in Play Console Data Safety.
- **How existing Google Sign-In for Drive fits:**
  - Today, `BackupProvider.signIn()` already authenticates into **Firebase Auth** (`FirebaseAuth.instance.signInWithCredential`) alongside requesting `drive.file`.
  - **Use the SAME Firebase Auth user (`uid`)** — do NOT run two separate Firebase Auth sessions.
  - Decouple **account authentication** from **Drive scope authorization**:
    - Connecting **Habitt Sync** with Google asks only for basic Google Sign-In (no Drive permission prompt!).
    - Connecting **Google Drive** asks for Google Sign-In + `drive.file` scope (as today).
    - If an existing Drive user switches to Habitt Sync with the same Google account, they seamlessly keep their Firebase `uid`, their Drive files remain untouched in Google Drive, and their Habitt Sync vault starts cleanly in Firebase.

---

## 14. Remaining Open Questions for the Owner

1. **Enable gzip-before-encrypt on Habitt Sync payloads (`compressed: true` envelope flag)?**
   - *Context:* Habit/day JSON compresses ~4×, cutting Firestore network egress and Cloud Storage bills roughly in half at 10k–100k users (~$357/mo vs ~$708/mo at 100k users). Safe for single-user personal backups; future multi-party shared habits would leave compression off.
   - *Recommendation:* **Yes**, enable gzip-before-encrypt for Habitt Sync v2/v3 envelopes from day one (keeping `compressed: false` default for Drive/iCloud backward compatibility).

2. **Ship FCM silent wake pushes (`onDeltaCreated`) in v1, or defer to a fast follow-up?**
   - *Context:* Because the fixed promise is *"instant while open, on next open otherwise"* — and Hive is not multi-isolate safe for background merges anyway — Firestore listeners already deliver 100% of the v1 promise without FCM. Shipping `onDeltaCreated` later avoids APNs setup complexity during beta and eliminates ~98% of Cloud Functions invocations until needed (e.g., for Shared Habits friend notifications).
   - *Recommendation:* **Defer `onDeltaCreated` until Phase 3b / Shared Habits** (keep FCM token registration scaffolded or add it when friend notifications arrive). Revisit only if you specifically want background wake-ups for Android home-screen widget freshness.

3. **Allow optional iCloud Keychain backup of the Habitt Sync Key Bundle on iOS?**
   - *Context:* Keeping `IOSOptions(synchronizable: false)` gives strict separation and uniform cross-platform behavior (QR pairing everywhere). Setting `synchronizable: true` would let iPhone → iPad auto-unlock without scanning a QR code, while still requiring QR pairing for iPhone ↔ Android.
   - *Recommendation:* **Keep `synchronizable: false` initially** so pairing & Recovery Code behavior is predictable, testable, and identical across platforms (and so signing out of Habitt Sync doesn't get confused by stale Keychain sync).

4. **Should Habitt Sync be completely free, or eventually gated behind voluntary support / Habitt Pro?**
   - *Context:* RevenueCat is currently voluntary support only (no feature gating). At ~$0.003–$0.007/active user/month, 10k active Habitt Sync users cost only ~$30–$65/month — very affordable to offer free, though a sudden viral spike to 100k+ free users would cost $350–$700/month.
   - *Recommendation:* **Launch free during beta & early GA** (preserving Habitt's goodwill), with billing alerts + a soft fair-usage cap (e.g. 50 MiB backup / 20 devices) and the Remote Config kill/throttle switch ready in case infrastructure costs outgrow voluntary support.

5. **Firebase region & existing `.appspot.com` bucket check:**
   - *Context:* `lib/firebase_options.dart` references `habit-tracker-df84b.appspot.com`, and ThinkingApp is based in Italy (EU).
   - *Recommendation:* **Confirm in Firebase Console** whether Firestore or Storage has already been initialized in `habit-tracker-df84b`. If neither is initialized yet, provision both in **`europe-west1`** (EU GDPR residency + lowest EU single-region pricing). If an old US bucket already exists, decide whether to keep its legacy free tier or create an EU bucket for strict EU data residency.

6. **Web & desktop support priority for QR pairing:**
   - *Context:* `mobile_scanner` works well on iOS/Android/macOS/Web, but Windows/Linux lack reliable built-in camera scanning.
   - *Recommendation:* **Ship both QR pairing (mobile primary) and 8-char short code + 6-digit SAS fallback in Phase 1** so desktop/web and camera-less devices work cleanly from day one.
