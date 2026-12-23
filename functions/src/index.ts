/**
 * Habitt Sync Cloud Functions (europe-west1).
 *
 * - deleteUserAccount: in-app "Delete account" (callable).
 * - revenueCatWebhook / refreshPlusAccess: keep users/{uid}/meta/access in
 *   step with the Habitt Plus subscription (see access.ts).
 * - dailyRetention: deletes synced data some time after access ended and sends
 *   the emails about it and about renewals (see retention.ts).
 * - onDeltaDeleted / onBackupDeleted: remove the matching Storage file so
 *   Storage never keeps orphans (covers TTL expiry and compaction).
 * - cleanupDeletedUser: safety net when an Auth user is deleted elsewhere
 *   (console, Admin SDK). Uses the 1st-gen trigger: 2nd gen has no
 *   "user deleted" event, only blocking before* triggers.
 *
 * No FCM in v1 (design D2), so there is no onDeltaCreated.
 */
import { setGlobalOptions } from "firebase-functions/v2";
import { onCall, onRequest, HttpsError } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { onDocumentDeleted } from "firebase-functions/v2/firestore";
import { defineJsonSecret } from "firebase-functions/params";
import * as functionsV1 from "firebase-functions/v1";
import { logger } from "firebase-functions";

import { auth } from "./admin";
import { deleteOwnedObject, deleteUserData } from "./userData";
import { AppleSignInConfig, revokeAppleSignIn } from "./apple";
import { ResendConfig, resendSender } from "./emails";
import { runRetention } from "./retention";
import { handleWebhook, RevenueCatConfig, revenueCatReader, syncAccess } from "./access";

const REGION = "europe-west1";

setGlobalOptions({ region: REGION, maxInstances: 10 });

/**
 * App Check for the callable: tokens are always checked and consumed (replay
 * protection) when present, but requests without a valid token are only
 * rejected once this is true. Flip at GA (task 4.1) and redeploy.
 * (A plain constant, not a param: the SDK reads this option at load time.)
 */
const ENFORCE_APP_CHECK = false;

/**
 * Sign in with Apple credentials as JSON:
 * {"teamId","keyId","clientId" (bundle ID),"servicesId","privateKey"}.
 * Set to {} to skip revocation.
 */
const APPLE_SIGN_IN = defineJsonSecret<AppleSignInConfig>("APPLE_SIGN_IN");

/** RevenueCat credentials as JSON: {"apiKey" (sk_...),"webhookAuth"}. */
const REVENUECAT = defineJsonSecret<RevenueCatConfig>("REVENUECAT");

/** Resend credentials as JSON: {"apiKey" (re_...),"from"}. */
const RESEND = defineJsonSecret<ResendConfig>("RESEND");

/** How recent the sign-in must be to delete the account (seconds). */
const RECENT_LOGIN_SECONDS = 5 * 60;

function appleConfig(): AppleSignInConfig | undefined {
  try {
    return APPLE_SIGN_IN.value();
  } catch {
    return undefined;
  }
}

function revenueCatConfig(): RevenueCatConfig {
  try {
    return REVENUECAT.value();
  } catch {
    return {};
  }
}

/** RevenueCat calls this after every purchase, renewal, end and transfer. */
export const revenueCatWebhook = onRequest(
  { secrets: [REVENUECAT], memory: "256MiB", timeoutSeconds: 60 },
  async (request, response) => {
    const { apiKey, webhookAuth } = revenueCatConfig();
    if (!apiKey || !webhookAuth) {
      logger.error("The REVENUECAT secret is not set");
      response.sendStatus(500);
      return;
    }
    const status = await handleWebhook(
      { authorization: request.get("authorization"), body: request.body },
      webhookAuth,
      revenueCatReader(apiKey),
    );
    response.sendStatus(status);
  },
);

/** The app calls this right after buying, so it needn't wait for the webhook. */
export const refreshPlusAccess = onCall(
  { enforceAppCheck: ENFORCE_APP_CHECK, secrets: [REVENUECAT], memory: "256MiB", timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign-in required.");
    }
    const { apiKey } = revenueCatConfig();
    if (!apiKey) {
      throw new HttpsError("failed-precondition", "not-configured");
    }
    try {
      const { active } = await syncAccess(request.auth.uid, revenueCatReader(apiKey));
      return { active };
    } catch (err) {
      logger.error("Refreshing Plus access failed", { message: (err as Error).message });
      throw new HttpsError("unavailable", "try-again");
    }
  },
);

export const dailyRetention = onSchedule(
  {
    schedule: "every day 09:00",
    timeZone: "Europe/Rome",
    secrets: [REVENUECAT, RESEND],
    memory: "512MiB",
    timeoutSeconds: 1800,
    maxInstances: 1,
    retryCount: 0,
  },
  async () => {
    const { apiKey } = revenueCatConfig();
    if (!apiKey) {
      logger.error("The REVENUECAT secret is not set");
      return;
    }
    await runRetention({ read: revenueCatReader(apiKey), send: resendSender(RESEND.value()) });
  },
);

export const deleteUserAccount = onCall(
  {
    enforceAppCheck: ENFORCE_APP_CHECK,
    consumeAppCheckToken: true,
    secrets: [APPLE_SIGN_IN],
    memory: "512MiB",
    timeoutSeconds: 120,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign-in required.");
    }
    const uid = request.auth.uid;
    const authTime = Number(request.auth.token.auth_time ?? 0);
    if (Date.now() / 1000 - authTime > RECENT_LOGIN_SECONDS) {
      throw new HttpsError("failed-precondition", "requires-recent-login");
    }

    const user = await auth.getUser(uid);
    const hasApple = user.providerData.some((p) => p.providerId === "apple.com");
    let appleRevoked = false;
    // appleAuthCode: fresh code from re-auth. appleWebFlow: true when it came
    // from the Android/web flow (issued for the Services ID).
    const input = (request.data ?? {}) as { appleAuthCode?: unknown; appleWebFlow?: unknown };
    const code = input.appleAuthCode;
    if (hasApple && typeof code === "string" && code.length > 0) {
      appleRevoked = await revokeAppleSignIn(appleConfig(), code, input.appleWebFlow === true);
    }

    await deleteUserData(uid);
    await auth.deleteUser(uid);
    logger.info("Account deleted", { uid, hasApple, appleRevoked });
    return { deleted: true, appleRevoked };
  },
);

export const onDeltaDeleted = onDocumentDeleted(
  { document: "users/{uid}/deltas/{deltaId}", memory: "256MiB" },
  async (event) => {
    const uid = event.params.uid;
    await deleteOwnedObject(event.data?.get("storagePath"), `users/${uid}/delta_blobs/`);
  },
);

export const onBackupDeleted = onDocumentDeleted(
  { document: "users/{uid}/backups/{backupId}", memory: "256MiB" },
  async (event) => {
    const uid = event.params.uid;
    await deleteOwnedObject(event.data?.get("storagePath"), `users/${uid}/backups/`);
  },
);

export const cleanupDeletedUser = functionsV1
  .region(REGION)
  .runWith({ memory: "256MB", timeoutSeconds: 120 })
  .auth.user()
  .onDelete(async (user) => {
    await deleteUserData(user.uid);
  });
