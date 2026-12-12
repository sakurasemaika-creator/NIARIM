import {beforeEach,describe,expect,it,vi} from "vitest";
import {BatchGetCommand,QueryCommand} from "@aws-sdk/lib-dynamodb";
import type {APIGatewayProxyEventV2} from "aws-lambda";
const {send}=vi.hoisted(()=>({send:vi.fn()}));
vi.mock("../src/lib/dynamo",async(original)=>({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb:{send},
}));
import {getRanking,getRankingVisibility} from "../src/api/routes/ranking";
import {forgetListedWorks} from "../src/lib/listWorkCache";
import {isRecentHidesQuery,recentHidesReply} from "./helpers/recentHides";
const a="aaaaaaaaaaa",b="bbbbbbbbbbb",c="ccccccccccc",d="ddddddddddd";
const work=(id:string,privacy:"public"|"unlisted"|"private"|"deleted",published=true)=>({
  pk:"WORK#"+id,sk:"META",itemType:"WORK",workId:id,
  authorId:"author",channelName:"author",
  title:"title:"+id,thumbnailUrl:"private-thumbnail:"+id,
  youtubeUrl:"https://www.youtube.com/watch?v="+id,
  youtubePrivacyStatus:privacy,isNiarimPublished:published,
  bookmarkCount:12,repostCount:7,postedAt:"2026-11-09T12:00:00Z",tags:[],lockedTags:[],
});
const ev=(period?:string,ids?:string,ascending=false)=>({
  queryStringParameters: ids===undefined?{limit:"25",...(ascending?{ascending:"true"}:{})}:{ids},
  headers:{},
}) as unknown as APIGatewayProxyEventV2;
const body=(reply:any)=>JSON.parse(reply.body??"{}");
let works: ReturnType<typeof work>[];
/** What an eventually consistent read still returns, and the recent-hide marks. */
let staleCopies: ReturnType<typeof work>[];
let justHidden: string[];
beforeEach(()=>{
 // Each test reads its own table, not what the last one left in memory.
 forgetListedWorks([a,b,c,d]);
 works=[work(a,"public"),work(b,"private"),work(c,"unlisted"),work(d,"deleted")];
 staleCopies=[];
 justHidden=[];
 process.env.TABLE_NAME="test";
 send.mockReset();
 send.mockImplementation(async(command:any)=>{
   const marks=recentHidesReply(command,justHidden);
   if(marks)return marks;
   if(command instanceof QueryCommand){
     const pk=command.input.ExpressionAttributeValues?.[":pk"];
     if(pk==="BOOKMARK_RANKING"){
       return {Items:works.map(x=>({...x,gsi2pk:"BOOKMARK_RANKING",gsi2sk:12}))};
     }
     if(pk==="REPOST_RANKING"){
       return {Items:works.map((x,i)=>({
         itemType:"REPOST_RANKING_SCORE",workId:x.workId,score:80-i,
       }))};
     }
     return {Items:works.map((x,i)=>({
       itemType:"BOOKMARK_PERIOD_SCORE",workId:x.workId,score:40-i,
     }))};
   }
   if(command instanceof BatchGetCommand){
     const keys=command.input.RequestItems?.test?.Keys??[];
     const strong=command.input.RequestItems?.test?.ConsistentRead===true;
     const seen=works.map(x=>(!strong&&staleCopies.find(s=>s.pk===x.pk))||x);
     return {Responses:{test:seen.filter(x=>
       keys.some((k:any)=>k.pk===x.pk))}};
   }
   throw Error("unexpected command "+command.constructor.name);
 });
});
describe("ranking visibility & compact rank contract",()=>{
 it("all-time fresh retrieval excludes private and deleted, includes public and unlisted",async()=>{
   const reply=body(await getRanking(ev(),"bookmarks"));
   expect(reply.works.map((w:any)=>w.workId)).toEqual([a,c]);
   expect(JSON.stringify(reply)).not.toContain("private-thumbnail:"+b);
   expect(JSON.stringify(reply)).not.toContain("private-thumbnail:"+d);
   // The works are read again from the table (eventually consistently,
   // then the recent-hide marks strongly).
   const calls=send.mock.calls.map(([cmd])=>cmd);
   expect(calls.some(cmd=>cmd instanceof BatchGetCommand &&
     cmd.input.RequestItems?.test?.Keys?.some((k:any)=>k.pk==="WORK#"+a))).toBe(true);
   expect(calls.filter(isRecentHidesQuery).every(cmd=>cmd.input.ConsistentRead===true)).toBe(true);
   expect(calls.some(isRecentHidesQuery)).toBe(true);
 });
 it("a work hidden a moment ago is not ranked from a stale eventually consistent read",async()=>{
   works[0]=work(a,"private");
   staleCopies=[work(a,"public")];
   justHidden=[a];
   for(const period of ["bookmarks","daily"]){
     const reply=body(await getRanking(ev(),period));
     // The unlisted work c still ranks; only the just-hidden a is gone.
     expect(reply.works.map((w:any)=>w.workId),period).toEqual([c]);
     expect(JSON.stringify(reply)).not.toContain("private-thumbnail:"+a);
   }
   // Only the marked work is read again strongly.
   const strong=send.mock.calls.map(([cmd])=>cmd).filter(cmd=>cmd instanceof BatchGetCommand &&
     cmd.input.RequestItems?.test?.ConsistentRead===true);
   expect(strong.map(cmd=>cmd.input.RequestItems.test.Keys.map((k:any)=>k.pk))).toEqual([["WORK#"+a],["WORK#"+a]]);
 });
 it("the visibility check of shown ranking slots stays strongly consistent",async()=>{
   await getRankingVisibility(ev(undefined,[a,b].join(",")));
   const reads=send.mock.calls.map(([cmd])=>cmd).filter(cmd=>cmd instanceof BatchGetCommand);
   expect(reads.map(cmd=>cmd.input.RequestItems?.test?.ConsistentRead)).toEqual([true]);
   expect(send.mock.calls.some(([cmd])=>isRecentHidesQuery(cmd))).toBe(false);
 });
 it("repost ranking reads the independent repost score partition and keeps visibility rules",async()=>{
   const reply=body(await getRanking(ev(),"reposts"));
   expect(reply).toMatchObject({period:"reposts",metric:"reposts"});
   expect(reply.works.map((w:any)=>w.workId)).toEqual([a,c]);
   expect(reply.works[0].repostCount).toBe(7);
   const query=send.mock.calls.find(([cmd])=>cmd instanceof QueryCommand)?.[0];
   expect(query?.input.ExpressionAttributeValues).toMatchObject({":pk":"REPOST_RANKING",":zero":0});
 });
 it("period retrieval filters private/deleted BEFORE calculating visible rank, unlisted ranks",async()=>{
   const reply=body(await getRanking(ev(),"daily"));
   expect(reply.works.map((w:any)=>w.workId)).toEqual([a,c]);
   expect(reply.works.map((w:any)=>w.periodBookmarkCount)).toEqual([40,38]);
 });
 it("hidden works are omitted on the next read, without exposing metadata",async()=>{
   const prior=body(await getRanking(ev(),"daily")).works.map((w:any)=>w.workId);
   expect(prior).toEqual([a,c]);
   works[0]=work(a,"private");
   // Unpublishing marks the work as just hidden (lib/recentHides.ts).
   justHidden=[a];
   const now=body(await getRankingVisibility(ev(undefined,prior.join(","))));
   expect(now.visibility).toEqual({[a]:false,[c]:true});
   expect(JSON.stringify(now)).not.toContain("title:");
   const refreshed=body(await getRanking(ev(),"daily"));
   expect(refreshed.works.map((w:any)=>w.workId)).toEqual([c]);
   expect(JSON.stringify(refreshed)).not.toContain("private-thumbnail:"+a);
 });
 it("an unlisted work ranks, and stays ranked when re-published as public",async()=>{
   const before=body(await getRanking(ev(),"daily")).works.map((w:any)=>w.workId);
   expect(before).toEqual([a,c]);
   works[2]=work(c,"public");
   // The write through this Lambda's client forgets the remembered copy
   // (lib/listWorkCache.ts); another Lambda shows it within 30 seconds.
   forgetListedWorks([c]);
   const after=body(await getRanking(ev(),"daily"));
   expect(after.works.map((w:any)=>w.workId)).toEqual([a,c]);
   expect(after.works.map((w:any)=>w.periodBookmarkCount)).toEqual([40,38]);
 });
 it("ascending daily order reverses eligible Top 50 instead of querying bottom 50",async()=>{
   const result=body(await getRanking(ev(undefined,undefined,true),"daily"));
   expect(result.works.map((w:any)=>w.workId)).toEqual([c,a]);
   const query=send.mock.calls.find(([cmd])=>cmd instanceof QueryCommand)?.[0];
   expect(query?.input.ScanIndexForward).toBe(false);
 });
 it("nonexistent identifiers are indistinguishable from hidden works",async()=>{
   const result=body(await getRankingVisibility(ev(undefined,[a,"zzzzzzzzzzz"].join(","))));
   expect(result.visibility).toEqual({[a]:true,zzzzzzzzzzz:false});
 });
 it("rejects arbitrary query lengths and invalid identifiers",async()=>{
   await expect(getRankingVisibility(ev(undefined,"../../etc/passwd"))).rejects.toThrow();
   await expect(getRankingVisibility(ev(undefined,Array(51).fill(a).join(",")))).rejects.toThrow();
 });
});
