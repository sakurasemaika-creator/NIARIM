import { beforeEach, describe, expect, it, vi } from "vitest";
import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import { GetCommand, PutCommand, QueryCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()), ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({ niarimUserId: "NactualOwner" })),
}));
import { scanMyQualifiedWorks } from "../src/api/routes/creatorQualifiedWorksScan";
import { FakeWorkTable } from "./helpers/workTable";

const request = (body?: object) => ({
  headers: { authorization: "Bearer verified" },
  body: body === undefined ? undefined : JSON.stringify(body),
  queryStringParameters: { niarimUserId: "Nattacker" },
}) as unknown as APIGatewayProxyEventV2;
const work = (bookmarkCount: number, authorId = "NactualOwner") => ({
  itemType: "WORK", authorId, isNiarimPublished: true,
  youtubePrivacyStatus: "public", gsi2pk: "BOOKMARK_RANKING",
  bookmarkCount,
});
beforeEach(() => {
  process.env.TABLE_NAME = "test-table";
  delete process.env.CREATOR_QUALIFIED_WORK_SCAN_ENABLED;
  send.mockReset();
  send.mockResolvedValue({});
});
describe("bounded per-author candidate scans", () => {
  it("does not read DB until explicitly enabled", async () => {
    await expect(scanMyQualifiedWorks(request()))
      .rejects.toMatchObject({code: "MISSION_SCAN_DISABLED"});
    expect(send).not.toHaveBeenCalled();
  });
  it("does not count works hidden by moderation", async () => {
    process.env.CREATOR_QUALIFIED_WORK_SCAN_ENABLED = "true";
    const table = new FakeWorkTable();
    send.mockImplementation(async (command: unknown) => {
      if (command instanceof GetCommand) return {};
      if (command instanceof QueryCommand) return {
        Items: table.add([work(10), { ...work(100), moderationHidden: true }, work(20)]),
      };
      return table.answer(command) ?? {};
    });
    const body = JSON.parse((await scanMyQualifiedWorks(request())).body ?? "{}");
    expect(body).toMatchObject({
      processedWorks: 3, worksWith10Bookmarks: 2, worksWith20Bookmarks: 1,
    });
  });
  it("does not accept client progress or client owner identities", async () => {
    process.env.CREATOR_QUALIFIED_WORK_SCAN_ENABLED = "true";
    const table = new FakeWorkTable();
    send.mockImplementation(async (command: unknown) => {
      if (command instanceof GetCommand) return {};
      if (command instanceof QueryCommand) return {
        Items: table.add([work(10), work(20), work(500, "Nattacker"), work(9)]),
      };
      return table.answer(command) ?? {};
    });
    const response = await scanMyQualifiedWorks(request({
      processedWorks: 99999, worksWith20Bookmarks: 9999,
    }));
    const body = JSON.parse(response.body ?? "{}");
    expect(body).toMatchObject({
      processedWorks: 4, worksWith10Bookmarks: 2,
      worksWith20Bookmarks: 1, scanComplete: true,
      authoritativeForRewards: false, provisional: true,
      pagesScanned: 1,
    });
    const query = send.mock.calls.map(([x])=>x)
      .find(x=>x instanceof QueryCommand) as QueryCommand;
    expect(query.input.ExpressionAttributeValues?.[":author"])
      .toBe("AUTHOR#NactualOwner");
    const writes = send.mock.calls.map(([x]) => x)
      .filter(x => x instanceof PutCommand) as PutCommand[];
    expect(writes).toHaveLength(2); // initial lease + committed result
    expect(writes[0].input.Item?.scanLeaseToken).toMatch(/^[0-9a-f-]{36}$/);
    expect(writes[1].input.Item?.pk).toBe("USER#NactualOwner");
    expect(writes[1].input.Item?.revision).toBe(1);
    expect(writes[1].input.ConditionExpression).toContain("scanLeaseToken = :token");
    expect(writes[1].input.Item?.scanLeaseUntilEpochMs).toBe(0);
  });
  it("resumes the server cursor and version under an atomic compare", async () => {
    process.env.CREATOR_QUALIFIED_WORK_SCAN_ENABLED = "true";
    const started = Date.now() - 60000;
    const cursor = {pk: "WORK#aaaaaaaaaaa", sk:"META", gsi3pk:"AUTHOR#NactualOwner",gsi3sk:"2026-10-01"};
    const old = {
      pk: "USER#NactualOwner", sk:"MISSION_QUALIFIED_WORK_SCAN_V1",
      itemType:"MISSION_QUALIFIED_WORK_SCAN_V1", revision: 7,
      startedAtEpochMs: started, updatedAtEpochMs: started,
      processedWorks: 500, worksWith10Bookmarks: 80,
      worksWith20Bookmarks: 17, cursor, scanComplete: false,
    };
    const table = new FakeWorkTable();
    send.mockImplementation(async (cmd: unknown) => {
      if (cmd instanceof GetCommand) return {Item: old};
      if (cmd instanceof QueryCommand) return {Items: table.add([work(20), work(15)])};
      return table.answer(cmd) ?? {};
    });
    const body = JSON.parse((await scanMyQualifiedWorks(request())).body ?? "{}");
    expect(body).toMatchObject({processedWorks:502,worksWith10Bookmarks:82,
      worksWith20Bookmarks:18,scanComplete:true});
    const query = send.mock.calls.map(([x])=>x)
      .find(x=>x instanceof QueryCommand) as QueryCommand;
    expect(query.input.ExclusiveStartKey).toEqual(cursor);
    const put = send.mock.calls.map(([x])=>x)
      .find(x=>x instanceof PutCommand) as PutCommand;
    expect(put.input.ConditionExpression).toContain("revision = :revision");
    expect(put.input.ConditionExpression).toContain("scanLeaseToken = :token");
    expect(put.input.ExpressionAttributeValues?.[":revision"]).toBe(7);
    expect(send.mock.calls.some(([x]) => x instanceof UpdateCommand)).toBe(true);
    expect(put.input.Item?.cursor).toBeUndefined();
  });
  it("never scans more than 8 pages within one 10-second Lambda request", async () => {
    process.env.CREATOR_QUALIFIED_WORK_SCAN_ENABLED = "true";
    let page = 0;
    const table = new FakeWorkTable();
    send.mockImplementation(async (cmd: unknown) => {
      if (cmd instanceof GetCommand) return {};
      if (cmd instanceof QueryCommand) {
        page++;
        return {Items:table.add(Array.from({length:25},()=>work(20))),
          LastEvaluatedKey:{pk:`WORK#${page}`,sk:"META"}};
      }
      return table.answer(cmd) ?? {};
    });
    const body = JSON.parse((await scanMyQualifiedWorks(request())).body ?? "{}");
    expect(body).toMatchObject({processedWorks:200,worksWith20Bookmarks:200,
      scanComplete:false,pagesScanned:8,morePages:true});
    expect(page).toBe(8);
    expect(send.mock.calls.filter(([c])=>c instanceof PutCommand)).toHaveLength(2);
  });
  it("rejects concurrent scans before any GSI read", async () => {
    process.env.CREATOR_QUALIFIED_WORK_SCAN_ENABLED = "true";
    const stamp = Date.now();
    send.mockResolvedValueOnce({Item: {
      pk: "USER#NactualOwner", sk:"MISSION_QUALIFIED_WORK_SCAN_V1",
      itemType:"MISSION_QUALIFIED_WORK_SCAN_V1", revision:3,
      startedAtEpochMs:stamp-10000, updatedAtEpochMs:stamp-10000,
      processedWorks:200, worksWith10Bookmarks:3, worksWith20Bookmarks:1,
      scanComplete:false, scanLeaseToken:"123e4567-e89b-12d3-a456-426614174000",
      scanLeaseUntilEpochMs:stamp+20000,
    }});
    await expect(scanMyQualifiedWorks(request()))
      .rejects.toMatchObject({code:"MISSION_SCAN_BUSY"});
    expect(send.mock.calls.filter(([x]) => x instanceof QueryCommand))
      .toHaveLength(0);
    expect(send).toHaveBeenCalledTimes(1);
  });
  it("rate-limits repeated page reads without discarding server counts", async () => {
    process.env.CREATOR_QUALIFIED_WORK_SCAN_ENABLED = "true";
    const stamp = Date.now();
    send.mockResolvedValueOnce({Item: {
      pk: "USER#NactualOwner", sk:"MISSION_QUALIFIED_WORK_SCAN_V1",
      itemType:"MISSION_QUALIFIED_WORK_SCAN_V1", revision:3,
      startedAtEpochMs:stamp-10000, updatedAtEpochMs:stamp-10000,
      processedWorks:200, worksWith10Bookmarks:3, worksWith20Bookmarks:1,
      scanComplete:false, nextAllowedAtEpochMs:stamp+3000,
    }});
    const data = JSON.parse((await scanMyQualifiedWorks(request())).body ?? "{}");
    expect(data).toMatchObject({
      processedWorks:200, unchanged:true,
      authoritativeForRewards:false,
    });
    expect(send).toHaveBeenCalledTimes(1);
  });
  it("rejects a write race before starting expensive GSI reads", async () => {
    process.env.CREATOR_QUALIFIED_WORK_SCAN_ENABLED = "true";
    const stamp = Date.now()-100000;
    send.mockImplementation(async (command: unknown) => {
      if (command instanceof GetCommand) return {Item: {
        pk:"USER#NactualOwner",sk:"MISSION_QUALIFIED_WORK_SCAN_V1",
        itemType:"MISSION_QUALIFIED_WORK_SCAN_V1", revision:2,
        startedAtEpochMs:stamp,updatedAtEpochMs:stamp,
        processedWorks:200,worksWith10Bookmarks:20,
        worksWith20Bookmarks:4,scanComplete:false,
      }};
      if (command instanceof UpdateCommand) {
        throw new ConditionalCheckFailedException({
          $metadata:{},message:"concurrent lease",
        });
      }
      return {};
    });
    await expect(scanMyQualifiedWorks(request()))
      .rejects.toMatchObject({code:"MISSION_SCAN_BUSY"});
    expect(send.mock.calls.filter(([x]) => x instanceof QueryCommand))
      .toHaveLength(0);
  });
  it("requires an explicit restart for completed current scans", async () => {
    process.env.CREATOR_QUALIFIED_WORK_SCAN_ENABLED = "true";
    const stamp = Date.now();
    send.mockResolvedValueOnce({Item:{
      pk:"USER#NactualOwner",sk:"MISSION_QUALIFIED_WORK_SCAN_V1",
      itemType:"MISSION_QUALIFIED_WORK_SCAN_V1",revision:11,
      startedAtEpochMs:stamp,updatedAtEpochMs:stamp,
      processedWorks:11000,worksWith10Bookmarks:10070,
      worksWith20Bookmarks:10001,scanComplete:true,
    }});
    const out=JSON.parse((await scanMyQualifiedWorks(request())).body??"{}");
    expect(out).toMatchObject({processedWorks:11000,
      worksWith20Bookmarks:10001,scanComplete:true,unchanged:true,
      authoritativeForRewards:false});
    expect(send).toHaveBeenCalledTimes(1);
  });
});
