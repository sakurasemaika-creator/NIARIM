import { describe, expect, it } from "vitest";
import { hashDeviceToken, invalidFcmRegistration, fcmNotificationForDevice, newestDeviceTokens, excessDeviceTokens, MAX_PUSH_DEVICES_PER_USER, MAX_PUSH_REGISTRATIONS_PER_USER } from "../src/lib/push";

describe("hashDeviceToken", () => {
  it("同じトークンからは同じハッシュになる（再登録が上書きになる）", () => {
    expect(hashDeviceToken("abc")).toBe(hashDeviceToken("abc"));
  });

  it("異なるトークンは異なるハッシュになる（別端末が別レコードになる）", () => {
    expect(hashDeviceToken("abc")).not.toBe(hashDeviceToken("abd"));
  });

  it("ソートキーに使える固定長の16進文字列を返す", () => {
    expect(hashDeviceToken("any-token")).toMatch(/^[0-9a-f]{32}$/);
  });

  it("トークン本体をそのまま含まない（キーに実トークンを出さない）", () => {
    const token = "super-secret-fcm-token";
    expect(hashDeviceToken(token)).not.toContain(token);
  });
});

describe("FCM token cleanup guards", () => {
  const errorBody = (status: string, type: string, code: string) =>
    JSON.stringify({
      error: { status, details: [{
        "@type": type, errorCode: code,
      }] },
    });
  const fcmType = "type.googleapis.com/google.firebase.fcm.v1.FcmError";
  const requestType = "type.googleapis.com/google.rpc.BadRequest";

  it("deletes only a verified UNREGISTERED 404", () => {
    expect(invalidFcmRegistration(404,
      JSON.stringify({ error: { status: "UNREGISTERED" } }))).toBe(true);
    expect(invalidFcmRegistration(404,
      JSON.stringify({ error: { status: "NOT_FOUND" } }))).toBe(false);
    expect(invalidFcmRegistration(404, "")).toBe(false);
    expect(invalidFcmRegistration(404, errorBody("NOT_FOUND", fcmType, "UNREGISTERED"))).toBe(true);
  });

  it("deletes only a typed invalid registration token 400", () => {
    expect(invalidFcmRegistration(400,
      errorBody("INVALID_ARGUMENT", fcmType, "INVALID_ARGUMENT")))
      .toBe(true);
  });

  it("keeps the registration when a message payload is invalid", () => {
    expect(invalidFcmRegistration(400,
      errorBody("INVALID_ARGUMENT", requestType, "INVALID_ARGUMENT")))
      .toBe(false);
    expect(invalidFcmRegistration(400,
      JSON.stringify({ error: { status: "INVALID_ARGUMENT" } })))
      .toBe(false);
    expect(invalidFcmRegistration(400,
      JSON.stringify({ error: { status: "INVALID_ARGUMENT", details: [{
        "@type": requestType, fieldViolations: [{
          field: "message.data[0].value",
        }],
      }] } }))).toBe(false);
  });

  it("ignores malformed and unrelated responses", () => {
    expect(invalidFcmRegistration(400, "INVALID_ARGUMENT")).toBe(false);
    expect(invalidFcmRegistration(401,
      JSON.stringify({ error: { status: "UNREGISTERED" } }))).toBe(false);
    expect(invalidFcmRegistration(403,
      JSON.stringify({ error: { status: "SENDER_ID_MISMATCH" } }))).toBe(false);
    expect(invalidFcmRegistration(500,
      JSON.stringify({ error: { status: "INTERNAL" } }))).toBe(false);
  });
});

describe("FCM Android payload compatibility", () => {
  const device = { pk: "USER#test", sk: "DEVICE#test", itemType: "DEVICE_TOKEN",
    niarimUserId: "test", token: "synthetic-token", platform: "android",
    updatedAt: "2026-11-16T04:20:00Z", ttl: 2_000_000_000 } as Parameters<typeof fcmNotificationForDevice>[0];
  const notice = { title: "NIARIM", body: "Fallback", androidBodyLocKey: "push_new_bookmark",
    data: { type: "newBookmark", targetRoute: "/community/work/Ab_12345678" } };

  it("uses a resource only for an APK that registered localization support", () => {
    const modern = fcmNotificationForDevice({ ...device, localizedNotifications: true }, notice)!;
    expect(modern).toHaveProperty("notification");
    expect("notification" in modern && modern.notification).toEqual({ title: "NIARIM" });
    expect(modern.android.notification).toEqual({ body_loc_key: "push_new_bookmark", visibility: "PRIVATE" });
    const older = fcmNotificationForDevice(device, notice)!;
    expect("notification" in older && older.notification).toEqual({ title: "NIARIM", body: "Fallback" });
    expect(older.android.notification).not.toHaveProperty("body_loc_key");
  });

  it("sends only data to APKs that can apply local history and switches", () => {
    const data = { ...notice.data, niarimNoticeVersion: "1", firstKey: "a".repeat(64) };
    const input = { ...notice, data, deviceHandled: true };
    const capable = fcmNotificationForDevice({ ...device, deviceHandledNotices: true }, input);
    expect(capable).toEqual({ token: device.token, data,
      android: { priority: "HIGH", ttl: "86400s" } });
    expect(fcmNotificationForDevice(device, input)).toBeUndefined();
    const legacy = fcmNotificationForDevice(device, { ...input, allowLegacy: true });
    expect(legacy).toMatchObject({ data: notice.data });
    expect(legacy?.data).not.toHaveProperty("firstKey");
    expect(legacy?.data).not.toHaveProperty("niarimNoticeVersion");
  });
});

describe("push registration cap", () => {
  const row = (index: number) => ({
    pk: "USER#test", sk: `DEVICE#${index}`,
    updatedAt: new Date(1_700_000_000_000 + index * 1000).toISOString(),
  });

  it("drops the oldest registrations beyond the cap, never the new one", () => {
    const many = Array.from(
      { length: MAX_PUSH_REGISTRATIONS_PER_USER + 5 }, (_, i) => row(i));
    const excess = excessDeviceTokens(many, "DEVICE#new");
    expect(excess.map((r) => r.sk)).toEqual(
      ["DEVICE#0", "DEVICE#1", "DEVICE#2", "DEVICE#3", "DEVICE#4", "DEVICE#5"]);
    // Re-registering an existing device at the cap drops nothing.
    const atCap = many.slice(0, MAX_PUSH_REGISTRATIONS_PER_USER);
    expect(excessDeviceTokens(atCap, atCap[0].sk)).toEqual([]);
    expect(excessDeviceTokens(atCap, "DEVICE#new").map((r) => r.sk))
      .toEqual(["DEVICE#0"]);
  });
});

describe("push fan-out cap", () => {
  it("keeps only the newest registrations", () => {
    const device = (index: number) => ({
      pk: "USER#test", sk: `DEVICE#${index}`, itemType: "DEVICE_TOKEN",
      niarimUserId: "test", token: `token-${index}`, platform: "android",
      updatedAt: new Date(1_700_000_000_000 + index * 1000).toISOString(),
      ttl: 2_000_000_000,
    }) as Parameters<typeof newestDeviceTokens>[0][number];
    const many = Array.from({ length: MAX_PUSH_DEVICES_PER_USER + 30 },
      (_, index) => device(index));
    const kept = newestDeviceTokens(many);
    expect(kept).toHaveLength(MAX_PUSH_DEVICES_PER_USER);
    expect(kept[0].token).toBe(`token-${many.length - 1}`);
    expect(kept.at(-1)?.token).toBe("token-30");
  });
});
