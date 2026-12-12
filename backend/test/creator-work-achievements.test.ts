import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { BatchGetCommand, QueryCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
const { send } = vi.hoisted(() => ({send:vi.fn()}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: {send},
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({niarimUserId:"Nowner",membershipTier:"free"})),
}));
import { getMyWorkMissionAchievements } from "../src/api/routes/creatorWorkAchievements";
import { FakeWorkTable } from "./helpers/workTable";
const request = (cursor?: string) => ({
  headers: {authorization:"Bearer verified"},
  queryStringParameters:{...(cursor ? {cursor}:{}),niarimUserId:"Nattacker"},
}) as unknown as APIGatewayProxyEventV2;
const work = (workId: string, title: string, bookmarkCount: number) => ({
  itemType:"WORK",workId,title,bookmarkCount,authorId:"Nowner",
  isNiarimPublished:true,youtubePrivacyStatus:"public",
  gsi2pk:"BOOKMARK_RANKING",
});
beforeEach(()=>{
  process.env.TABLE_NAME="test-table";
  delete process.env.CREATOR_MISSION_CLAIMS_ENABLED;
  delete process.env.CREATOR_MISSION_CLAIMS_REVIEW_APPROVED;
  send.mockReset();
  send.mockResolvedValue({});
});
describe("manual, per-work mission achievement list",()=>{
  it("lists only achieved bookmark milestones without granting any coins",async()=>{
    const table=new FakeWorkTable();
    send.mockImplementation(async(command:unknown)=>{
      if(command instanceof QueryCommand)return {Items:table.add([
        work("abcdefghijk","My animation",123),
        work("lmnopqrstuv","Not yet",4),
        {...work("wxyzabcdefg","Another artist",150),authorId:"Nattacker"},
      ])};
      const works=table.answer(command);
      if(works)return works;
      if(command instanceof BatchGetCommand)return {Responses:{"test-table":[{
        pk:"USER#Nowner",sk:"MISSION_WORK#abcdefghijk",
        itemType:"CREATOR_WORK_MISSIONS_V1",claimedMask:2**5,
        firstQualifiedAt:{"7":Math.floor(Date.now()/1000)},
        pendingCoins:{"7":65},
      }]}};
      return {};
    });
    const result=await getMyWorkMissionAchievements(request());
    const body=JSON.parse(result.body??"{}");
    expect(body.rewardEnabled).toBe(false);
    expect(body.items).toHaveLength(12);
    expect(body.items.map((x:{required:number})=>x.required)).toEqual(
      [0,10,20,30,40,50,60,70,80,90,100,0]);
    expect(body.items[1]).toMatchObject({workTitle:"My animation",
      claimed:true,workId:"abcdefghijk",missionId:"work_bookmarks_10"});
    expect(body.items[10]).toMatchObject({
      claimed:false,required:100,readyForClaim:true,coins:65});
    expect(body.items[11]).toMatchObject({
      claimed:false,required:0,workTitle:"Not yet",readyForClaim:true});
    expect(send.mock.calls.some(([c])=>c instanceof BatchGetCommand)).toBe(true);
    expect(send.mock.calls.every(([c])=>c instanceof QueryCommand ||
      c instanceof BatchGetCommand)).toBe(true);
    const q=send.mock.calls[0][0] as QueryCommand;
    expect(q.input.ExpressionAttributeValues?.[":author"]).toBe("AUTHOR#Nowner");
    expect(q.input.Limit).toBe(25);
  });
  it("lists no bookmark or repost milestone of a work hidden by moderation",async()=>{
    const table=new FakeWorkTable();
    send.mockImplementation(async(command:unknown)=>{
      if(command instanceof QueryCommand)return {Items:table.add([
        {...work("abcdefghijk","Hidden",123),repostCount:40,moderationHidden:true},
        {...work("lmnopqrstuv","Shown",12),repostCount:40,moderationHidden:false},
      ])};
      const works=table.answer(command);
      if(works)return works;
      if(command instanceof BatchGetCommand)return {Responses:{"test-table":[]}};
      return {};
    });
    const body=JSON.parse((await getMyWorkMissionAchievements(request())).body??"{}");
    expect(new Set(body.items.map((x:{workId:string})=>x.workId))).toEqual(new Set(["lmnopqrstuv"]));
    expect(body.items.some((x:{kind:string})=>x.kind==="workReposts")).toBe(true);
    // The hidden work's repost record is not even read.
    const get=send.mock.calls.find(([c])=>c instanceof BatchGetCommand &&
      c.input.RequestItems?.["test-table"]?.Keys?.some(k=>String(k.sk).startsWith("MISSION_WORK#")))![0] as BatchGetCommand;
    expect(get.input.RequestItems!["test-table"].Keys!.map(k=>k.sk)).toEqual([
      "MISSION_WORK#abcdefghijk","MISSION_WORK#lmnopqrstuv","MISSION_WORK#REPOST#lmnopqrstuv",
    ]);
  });
  it("restricts cursors to the logged-in author",async()=>{
    const forged=Buffer.from(JSON.stringify({
      pk:"WORK#abcdefghijk",sk:"META",gsi3pk:"AUTHOR#Nattacker",
      gsi3sk:"2026-11-01T00:00:00Z",
    })).toString("base64url");
    await expect(getMyWorkMissionAchievements(request(forged)))
      .rejects.toMatchObject({code:"WORK_MISSION_CURSOR_INVALID"});
    expect(send).not.toHaveBeenCalled();
  });
  it("returns server cursor for the next 25 works, without client reward writes",async()=>{
    const key={pk:"WORK#abcdefghijk",sk:"META",
      gsi3pk:"AUTHOR#Nowner",gsi3sk:"2026-11-01T00:00:00Z"};
    send.mockResolvedValueOnce({Items:[],LastEvaluatedKey:key});
    const result=await getMyWorkMissionAchievements(request());
    const body=JSON.parse(result.body??"{}");
    expect(JSON.parse(Buffer.from(body.nextCursor,"base64url").toString("utf8")))
      .toEqual(key);
    expect(body.items).toEqual([]);
    expect(send).toHaveBeenCalledTimes(1);
  });
  describe("settled ranking placements",()=>{
    afterEach(()=>{
      delete process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED;
    });
    const placement={period:"weekly",windowId:"2026W19",place:7,periodBookmarks:18};
    const answer=(workChanges:Record<string,unknown>={})=>{
      const table=new FakeWorkTable();
      return async(command:unknown)=>{
        if(command instanceof QueryCommand)return {Items:table.add([
          {...work("abcdefghijk","Ranked",30),...workChanges},
        ])};
        const works=table.answer(command);
        if(works)return works;
        if(command instanceof BatchGetCommand)return {Responses:{"test-table":[{
          pk:"USER#Nowner",sk:"MISSION_WORK#abcdefghijk",
          itemType:"CREATOR_WORK_MISSIONS_V1",
          // bookmark_rank_50 (bit 13) claimed, bookmark_rank_10 (bit 14) not;
          // a bit of another mission in the mask is not a ranking tier.
          claimedMask:2**13,rankAchievedMask:2**13+2**14+2**1,
          rankAchievements:{"13":placement,"14":placement},
          rankBest:placement,claimedAt:{"13":"2026-05-20T00:00:00.000Z"},
        }]}};
        return {};
      };
    };
    const ranking=(body:{items:Array<Record<string,unknown>>})=>
      body.items.filter(x=>x.kind==="niarimBookmarkRanking");

    it("lists the recorded tiers with their placements from the same read",async()=>{
      process.env.CREATOR_MISSION_CLAIMS_ENABLED="true";
      process.env.CREATOR_MISSION_CLAIMS_REVIEW_APPROVED="true";
      process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED="true";
      send.mockImplementation(answer());
      const body=JSON.parse((await getMyWorkMissionAchievements(request())).body??"{}");
      expect(body.includedKinds).toContain("niarimBookmarkRanking");
      expect(ranking(body)).toEqual([
        expect.objectContaining({
          missionId:"bookmark_rank_50",workId:"abcdefghijk",workTitle:"Ranked",
          required:50,coins:35,claimed:true,readyForClaim:false,
          claimedAt:"2026-05-20T00:00:00.000Z",
          rankingAchievement:placement,rankingBest:placement,
          rankingWorkVisible:true,rewardEnabled:true,
        }),
        expect.objectContaining({
          missionId:"bookmark_rank_10",required:10,coins:80,claimed:false,
          readyForClaim:true,rankingAchievement:placement,rewardEnabled:true,
        }),
      ]);
      // The ranking rows follow the work's bookmark rows.
      expect(body.items.at(-1).missionId).toBe("bookmark_rank_10");
      // The author index, the works read again from the table and the
      // mission records: nothing more for the ranking rows.
      expect(send).toHaveBeenCalledTimes(3);
    });
    it("cannot be claimed while the work is not shown in the rankings",async()=>{
      process.env.CREATOR_MISSION_CLAIMS_ENABLED="true";
      process.env.CREATOR_MISSION_CLAIMS_REVIEW_APPROVED="true";
      process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED="true";
      // Hidden by moderation: rows stay listed, not claimable.
      send.mockImplementation(answer({moderationHidden:true}));
      const hidden=JSON.parse((await getMyWorkMissionAchievements(request())).body??"{}");
      expect(ranking(hidden).map(x=>[x.readyForClaim,x.rankingWorkVisible]))
        .toEqual([[false,false],[false,false]]);
      // Private on YouTube: the work is not listed at all, so no claim.
      send.mockImplementation(answer({youtubePrivacyStatus:"private"}));
      const priv=JSON.parse((await getMyWorkMissionAchievements(request())).body??"{}");
      expect(ranking(priv)).toEqual([]);
    });
    it("marks only the ranking rows as off without the ranking approval",async()=>{
      process.env.CREATOR_MISSION_CLAIMS_ENABLED="true";
      process.env.CREATOR_MISSION_CLAIMS_REVIEW_APPROVED="true";
      send.mockImplementation(answer());
      const body=JSON.parse((await getMyWorkMissionAchievements(request())).body??"{}");
      expect(body.rewardEnabled).toBe(true);
      expect(ranking(body).map(x=>x.rewardEnabled)).toEqual([false,false]);
      expect(body.items.filter((x:{kind:string})=>x.kind!=="niarimBookmarkRanking")
        .every((x:{rewardEnabled?:boolean})=>x.rewardEnabled===undefined)).toBe(true);
    });
  });
});
