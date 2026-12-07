// A dry run of backend/scripts/plaza-production-run.mjs against the local
// plaza, so the script that will post on PRODUCTION has already done its
// whole job once: sign in with a refresh token, reserve, upload, register,
// check, edit, hide, delete the YouTube video, verify (the work itself stays
// private: NIARIM does not delete posted works, owner decision 2026-12-04). Also the
// failure path: a refused registration must still delete the uploaded video
// and give the reservation back. Run with NIARIM_PLAZA_E2E_DYNAMODB.
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, LOCAL_GOOGLE_CLIENT_ID, localDynamoEndpoint } from "./e2e/localPlaza";
import { getItem, queryPartition } from "./e2e/plazaActors";
// @ts-expect-error -- plain JavaScript module without type declarations
import { runProductionCheck } from "../scripts/plaza-production-run.mjs";

const endpoint = localDynamoEndpoint();

describe.skipIf(!endpoint)("production run script, dry run on the local plaza", () => {
  let plaza: LocalPlaza;
  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint!, streamPollMs: 200 }).start();
  }, 120_000);
  afterAll(async () => { await plaza?.stop(); });

  const account = (name: string) => {
    const refreshToken = `1//local-refresh-${name}`;
    const accessToken = `ya29.local-run-${name}`;
    const email = `${name}@example.test`;
    plaza.oauth.accounts.set(refreshToken, {
      sub: `google-run-${name}`, email, accessToken,
      scope: "openid https://www.googleapis.com/auth/userinfo.email " +
        "https://www.googleapis.com/auth/youtube.upload https://www.googleapis.com/auth/youtube.force-ssl",
    });
    plaza.youtube.linkChannel(accessToken, `UCrun${name}`.padEnd(24, "x").slice(0, 24), `${name} channel`);
    return { refreshToken, email, accessToken };
  };
  const options = (a: { refreshToken: string; email: string }) => ({
    api: plaza.apiUrl, clientId: LOCAL_GOOGLE_CLIENT_ID, refreshToken: a.refreshToken,
    expectedEmail: a.email, clientSecret: undefined,
  });

  it("posts, checks every place, edits, hides, deletes the YouTube video and proves the work is out of every public place", async () => {
    const a = account("tester");
    // The proxy's network secret supplies the client secret as HTTP Basic.
    const original = plaza.oauth.handle.bind(plaza.oauth);
    plaza.oauth.handle = (req) => original({ ...req, headers: { ...req.headers,
      authorization: `Basic ${Buffer.from(`${LOCAL_GOOGLE_CLIENT_ID}:local-client-secret`).toString("base64")}` } });
    try {
      const result = await runProductionCheck(options(a));
      const failedSteps = result.steps.filter((s: any) => !s.ok);
      expect(failedSteps, JSON.stringify(result.steps, null, 1)).toEqual([]);
      expect(result.failed).toBe(false);
      expect(plaza.oauth.requests.every((r) => r.basic)).toBe(true);
      const workId = result.workId as string;
      expect(plaza.youtube.videos.get(workId)?.deleted).toBe(true);
      // Not deleted from NIARIM: the test account's private work.
      expect(await getItem(plaza, { pk: `WORK#${workId}`, sk: "META" }))
        .toMatchObject({ itemType: "WORK", isNiarimPublished: false });
      expect(result.steps.map((s: any) => s.step)).toEqual(expect.arrayContaining([
        "register (hidden in the Work Plaza)",
        "public: latest, title and tag search, author page, not ranked while unlisted, description",
        "mission: work_posted recorded by the stream",
        "keep the work private in the Work Plaza",
        "delete YouTube video",
        "verify: the YouTube video is gone and the work is out of every public place",
      ]));
      // Nothing in the steps leaks a token.
      expect(JSON.stringify(result.steps)).not.toMatch(/ya29\.local|1\/\/local|eyJ/);
    } finally {
      plaza.oauth.handle = original;
    }
  }, 240_000);

  it("a refused registration still deletes the uploaded video and gives the reservation back", async () => {
    const a = account("refused");
    // The upload looks older than the reservation: POST /works answers VIDEO_NOT_RECENT.
    plaza.youtube.nextUploadPublishedAt = new Date(Date.now() - 3_600_000).toISOString();
    const result = await runProductionCheck({ ...options(a), clientSecret: "local-client-secret" });
    expect(result.failed).toBe(true);
    expect(result.steps.find((s: any) => s.step === "run").detail).toContain("VIDEO_NOT_RECENT");
    expect(plaza.youtube.videos.get(result.workId)?.deleted).toBe(true);
    const sub = "google-run-refused";
    const lookup = await getItem(plaza, { pk: `GOOGLESUB#${sub}`, sk: "META" });
    const reservations = (await queryPartition(plaza, `USER#${lookup.niarimUserId}`))
      .filter((item) => item.sk.startsWith("POST_RESERVATION#"));
    expect(reservations.map((r) => r.status)).toEqual(["cancelled"]);
  }, 240_000);

  it("a refresh token of another account changes nothing", async () => {
    const a = account("someone");
    const before = plaza.youtube.count("videos.insert");
    const result = await runProductionCheck({ ...options(a), expectedEmail: "tester@example.test",
      clientSecret: "local-client-secret" });
    expect(result.failed).toBe(true);
    expect(result.workId).toBeUndefined();
    expect(plaza.youtube.count("videos.insert")).toBe(before);
  }, 60_000);
});
