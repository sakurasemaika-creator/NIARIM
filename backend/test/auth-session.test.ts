import { createHash } from "node:crypto";
import { beforeEach, describe, expect, it, vi } from "vitest";
import {
  BatchWriteCommand,
  DeleteCommand,
  GetCommand,
  PutCommand,
  QueryCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";

const { send, tokenPayload } = vi.hoisted(() => ({
  send: vi.fn(),
  tokenPayload: { sub: "google-sub", iat: 1500 } as Record<string, unknown>,
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("google-auth-library", () => ({
  OAuth2Client: class {
    async verifyIdToken() {
      return { getPayload: () => tokenPayload };
    }
  },
}));
import {
  authenticate,
  createAuthSession,
  excessAuthSessions,
  MAX_AUTH_SESSIONS_PER_USER,
  revokeAllAuthSessions,
  revokeAuthSession,
} from "../src/lib/auth";

const NIARIM_USER_ID = `N${"0123456789abcdef".repeat(2)}`;
const SECRET = "A".repeat(43);
const SESSION_TOKEN = `ns1.${NIARIM_USER_ID}.${SECRET}`;
const SECRET_HASH = createHash("sha256").update(SECRET).digest("hex");
const DAY_MS = 24 * 60 * 60 * 1000;

const userItem = {
  itemType: "USER",
  pk: `USER#${NIARIM_USER_ID}`,
  sk: "META",
  niarimUserId: NIARIM_USER_ID,
  googleSub: "google-sub",
  membershipTier: "free",
  coinPremiumExpiresAtEpochMs: Date.now() + DAY_MS,
  createdAt: "2026-12-01T00:00:00.000Z",
};

function sessionItem(expiresAtEpochMs: number, createdAt = "2026-12-01T00:00:00.000Z") {
  return {
    itemType: "AUTH_SESSION",
    pk: `USER#${NIARIM_USER_ID}`,
    sk: `AUTH_SESSION#${SECRET_HASH}`,
    niarimUserId: NIARIM_USER_ID,
    googleSub: "google-sub",
    createdAt,
    lastUsedAt: createdAt,
    expiresAtEpochMs,
    ttl: Math.floor(expiresAtEpochMs / 1000),
  };
}

/** Answers GetCommand from a key->item map; other commands succeed. */
function serveItems(items: Record<string, unknown>) {
  send.mockImplementation(async (command: { input: { Key?: { pk: string; sk: string } } }) => {
    if (command instanceof GetCommand) {
      const key = command.input.Key!;
      const item = items[`${key.pk}|${key.sk}`];
      return item ? { Item: item } : {};
    }
    return {};
  });
}

beforeEach(() => {
  send.mockReset();
  process.env.GOOGLE_CLIENT_ID = "test-client";
  process.env.TABLE_NAME = "test-table";
});

describe("login sessions", () => {
  it("issues a session for a verified Google ID token, storing only the hash", async () => {
    serveItems({
      "GOOGLESUB#google-sub|META": { niarimUserId: NIARIM_USER_ID },
      [`USER#${NIARIM_USER_ID}|META`]: userItem,
    });
    const created = await createAuthSession("Bearer google-id-token");
    expect(created.niarimUserId).toBe(NIARIM_USER_ID);
    expect(created.sessionToken).toMatch(
      new RegExp(`^ns1\\.${NIARIM_USER_ID}\\.[A-Za-z0-9_-]{43}$`),
    );
    // A 90-day sliding lifetime (the absolute cap is a year from issue).
    expect(created.expiresAtEpochMs).toBeGreaterThan(Date.now() + 89 * DAY_MS);
    expect(created.expiresAtEpochMs).toBeLessThan(Date.now() + 91 * DAY_MS);

    const put = send.mock.calls
      .map(([c]) => c)
      .find((c) => c instanceof PutCommand);
    expect(put).toBeDefined();
    const secret = created.sessionToken.split(".")[2];
    const hash = createHash("sha256").update(secret).digest("hex");
    expect(put!.input.Item!.pk).toBe(`USER#${NIARIM_USER_ID}`);
    expect(put!.input.Item!.sk).toBe(`AUTH_SESSION#${hash}`);
    expect(put!.input.Item!.itemType).toBe("AUTH_SESSION");
    expect(put!.input.ConditionExpression).toBe("attribute_not_exists(pk)");
    // The raw secret is never stored.
    expect(JSON.stringify(put!.input.Item)).not.toContain(secret);
  });

  it("records the app family from the token audience on the session", async () => {
    process.env.GOOGLE_DESKTOP_CLIENT_ID = "test-desktop-client";
    tokenPayload.aud = "test-desktop-client";
    try {
      serveItems({
        "GOOGLESUB#google-sub|META": { niarimUserId: NIARIM_USER_ID },
        [`USER#${NIARIM_USER_ID}|META`]: userItem,
      });
      await createAuthSession("Bearer google-id-token");
      const put = send.mock.calls
        .map(([c]) => c)
        .find((c) => c instanceof PutCommand);
      // Desktop OAuth audience = Windows版; anything else is スマホ版.
      expect(put!.input.Item!.platform).toBe("windows");
      serveItems({
        [`USER#${NIARIM_USER_ID}|AUTH_SESSION#${SECRET_HASH}`]: {
          ...sessionItem(Date.now() + 300 * DAY_MS),
          platform: "windows",
        },
        [`USER#${NIARIM_USER_ID}|META`]: userItem,
      });
      const user = await authenticate(`Bearer ${SESSION_TOKEN}`);
      expect(user.platform).toBe("windows");
    } finally {
      delete tokenPayload.aud;
      delete process.env.GOOGLE_DESKTOP_CLIENT_ID;
    }
  });

  it("authenticates with a session token without Google", async () => {
    serveItems({
      [`USER#${NIARIM_USER_ID}|AUTH_SESSION#${SECRET_HASH}`]:
        sessionItem(Date.now() + 300 * DAY_MS),
      [`USER#${NIARIM_USER_ID}|META`]: userItem,
    });
    const user = await authenticate(`Bearer ${SESSION_TOKEN}`);
    expect(user.niarimUserId).toBe(NIARIM_USER_ID);
    expect(user.googleSub).toBe("google-sub");
    // Coin premium still applies through the session path.
    expect(user.membershipTier).toBe("premium");
    // Far from expiry: no extension write.
    expect(
      send.mock.calls.some(([c]) => c instanceof UpdateCommand),
    ).toBe(false);
  });

  it("counts a verified Microsoft Store term as premium, like Play", async () => {
    const msUser = {
      ...userItem,
      coinPremiumExpiresAtEpochMs: undefined,
      msStorePremiumExpiresAtEpochMs: Date.now() + 30 * DAY_MS,
      msStorePremiumVerifiedUntilEpochMs: Date.now() + 10 * 60_000,
    };
    serveItems({
      [`USER#${NIARIM_USER_ID}|AUTH_SESSION#${SECRET_HASH}`]:
        sessionItem(Date.now() + 300 * DAY_MS),
      [`USER#${NIARIM_USER_ID}|META`]: msUser,
    });
    expect((await authenticate(`Bearer ${SESSION_TOKEN}`)).membershipTier)
      .toBe("premium");

    // Within the 7-day record lease the term still counts even though
    // the 15-minute verification lease has run out: this is the
    // cross-platform grant (bought on Windows, used on Android).
    serveItems({
      [`USER#${NIARIM_USER_ID}|AUTH_SESSION#${SECRET_HASH}`]:
        sessionItem(Date.now() + 300 * DAY_MS),
      [`USER#${NIARIM_USER_ID}|META`]: {
        ...msUser,
        msStorePremiumVerifiedUntilEpochMs: Date.now() - 1000,
        msStorePremiumCheckedAtMs: Date.now() - DAY_MS,
      },
    });
    expect((await authenticate(`Bearer ${SESSION_TOKEN}`)).membershipTier)
      .toBe("premium");

    // Past the record lease without a fresh verification (a refund the
    // selling platform has not reported back), the paid term alone no
    // longer premiums the account.
    serveItems({
      [`USER#${NIARIM_USER_ID}|AUTH_SESSION#${SECRET_HASH}`]:
        sessionItem(Date.now() + 300 * DAY_MS),
      [`USER#${NIARIM_USER_ID}|META`]: {
        ...msUser,
        msStorePremiumVerifiedUntilEpochMs: Date.now() - 8 * DAY_MS,
        msStorePremiumCheckedAtMs: Date.now() - 8 * DAY_MS,
      },
    });
    expect((await authenticate(`Bearer ${SESSION_TOKEN}`)).membershipTier)
      .toBe("free");

    // A legacy record with no check time falls back to its short
    // verification lease, as Play does.
    serveItems({
      [`USER#${NIARIM_USER_ID}|AUTH_SESSION#${SECRET_HASH}`]:
        sessionItem(Date.now() + 300 * DAY_MS),
      [`USER#${NIARIM_USER_ID}|META`]: {
        ...msUser,
        msStorePremiumVerifiedUntilEpochMs: Date.now() - 1000,
      },
    });
    expect((await authenticate(`Bearer ${SESSION_TOKEN}`)).membershipTier)
      .toBe("free");
  });

  it("extends a session that is near expiry, even if the write fails", async () => {
    const items = {
      [`USER#${NIARIM_USER_ID}|AUTH_SESSION#${SECRET_HASH}`]:
        sessionItem(Date.now() + 30 * DAY_MS),
      [`USER#${NIARIM_USER_ID}|META`]: userItem,
    };
    serveItems(items);
    await authenticate(`Bearer ${SESSION_TOKEN}`);
    const update = send.mock.calls
      .map(([c]) => c)
      .find((c) => c instanceof UpdateCommand);
    expect(update).toBeDefined();
    expect(update!.input.UpdateExpression).toContain("#ttl = :ttl");
    expect(update!.input.ExpressionAttributeNames).toEqual({ "#ttl": "ttl" });
    // Extended by the 90-day lifetime, but never past the absolute cap
    // of a year from issue (2026-12-01 + 365 days).
    const extended = update!.input.ExpressionAttributeValues![":expires"] as number;
    expect(extended).toBeGreaterThan(Date.now() + 89 * DAY_MS);
    expect(extended).toBeLessThanOrEqual(
      Date.parse("2026-12-01T00:00:00.000Z") + 365 * DAY_MS,
    );
    expect(update!.input.ExpressionAttributeValues![":ttl"]).toBe(
      Math.floor(
        (update!.input.ExpressionAttributeValues![":expires"] as number) /
          1000,
      ),
    );

    send.mockReset();
    send.mockImplementation(async (command: { input: { Key?: { pk: string; sk: string } } }) => {
      if (command instanceof UpdateCommand) throw new Error("throttled");
      const key = command.input.Key!;
      const item = items[`${key.pk}|${key.sk}` as keyof typeof items];
      return item ? { Item: item } : {};
    });
    await expect(
      authenticate(`Bearer ${SESSION_TOKEN}`),
    ).resolves.toMatchObject({ niarimUserId: NIARIM_USER_ID });
  });

  it("refuses an expired or unknown session", async () => {
    serveItems({
      [`USER#${NIARIM_USER_ID}|AUTH_SESSION#${SECRET_HASH}`]:
        sessionItem(Date.now() - 1000),
      [`USER#${NIARIM_USER_ID}|META`]: userItem,
    });
    await expect(authenticate(`Bearer ${SESSION_TOKEN}`)).rejects.toMatchObject({
      code: "UNAUTHORIZED",
    });

    serveItems({});
    await expect(authenticate(`Bearer ${SESSION_TOKEN}`)).rejects.toMatchObject({
      code: "UNAUTHORIZED",
    });
  });

  it("refuses a session past its absolute cap, however recently extended", async () => {
    const issued = new Date(Date.now() - 400 * DAY_MS).toISOString();
    serveItems({
      [`USER#${NIARIM_USER_ID}|AUTH_SESSION#${SECRET_HASH}`]:
        sessionItem(Date.now() + 30 * DAY_MS, issued),
      [`USER#${NIARIM_USER_ID}|META`]: userItem,
    });
    await expect(authenticate(`Bearer ${SESSION_TOKEN}`)).rejects.toMatchObject({
      code: "UNAUTHORIZED",
    });
    // And it is not extended further on the way out.
    expect(
      send.mock.calls.some(([c]) => c instanceof UpdateCommand),
    ).toBe(false);
  });

  it("tells the app when the account behind a session was erased", async () => {
    serveItems({
      [`USER#${NIARIM_USER_ID}|AUTH_SESSION#${SECRET_HASH}`]:
        sessionItem(Date.now() + 300 * DAY_MS),
      // No USER item: erased.
    });
    await expect(authenticate(`Bearer ${SESSION_TOKEN}`)).rejects.toMatchObject({
      statusCode: 410,
      code: "ACCOUNT_ERASED",
    });
  });

  it("refuses a malformed session token without touching the table", async () => {
    serveItems({});
    await expect(authenticate("Bearer ns1.not-a-user.short")).rejects.toMatchObject({
      code: "UNAUTHORIZED",
    });
    expect(send).not.toHaveBeenCalled();
  });

  it("revokes a session idempotently", async () => {
    serveItems({});
    await expect(revokeAuthSession(`Bearer ${SESSION_TOKEN}`)).resolves.toEqual({
      revoked: true,
    });
    await expect(revokeAuthSession(`Bearer ${SESSION_TOKEN}`)).resolves.toEqual({
      revoked: true,
    });
    const deletes = send.mock.calls
      .map(([c]) => c)
      .filter((c) => c instanceof DeleteCommand);
    expect(deletes).toHaveLength(2);
    expect(deletes[0].input.Key).toEqual({
      pk: `USER#${NIARIM_USER_ID}`,
      sk: `AUTH_SESSION#${SECRET_HASH}`,
    });
    // A Google ID token cannot revoke a session.
    await expect(revokeAuthSession("Bearer google-id-token")).rejects.toMatchObject({
      code: "UNAUTHORIZED",
    });
  });
});

describe("session cap and revoke-all", () => {
  const row = (index: number, expiresAtEpochMs = Date.now() + DAY_MS) => ({
    pk: `USER#${NIARIM_USER_ID}`,
    sk: `AUTH_SESSION#${index}`,
    createdAt: new Date(1_700_000_000_000 + index * 1000).toISOString(),
    expiresAtEpochMs,
  });

  it("revokes expired sessions first, then the oldest, beyond the cap", () => {
    const now = Date.now();
    const rows = Array.from(
      { length: MAX_AUTH_SESSIONS_PER_USER + 2 }, (_, i) => row(i));
    rows[rows.length - 1] = row(rows.length - 1, now - 1); // expired, newest
    const excess = excessAuthSessions(rows, now);
    expect(excess.map((r) => r.sk)).toEqual([
      `AUTH_SESSION#${rows.length - 1}`,
      "AUTH_SESSION#0",
      "AUTH_SESSION#1",
    ]);
    expect(excessAuthSessions(rows.slice(0, MAX_AUTH_SESSIONS_PER_USER - 1), now))
      .toEqual([]);
  });

  it("issuing beyond the cap revokes the oldest stored sessions", async () => {
    const stored = Array.from(
      { length: MAX_AUTH_SESSIONS_PER_USER }, (_, i) => row(i));
    send.mockImplementation(async (command: { input: { Key?: { pk: string; sk: string } } }) => {
      if (command instanceof GetCommand) {
        const key = command.input.Key!;
        if (key.pk.startsWith("GOOGLESUB#")) return { Item: { niarimUserId: NIARIM_USER_ID } };
        return { Item: userItem };
      }
      if (command instanceof QueryCommand) return { Items: stored };
      return {};
    });
    await createAuthSession("Bearer google-id-token");
    const batch = send.mock.calls.map(([c]) => c)
      .find((c) => c instanceof BatchWriteCommand);
    expect(batch).toBeDefined();
    const deletes = batch!.input.RequestItems!["test-table"]!;
    expect(deletes).toHaveLength(1);
    expect(deletes[0].DeleteRequest!.Key).toEqual({
      pk: `USER#${NIARIM_USER_ID}`, sk: "AUTH_SESSION#0",
    });
    // The new session is still issued.
    expect(send.mock.calls.some(([c]) => c instanceof PutCommand)).toBe(true);
  });

  it("revoke-all deletes every session of the Google-verified account", async () => {
    let stored = Array.from({ length: 3 }, (_, i) => row(i));
    send.mockImplementation(async (command: { input: Record<string, any> }) => {
      if (command instanceof GetCommand) {
        const key = command.input.Key!;
        if (key.pk.startsWith("GOOGLESUB#")) return { Item: { niarimUserId: NIARIM_USER_ID } };
        return { Item: userItem };
      }
      if (command instanceof QueryCommand) return { Items: stored };
      if (command instanceof BatchWriteCommand) {
        const keys = new Set(command.input.RequestItems!["test-table"]!
          .map((w: any) => w.DeleteRequest.Key.sk));
        stored = stored.filter((r) => !keys.has(r.sk));
        return {};
      }
      return {};
    });
    await expect(revokeAllAuthSessions("Bearer google-id-token"))
      .resolves.toEqual({ revoked: 3 });
    expect(stored).toEqual([]);
  });
});
