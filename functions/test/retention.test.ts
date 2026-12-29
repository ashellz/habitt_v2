import { beforeEach, describe, it } from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { SubscriberResponse } from "../src/access";
import { auth, bucket, db } from "../src/admin";
import { Notice, textOf } from "../src/emails";
import { runRetention } from "../src/retention";

const DAY = 86400000;
const START = Date.UTC(2027, 0, 10, 8);
const at = (day: number) => new Date(START + day * DAY);

type Subscriber = SubscriberResponse["subscriber"];

/** The job over simulated days, with the real database. */
class World {
  sent: { day: number; to: string; notice: Notice; key: string }[] = [];
  subscriber: (uid: string, day: number) => Subscriber = () => ({});
  emailsFail = false;
  revenueCatFails = false;
  day = 0;

  async run(day: number) {
    this.day = day;
    return runRetention(
      {
        read: async (uid) => {
          if (this.revenueCatFails) throw new Error("down");
          return { request_date_ms: at(day).getTime(), subscriber: this.subscriber(uid, day) };
        },
        send: async (to, notice, key) => {
          if (this.emailsFail) throw new Error("down");
          this.sent.push({ day, to, notice, key });
        },
      },
      at(day),
    );
  }

  async runDays(from: number, to: number) {
    for (let day = from; day <= to; day++) await this.run(day);
  }

  get log() {
    return this.sent.map(({ day, notice }) => `${day} ${notice.kind}`);
  }
}

let world: World;

beforeEach(async () => {
  await db.recursiveDelete(db.collection("users"));
  await db.recursiveDelete(db.collection("config"));
  world = new World();
});

const freeUntil = (day: number) => db.doc("config/sync").set({ freeUntil: at(day) });

async function user({ devices = true, verified = true, data = true } = {}): Promise<string> {
  const uid = `r${randomUUID()}`;
  await auth.createUser({ uid, email: `${uid}@example.com`, emailVerified: verified, password: "secret123" });
  await db.doc(`users/${uid}/public/keys`).set({ keyVersion: 1 });
  if (data) {
    await db.doc(`users/${uid}/sync/metadata`).set({ payload: Buffer.from("x") });
    await bucket().file(`users/${uid}/backups/b.habitt`).save(Buffer.from("backup"));
  }
  if (devices) await db.doc(`users/${uid}/devices/device-1234`).set({ platform: "ios" });
  return uid;
}

const access = (uid: string, data: object) =>
  db.doc(`users/${uid}/meta/access`).set({
    active: true, expiresAt: null, everPaid: false, renewsAt: null, trial: false, ...data,
  });

async function hasData(uid: string) {
  const [files] = await bucket().getFiles({ prefix: `users/${uid}/` });
  return (await db.doc(`users/${uid}/sync/metadata`).get()).exists && files.length > 0;
}

const deleteAt = async (uid: string) =>
  (await db.doc(`users/${uid}/meta/notices`).get()).get("deleteAt")?.toDate() as Date | undefined;

describe("without Plus", () => {
  it("nothing happens while sync is free", async () => {
    const uid = await user();
    await world.runDays(0, 3);
    await freeUntil(100);
    await world.runDays(4, 40);
    assert.deepEqual(world.log, []);
    assert.ok(await hasData(uid));
  });

  it("warned 14 days ahead, told, reminded, then deleted after 30 days", async () => {
    const uid = await user();
    await freeUntil(20);
    await world.runDays(0, 49);
    assert.deepEqual(world.log, ["6 freeEnds", "20 ended", "43 deletion"]);
    assert.ok(await hasData(uid));
    assert.deepEqual(await deleteAt(uid), at(50));
    assert.deepEqual(world.sent[2].notice.date, at(50));
    await world.run(50);
    assert.ok(!(await hasData(uid)));
    assert.deepEqual(await db.doc(`users/${uid}`).listCollections(), []);
    assert.ok(await auth.getUser(uid), "the account itself stays");
    assert.equal(new Set(world.sent.map((e) => e.key)).size, 3);
  });

  it("a date far in the past still gives the full 30 days", async () => {
    const uid = await user();
    await freeUntil(-200);
    await world.runDays(0, 29);
    assert.ok(await hasData(uid));
    assert.deepEqual(world.log, ["0 ended", "23 deletion"]);
  });

  it("subscribing in between stops it, and a later end counts anew", async () => {
    const uid = await user();
    await freeUntil(0);
    await world.runDays(1, 25);
    // the webhook got lost: the job finds out by itself
    world.subscriber = (_, day) =>
      day < 60 ? { entitlements: { plus: { expires_date: at(60).toISOString() } } } : {};
    await world.runDays(26, 59);
    assert.ok(await hasData(uid));
    assert.equal((await deleteAt(uid)) ?? null, null);
    await world.runDays(61, 90);
    assert.ok(await hasData(uid));
    assert.deepEqual(world.log, ["1 ended", "24 deletion", "61 ended", "84 deletion"]);
    await world.run(91);
    assert.ok(!(await hasData(uid)));
  });

  it("sync turned off: no emails, but the data goes", async () => {
    const uid = await user({ devices: false });
    await freeUntil(20);
    await world.runDays(0, 49);
    assert.ok(await hasData(uid));
    await world.run(50);
    assert.deepEqual(world.log, []);
    assert.ok(!(await hasData(uid)));
  });

  it("never writes to an unconfirmed address, or where nothing is synced", async () => {
    await user({ verified: false });
    await user({ data: false, devices: false });
    await freeUntil(1);
    await world.runDays(0, 5);
    assert.deepEqual(world.log, []);
  });
});

