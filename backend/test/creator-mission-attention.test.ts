import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { BatchGetCommand, GetCommand, QueryCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
const { send, getUser } = vi.hoisted(() => ({
  send: vi.fn(), getUser: vi.fn(async () => ({ followerCount: 0 })),
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({niarimUserId:"Nowner"})),
  getUser,
}));
import { getMyCreatorMissionAttention } from "../src/api/routes/creatorMissionAttention";
import { FakeWorkTable } from "./helpers/workTable";
import { PER_WORK_MISSIONS } from "../src/lib/missionCatalog";

const req = {
  headers: { authorization:"Bearer id-token" },
  queryStringParameters: { niarimUserId:"Nattacker" },
} as unknown as APIGatewayProxyEventV2;
const work = (id:string, n:number) => ({
  itemType:"WORK",workId:id,authorId:"Nowner",bookmarkCount:n,
  isNiarimPublished:true,youtubePrivacyStatus:"public",
  gsi2pk:"BOOKMARK_RANKING",
});
const ids=["abcdefghijk","lmnopqrstuv","wxyzabcdefg"];
beforeEach(()=>{
  process.env.TABLE_NAME="test";
  send.mockReset();send.mockResolvedValue({});
  getUser.mockReset();getUser.mockResolvedValue({followerCount:0});
});
describe("creator mission drawer attention is read-only and owner-bound",()=>{
  it("signals an unclaimed follower milestone without a work scan",async()=>{
    getUser.mockResolvedValue({followerCount:10});
    const data=JSON.parse((await getMyCreatorMissionAttention(req)).body??"{}");
    expect(data).toMatchObject({
      hasAchievedUnclaimed:true,source:"followers",complete:true,
    });
    expect(send.mock.calls.map(([c])=>c).every(c=>c instanceof GetCommand))
      .toBe(true);
  });
  it("flags a just-published work even with zero bookmarks",async()=>{
    const table=new FakeWorkTable();
    send.mockImplementation(async(c:unknown)=>{
      if(c instanceof QueryCommand)return {Items:table.add([work(ids[0],0)])};
      return table.answer(c)??{};
    });
    const data=JSON.parse((await getMyCreatorMissionAttention(req)).body??"{}");
    expect(data).toMatchObject({
      hasAchievedUnclaimed:true,source:"work",provisional:true,
    });
    const query=send.mock.calls.map(([c])=>c)
      .find(c=>c instanceof QueryCommand) as QueryCommand;
    expect(query.input.ExpressionAttributeValues?.[":author"]).toBe("AUTHOR#Nowner");
    expect(send.mock.calls.every(([c])=>
      c instanceof QueryCommand||c instanceof GetCommand||c instanceof BatchGetCommand))
      .toBe(true);
  });
  it("finds a 3-work posting milestone after individual posts were claimed",async()=>{
    const posted=PER_WORK_MISSIONS.find(m=>m.id==="work_posted")!;
    const table=new FakeWorkTable();
    send.mockImplementation(async(c:unknown)=>{
      if(c instanceof QueryCommand)return {Items:table.add(ids.map(id=>work(id,0)))};
      const works=table.answer(c);
      if(works)return works;
      if(c instanceof BatchGetCommand && c.input.RequestItems?.test?.Keys
          ?.some(x=>typeof x.sk==="string" && x.sk.startsWith("MISSION_WORK#"))){
        return {Responses:{test:ids.map(id=>({
          pk:"USER#Nowner",sk:"MISSION_WORK#"+id,
          itemType:"CREATOR_WORK_MISSIONS_V1",claimedMask:2**posted.bit,
        }))}};
      }
      if(c instanceof BatchGetCommand)return {Responses:{test:[]}};
      return {};
    });
    const data=JSON.parse((await getMyCreatorMissionAttention(req)).body??"{}");
    expect(data).toMatchObject({
      hasAchievedUnclaimed:true,source:"works",complete:true,
    });
  });
  it("does not show a marker when the only posted-work bit is claimed",async()=>{
    const posted=PER_WORK_MISSIONS.find(m=>m.id==="work_posted")!;
    const table=new FakeWorkTable();
    send.mockImplementation(async(c:unknown)=>{
      if(c instanceof QueryCommand)return {Items:table.add([work(ids[0],0)])};
      const works=table.answer(c);
      if(works)return works;
      if(c instanceof BatchGetCommand && c.input.RequestItems?.test?.Keys
          ?.some(x=>typeof x.sk==="string" && x.sk.startsWith("MISSION_WORK#"))){
        return {Responses:{test:[{
          pk:"USER#Nowner",sk:"MISSION_WORK#"+ids[0],
          itemType:"CREATOR_WORK_MISSIONS_V1",claimedMask:2**posted.bit,
        }]}};
      }
      if(c instanceof BatchGetCommand)return {Responses:{test:[]}};
      return {};
    });
    const data=JSON.parse((await getMyCreatorMissionAttention(req)).body??"{}");
    expect(data).toMatchObject({
      hasAchievedUnclaimed:false,source:"none",complete:true,
    });
  });
  it("ignores works hidden by moderation, for one work and for the work counts",async()=>{
    const answer=(hidden:boolean)=>{
      const table=new FakeWorkTable();
      return async(c:unknown)=>{
        if(c instanceof QueryCommand)return {Items:table.add(ids.map(id=>({
          ...work(id,100),repostCount:100,moderationHidden:hidden,
        })))};
        const works=table.answer(c);
        if(works)return works;
        if(c instanceof BatchGetCommand)return {Responses:{test:[]}};
        return {};
      };
    };
    send.mockImplementation(answer(true));
    const hidden=JSON.parse((await getMyCreatorMissionAttention(req)).body??"{}");
    expect(hidden).toMatchObject({hasAchievedUnclaimed:false,source:"none",complete:true});
    // Neither the per-work records nor anything else of these works is read.
    expect(send.mock.calls.filter(([c])=>c instanceof BatchGetCommand &&
      c.input.RequestItems?.test?.Keys?.some(x=>String(x.sk).startsWith("MISSION_WORK#"))))
      .toHaveLength(0);
    send.mockReset();
    send.mockImplementation(answer(false));
    const shown=JSON.parse((await getMyCreatorMissionAttention(req)).body??"{}");
    expect(shown).toMatchObject({hasAchievedUnclaimed:true,source:"work"});
  });
  describe("settled ranking placements",()=>{
    const posted=PER_WORK_MISSIONS.find(m=>m.id==="work_posted")!;
    // bookmark_rank_50 (bit 13) and bookmark_rank_10 (bit 14) recorded;
    // only bookmark_rank_50 claimed.
    const answer=(workChanges:Record<string,unknown>={},claimedMask=2**posted.bit+2**13)=>{
      const table=new FakeWorkTable();
      return async(c:unknown)=>{
        if(c instanceof QueryCommand)return {Items:table.add([{...work(ids[0],0),...workChanges}])};
        const works=table.answer(c);
        if(works)return works;
        if(c instanceof BatchGetCommand && c.input.RequestItems?.test?.Keys
            ?.some(x=>typeof x.sk==="string" && x.sk.startsWith("MISSION_WORK#"))){
          return {Responses:{test:[{
            pk:"USER#Nowner",sk:"MISSION_WORK#"+ids[0],
            itemType:"CREATOR_WORK_MISSIONS_V1",claimedMask,
            rankAchievedMask:2**13+2**14,
          }]}};
        }
        if(c instanceof BatchGetCommand)return {Responses:{test:[]}};
        return {};
      };
    };
    const on=()=>{
      process.env.CREATOR_MISSION_CLAIMS_ENABLED="true";
      process.env.CREATOR_MISSION_CLAIMS_REVIEW_APPROVED="true";
      process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED="true";
    };
    const off=()=>{
      delete process.env.CREATOR_MISSION_CLAIMS_ENABLED;
      delete process.env.CREATOR_MISSION_CLAIMS_REVIEW_APPROVED;
      delete process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED;
    };
    beforeEach(on);
    afterEach(off);

    it("signals a recorded tier that is not claimed yet",async()=>{
      send.mockImplementation(answer());
      const data=JSON.parse((await getMyCreatorMissionAttention(req)).body??"{}");
      expect(data).toMatchObject({hasAchievedUnclaimed:true,source:"ranking",complete:true});
      // No reads beyond the ones the drawer already makes.
      expect(send.mock.calls.every(([c])=>
        c instanceof QueryCommand||c instanceof GetCommand||c instanceof BatchGetCommand))
        .toBe(true);
    });
    it("stays quiet when every recorded tier is claimed",async()=>{
      send.mockImplementation(answer({},2**posted.bit+2**13+2**14));
      const data=JSON.parse((await getMyCreatorMissionAttention(req)).body??"{}");
      expect(data).toMatchObject({hasAchievedUnclaimed:false,source:"none"});
    });
    it("stays quiet while the work cannot be paid or ranking rewards are off",async()=>{
      for(const changes of [
        {moderationHidden:true},{youtubePrivacyStatus:"unlisted"},
      ]){
        send.mockImplementation(answer(changes));
        const data=JSON.parse((await getMyCreatorMissionAttention(req)).body??"{}");
        expect(data,JSON.stringify(changes)).toMatchObject({hasAchievedUnclaimed:false});
      }
      delete process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED;
      send.mockImplementation(answer());
      const data=JSON.parse((await getMyCreatorMissionAttention(req)).body??"{}");
      expect(data).toMatchObject({hasAchievedUnclaimed:false,source:"none"});
    });
  });
});
