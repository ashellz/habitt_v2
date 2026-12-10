import { after, before, beforeEach, describe, it } from "node:test";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  Bytes,
  Firestore,
  Timestamp,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from "firebase/firestore";
import { PROJECT_ID, hostAndPort, readRules } from "./helpers";

let env: RulesTestEnvironment;

const ALICE = "alice";
const BOB = "bob";
const DEVICE = "device-aaaa-1111";

function dbAs(uid: string | null): Firestore {
  const ctx = uid ? env.authenticatedContext(uid) : env.unauthenticatedContext();
  return ctx.firestore() as unknown as Firestore;
}

const inDays = (d: number) => Timestamp.fromMillis(Date.now() + d * 86400000);
const inMinutes = (m: number) => Timestamp.fromMillis(Date.now() + m * 60000);
const bytesOf = (n: number) => Bytes.fromUint8Array(new Uint8Array(n).fill(7));

function inlineDelta(size = 1000) {
  return {
    name: "10-12-26-1200-abcd1234-habitt-delta.habittd",
    deviceId: DEVICE,
    shortDeviceId: DEVICE.slice(0, 8),
    version: 3,
    compressed: true,
    sizeBytes: size,
    payload: bytesOf(size),
    serverTime: serverTimestamp(),
    expiresAt: inDays(7),
  };
}

function device() {
  return {
    deviceId: DEVICE,
    platform: "ios",
    appVersion: "2.7.0+130",
    createdAt: serverTimestamp(),
    lastSeenAt: serverTimestamp(),
  };
}

function publicKeys() {
  return { pubEnc: "AAAA", pubSig: "BBBB", keySig: "CCCC", keyVersion: 1, updatedAt: serverTimestamp() };
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: readRules("firestore.rules"), ...hostAndPort("FIRESTORE_EMULATOR_HOST") },
  });
});

after(async () => {
  await env?.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
});

describe("firestore.rules: ownership", () => {
  it("owner can write and read their own delta", async () => {
    const db = dbAs(ALICE);
    await assertSucceeds(setDoc(doc(db, `users/${ALICE}/deltas/d1`), inlineDelta()));
    await assertSucceeds(getDoc(doc(db, `users/${ALICE}/deltas/d1`)));
    await assertSucceeds(getDocs(collection(db, `users/${ALICE}/deltas`)));
    await assertSucceeds(deleteDoc(doc(db, `users/${ALICE}/deltas/d1`)));
  });

  it("other users cannot read or write someone else's data", async () => {
    await assertSucceeds(setDoc(doc(dbAs(ALICE), `users/${ALICE}/deltas/d1`), inlineDelta()));
    const bob = dbAs(BOB);
    await assertFails(getDoc(doc(bob, `users/${ALICE}/deltas/d1`)));
    await assertFails(getDocs(collection(bob, `users/${ALICE}/deltas`)));
    await assertFails(setDoc(doc(bob, `users/${ALICE}/deltas/d2`), inlineDelta()));
    await assertFails(deleteDoc(doc(bob, `users/${ALICE}/deltas/d1`)));
    await assertFails(getDoc(doc(bob, `users/${ALICE}/meta/keyRecovery`)));
    await assertFails(getDoc(doc(bob, `users/${ALICE}/sync/metadata`)));
    await assertFails(getDocs(collection(bob, `users/${ALICE}/devices`)));
    await assertFails(getDocs(collection(bob, `users/${ALICE}/backups`)));
    await assertFails(getDocs(collection(bob, `users/${ALICE}/pairing`)));
  });

  it("signed-out clients are denied", async () => {
    const anon = dbAs(null);
    await assertFails(getDoc(doc(anon, `users/${ALICE}/public/keys`)));
    await assertFails(setDoc(doc(anon, `users/${ALICE}/deltas/d1`), inlineDelta()));
  });

  it("unknown paths are denied", async () => {
    const db = dbAs(ALICE);
    await assertFails(setDoc(doc(db, `users/${ALICE}`), { a: 1 }));
    await assertFails(getDoc(doc(db, `users/${ALICE}`)));
    await assertFails(setDoc(doc(db, `users/${ALICE}/other/x`), { a: 1 }));
    await assertFails(setDoc(doc(db, `users/${ALICE}/sync/other`), { a: 1 }));
    await assertFails(setDoc(doc(db, `users/${ALICE}/access/state`), { active: true }));
    await assertFails(setDoc(doc(db, "shares/s1"), { ownerUid: ALICE }));
    await assertFails(setDoc(doc(db, "config/free"), { freeUntil: inDays(1000) }));
  });
});

