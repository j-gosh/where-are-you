import { getFirestore, type DocumentReference, type Firestore } from "firebase-admin/firestore";
import { onDocumentWritten } from "firebase-functions/v2/firestore";

/**
 * A push token belongs to one device, whoever is signed in on it. When a device saves a new
 * token, removes every other device document holding it: for example one left under another
 * account after signing out offline, which would otherwise keep getting that account's alerts.
 */
export const onDeviceWritten = onDocumentWritten("users/{uid}/devices/{deviceId}", async (event) => {
  const after = event.data?.after;
  const token: unknown = after?.get("fcmToken");
  if (!after?.exists || typeof token !== "string") {
    return;
  }
  // An unchanged token was already handled when it was first saved.
  if (event.data?.before.get("fcmToken") === token) {
    return;
  }
  await removeOtherDevicesWithToken(getFirestore(), after.ref, token);
});

/** Deletes the documents under `users/{uid}/devices` holding `token`, except `keep`. */
export async function removeOtherDevicesWithToken(db: Firestore, keep: DocumentReference, token: string): Promise<void> {
  const matches = await db.collectionGroup("devices").where("fcmToken", "==", token).get();
  await Promise.all(
    matches.docs.filter((doc) => doc.ref.path !== keep.path && isUserDevice(doc.ref)).map((doc) => doc.ref.delete()),
  );
}

function isUserDevice(ref: DocumentReference): boolean {
  return ref.parent.parent?.parent.id === "users";
}
