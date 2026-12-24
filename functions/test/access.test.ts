import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { auth, db } from "../src/admin";
import { accessOf, accountsOf, handleWebhook, SubscriberResponse, syncAccess } from "../src/access";

const NOW = Date.now();
const iso = (days: number) => new Date(NOW + days * 86400000).toISOString();

type Subscriber = SubscriberResponse["subscriber"];
const answer = (subscriber: Subscriber, at = NOW): SubscriberResponse => ({ request_date_ms: at, subscriber });
const monthly = (days: number, period = "normal") =>
  answer({
    entitlements: { plus: { expires_date: iso(days), grace_period_expires_date: null } },
    subscriptions: { plus_monthly: { period_type: period, expires_date: iso(days) } },
  });

const stored = async (uid: string) => (await db.doc(`users/${uid}/meta/access`).get()).data();
const newUser = async () => (await auth.createUser({ uid: `u${randomUUID()}` })).uid;

describe("accessOf", () => {
  it("nothing bought", () => {
    assert.deepEqual(accessOf(answer({})), { active: false, expiresAt: null, everPaid: false, renewsAt: null, trial: false });
  });

  it("subscription, trial and end", () => {
    assert.deepEqual(accessOf(monthly(3)), {
      active: true,
      expiresAt: new Date(iso(3)),
      everPaid: true,
      renewsAt: new Date(iso(3)),
      trial: false,
    });
    assert.equal(accessOf(monthly(3, "trial")).everPaid, false);
    assert.equal(accessOf(monthly(-1)).active, false);
  });

  it("the grace period counts", () => {
    const access = accessOf(
      answer({ entitlements: { plus: { expires_date: iso(-1), grace_period_expires_date: iso(5) } } }),
    );
    assert.deepEqual([access.active, access.expiresAt], [true, new Date(iso(5))]);
  });

  it("lifetime has no end, next to an ended subscription too", () => {
    const access = accessOf(
      answer({
        entitlements: { "Habitt Pro": { expires_date: iso(-9) }, plus: { expires_date: null } },
        non_subscriptions: { plus_lifetime: [{}] },
      }),
    );
    assert.deepEqual(access, { active: true, expiresAt: null, everPaid: true, renewsAt: null, trial: false });
  });
});

describe("renewals", () => {
  const renewal = (extra: object) => {
    const { renewsAt, trial } = accessOf(
      answer({ subscriptions: { plus_yearly: { period_type: "trial", expires_date: iso(2), ...extra } } }),
    );
    return [renewsAt, trial];
  };

  it("a trial that goes on is charged, a cancelled or failing one isn't", () => {
    assert.deepEqual(renewal({}), [new Date(iso(2)), true]);
    assert.deepEqual(renewal({ unsubscribe_detected_at: iso(-1) }), [null, false]);
    assert.deepEqual(renewal({ billing_issues_detected_at: iso(-1) }), [null, false]);
    assert.deepEqual(renewal({ refunded_at: iso(-1) }), [null, false]);
    assert.deepEqual(renewal({ expires_date: iso(-1) }), [null, false]);
  });
});

describe("syncAccess", () => {
  it("having paid is remembered, and an older answer is ignored", async () => {
    const uid = await newUser();
    await syncAccess(uid, async () => monthly(3));
    await syncAccess(uid, async () => answer({}, NOW + 1000));
    assert.equal((await stored(uid))?.active, false);
    assert.equal((await stored(uid))?.everPaid, true);
    await syncAccess(uid, async () => monthly(3));
    assert.equal((await stored(uid))?.active, false);
  });
});

describe("handleWebhook", () => {
  const call = (event: object, read = async () => monthly(3), authorization: string | undefined = "secret") =>
    handleWebhook({ authorization, body: { event } }, "secret", read);

  it("needs the shared secret", async () => {
    const uid = await newUser();
    assert.equal(await call({ app_user_id: uid }, undefined, "wrong"), 401);
    assert.equal(await handleWebhook({ authorization: undefined, body: {} }, "secret", async () => monthly(3)), 401);
    assert.equal(await handleWebhook({ authorization: "x", body: {} }, undefined, async () => monthly(3)), 401);
    assert.equal(await stored(uid), undefined);
  });

  it("stores the status of everyone in the event", async () => {
    const [from, to] = [await newUser(), await newUser()];
    const read = async (uid: string) => (uid === to ? monthly(3) : answer({}));
    assert.equal(
      await handleWebhook(
        { authorization: "secret", body: { event: { type: "TRANSFER", transferred_from: [from], transferred_to: [to] } } },
        "secret",
        read,
      ),
      200,
    );
    assert.equal((await stored(from))?.active, false);
    assert.equal((await stored(to))?.active, true);
  });

  it("skips anonymous and deleted users", async () => {
    const gone = `gone-${randomUUID()}`;
    const read = async (): Promise<SubscriberResponse> => assert.fail("should not be read");
    assert.equal(await call({ app_user_id: "$RCAnonymousID:abc", aliases: [gone, "a/b"] }, read), 200);
    assert.equal(await stored(gone), undefined);
    assert.equal(await call({}, read), 200);
  });

  it("asks for the event again when RevenueCat can't be read", async () => {
    const uid = await newUser();
    assert.equal(await call({ app_user_id: uid }, async () => Promise.reject(new Error("down"))), 500);
  });

  it("names an account once", () => {
    assert.deepEqual(accountsOf({ event: { app_user_id: "a", original_app_user_id: "a", aliases: ["a", "b"] } }), ["a", "b"]);
    assert.deepEqual(accountsOf(null), []);
  });
});
