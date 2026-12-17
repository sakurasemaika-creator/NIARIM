import { beforeEach, describe, expect, it, vi } from "vitest";
import { BatchGetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";

const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/lib/feedChanges", () => ({
  noteFeedChanges: vi.fn(async () => {}),
}));
import { cacheChannelInfo } from "../src/lib/auth";
import {
  authorProfiles,
  clearAuthorProfileCache,
} from "../src/lib/authorProfiles";

beforeEach(() => {
  send.mockReset();
  process.env.TABLE_NAME = "test-table";
  clearAuthorProfileCache();
});

describe("operator NG: username intake and display", () => {
  it("does not store an impersonating channel name at posting time", async () => {
    send.mockResolvedValue({});
    await cacheChannelInfo("Nuser", {
      youtubeChannelId: "channel",
      channelName: "NIARIM公式",
      channelAvatarUrl: "https://example.com/a.png",
    });
    const update = send.mock.calls
      .map(([c]) => c)
      .find((c) => c instanceof UpdateCommand) as UpdateCommand;
    expect(update.input.ExpressionAttributeValues?.[":name"]).toBe("");
  });

  it("stores an ordinary channel name as-is", async () => {
    send.mockResolvedValue({});
    await cacheChannelInfo("Nuser", {
      youtubeChannelId: "channel",
      channelName: "NIARIMファン",
      channelAvatarUrl: "",
    });
    const update = send.mock.calls
      .map(([c]) => c)
      .find((c) => c instanceof UpdateCommand) as UpdateCommand;
    expect(update.input.ExpressionAttributeValues?.[":name"])
      .toBe("NIARIMファン");
  });

  it("hides a stored impersonating name on read (pre-existing rows)", async () => {
    send.mockImplementation(async (command) => {
      if (command instanceof BatchGetCommand) {
        return {
          Responses: {
            "test-table": [
              {
                pk: "USER#Nbad",
                itemType: "USER",
                channelName: "MIRANIMA運営",
                channelAvatarUrl: "",
              },
              {
                pk: "USER#Ngood",
                itemType: "USER",
                channelName: "死亡フラグ研究会",
                channelAvatarUrl: "",
              },
            ],
          },
        };
      }
      return {};
    });
    const profiles = await authorProfiles(["Nbad", "Ngood"]);
    expect(profiles.get("Nbad")?.channelName).toBe("");
    expect(profiles.get("Ngood")?.channelName).toBe("死亡フラグ研究会");
  });
});
