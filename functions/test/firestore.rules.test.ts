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

describe("firestore.rules: config/sync", () => {
  it("signed-in users read it, nobody writes it", async () => {
    const alice = env.authenticatedContext(ALICE).firestore();
    const nobody = env.unauthenticatedContext().firestore();
    await assertSucceeds(getDoc(doc(alice, "config/sync")));
    await assertFails(getDoc(doc(nobody, "config/sync")));
    await assertFails(setDoc(doc(alice, "config/sync"), { freeUntil: null }));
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
    await assertSucceeds(updateDoc(ref, { lastSeenAt: serverTimestamp() }));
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
  const KEY = "A".repeat(43) + "=";
  const codeSession = () => ({
    state: "waiting",
    mode: "code",
    code: "7K3M9QXZ",
    commitB: KEY,
    createdAt: serverTimestamp(),
    expiresAt: inMinutes(5),
  });
  const qrSession = () => ({
    state: "waiting",
    mode: "qr",
    createdAt: serverTimestamp(),
    expiresAt: inMinutes(5),
  });
  const bundle = { nonce: "bm9uY2U=", ciphertext: "Y2lwaGVy", tag: "dGFn" };
  const session = (db: Firestore, id = "s1") => doc(db, `users/${ALICE}/pairing/${id}`);

  it("code: found by code, then commit -> pubA -> pubB -> bundle", async () => {
    const db = dbAs(ALICE);
    await assertSucceeds(setDoc(session(db), codeSession()));
    const found = await assertSucceeds(
      getDocs(query(collection(db, `users/${ALICE}/pairing`), where("code", "==", "7K3M9QXZ"))),
    );
    if (found.size !== 1) throw new Error(`expected 1 session, got ${found.size}`);
    await assertSucceeds(updateDoc(session(db), { state: "joined", pubA: KEY }));
    await assertSucceeds(updateDoc(session(db), { state: "revealed", pubB: KEY }));
    await assertSucceeds(updateDoc(session(db), { state: "delivered", ...bundle }));
    await assertSucceeds(deleteDoc(session(db)));
  });

  it("code: pubB cannot be published before pubA is fixed", async () => {
    const db = dbAs(ALICE);
    await assertFails(setDoc(session(db), { ...codeSession(), pubB: KEY }));
    await assertFails(setDoc(session(db), { ...codeSession(), commitB: null }));
    await assertSucceeds(setDoc(session(db), codeSession()));
    await assertFails(updateDoc(session(db), { state: "revealed", pubB: KEY }));
    await assertFails(updateDoc(session(db), { state: "joined", pubA: KEY, pubB: KEY }));
    await assertFails(updateDoc(session(db), { state: "joined" }));
  });

  it("code: no step can be skipped, repeated or undone", async () => {
    const db = dbAs(ALICE);
    await assertSucceeds(setDoc(session(db), codeSession()));
    await assertFails(updateDoc(session(db), { state: "delivered", pubA: KEY, ...bundle }));
    await assertSucceeds(updateDoc(session(db), { state: "joined", pubA: KEY }));
    // a second device joining, or pubA being swapped
    await assertFails(updateDoc(session(db), { state: "joined", pubA: "B".repeat(44) }));
    await assertFails(updateDoc(session(db), { state: "delivered", ...bundle }));
    await assertFails(updateDoc(session(db), { state: "revealed", pubB: KEY, pubA: "B".repeat(44) }));
    await assertSucceeds(updateDoc(session(db), { state: "revealed", pubB: KEY }));
    await assertFails(updateDoc(session(db), { state: "revealed", pubB: "B".repeat(44) }));
    await assertFails(updateDoc(session(db), { state: "delivered", ...bundle, commitB: "B".repeat(44) }));
    await assertFails(updateDoc(session(db), { state: "delivered" }));
    await assertSucceeds(updateDoc(session(db), { state: "delivered", ...bundle }));
    await assertFails(updateDoc(session(db), { state: "delivered", ...bundle, ciphertext: "eA==" }));
    await assertFails(updateDoc(session(db), { state: "waiting" }));
  });

  it("another user cannot look up or answer a session", async () => {
    await assertSucceeds(setDoc(session(dbAs(ALICE)), codeSession()));
    const bob = dbAs(BOB);
    await assertFails(getDocs(query(collection(bob, `users/${ALICE}/pairing`), where("code", "==", "7K3M9QXZ"))));
    await assertFails(updateDoc(session(bob), { state: "joined", pubA: KEY }));
  });

  it("rejects long expiry, bad code, and changing the session identity", async () => {
    const db = dbAs(ALICE);
    await assertFails(setDoc(session(db, "s2"), { ...codeSession(), expiresAt: inMinutes(60) }));
    await assertFails(setDoc(session(db, "s3"), { ...codeSession(), code: "short" }));
    await assertFails(setDoc(session(db, "s4"), { ...codeSession(), state: "joined" }));
    await assertSucceeds(setDoc(session(db), codeSession()));
    await assertFails(updateDoc(session(db), { state: "joined", pubA: KEY, expiresAt: inMinutes(9) }));
    await assertFails(updateDoc(session(db), { state: "joined", pubA: KEY, code: "7K3M9QXA" }));
  });

  it("qr: carries no code or keys, and is answered in one step", async () => {
    const db = dbAs(ALICE);
    await assertFails(setDoc(session(db, "q0"), { ...qrSession(), code: "7K3M9QXZ" }));
    await assertFails(setDoc(session(db, "q0"), { ...qrSession(), commitB: KEY }));
    await assertFails(setDoc(session(db, "q0"), { ...qrSession(), pubB: KEY }));
    await assertSucceeds(setDoc(session(db, "q1"), qrSession()));
    await assertFails(updateDoc(session(db, "q1"), { state: "joined", pubA: KEY }));
    await assertFails(updateDoc(session(db, "q1"), { state: "delivered", ...bundle }));
    await assertSucceeds(updateDoc(session(db, "q1"), { state: "delivered", pubA: KEY, ...bundle }));
    await assertFails(updateDoc(session(db, "q1"), { state: "delivered", pubA: "B".repeat(44), ...bundle }));
  });

  it("expired sessions cannot be answered", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(session(ctx.firestore() as unknown as Firestore, "old"), {
        state: "waiting", mode: "qr", createdAt: Timestamp.now(), expiresAt: Timestamp.fromMillis(Date.now() - 1000),
      });
    });
    await assertFails(updateDoc(session(dbAs(ALICE), "old"), { state: "delivered", pubA: KEY, ...bundle }));
  });
});

