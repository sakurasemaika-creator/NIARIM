// The author name and icon on LocalPlaza (the real API on DynamoDB Local with
// the table from the CDK stack, local Google/YouTube): every place of the Work
// Plaza shows the author's current name and icon from their account, the one
// the admin screen shows, and a work never keeps a copy of them. Runs only
// with NIARIM_PLAZA_E2E_DYNAMODB set.
import { afterAll, afterEach, beforeAll, describe, expect, it, vi } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, getItem, post, setAttributes, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const ADMIN = "moderator@example.test";
const TEST_TIMEOUT = 180_000;

describe.skipIf(!endpoint)("author names and icons (DynamoDB Local)", () => {
  let plaza: LocalPlaza;
  let admin: { call: (method: string, path: string, body?: unknown) => ReturnType<LocalPlaza["call"]> };

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint!, adminEmails: [ADMIN] }).start();
    const auth = plaza.bearer("google-moderator", { email: ADMIN, emailVerified: true });
    admin = { call: (method, path, body) => plaza.call(method, path, { auth, body }) };
  }, 120_000);

  afterEach(() => {
    vi.useRealTimers();
  });

  afterAll(async () => {
    await plaza?.stop();
  });

  const rename = (a: Actor, title: string, avatarUrl: string) =>
    plaza.youtube.linkChannel(a.youtubeToken, a.channelId, title, avatarUrl);

  const named = (work: any) => ({ channelName: work?.channelName, channelAvatarUrl: work?.channelAvatarUrl });
  const find = (works: any[] | undefined, workId: string) =>
    (works ?? []).find((w: any) => w.workId === workId);
  const ids = (works: any[] | undefined) => (works ?? []).map((w: any) => w.workId);

  /** Every reply of the plaza that lists [workId], as `place -> work`. */
  const everywhere = async (author: Actor, fan: Actor, workId: string) => {
    const latest = await plaza.call("GET", "/works/latest");
    const authorPage = await plaza.call("GET", `/users/${author.id}/works?public=true`);
    const own = await author.get("/me/works");
    const ownOne = await author.get(`/me/works/${workId}`);
    const all = await plaza.call("GET", "/ranking/all");
    const daily = await plaza.call("GET", "/ranking/daily");
    const bookmarks = await fan.get(`/users/${fan.id}/bookmarks`);
    const reposts = await plaza.call("GET", `/users/${fan.id}/reposts`);
    for (const reply of [latest, authorPage, own, ownOne, all, daily, bookmarks, reposts]) {
      expect(reply.status, reply.text).toBe(200);
    }
    return {
      latest: find(latest.json.works, workId),
      authorPage: find(authorPage.json.works, workId),
      ownWorks: find(own.json.works, workId),
      ownWork: ownOne.json.work,
      rankingAll: find(all.json.works, workId),
      rankingDaily: find(daily.json.works, workId),
      bookmarks: find(bookmarks.json.works, workId),
      reposts: find(reposts.json.reposts?.map((r: any) => r.work), workId),
    } as Record<string, any>;
  };

  it("a refreshed channel name and icon show at once in every place, and searching finds the new name only", async () => {
    const author = await signIn(plaza, "renamer");
    const fan = await signIn(plaza, "fan");
    rename(author, "Ochre Studio", "https://yt3.ggpht.com/local/ochre");
    const posted = await post(author, { title: "Paper Lantern Walk", privacyStatus: "public" });
    expect(posted.register.status, posted.register.text).toBe(201);
    const workId = posted.workId;
    expect(named(posted.register.json.work))
      .toEqual({ channelName: "Ochre Studio", channelAvatarUrl: "https://yt3.ggpht.com/local/ochre" });
    expect((await fan.post(`/works/${workId}/bookmark`)).json.bookmarked).toBe(true);
    expect((await fan.post(`/works/${workId}/repost`)).json.reposted).toBe(true);
    expect((await fan.post("/reports", { workId, reason: "checking the name" })).status).toBe(201);
    await plaza.drain();

    // The work's own row never holds the name or icon.
    const row = await getItem(plaza, { pk: `WORK#${workId}`, sk: "META" });
    expect(row).toBeTruthy();
    expect(row).not.toHaveProperty("channelName");
    expect(row).not.toHaveProperty("channelAvatarUrl");
    expect(row).not.toHaveProperty("channelInfoCachedAt");

    const old = { channelName: "Ochre Studio", channelAvatarUrl: "https://yt3.ggpht.com/local/ochre" };
    for (const [place, work] of Object.entries(await everywhere(author, fan, workId))) {
      expect([place, named(work)]).toEqual([place, old]);
    }

    // The author renames the channel on YouTube and refreshes it in the app.
    const fresh = { channelName: "Indigo Atelier", channelAvatarUrl: "https://yt3.ggpht.com/local/indigo" };
    rename(author, fresh.channelName, fresh.channelAvatarUrl);
    const refreshed = await author.post("/me/youtube-channel/refresh",
      { youtubeAccessToken: author.youtubeToken });
    expect(refreshed.status, refreshed.text).toBe(200);
    expect(refreshed.json).toMatchObject(fresh);

    for (const [place, work] of Object.entries(await everywhere(author, fan, workId))) {
      expect([place, named(work)]).toEqual([place, fresh]);
    }
    // Replies of the author's own edits carry the new name too.
    const edited = await author.patch(`/works/${workId}`, { title: "Paper Lantern Night" });
    expect(edited.status, edited.text).toBe(200);
    expect(named(edited.json.work)).toEqual(fresh);
    const tagged = await fan.patch(`/works/${workId}/tags`, { action: "add", tag: "lantern" });
    expect(tagged.status, tagged.text).toBe(200);
    expect(named(tagged.json.work)).toEqual(fresh);
    // Posting the same video again answers with the work as it is now.
    const again = await author.post("/works", {
      youtubeVideoId: workId, youtubeAccessToken: author.youtubeToken,
      description: "", isShort: false, isNiarimPublished: true,
      containsGenerativeAiImageOrVideo: false,
      projectFps: 12, projectFrameCount: 24, projectWorkSeconds: 600,
      projectCanvasWidth: 1920, projectCanvasHeight: 1080,
    });
    expect(again.status, again.text).toBeLessThan(300);
    expect(named(again.json.work)).toEqual(fresh);

    // Searching by the author's name finds the work by the current name.
    for (const q of ["indigo", "indigo atelier", "lantern indigo"]) {
      expect([q, ids((await plaza.call("GET", `/works/latest?q=${encodeURIComponent(q)}`)).json.works)])
        .toEqual([q, [workId]]);
    }
    for (const q of ["ochre", "indigo -atelier", "lantern -indigo"]) {
      expect([q, ids((await plaza.call("GET", `/works/latest?q=${encodeURIComponent(q)}`)).json.works)])
        .toEqual([q, []]);
    }
    // A tag search does not look at names.
    expect(ids((await plaza.call("GET", "/works/latest?q=indigo&tagMode=true")).json.works)).toEqual([]);
    expect(ids((await plaza.call("GET", "/works/latest?q=lantern&tagMode=true")).json.works)).toEqual([workId]);

    // The admin and report-review screens show the same name and icon.
    const reports = await admin.call("GET", "/admin/reports?status=pending&limit=25");
    expect(reports.status, reports.text).toBe(200);
    const report = reports.json.reports.find((r: any) => r.workId === workId);
    expect(report?.work?.channelName).toBe(fresh.channelName);
    expect(report?.author).toMatchObject({ displayName: fresh.channelName, avatarUrl: fresh.channelAvatarUrl });
    const detail = await admin.call("GET", `/admin/reports/${encodeURIComponent(report.reportId)}`);
    expect(detail.status, detail.text).toBe(200);
    expect(JSON.stringify(detail.json)).toContain(fresh.channelName);
    expect(JSON.stringify(detail.json)).not.toContain("Ochre Studio");
    const user = await admin.call("GET", `/admin/users/${author.id}`);
    expect(user.status, user.text).toBe(200);
    expect(JSON.stringify(user.json)).toContain(fresh.channelName);
    expect(JSON.stringify(user.json)).not.toContain("Ochre Studio");

    // Still no copy on the work after all these writes.
    const after = await getItem(plaza, { pk: `WORK#${workId}`, sk: "META" });
    expect(after).not.toHaveProperty("channelName");
    expect(after).not.toHaveProperty("channelAvatarUrl");
  }, TEST_TIMEOUT);

  it("an old copy left on a work row is never shown", async () => {
    const author = await signIn(plaza, "legacy");
    rename(author, "Current Name", "https://yt3.ggpht.com/local/current");
    const { workId } = await post(author, { title: "Old Row", privacyStatus: "public" });
    // A work posted by an earlier server still carries a copy.
    await setAttributes(plaza, { pk: `WORK#${workId}`, sk: "META" },
      { channelName: "Stale Copy", channelAvatarUrl: "https://yt3.ggpht.com/local/stale" });
    const latest = await plaza.call("GET", "/works/latest");
    expect(named(find(latest.json.works, workId)))
      .toEqual({ channelName: "Current Name", channelAvatarUrl: "https://yt3.ggpht.com/local/current" });
    expect(ids((await plaza.call("GET", "/works/latest?q=stale")).json.works)).toEqual([]);
    expect(ids((await plaza.call("GET", "/works/latest?q=current")).json.works)).toContain(workId);
  }, TEST_TIMEOUT);

  it("a name changed by another server shows within a minute", async () => {
    const author = await signIn(plaza, "elsewhere");
    rename(author, "First Name", "https://yt3.ggpht.com/local/first");
    const { workId } = await post(author, { title: "Somewhere", privacyStatus: "public" });
    const nameOf = async () =>
      find((await plaza.call("GET", "/works/latest")).json.works, workId)?.channelName;
    expect(await nameOf()).toBe("First Name");
    // Another Lambda refreshed the channel: only the account row changed.
    await setAttributes(plaza, { pk: `USER#${author.id}`, sk: "META" }, { channelName: "Second Name" });
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(new Date(Date.now() + 61_000));
    expect(await nameOf()).toBe("Second Name");
    expect(ids((await plaza.call("GET", "/works/latest?q=second")).json.works)).toContain(workId);
    expect(ids((await plaza.call("GET", "/works/latest?q=first")).json.works)).not.toContain(workId);
  }, TEST_TIMEOUT);
});
