import { after, before, describe, it } from "node:test";
import assert from "node:assert/strict";
import { deleteApp as deleteAdminApp, initializeApp as initAdmin, App } from "firebase-admin/app";
import { getAuth as adminAuth } from "firebase-admin/auth";
import { getFirestore as adminFirestore, Firestore } from "firebase-admin/firestore";
import { getStorage as adminStorage } from "firebase-admin/storage";
import { deleteApp, initializeApp, FirebaseApp } from "firebase/app";
import { connectAuthEmulator, createUserWithEmailAndPassword, getAuth } from "firebase/auth";
import { connectFunctionsEmulator, getFunctions, httpsCallable } from "firebase/functions";
import { BUCKET, PROJECT_ID, hostAndPort, waitFor } from "./helpers";

let admin: App;
let db: Firestore;
let client: FirebaseApp;

const bucket = () => adminStorage(admin).bucket(BUCKET);

async function seedUser(uid: string) {
  const now = new Date();
  await db.doc(`users/${uid}/public/keys`).set({ pubEnc: "a", pubSig: "b", keySig: "c", keyVersion: 1, updatedAt: now });
  await db.doc(`users/${uid}/meta/keyRecovery`).set({ version: 1, ciphertext: "x" });
  await db.doc(`users/${uid}/sync/metadata`).set({ payload: Buffer.from("x"), deviceId: "device-1234" });
  await db.doc(`users/${uid}/devices/device-1234`).set({ deviceId: "device-1234", platform: "ios" });
  await db.doc(`users/${uid}/deltas/d1`).set({ name: "d1", payload: Buffer.from("x") });
  await db.doc(`users/${uid}/backups/b1`).set({ name: "b1", storagePath: `users/${uid}/backups/b1.habitt` });
  await bucket().file(`users/${uid}/backups/b1.habitt`).save(Buffer.from("backup"));
  await bucket().file(`users/${uid}/delta_blobs/d9.habittd`).save(Buffer.from("blob"));
}

async function firestoreIsEmpty(uid: string) {
  const cols = await db.doc(`users/${uid}`).listCollections();
  for (const col of cols) {
    if (!(await col.limit(1).get()).empty) return false;
  }
  return true;
}

async function storageIsEmpty(uid: string) {
  const [files] = await bucket().getFiles({ prefix: `users/${uid}/` });
  return files.length === 0;
}

before(() => {
  admin = initAdmin({ projectId: PROJECT_ID, storageBucket: BUCKET }, "admin-test");
  db = adminFirestore(admin);
  client = initializeApp({ projectId: PROJECT_ID, apiKey: "demo-key", appId: "demo-app" }, "client-test");
  const authEmu = hostAndPort("FIREBASE_AUTH_EMULATOR_HOST");
  connectAuthEmulator(getAuth(client), `http://${authEmu.host}:${authEmu.port}`, { disableWarnings: true });
  // emulators:exec doesn't export a functions host variable; use firebase.json's port.
  connectFunctionsEmulator(getFunctions(client, "europe-west1"), "127.0.0.1", 5001);
});

after(async () => {
  await deleteApp(client);
  await deleteAdminApp(admin);
});

describe("deleteUserAccount", () => {
  it("rejects signed-out callers", async () => {
    const fn = httpsCallable(getFunctions(client, "europe-west1"), "deleteUserAccount");
    await getAuth(client).signOut();
    await assert.rejects(fn({}), (err: { code?: string }) => err.code === "functions/unauthenticated");
  });

  it("wipes the user's Firestore and Storage data and the Auth user, leaving others alone", async () => {
    const cred = await createUserWithEmailAndPassword(getAuth(client), `t${Date.now()}@example.com`, "secret123");
    const uid = cred.user.uid;
    await seedUser(uid);
    await seedUser("someone-else");

    const fn = httpsCallable(getFunctions(client, "europe-west1"), "deleteUserAccount");
    const result = await fn({});
    assert.deepEqual(result.data, { deleted: true, appleRevoked: false });

    assert.ok(await firestoreIsEmpty(uid), "Firestore data left behind");
    assert.ok(await storageIsEmpty(uid), "Storage files left behind");
    await assert.rejects(adminAuth(admin).getUser(uid), /no user record/i);

    assert.ok(!(await firestoreIsEmpty("someone-else")), "other user's Firestore data was deleted");
    assert.ok(!(await storageIsEmpty("someone-else")), "other user's Storage data was deleted");
  });
});

describe("Habitt Plus endpoints", () => {
  it("refreshPlusAccess rejects signed-out callers", async () => {
    await getAuth(client).signOut();
    const fn = httpsCallable(getFunctions(client, "europe-west1"), "refreshPlusAccess");
    await assert.rejects(fn({}), (err: { code?: string }) => err.code === "functions/unauthenticated");
  });

  it("the webhook never answers 200 to a stranger", async () => {
    const response = await fetch(`http://127.0.0.1:5001/${PROJECT_ID}/europe-west1/revenueCatWebhook`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: "guess" },
      body: JSON.stringify({ event: { app_user_id: "someone" } }),
    });
    assert.ok([401, 500].includes(response.status), `answered ${response.status}`);
  });
});

describe("storage cleanup triggers", () => {
  it("onDeltaDeleted removes the spilled blob", async () => {
    const uid = "trigger-user";
    const path = `users/${uid}/delta_blobs/spill.habittd`;
    await bucket().file(path).save(Buffer.from("blob"));
    await db.doc(`users/${uid}/deltas/spill`).set({ storagePath: path });
    await db.doc(`users/${uid}/deltas/spill`).delete();
    assert.ok(await waitFor(async () => !(await bucket().file(path).exists())[0]), "blob not deleted");
  });

  it("onBackupDeleted removes the backup file", async () => {
    const uid = "trigger-user";
    const path = `users/${uid}/backups/old.habitt`;
    await bucket().file(path).save(Buffer.from("backup"));
    await db.doc(`users/${uid}/backups/old`).set({ storagePath: path });
    await db.doc(`users/${uid}/backups/old`).delete();
    assert.ok(await waitFor(async () => !(await bucket().file(path).exists())[0]), "backup not deleted");
  });

  it("ignores a storagePath outside the user's folder", async () => {
    const path = "users/victim/backups/keep.habitt";
    await bucket().file(path).save(Buffer.from("keep"));
    await db.doc("users/attacker/backups/x").set({ storagePath: path });
    await db.doc("users/attacker/backups/x").delete();
    await new Promise((r) => setTimeout(r, 3000));
    assert.ok((await bucket().file(path).exists())[0], "foreign file was deleted");
  });
});

describe("cleanupDeletedUser", () => {
  it("wipes data when the Auth user is deleted elsewhere", async () => {
    const user = await adminAuth(admin).createUser({ email: `c${Date.now()}@example.com`, password: "secret123" });
    await seedUser(user.uid);
    await adminAuth(admin).deleteUser(user.uid);
    assert.ok(await waitFor(() => firestoreIsEmpty(user.uid)), "Firestore data left behind");
    assert.ok(await waitFor(() => storageIsEmpty(user.uid)), "Storage files left behind");
  });
});
