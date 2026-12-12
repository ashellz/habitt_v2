import { after, before, describe, it } from "node:test";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import { FirebaseStorage, deleteObject, getBytes, ref, uploadBytes } from "firebase/storage";
import { PROJECT_ID, hostAndPort, readRules } from "./helpers";

let env: RulesTestEnvironment;

const MiB = 1024 * 1024;
const blob = (n: number) => new Uint8Array(n);

function storageAs(uid: string | null): FirebaseStorage {
  const ctx = uid ? env.authenticatedContext(uid) : env.unauthenticatedContext();
  return ctx.storage() as unknown as FirebaseStorage;
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    storage: { rules: readRules("storage.rules"), ...hostAndPort("FIREBASE_STORAGE_EMULATOR_HOST") },
  });
});

after(async () => {
  await env?.clearStorage();
  await env?.cleanup();
});

describe("storage.rules", () => {
  it("owner can upload, read and delete a backup", async () => {
    const s = storageAs("alice");
    const r = ref(s, "users/alice/backups/b1.habitt");
    await assertSucceeds(uploadBytes(r, blob(1024)));
    await assertSucceeds(getBytes(r));
    await assertSucceeds(deleteObject(r));
  });

  it("other users and signed-out clients are denied", async () => {
    await assertSucceeds(uploadBytes(ref(storageAs("alice"), "users/alice/backups/b2.habitt"), blob(10)));
    await assertFails(getBytes(ref(storageAs("bob"), "users/alice/backups/b2.habitt")));
    await assertFails(deleteObject(ref(storageAs("bob"), "users/alice/backups/b2.habitt")));
    await assertFails(uploadBytes(ref(storageAs("bob"), "users/alice/backups/b3.habitt"), blob(10)));
    await assertFails(getBytes(ref(storageAs(null), "users/alice/backups/b2.habitt")));
  });

  it("enforces size caps (50 MiB backups, 10 MiB delta blobs)", async () => {
    const s = storageAs("alice");
    await assertSucceeds(uploadBytes(ref(s, "users/alice/delta_blobs/d1.habittd"), blob(10 * MiB)));
    await assertFails(uploadBytes(ref(s, "users/alice/delta_blobs/d2.habittd"), blob(10 * MiB + 1)));
    await assertFails(uploadBytes(ref(s, "users/alice/backups/huge.habitt"), blob(50 * MiB + 1)));
    await assertFails(uploadBytes(ref(s, "users/alice/backups/empty.habitt"), blob(0)));
  });

  it("files are immutable and names are checked", async () => {
    const s = storageAs("alice");
    await assertSucceeds(uploadBytes(ref(s, "users/alice/backups/b4.habitt"), blob(10)));
    await assertFails(uploadBytes(ref(s, "users/alice/backups/b4.habitt"), blob(20)));
    await assertFails(uploadBytes(ref(s, "users/alice/backups/b5.txt"), blob(10)));
    await assertFails(uploadBytes(ref(s, "users/alice/delta_blobs/d3.habitt"), blob(10)));
  });

  it("unknown paths are denied", async () => {
    const s = storageAs("alice");
    await assertFails(uploadBytes(ref(s, "users/alice/other/x.habitt"), blob(10)));
    await assertFails(uploadBytes(ref(s, "public/x.habitt"), blob(10)));
  });
});
