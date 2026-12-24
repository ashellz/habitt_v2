/**
 * The daily job behind Habitt Sync's promises (openspec add-habitt-sync D14):
 * deletes synced data some time after access ended, and sends the emails about
 * that and about renewals.
 *
 * What it remembers is in users/{uid}/meta/notices. The time to deletion counts
 * from the day this job first saw that access had ended, never from an older
 * date, so a wrong or back-dated `freeUntil` can't delete anything at once.
 */
import { createHash } from "node:crypto";
import { Timestamp } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { PlusAccess, ReadSubscriber, syncAccess } from "./access";
import { auth, db } from "./admin";
import { Notice, SendEmail } from "./emails";
import { deleteUserData } from "./userData";

const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;

/** Days until deletion, and the days on which we write about it. */
const NEVER_PAID = { keep: 30, notices: [0, 23] };
const EVER_PAID = { keep: 90, notices: [0, 60, 83] };
/** The last email is always this long before the deletion. */
const LAST_NOTICE = 7 * DAY;

export interface Notices {
  endedAt: Date | null;
  /** The app shows this date. */
  deleteAt: Date | null;
  sent: string[];
}

export interface Account {
  now: Date;
  /** config/sync.freeUntil. Null: free for everyone. */
  freeUntil: Date | null;
  access: PlusAccess | null;
  notices: Notices;
  hasData: boolean;
  /** At least one device syncs. None: the user turned it off. */
  hasDevices: boolean;
  hasEmail: boolean;
}

export interface Step {
  notices: Notices;
  email?: { key: string; notice: Notice; deleteAt?: Date };
  remove?: boolean;
}

const NOTHING: Notices = { endedAt: null, deleteAt: null, sent: [] };

/** What to do for one account today. */
export function nextStep(account: Account): Step {
  const { now, freeUntil, access, notices, hasData, hasDevices, hasEmail } = account;
  const at = now.getTime();
  const unsent = (key: string, notice: Notice, deleteAt?: Date) =>
    hasEmail && !notices.sent.includes(key) ? { key, notice, deleteAt } : undefined;

  // the same hour of slack as in firestore.rules
  if (access?.active && (!access.expiresAt || access.expiresAt.getTime() + HOUR > at)) {
    const { renewsAt, trial } = access;
    const left = renewsAt ? renewsAt.getTime() - at : 0;
    const key = `renews-${renewsAt?.toISOString().slice(0, 10)}`;
    return {
      notices: { ...NOTHING, sent: notices.sent.filter((sent) => sent === key) },
      // Stores want 24 hours to cancel. Once a day, so this is 2 to 3 days before.
      email: renewsAt && left > DAY && left <= 3 * DAY ? unsent(key, { kind: "renews", date: renewsAt, trial }) : undefined,
    };
  }

  if (!hasData) return { notices: NOTHING };

  if (!freeUntil || freeUntil > now) {
    const key = `freeEnds-${freeUntil?.toISOString().slice(0, 10)}`;
    const soon = freeUntil && freeUntil.getTime() - at <= 14 * DAY;
    return {
      notices: { ...NOTHING, sent: notices.sent.filter((sent) => sent === key) },
      email: soon && hasDevices ? unsent(key, { kind: "freeEnds", date: freeUntil }) : undefined,
    };
  }

  const plan = access?.everPaid ? EVER_PAID : NEVER_PAID;
  const endedAt = notices.endedAt ?? now;
  const deleteAt = notices.deleteAt ?? new Date(endedAt.getTime() + plan.keep * DAY);
  const next: Notices = { endedAt, deleteAt, sent: notices.sent };
  // a run may start a little earlier than the one before
  const days = Math.floor((at - endedAt.getTime()) / DAY + 0.1);
  const due = plan.notices.filter((d) => d <= days).at(-1)!;
  const isLast = due === plan.notices.at(-1);
  const wantsEmail = hasEmail && hasDevices;

  if (wantsEmail && !notices.sent.includes(`ended-${due}`)) {
    const date = isLast ? new Date(Math.max(deleteAt.getTime(), at + LAST_NOTICE)) : deleteAt;
    const kind = due === 0 ? "ended" : "deletion";
    return {
      notices: next,
      email: unsent(`ended-${due}`, { kind, date, hadPlus: Boolean(access?.expiresAt) }, date),
    };
  }
  // Without the last email nothing is deleted: rather late than by surprise.
  return { notices: next, remove: now >= deleteAt && (isLast || !wantsEmail) };
}

