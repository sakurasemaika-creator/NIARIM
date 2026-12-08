import { beforeEach, describe, expect, it, vi } from "vitest";
import { BatchGetCommand } from "@aws-sdk/lib-dynamodb";

const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));

import { batchGetItems, itemKey } from "../src/lib/batchGetItems";

describe("batchGetItems", () => {
  beforeEach(() => {
    send.mockReset();
    process.env.TABLE_NAME = "batch-test";
  });

  it("reads unique keys strongly in one BatchGet and retries unprocessed keys strongly", async () => {
    const keys = [
      { pk: "USER#a", sk: "DEVICE#1" },
      { pk: "USER#a", sk: "DEVICE#2" },
      { pk: "USER#a", sk: "DEVICE#1" },
    ];
    send
      .mockResolvedValueOnce({
        Responses: { "batch-test": [{ ...keys[1], owner: "a" }] },
        UnprocessedKeys: { "batch-test": { Keys: [keys[0]] } },
      })
      .mockResolvedValueOnce({
        Responses: { "batch-test": [{ ...keys[0], owner: "a" }] },
      });

    const result = await batchGetItems(keys, { consistentRead: true });

    expect(result.get(itemKey(keys[0]))).toMatchObject({ owner: "a" });
    expect(result.get(itemKey(keys[1]))).toMatchObject({ owner: "a" });
    expect(send).toHaveBeenCalledTimes(2);
    const first = send.mock.calls[0][0] as BatchGetCommand;
    const retry = send.mock.calls[1][0] as BatchGetCommand;
    expect(first.input.RequestItems?.["batch-test"]).toEqual({
      Keys: [keys[0], keys[1]],
      ConsistentRead: true,
    });
    expect(retry.input.RequestItems?.["batch-test"]).toEqual({
      Keys: [keys[0]],
      ConsistentRead: true,
    });
  });

  it("fails rather than treating exhausted unprocessed keys as absent", async () => {
    const key = { pk: "USER#a", sk: "DEVICE#1" };
    send.mockResolvedValue({
      UnprocessedKeys: { "batch-test": { Keys: [key] } },
    });

    await expect(batchGetItems([key], { consistentRead: true }))
      .rejects.toThrow("left 1 unprocessed keys after retries");
    expect(send).toHaveBeenCalledTimes(4);
    for (const [command] of send.mock.calls) {
      expect((command as BatchGetCommand).input.RequestItems?.["batch-test"]?.ConsistentRead)
        .toBe(true);
    }
  });

  it("keeps the default read eventually consistent", async () => {
    send.mockResolvedValueOnce({ Responses: { "batch-test": [] } });
    await batchGetItems([{ pk: "USER#a", sk: "META" }]);
    const command = send.mock.calls[0][0] as BatchGetCommand;
    expect(command.input.RequestItems?.["batch-test"]).toEqual({
      Keys: [{ pk: "USER#a", sk: "META" }],
    });
  });
});
