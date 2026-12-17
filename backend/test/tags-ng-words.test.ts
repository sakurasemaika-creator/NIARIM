import { beforeEach, describe, expect, it, vi } from "vitest";
import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import { GetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import type { WorkItem } from "../src/lib/types";

const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({ niarimUserId: "Nauthor" })),
}));
import { authenticate } from "../src/lib/auth";
import { updateTags } from "../src/api/routes/tags";
import { toOwnerWork } from "../src/api/routes/userWorks";
import { toPublicWork } from "../src/api/routes/_publicWork";

const work: WorkItem = {
  itemType: "WORK",
  pk: "WORK#abcdefghijk",
  sk: "META",
  workId: "abcdefghijk",
  youtubeVideoId: "abcdefghijk",
  authorId: "Nauthor",
  youtubeChannelId: "channel",
  channelName: "Channel",
  channelAvatarUrl: "",
  channelInfoCachedAt: "2026-09-01T00:00:00Z",
  title: "Work",
  postedAt: "2026-09-01T00:00:00Z",
  createdAt: "2026-09-01T00:00:00Z",
  youtubeUrl: "",
  thumbnailUrl: "",
  likeCount: 0,
  commentCount: 0,
  lastFetchedAt: "2026-09-01T00:00:00Z",
  bookmarkCount: 0,
  repostCount: 0,
  isNiarimPublished: true,
  youtubePrivacyStatus: "public",
  isShort: false,
  tags: ["作画", "荒らしタグ", "keep"],
  lockedTags: ["荒らしタグ"],
  gsi3AllPk: "AUTHOR#Nauthor",
  gsi3AllSk: "2026-09-01T00:00:00Z",
};
const event = (body: object) =>
  ({ headers: {}, body: JSON.stringify(body) }) as APIGatewayProxyEventV2;
const updates = () =>
  send.mock.calls.map(([c]) => c).filter((c) => c instanceof UpdateCommand);
const asViewer = () =>
  vi.mocked(authenticate).mockResolvedValueOnce({
    niarimUserId: "Nviewer",
  } as Awaited<ReturnType<typeof authenticate>>);

/** Reads return [item]; writes echo it back with the SET values applied. */
function serve(item: WorkItem) {
  send.mockImplementation(async (command) => {
    if (command instanceof GetCommand) return { Item: { ...item } };
    if (command instanceof UpdateCommand) {
      const values = command.input.ExpressionAttributeValues ?? {};
      return {
        Attributes: {
          ...item,
          tags: values[":tags"],
          lockedTags: values[":lockedTags"],
          tagNgWords: values[":tagNgWords"],
        },
      };
    }
    return { Item: { ...item } };
  });
}

beforeEach(() => {
  send.mockReset();
  vi.mocked(authenticate).mockResolvedValue({
    niarimUserId: "Nauthor",
  } as Awaited<ReturnType<typeof authenticate>>);
  process.env.TABLE_NAME = "test-table";
  serve(work);
});

