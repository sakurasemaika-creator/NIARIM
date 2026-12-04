import { beforeEach, describe, expect, it, vi } from "vitest";
import { TransactionCanceledException } from "@aws-sdk/client-dynamodb";
import { GetCommand, TransactWriteCommand } from "@aws-sdk/lib-dynamodb";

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
import { authenticate } from "../src/lib/auth";

const user = { niarimUserId: "Nexisting", membershipTier: "premium" };
const lookup = { niarimUserId: user.niarimUserId };
const conflict = () =>
  new TransactionCanceledException({ message: "conflict", $metadata: {} });

beforeEach(() => {
  send.mockReset();
  for (const key of Object.keys(tokenPayload)) delete tokenPayload[key];
  Object.assign(tokenPayload, { sub: "google-sub", iat: 1500 });
  process.env.GOOGLE_CLIENT_ID = "test-client";
  process.env.TABLE_NAME = "test-table";
});

describe("stable account identity", () => {
  it("preserves an existing account and membership using consistent reads", async () => {
    send
      .mockResolvedValueOnce({ Item: lookup })
      .mockResolvedValueOnce({ Item: user });
    expect(await authenticate("Bearer token")).toMatchObject(user);
    expect(send.mock.calls).toHaveLength(2);
    for (const [command] of send.mock.calls) {
      expect(command).toBeInstanceOf(GetCommand);
      expect(command.input.ConsistentRead).toBe(true);
    }
  });

  it("joins the winning account after concurrent registration", async () => {
    send
      .mockResolvedValueOnce({})
      .mockResolvedValueOnce({})
      .mockRejectedValueOnce(conflict())
      .mockResolvedValueOnce({ Item: lookup })
      .mockResolvedValueOnce({ Item: user });
    expect(await authenticate("Bearer token")).toMatchObject(user);
    const writes = send.mock.calls
      .map(([c]) => c)
      .filter((c) => c instanceof TransactWriteCommand);
    expect(writes).toHaveLength(1);
    for (const action of writes[0].input.TransactItems ?? []) {
      if (action.Put) expect(action.Put.ConditionExpression).toBe("attribute_not_exists(pk)");
      else expect(action.ConditionCheck?.ConditionExpression).toContain("rejectIssuedAtOrBefore");
    }
  });

  it("repairs a missing user under the original identity without replacing its lookup", async () => {
    send
      .mockResolvedValueOnce({ Item: lookup })
      .mockResolvedValueOnce({})
      .mockResolvedValueOnce({});
    expect(await authenticate("Bearer token")).toMatchObject({
      niarimUserId: user.niarimUserId,
    });
    const transaction = send.mock.calls[2][0].input.TransactItems;
    expect(
      transaction[0].ConditionCheck.ExpressionAttributeValues[":uid"],
    ).toBe(user.niarimUserId);
    expect(transaction[1].Put.Item.niarimUserId).toBe(user.niarimUserId);
    expect(transaction[1].Put.ConditionExpression).toBe(
      "attribute_not_exists(pk)",
    );
  });

  it("fails safely on repeated transaction cancellation without unconditional writes", async () => {
    send.mockImplementation(async (command) => {
      if (command instanceof GetCommand) return {};
      throw conflict();
    });
    await expect(authenticate("Bearer token")).rejects.toBeInstanceOf(
      TransactionCanceledException,
    );
    const writes = send.mock.calls
      .map(([c]) => c)
      .filter((c) => c instanceof TransactWriteCommand);
    expect(writes).toHaveLength(3);
    expect(
      writes.every((c) =>
        c.input.TransactItems?.every((a) => a.Put?.ConditionExpression || a.ConditionCheck?.ConditionExpression),
      ),
    ).toBe(true);
  });

  it("does not sign in a pending account or recreate it with a prior token", async () => {
    send.mockResolvedValueOnce({ Item: { ...lookup, erasureReceipt: "pending" } });
    await expect(authenticate("Bearer token")).rejects.toMatchObject({
      code: "ACCOUNT_ERASURE_PENDING",
    });
    expect(send).toHaveBeenCalledTimes(1);
    send
      .mockResolvedValueOnce({})
      .mockResolvedValueOnce({ Item: { rejectIssuedAtOrBefore: 1500 } });
    await expect(authenticate("Bearer token")).rejects.toMatchObject({ statusCode: 410, code: "ACCOUNT_ERASED" });
    send.mockResolvedValueOnce({ Item: { ...lookup, rejectIssuedAtOrBefore: 1500 } });
    await expect(authenticate("Bearer token")).rejects.toMatchObject({ statusCode: 410, code: "ACCOUNT_ERASED" });
  });
});

describe("contact email for moderation notices", () => {
  it("stores a verified email when creating an account", async () => {
    tokenPayload.email = "author@example.com";
    tokenPayload.email_verified = true;
    send.mockResolvedValueOnce({}).mockResolvedValueOnce({}).mockResolvedValueOnce({});
    await authenticate("Bearer token");
    const writes = send.mock.calls
      .map(([c]) => c)
      .filter((c) => c instanceof TransactWriteCommand);
    expect(writes).toHaveLength(1);
    const userPut = writes[0].input.TransactItems?.find((a) => a.Put?.Item?.itemType === "USER");
    expect(userPut?.Put?.Item?.contactEmail).toBe("author@example.com");
  });

  it("does not store an unverified email", async () => {
    tokenPayload.email = "author@example.com";
    tokenPayload.email_verified = false;
    send.mockResolvedValueOnce({}).mockResolvedValueOnce({}).mockResolvedValueOnce({});
    await authenticate("Bearer token");
    const writes = send.mock.calls
      .map(([c]) => c)
      .filter((c) => c instanceof TransactWriteCommand);
    const userPut = writes[0].input.TransactItems?.find((a) => a.Put?.Item?.itemType === "USER");
    expect(userPut?.Put?.Item?.contactEmail).toBeUndefined();
  });

  it("updates the stored email when it changes at sign-in", async () => {
    tokenPayload.email = "new@example.com";
    tokenPayload.email_verified = true;
    send
      .mockResolvedValueOnce({ Item: lookup })
      .mockResolvedValueOnce({ Item: { ...user, contactEmail: "old@example.com" } })
      .mockResolvedValueOnce({});
    await authenticate("Bearer token");
    const updates = send.mock.calls.map(([c]) => c).filter((c) => c.constructor.name === "UpdateCommand");
    expect(updates).toHaveLength(1);
    expect(updates[0].input.UpdateExpression).toContain("contactEmail");
    expect(updates[0].input.ExpressionAttributeValues[":email"]).toBe("new@example.com");
  });

  it("writes nothing extra when the stored email is unchanged", async () => {
    tokenPayload.email = "author@example.com";
    tokenPayload.email_verified = true;
    send
      .mockResolvedValueOnce({ Item: lookup })
      .mockResolvedValueOnce({ Item: { ...user, contactEmail: "author@example.com" } });
    await authenticate("Bearer token");
    expect(send).toHaveBeenCalledTimes(2);
  });
});