describe("firestore.rules: public/keys", () => {
  it("is readable by any signed-in user but writable only by the owner", async () => {
    await assertSucceeds(setDoc(doc(dbAs(ALICE), `users/${ALICE}/public/keys`), publicKeys()));
    await assertSucceeds(getDoc(doc(dbAs(BOB), `users/${ALICE}/public/keys`)));
    await assertFails(setDoc(doc(dbAs(BOB), `users/${ALICE}/public/keys`), publicKeys()));
    await assertFails(updateDoc(doc(dbAs(BOB), `users/${ALICE}/public/keys`), { keyVersion: 2 }));
    await assertFails(deleteDoc(doc(dbAs(BOB), `users/${ALICE}/public/keys`)));
  });

  it("rejects extra fields and client-chosen timestamps", async () => {
    const db = dbAs(ALICE);
    await assertFails(setDoc(doc(db, `users/${ALICE}/public/keys`), { ...publicKeys(), extra: 1 }));
    await assertFails(setDoc(doc(db, `users/${ALICE}/public/keys`), { ...publicKeys(), updatedAt: Timestamp.now() }));
  });
});

describe("firestore.rules: deltas", () => {
  it("accepts a 750 KiB inline payload", async () => {
    await assertSucceeds(setDoc(doc(dbAs(ALICE), `users/${ALICE}/deltas/big`), inlineDelta(768000)));
  });

  it("rejects an oversized inline payload", async () => {
    await assertFails(setDoc(doc(dbAs(ALICE), `users/${ALICE}/deltas/big`), inlineDelta(768001)));
  });

  it("accepts a spilled delta pointing at its own blob", async () => {
    const { payload: _p, ...rest } = inlineDelta();
    void _p;
    await assertSucceeds(
      setDoc(doc(dbAs(ALICE), `users/${ALICE}/deltas/spill1`), {
        ...rest,
        sizeBytes: 5_000_000,
        storagePath: `users/${ALICE}/delta_blobs/spill1.habittd`,
      }),
    );
  });

  it("rejects a spilled delta pointing at another user's blob", async () => {
    const { payload: _p, ...rest } = inlineDelta();
    void _p;
    await assertFails(
      setDoc(doc(dbAs(ALICE), `users/${ALICE}/deltas/spill1`), {
        ...rest,
        sizeBytes: 5_000_000,
        storagePath: `users/${BOB}/delta_blobs/spill1.habittd`,
      }),
    );
  });

  it("rejects both payload and storagePath, bad version, bad expiry, client serverTime", async () => {
    const db = dbAs(ALICE);
    const ref = doc(db, `users/${ALICE}/deltas/d1`);
    await assertFails(setDoc(ref, { ...inlineDelta(), storagePath: `users/${ALICE}/delta_blobs/d1.habittd` }));
    await assertFails(setDoc(ref, { ...inlineDelta(), version: 2 }));
    await assertFails(setDoc(ref, { ...inlineDelta(), expiresAt: inDays(30) }));
    await assertFails(setDoc(ref, { ...inlineDelta(), serverTime: Timestamp.now() }));
    await assertFails(setDoc(ref, { ...inlineDelta(), sizeBytes: 999 }));
    await assertFails(setDoc(ref, { ...inlineDelta(), fcmToken: "x" }));
  });

  it("deltas are immutable", async () => {
    const ref = doc(dbAs(ALICE), `users/${ALICE}/deltas/d1`);
    await assertSucceeds(setDoc(ref, inlineDelta()));
    await assertFails(updateDoc(ref, { name: "renamed" }));
  });
});