describe("tag NG words", () => {
  it("registers a word and removes matching tags, locked ones included", async () => {
    const reply = await updateTags(
      event({ action: "addNgWord", word: " #荒らし " }),
      work.workId,
    );
    expect(updates()).toHaveLength(1);
    expect(updates()[0].input.ExpressionAttributeValues).toMatchObject({
      ":tags": ["作画", "keep"],
      ":lockedTags": [],
      ":tagNgWords": ["荒らし"],
      ":expectedTagNgWords": [],
    });
    // A work from before this feature has no attribute; the condition
    // must still pass for it.
    expect(updates()[0].input.ConditionExpression).toContain(
      "attribute_not_exists(tagNgWords)",
    );
    const body = JSON.parse(reply.body ?? "{}");
    expect(body.work.tagNgWords).toEqual(["荒らし"]);
    expect(body.work.tags).toEqual(["作画", "keep"]);
  });

  it("refuses NG registration and removal by anyone but the author", async () => {
    asViewer();
    await expect(
      updateTags(event({ action: "addNgWord", word: "x" }), work.workId),
    ).rejects.toMatchObject({ statusCode: 403 });
    asViewer();
    await expect(
      updateTags(event({ action: "removeNgWord", word: "x" }), work.workId),
    ).rejects.toMatchObject({ statusCode: 403 });
    expect(updates()).toHaveLength(0);
  });

  it("blocks adding a tag that contains an NG word, whoever adds it", async () => {
    serve({ ...work, tags: [], lockedTags: [], tagNgWords: ["Foo"] });
    asViewer();
    await expect(
      updateTags(event({ action: "add", tag: "xfooY" }), work.workId),
    ).rejects.toMatchObject({ statusCode: 403, code: "TAG_NG_WORD_BLOCKED" });
    // The author is not exempt either.
    await expect(
      updateTags(event({ action: "add", tag: "#FOO" }), work.workId),
    ).rejects.toMatchObject({ statusCode: 403, code: "TAG_NG_WORD_BLOCKED" });
    expect(updates()).toHaveLength(0);
  });

  it("blocks renaming into an NG tag but allows renaming away and clean adds", async () => {
    serve({ ...work, tags: ["old"], lockedTags: [], tagNgWords: ["ng"] });
    asViewer();
    await expect(
      updateTags(
        event({ action: "rename", tag: "old", newTag: "aNGb" }),
        work.workId,
      ),
    ).rejects.toMatchObject({ statusCode: 403, code: "TAG_NG_WORD_BLOCKED" });
    asViewer();
    await updateTags(event({ action: "add", tag: "clean" }), work.workId);
    expect(updates()).toHaveLength(1);
    expect(updates()[0].input.ExpressionAttributeValues).toMatchObject({
      ":tags": ["old", "clean"],
      ":expectedTagNgWords": ["ng"],
    });
  });

  it("keeps the NG list out of other viewers' replies and public works", async () => {
    serve({ ...work, tags: [], lockedTags: [], tagNgWords: ["secret"] });
    asViewer();
    const reply = await updateTags(
      event({ action: "add", tag: "clean" }),
      work.workId,
    );
    expect(JSON.parse(reply.body ?? "{}").work).not.toHaveProperty(
      "tagNgWords",
    );
    expect(toPublicWork({ ...work, tagNgWords: ["secret"] })).not.toHaveProperty(
      "tagNgWords",
    );
    expect(toOwnerWork({ ...work, tagNgWords: ["secret"] }).tagNgWords).toEqual(
      ["secret"],
    );
    expect(toOwnerWork(work).tagNgWords).toEqual([]);
  });

  it("deduplicates by normalized key and removes by normalized key", async () => {
    serve({ ...work, tags: [], lockedTags: [], tagNgWords: ["Foo"] });
    await updateTags(event({ action: "addNgWord", word: "#foo" }), work.workId);
    expect(updates()[0].input.ExpressionAttributeValues).toMatchObject({
      ":tagNgWords": ["Foo"],
    });
    await updateTags(
      event({ action: "removeNgWord", word: " FOO " }),
      work.workId,
    );
    expect(updates()[1].input.ExpressionAttributeValues).toMatchObject({
      ":tagNgWords": [],
    });
  });

  it("caps NG words at 30 and each word at the tag length", async () => {
    serve({
      ...work,
      tags: [],
      lockedTags: [],
      tagNgWords: Array.from({ length: 30 }, (_, i) => `w${i}`),
    });
    await expect(
      updateTags(event({ action: "addNgWord", word: "one-more" }), work.workId),
    ).rejects.toMatchObject({
      statusCode: 400,
      code: "TAG_NG_WORD_LIMIT_EXCEEDED",
    });
    await expect(
      updateTags(
        event({ action: "addNgWord", word: "あ".repeat(31) }),
        work.workId,
      ),
    ).rejects.toMatchObject({ statusCode: 400, code: "TAG_TOO_LONG" });
    await expect(
      updateTags(event({ action: "addNgWord", word: " # " }), work.workId),
    ).rejects.toMatchObject({ statusCode: 400 });
    expect(updates()).toHaveLength(0);
  });

  it("re-reads after a concurrent NG registration and then refuses the tag", async () => {
    // First read predates the author's NG registration; the conditional
    // write fails because tagNgWords moved, and the retry sees the word.
    let reads = 0;
    send.mockImplementation(async (command) => {
      if (command instanceof GetCommand) {
        reads++;
        return {
          Item: {
            ...work,
            tags: [],
            lockedTags: [],
            tagNgWords: reads === 1 ? [] : ["bad"],
          },
        };
      }
      if (command instanceof UpdateCommand) {
        throw new ConditionalCheckFailedException({
          message: "changed",
          $metadata: {},
        });
      }
      return { Item: { ...work } };
    });
    asViewer();
    await expect(
      updateTags(event({ action: "add", tag: "bad-tag" }), work.workId),
    ).rejects.toMatchObject({ statusCode: 403, code: "TAG_NG_WORD_BLOCKED" });
    expect(updates()).toHaveLength(1);
  });
});