describe("firestore.rules: Habitt Plus", () => {
  const seed = (path: string, data: object) =>
    env.withSecurityRulesDisabled((ctx) =>
      setDoc(doc(ctx.firestore() as unknown as Firestore, path), data),
    );
  const endFreePeriod = () => seed("config/sync", { freeUntil: inDays(-1) });
  const access = (data: object) => seed(`users/${ALICE}/meta/access`, data);
  const delta = () => setDoc(doc(dbAs(ALICE), `users/${ALICE}/deltas/d1`), inlineDelta());

  it("sync is free while freeUntil is unset or in the future", async () => {
    await seed("config/sync", {});
    await assertSucceeds(delta());
    await seed("config/sync", { freeUntil: inDays(1) });
    await assertSucceeds(setDoc(doc(dbAs(ALICE), `users/${ALICE}/devices/${DEVICE}`), device()));
  });

  it("after it only Plus may write", async () => {
    await endFreePeriod();
    await assertFails(delta());
    await assertFails(setDoc(doc(dbAs(ALICE), `users/${ALICE}/devices/${DEVICE}`), device()));
    await access({ active: false, expiresAt: inDays(-3) });
    await assertFails(delta());
    await access({ active: true, expiresAt: inDays(3) });
    await assertSucceeds(delta());
    await assertFails(setDoc(doc(dbAs(BOB), `users/${BOB}/deltas/d1`), inlineDelta()));
  });

  it("lifetime never ends, a subscription does an hour after its end", async () => {
    await endFreePeriod();
    await access({ active: true, expiresAt: inMinutes(-90) });
    await assertFails(delta());
    await access({ active: true, expiresAt: inMinutes(-30) });
    await assertSucceeds(delta());
    await deleteDoc(doc(dbAs(ALICE), `users/${ALICE}/deltas/d1`));
    await access({ active: true, expiresAt: null });
    await assertSucceeds(delta());
  });

  it("without Plus the data can still be read, deleted and its keys kept", async () => {
    await assertSucceeds(delta());
    await endFreePeriod();
    await assertSucceeds(getDoc(doc(dbAs(ALICE), `users/${ALICE}/deltas/d1`)));
    await assertSucceeds(deleteDoc(doc(dbAs(ALICE), `users/${ALICE}/deltas/d1`)));
    await assertSucceeds(setDoc(doc(dbAs(ALICE), `users/${ALICE}/public/keys`), publicKeys()));
  });

  it("nobody can give themselves Plus", async () => {
    await access({ active: false, expiresAt: null });
    const own = doc(dbAs(ALICE), `users/${ALICE}/meta/access`);
    await assertSucceeds(getDoc(own));
    await assertFails(setDoc(own, { active: true, expiresAt: null }));
    await assertFails(updateDoc(own, { active: true }));
    await assertFails(deleteDoc(own));
    await assertFails(getDoc(doc(dbAs(BOB), `users/${ALICE}/meta/access`)));
  });

  it("the owner can read when their data is deleted, not change it", async () => {
    const own = doc(dbAs(ALICE), `users/${ALICE}/meta/notices`);
    await assertSucceeds(getDoc(own));
    await assertFails(setDoc(own, { deleteAt: inDays(1000) }));
    await assertFails(getDoc(doc(dbAs(BOB), `users/${ALICE}/meta/notices`)));
  });
});
