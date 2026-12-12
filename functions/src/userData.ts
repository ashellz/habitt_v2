import { logger } from "firebase-functions";
import { bucket, db } from "./admin";

/**
 * Deletes everything Habitt Sync stores for a user: the whole Firestore tree
 * under users/{uid} and every Storage object under users/{uid}/.
 * Safe to run more than once.
 */
export async function deleteUserData(uid: string): Promise<void> {
  if (!uid || uid.includes("/")) {
    throw new Error("Invalid uid");
  }
  await db.recursiveDelete(db.doc(`users/${uid}`));
  await bucket().deleteFiles({ prefix: `users/${uid}/`, force: true });
  logger.info("Deleted Habitt Sync data", { uid });
}

/**
 * Deletes a Storage object named by a Firestore doc's `storagePath`, but only
 * if the path is inside the expected folder of that same user.
 */
export async function deleteOwnedObject(
  path: unknown,
  expectedPrefix: string,
): Promise<boolean> {
  if (typeof path !== "string" || !path.startsWith(expectedPrefix) || path.includes("..")) {
    return false;
  }
  await bucket().file(path).delete({ ignoreNotFound: true });
  return true;
}
