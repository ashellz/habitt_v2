/**
 * Habitt Sync Cloud Functions (europe-west1).
 *
 * - deleteUserAccount: in-app "Delete account" (callable).
 * - onDeltaDeleted / onBackupDeleted: remove the matching Storage file so
 *   Storage never keeps orphans (covers TTL expiry and compaction).
 * - cleanupDeletedUser: safety net when an Auth user is deleted elsewhere
 *   (console, Admin SDK). Uses the 1st-gen trigger: 2nd gen has no
 *   "user deleted" event, only blocking before* triggers.
 *
 * No FCM in v1 (design D2), so there is no onDeltaCreated.
 */
import { setGlobalOptions } from "firebase-functions/v2";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { onDocumentDeleted } from "firebase-functions/v2/firestore";
import { defineJsonSecret } from "firebase-functions/params";
import * as functionsV1 from "firebase-functions/v1";
import { logger } from "firebase-functions";

import { auth } from "./admin";
import { deleteOwnedObject, deleteUserData } from "./userData";
import { AppleSignInConfig, revokeAppleSignIn } from "./apple";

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

/** How recent the sign-in must be to delete the account (seconds). */
const RECENT_LOGIN_SECONDS = 5 * 60;

function appleConfig(): AppleSignInConfig | undefined {
  try {
    return APPLE_SIGN_IN.value();
  } catch {
    return undefined;
  }
}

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
