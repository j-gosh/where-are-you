import type { Firestore } from "firebase-admin/firestore";

/**
 * How many alerts one person can set on one friend, so nobody can flood a friend with "X set
 * an alert on you" pushes. The app checks the same number (AlertPlanner.maxRequestsPerFriend
 * in WAYCore) before creating one.
 */
export const MAX_ALERT_REQUESTS_PER_FRIEND = 10;

/**
 * Deletes a new alert request if its requester already has the maximum on this person.
 * Returns whether the request was kept.
 */
export async function keepWithinAlertRequestLimit(
  db: Firestore,
  targetUid: string,
  alertId: string,
  requesterUid: string,
  limit = MAX_ALERT_REQUESTS_PER_FRIEND,
): Promise<boolean> {
  const requests = db.collection(`inboxes/${targetUid}/alertRequests`);
  const count = await requests.where("requesterUid", "==", requesterUid).count().get();
  // The count includes the new request.
  if (count.data().count <= limit) {
    return true;
  }
  await requests.doc(alertId).delete();
  return false;
}
