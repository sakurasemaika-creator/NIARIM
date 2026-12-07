import { describe, expect, it } from "vitest";
import { Keys, GLOBAL_COUNTER_USER_ID } from "../src/lib/dynamo";

describe("Keys（キー生成ヘルパー）", () => {
  it("workは`WORK#{id}`/`META`を返す", () => {
    expect(Keys.work("abc123")).toEqual({ pk: "WORK#abc123", sk: "META" });
  });

  it("followerRecordはtargetを基点にフォロワーIDをSKへ載せる", () => {
    expect(Keys.followerRecord("target1", "follower1")).toEqual({
      pk: "USER#target1",
      sk: "FOLLOWER#follower1",
    });
  });

  it("followingRecordはfollowerを基点にtargetIDをSKへ載せる（二重書き込みのミラー）", () => {
    expect(Keys.followingRecord("follower1", "target1")).toEqual({
      pk: "USER#follower1",
      sk: "FOLLOWING#target1",
    });
  });

  it("dailyCounterはユーザーIDと太平洋時間の日付でキーを分ける", () => {
    expect(Keys.dailyCounter("N1", "20260101")).toEqual({
      pk: "COUNTER#N1#PT20260101",
      sk: "META",
    });
    expect(Keys.dailyCounter(GLOBAL_COUNTER_USER_ID, "20260101")).toEqual({
      pk: "COUNTER#GLOBAL#PT20260101",
      sk: "META",
    });
  });

  it("dailyCounterは以前のUTCの日のキー（`COUNTER#{id}#{yyyymmdd}`）と重ならない", () => {
    // 切り替えた日に、UTCの日のカウンターを太平洋時間の日として読まない。
    expect(Keys.dailyCounter("N1", "20261130").pk).not.toBe(
      "COUNTER#N1#20261130",
    );
  });
});
