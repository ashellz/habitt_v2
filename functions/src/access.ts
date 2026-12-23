/**
 * Who may use Habitt Sync: mirrors the Habitt Plus subscription from RevenueCat
 * to users/{uid}/meta/access, which hasSyncAccess() in firestore.rules and
 * storage.rules reads. RevenueCat's App User ID is the Firebase uid.
 *
 * The event itself is only a hint about who changed: the status is always read
 * again from RevenueCat, so late, repeated or reordered events do no harm.
 */
import { createHash, timingSafeEqual } from "node:crypto";
import { Timestamp } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { auth, db } from "./admin";

/** Contents of the REVENUECAT secret. */
export interface RevenueCatConfig {
  /** Secret API key (sk_...). */
  apiKey?: string;
  /** The Authorization header value set on the webhook in RevenueCat. */
  webhookAuth?: string;
}

interface Expiring {
  expires_date?: string | null;
  grace_period_expires_date?: string | null;
}

/** What we use of GET /v1/subscribers/{app_user_id}. */
export interface SubscriberResponse {
  request_date_ms: number;
  subscriber: {
    entitlements?: Record<string, Expiring>;
    subscriptions?: Record<
      string,
      {
        period_type?: string;
        expires_date?: string | null;
        unsubscribe_detected_at?: string | null;
        billing_issues_detected_at?: string | null;
        refunded_at?: string | null;
      }
    >;
    non_subscriptions?: Record<string, unknown[]>;
  };
}

export interface PlusAccess {
  active: boolean;
  /** When it ends or ended. Null for lifetime, and when there never was any. */
  expiresAt: Date | null;
  /** More than a free trial. Decides how long unused data is kept. */
  everPaid: boolean;
  /** When the store charges next. Null after cancelling, and for lifetime. */
  renewsAt: Date | null;
  /** In a free trial until `renewsAt`. */
  trial: boolean;
}

export type ReadSubscriber = (uid: string) => Promise<SubscriberResponse>;

/**
 * Any entitlement counts, as in the app (BillingService.entitlementOf):
 * supporters from before Plus have the old one.
 */
export function accessOf(response: SubscriberResponse): PlusAccess {
  const { entitlements = {}, subscriptions = {}, non_subscriptions: oneTime = {} } = response.subscriber;
  const everPaid =
    Object.values(subscriptions).some((s) => s.period_type === "normal" || s.period_type === "intro") ||
    Object.values(oneTime).some((purchases) => purchases.length > 0);

  const renewing = Object.values(subscriptions)
    .filter(
      (s) =>
        s.expires_date &&
        Date.parse(s.expires_date) > response.request_date_ms &&
        !s.unsubscribe_detected_at &&
        !s.billing_issues_detected_at &&
        !s.refunded_at,
    )
    .sort((a, b) => Date.parse(a.expires_date!) - Date.parse(b.expires_date!))[0];
  const always = {
    everPaid,
    renewsAt: renewing ? new Date(renewing.expires_date!) : null,
    trial: renewing?.period_type === "trial",
  };

  let latest: number | null = null;
  for (const { expires_date: expires, grace_period_expires_date: grace } of Object.values(entitlements)) {
    if (!expires) return { active: true, expiresAt: null, ...always };
    latest = Math.max(latest ?? 0, Date.parse(expires), grace ? Date.parse(grace) : 0);
  }
  return {
    active: latest !== null && latest > response.request_date_ms,
    expiresAt: latest === null ? null : new Date(latest),
    ...always,
  };
}

export function revenueCatReader(apiKey: string): ReadSubscriber {
  return async (uid) => {
    const response = await fetch(`https://api.revenuecat.com/v1/subscribers/${encodeURIComponent(uid)}`, {
      headers: { Authorization: `Bearer ${apiKey}` },
      signal: AbortSignal.timeout(10_000),
    });
    if (!response.ok) throw new Error(`RevenueCat answered ${response.status}`);
    return (await response.json()) as SubscriberResponse;
  };
}

/** Reads the subscription and stores it. */
export async function syncAccess(uid: string, read: ReadSubscriber): Promise<PlusAccess> {
  const response = await read(uid);
  let access = accessOf(response);
  const ref = db.doc(`users/${uid}/meta/access`);
  await db.runTransaction(async (tx) => {
    const old = await tx.get(ref);
    // two reads at once: the newer answer stays
    access = { ...access, everPaid: access.everPaid || old.get("everPaid") === true };
    const checkedAt = old.get("checkedAt") as Timestamp | undefined;
    if (checkedAt && checkedAt.toMillis() > response.request_date_ms) return;
    tx.set(ref, {
      ...access,
      checkedAt: Timestamp.fromMillis(response.request_date_ms),
    });
  });
  return access;
}

/** The accounts an event is about: also both sides of a transfer. */
export function accountsOf(body: unknown): string[] {
  const event = ((body as { event?: unknown } | null)?.event ?? {}) as Record<string, unknown>;
  const ids = ["app_user_id", "original_app_user_id", "aliases", "transferred_from", "transferred_to"]
    .flatMap((field) => event[field])
    .filter((id): id is string => typeof id === "string" && /^[A-Za-z0-9_-]{1,128}$/.test(id));
  return [...new Set(ids)];
}

/** False for anonymous RevenueCat users, and for accounts deleted since. */
async function accountExists(uid: string): Promise<boolean> {
  try {
    await auth.getUser(uid);
    return true;
  } catch (err) {
    if ((err as { code?: string }).code === "auth/user-not-found") return false;
    throw err;
  }
}

function sameSecret(given: string | undefined, expected: string | undefined): boolean {
  if (!given || !expected) return false;
  const hash = (value: string) => createHash("sha256").update(value).digest();
  return timingSafeEqual(hash(given), hash(expected));
}

/**
 * Handles a webhook call and returns the HTTP status to answer with. RevenueCat
 * sends the event again after anything but 200.
 */
export async function handleWebhook(
  request: { authorization: string | undefined; body: unknown },
  webhookAuth: string | undefined,
  read: ReadSubscriber,
): Promise<number> {
  if (!sameSecret(request.authorization, webhookAuth)) return 401;
  try {
    for (const uid of accountsOf(request.body)) {
      if (!(await accountExists(uid))) continue;
      const { active } = await syncAccess(uid, read);
      logger.info("Plus access updated", { uid, active });
    }
    return 200;
  } catch (err) {
    logger.error("Plus webhook failed", { message: (err as Error).message });
    return 500;
  }
}