// ─── The job ────────────────────────────────────────────────────────────────

export interface Services {
  read: ReadSubscriber;
  send: SendEmail;
}

const dateOf = (value: unknown) => (value as Timestamp | null | undefined)?.toDate() ?? null;

async function readAccess(uid: string): Promise<PlusAccess | null> {
  const doc = await db.doc(`users/${uid}/meta/access`).get();
  if (!doc.exists) return null;
  return {
    active: doc.get("active") === true,
    expiresAt: dateOf(doc.get("expiresAt")),
    everPaid: doc.get("everPaid") === true,
    renewsAt: dateOf(doc.get("renewsAt")),
    trial: doc.get("trial") === true,
  };
}

/** An address we can write to. Unconfirmed ones may belong to someone else. */
async function emailOf(uid: string): Promise<string | null> {
  const user = await auth.getUser(uid);
  const confirmed = user.emailVerified || user.providerData.some((p) => p.providerId !== "password");
  return confirmed ? (user.email ?? null) : null;
}

async function checkAccount(uid: string, now: Date, freeUntil: Date | null, { read, send }: Services) {
  const root = db.doc(`users/${uid}`);
  const some = async (name: string) => !(await root.collection(name).limit(1).get()).empty;
  const [email, access, saved, head, devices, backups, deltas] = await Promise.all([
    emailOf(uid),
    readAccess(uid),
    root.collection("meta").doc("notices").get(),
    root.collection("sync").doc("metadata").get(),
    some("devices"),
    some("backups"),
    some("deltas"),
  ]);
  const account: Account = {
    now,
    freeUntil,
    access,
    notices: {
      endedAt: dateOf(saved.get("endedAt")),
      deleteAt: dateOf(saved.get("deleteAt")),
      sent: (saved.get("sent") as string[] | undefined) ?? [],
    },
    hasData: head.exists || devices || backups || deltas,
    hasDevices: devices,
    hasEmail: email !== null,
  };

  let step = nextStep(account);
  // Before doing anything the user notices, ask RevenueCat itself: a webhook
  // may have been missed.
  if (step.email || step.remove) {
    step = nextStep({ ...account, access: await syncAccess(uid, read) });
  }

  if (step.remove) {
    await deleteUserData(uid);
    return "deleted";
  }
  // Written before the email, so the days count even while emails fail.
  const save = async (notices: Notices) => {
    if (saved.exists || notices.endedAt || notices.sent.length > 0) await saved.ref.set({ ...notices });
  };
  await save(step.notices);
  if (!step.email || !email) return null;

  const { key, notice, deleteAt } = step.email;
  const id = createHash("sha256").update(`${uid}/${key}`).digest("hex");
  await send(email, notice, id);
  await save({
    ...step.notices,
    deleteAt: deleteAt ?? step.notices.deleteAt,
    sent: [...step.notices.sent, key],
  });
  return "emailed";
}

export async function runRetention(services: Services, now = new Date()) {
  const config = await db.doc("config/sync").get();
  const freeUntil = dateOf(config.get("freeUntil"));
  const result = { accounts: 0, emailed: 0, deleted: 0, failed: 0 };
  // users/{uid} itself doesn't exist, only what is below it
  for (const { id: uid } of await db.collection("users").listDocuments()) {
    result.accounts++;
    try {
      const done = await checkAccount(uid, now, freeUntil, services);
      if (done) result[done]++;
    } catch (err) {
      // one account must not hold up the others; tomorrow is another try
      result.failed++;
      logger.error("Retention failed for an account", { uid, message: (err as Error).message });
    }
  }
  logger.info("Retention done", result);
  return result;
}