describe("when something is down", () => {
  it("nothing is deleted before the last email went out 7 days earlier", async () => {
    const uid = await user();
    await freeUntil(0);
    await world.runDays(1, 10);
    world.emailsFail = true;
    await world.runDays(11, 40);
    assert.ok(await hasData(uid));
    world.emailsFail = false;
    await world.runDays(41, 47);
    assert.ok(await hasData(uid));
    assert.deepEqual(world.sent.at(-1)?.notice.date, at(48));
    await world.run(48);
    assert.ok(!(await hasData(uid)));
  });

  it("nothing is deleted while RevenueCat can't be asked", async () => {
    const uid = await user({ devices: false });
    await freeUntil(0);
    await world.runDays(1, 5);
    world.revenueCatFails = true;
    await world.runDays(30, 40);
    assert.ok(await hasData(uid));
  });

  it("files that can't be deleted are tried again the next day", async (t) => {
    const uid = await user({ devices: false });
    await freeUntil(0);
    await world.run(1);
    const files = t.mock.method(Object.getPrototypeOf(bucket()), "deleteFiles", async () => {
      throw [{ code: 404 }, { code: 503 }];
    });
    assert.equal((await world.run(31)).failed, 1);
    files.mock.restore();
    assert.ok(await hasData(uid));
    assert.equal((await world.run(32)).deleted, 1);
    assert.ok(!(await hasData(uid)));
  });

  it("one broken account doesn't stop the others", async () => {
    await db.doc("users/no-such-account/sync/metadata").set({});
    await user();
    await freeUntil(0);
    const { failed, emailed } = await world.run(1);
    assert.deepEqual([failed, emailed], [1, 1]);
  });
});

describe("subscribers", () => {
  it("who ever paid get 90 days", async () => {
    const uid = await user();
    await freeUntil(0);
    await access(uid, { active: false, expiresAt: at(0), everPaid: true });
    await world.runDays(1, 90);
    assert.deepEqual(world.log, ["1 ended", "61 deletion", "84 deletion"]);
    assert.ok(await hasData(uid));
    await world.run(91);
    assert.ok(!(await hasData(uid)));
  });

  it("are reminded once per period, 2 to 3 days ahead", async () => {
    const uid = await user();
    await freeUntil(0);
    const period = (day: number) => (day < 7 ? 7 : 37);
    world.subscriber = (_, day) => ({
      entitlements: { plus: { expires_date: at(period(day)).toISOString() } },
      subscriptions: { plus: { period_type: day < 7 ? "trial" : "normal", expires_date: at(period(day)).toISOString() } },
    });
    await access(uid, { expiresAt: at(7), renewsAt: at(7), trial: true });
    await world.runDays(0, 6);
    await access(uid, { expiresAt: at(37), renewsAt: at(37), everPaid: true });
    await world.runDays(7, 36);
    assert.deepEqual(world.log, ["4 renews", "34 renews"]);
    assert.deepEqual(world.sent.map((e) => e.notice.kind === "renews" && e.notice.trial), [true, false]);
  });

  it("who cancelled or bought lifetime are left alone", async () => {
    const [cancelled, lifetime] = [await user(), await user()];
    await freeUntil(0);
    await access(cancelled, { expiresAt: at(20) });
    await access(lifetime, { everPaid: true });
    await world.runDays(1, 19);
    assert.deepEqual(world.log, []);
  });

  it("cancelling that we missed is noticed before writing", async () => {
    const uid = await user();
    await access(uid, { expiresAt: at(3), renewsAt: at(3) });
    world.subscriber = () => ({
      entitlements: { plus: { expires_date: at(3).toISOString() } },
      subscriptions: { plus: { expires_date: at(3).toISOString(), unsubscribe_detected_at: at(0).toISOString() } },
    });
    await world.runDays(0, 2);
    assert.deepEqual(world.log, []);
  });
});

describe("texts", () => {
  it("name the date", () => {
    const date = at(0);
    const all: Notice[] = [
      { kind: "freeEnds", date },
      { kind: "ended", date, hadPlus: true },
      { kind: "ended", date, hadPlus: false },
      { kind: "deletion", date, hadPlus: false },
      { kind: "renews", date, trial: true },
      { kind: "renews", date, trial: false },
    ];
    for (const notice of all) assert.match(textOf(notice).text, /10 January 2027/);
  });
});
