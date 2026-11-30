import { getFirestore, Timestamp, type Firestore } from "firebase-admin/firestore";
import { onDocumentCreated } from "firebase-functions/v2/firestore";

/**
 * How many invites one person can have at a time. Creating another deletes the oldest, so an
 * account can't fill the invites collection.
 */
export const MAX_INVITES_PER_INVITER = 20;

export const onInviteCreated = onDocumentCreated("invites/{token}", async (event) => {
  const inviterUid: unknown = event.data?.get("inviterUid");
  if (typeof inviterUid !== "string") {
    return;
  }
  await trimInvites(getFirestore(), inviterUid);
});

/** Deletes all but the newest `limit` invites from `inviterUid`. */
export async function trimInvites(db: Firestore, inviterUid: string, limit = MAX_INVITES_PER_INVITER): Promise<void> {
  // Sorted here rather than by the query, which would need a composite index.
  const snapshot = await db.collection("invites").where("inviterUid", "==", inviterUid).get();
  const extra = invitesToTrim(
    snapshot.docs.map((doc) => ({ id: doc.id, createdAt: doc.get("createdAt") })),
    limit,
  );
  for (let start = 0; start < extra.length; start += 300) {
    const batch = db.batch();
    for (const id of extra.slice(start, start + 300)) {
      batch.delete(db.doc(`invites/${id}`));
    }
    await batch.commit();
  }
}

/** The IDs of the invites beyond the newest `limit`. Invites without a creation time count as oldest. */
export function invitesToTrim(invites: { id: string; createdAt: unknown }[], limit: number): string[] {
  const millis = (value: unknown) => (value instanceof Timestamp ? value.toMillis() : 0);
  return [...invites]
    .sort((a, b) => millis(b.createdAt) - millis(a.createdAt))
    .slice(limit)
    .map((invite) => invite.id);
}
