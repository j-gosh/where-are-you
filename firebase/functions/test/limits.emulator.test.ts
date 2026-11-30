// Runs against the Firestore emulator: `npm test` starts it via `firebase emulators:exec`,
// which sets FIRESTORE_EMULATOR_HOST for firebase-admin.
import { deleteApp, initializeApp, type App } from "firebase-admin/app";
import { getFirestore, Timestamp, type Firestore } from "firebase-admin/firestore";
import { afterAll, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { keepWithinAlertRequestLimit, MAX_ALERT_REQUESTS_PER_FRIEND } from "../src/alertRequests";
import { removeOtherDevicesWithToken } from "../src/devices";
import { MAX_INVITES_PER_INVITER, trimInvites } from "../src/invites";

const projectId = "demo-where-are-you";

let app: App;
let db: Firestore;

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST) {
    throw new Error("Run with `npm test` so the Firestore emulator is running.");
  }
  app = initializeApp({ projectId }, "limits-test");
  db = getFirestore(app);
});

afterAll(async () => {
  await deleteApp(app);
});

beforeEach(async () => {
  await fetch(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${projectId}/databases/(default)/documents`, {
    method: "DELETE",
  });
});

async function exists(path: string): Promise<boolean> {
  return (await db.doc(path).get()).exists;
}

describe("keepWithinAlertRequestLimit", () => {
  it("keeps requests up to the limit and deletes the next one", async () => {
    for (let index = 1; index <= MAX_ALERT_REQUESTS_PER_FRIEND; index++) {
      await db.doc(`inboxes/alice/alertRequests/r${index}`).set({ requesterUid: "bob" });
    }
    await db.doc("inboxes/alice/alertRequests/other").set({ requesterUid: "carol" });

    expect(await keepWithinAlertRequestLimit(db, "alice", `r${MAX_ALERT_REQUESTS_PER_FRIEND}`, "bob")).toBe(true);

    await db.doc("inboxes/alice/alertRequests/extra").set({ requesterUid: "bob" });
    expect(await keepWithinAlertRequestLimit(db, "alice", "extra", "bob")).toBe(false);
    expect(await exists("inboxes/alice/alertRequests/extra")).toBe(false);
    expect(await exists("inboxes/alice/alertRequests/r1")).toBe(true);
    // Other requesters have their own allowance.
    expect(await keepWithinAlertRequestLimit(db, "alice", "other", "carol")).toBe(true);
  });
});

describe("trimInvites", () => {
  it("keeps the newest invites and leaves other inviters alone", async () => {
    const total = MAX_INVITES_PER_INVITER + 2;
    for (let index = 0; index < total; index++) {
      await db.doc(`invites/alice${index}`).set({ inviterUid: "alice", createdAt: Timestamp.fromMillis(1_000_000 + index * 1_000) });
    }
    await db.doc("invites/bob0").set({ inviterUid: "bob", createdAt: Timestamp.fromMillis(0) });

    await trimInvites(db, "alice");

    expect(await exists("invites/alice0")).toBe(false);
    expect(await exists("invites/alice1")).toBe(false);
    expect(await exists("invites/alice2")).toBe(true);
    expect(await exists(`invites/alice${total - 1}`)).toBe(true);
    expect(await exists("invites/bob0")).toBe(true);
  });
});

describe("removeOtherDevicesWithToken", () => {
  it("removes the token from other accounts and devices only", async () => {
    await db.doc("users/alice/devices/phone").set({ fcmToken: "shared" });
    await db.doc("users/bob/devices/phone").set({ fcmToken: "shared" });
    await db.doc("users/bob/devices/old-install").set({ fcmToken: "shared" });
    await db.doc("users/bob/devices/ipad").set({ fcmToken: "different" });

    await removeOtherDevicesWithToken(db, db.doc("users/bob/devices/phone"), "shared");

    expect(await exists("users/alice/devices/phone")).toBe(false);
    expect(await exists("users/bob/devices/old-install")).toBe(false);
    expect(await exists("users/bob/devices/phone")).toBe(true);
    expect(await exists("users/bob/devices/ipad")).toBe(true);
  });
});
