// Pure helpers; runs without the emulators (`npm run test:unit`).
import { Timestamp } from "firebase-admin/firestore";
import { describe, expect, it } from "vitest";
import { invitesToTrim } from "../src/invites";

describe("invitesToTrim", () => {
  const at = (millis: number) => Timestamp.fromMillis(millis);

  it("keeps the newest invites", () => {
    const invites = [
      { id: "old", createdAt: at(1) },
      { id: "newest", createdAt: at(3) },
      { id: "middle", createdAt: at(2) },
    ];
    expect(invitesToTrim(invites, 2)).toEqual(["old"]);
  });

  it("treats a missing creation time as oldest", () => {
    const invites = [
      { id: "unknown", createdAt: undefined },
      { id: "dated", createdAt: at(1) },
    ];
    expect(invitesToTrim(invites, 1)).toEqual(["unknown"]);
  });

  it("trims nothing under the limit", () => {
    expect(invitesToTrim([{ id: "only", createdAt: at(1) }], 20)).toEqual([]);
  });
});