describe("firestore.rules: other owner docs", () => {
  it("devices: create, keep createdAt on update, no FCM token", async () => {
    const ref = doc(dbAs(ALICE), `users/${ALICE}/devices/${DEVICE}`);
    await assertSucceeds(setDoc(ref, device()));
    await assertSucceeds(updateDoc(ref, { lastSeenAt: serverTimestamp(), appVersion: "2.7.1+131" }));
    await assertFails(updateDoc(ref, { lastSeenAt: serverTimestamp(), createdAt: Timestamp.now() }));
    await assertFails(setDoc(doc(dbAs(ALICE), `users/${ALICE}/devices/other-device-1`), { ...device(), deviceId: "other-device-1", fcmToken: "t" }));
    await assertFails(setDoc(doc(dbAs(ALICE), `users/${ALICE}/devices/mismatch-1`), device()));
  });

  it("sync/metadata and sync/state", async () => {
    const db = dbAs(ALICE);
    await assertSucceeds(
      setDoc(doc(db, `users/${ALICE}/sync/metadata`), { payload: bytesOf(500), deviceId: DEVICE, serverTime: serverTimestamp() }),
    );
    await assertFails(
      setDoc(doc(db, `users/${ALICE}/sync/metadata`), { payload: bytesOf(20000), deviceId: DEVICE, serverTime: serverTimestamp() }),
    );
    await assertSucceeds(
      setDoc(doc(db, `users/${ALICE}/sync/state`), { compactingBy: DEVICE, compactingUntil: inMinutes(2), latestBackupId: "b1" }),
    );
    await assertSucceeds(setDoc(doc(db, `users/${ALICE}/sync/state`), { compactingBy: null, compactingUntil: null }));
    await assertFails(setDoc(doc(db, `users/${ALICE}/sync/state`), { lastPushSentAt: Timestamp.now() }));
  });

  it("meta/keyRecovery is owner-only", async () => {
    const data = {
      version: 1, keyVersion: 1, salt: "s", nonce: "n", ciphertext: "c", tag: "t", updatedAt: serverTimestamp(),
    };
    await assertSucceeds(setDoc(doc(dbAs(ALICE), `users/${ALICE}/meta/keyRecovery`), data));
    await assertSucceeds(getDoc(doc(dbAs(ALICE), `users/${ALICE}/meta/keyRecovery`)));
    await assertFails(setDoc(doc(dbAs(BOB), `users/${ALICE}/meta/keyRecovery`), data));
  });

  it("backups: own storage path only, immutable", async () => {
    const backup = (path: string) => ({
      name: "10-12-26-1200-habitt-backup.habitt",
      deviceId: DEVICE,
      version: 2,
      compressed: true,
      sizeBytes: 2_000_000,
      storagePath: path,
      supersedesUpToServerTime: Timestamp.now(),
      serverTime: serverTimestamp(),
    });
    const db = dbAs(ALICE);
    await assertSucceeds(setDoc(doc(db, `users/${ALICE}/backups/b1`), backup(`users/${ALICE}/backups/b1.habitt`)));
    await assertFails(setDoc(doc(db, `users/${ALICE}/backups/b2`), backup(`users/${ALICE}/backups/b1.habitt`)));
    await assertFails(updateDoc(doc(db, `users/${ALICE}/backups/b1`), { sizeBytes: 1 }));
  });
});

describe("firestore.rules: pairing", () => {
  const codeSession = () => ({
    state: "waiting",
    mode: "code",
    code: "7K3M9QXZ",
    pubB: "cHViQg==",
    createdAt: serverTimestamp(),
    expiresAt: inMinutes(5),
  });

  it("new device creates, existing device finds it by code and delivers", async () => {
    const db = dbAs(ALICE);
    await assertSucceeds(setDoc(doc(db, `users/${ALICE}/pairing/s1`), codeSession()));
    const found = await assertSucceeds(
      getDocs(query(collection(db, `users/${ALICE}/pairing`), where("code", "==", "7K3M9QXZ"))),
    );
    if (found.size !== 1) throw new Error(`expected 1 session, got ${found.size}`);
    await assertSucceeds(
      updateDoc(doc(db, `users/${ALICE}/pairing/s1`), {
        state: "delivered", pubA: "cHViQQ==", nonce: "bm9uY2U=", ciphertext: "Y2lwaGVy", tag: "dGFn",
      }),
    );
    await assertSucceeds(deleteDoc(doc(db, `users/${ALICE}/pairing/s1`)));
  });

  it("another user cannot look up or answer a session", async () => {
    await assertSucceeds(setDoc(doc(dbAs(ALICE), `users/${ALICE}/pairing/s1`), codeSession()));
    const bob = dbAs(BOB);
    await assertFails(getDocs(query(collection(bob, `users/${ALICE}/pairing`), where("code", "==", "7K3M9QXZ"))));
    await assertFails(updateDoc(doc(bob, `users/${ALICE}/pairing/s1`), { state: "delivered", ciphertext: "x" }));
  });

  it("rejects long expiry, bad code, and changing the session identity", async () => {
    const db = dbAs(ALICE);
    await assertFails(setDoc(doc(db, `users/${ALICE}/pairing/s2`), { ...codeSession(), expiresAt: inMinutes(60) }));
    await assertFails(setDoc(doc(db, `users/${ALICE}/pairing/s3`), { ...codeSession(), code: "short" }));
    await assertSucceeds(setDoc(doc(db, `users/${ALICE}/pairing/s1`), codeSession()));
    await assertFails(updateDoc(doc(db, `users/${ALICE}/pairing/s1`), { state: "delivered", expiresAt: inMinutes(9) }));
    await assertFails(updateDoc(doc(db, `users/${ALICE}/pairing/s1`), { state: "waiting" }));
  });

  it("qr sessions carry no code", async () => {
    const db = dbAs(ALICE);
    await assertSucceeds(
      setDoc(doc(db, `users/${ALICE}/pairing/q1`), {
        state: "waiting", mode: "qr", createdAt: serverTimestamp(), expiresAt: inMinutes(5),
      }),
    );
  });

  it("expired sessions cannot be answered", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore() as unknown as Firestore, `users/${ALICE}/pairing/old`), {
        state: "waiting", mode: "qr", createdAt: Timestamp.now(), expiresAt: Timestamp.fromMillis(Date.now() - 1000),
      });
    });
    await assertFails(updateDoc(doc(dbAs(ALICE), `users/${ALICE}/pairing/old`), { state: "delivered", ciphertext: "x" }));
  });
});
