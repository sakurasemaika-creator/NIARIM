import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, getItem, post, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();

describe.skipIf(!endpoint)("repost ranking, cumulative and period (DynamoDB Local)", () => {
  let plaza: LocalPlaza;

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
  }, 120_000);

  afterAll(async () => {
    await plaza?.stop();
  });

  it("ranks by cumulative repost count, supports ascending order, and removes zero-score rows", async () => {
    const authors = [
      await signIn(plaza, "repost-rank-author-1"),
      await signIn(plaza, "repost-rank-author-2"),
      await signIn(plaza, "repost-rank-author-3"),
    ];
    const works: string[] = [];
    for (const [index, author] of authors.entries()) {
      const created = await post(author, {
        title: `Repost ranking ${index}`,
        privacyStatus: "public",
      });
      expect(created.register.status, created.register.text).toBe(201);
      works.push(created.workId);
    }

    const fans: Actor[] = [];
    for (let index = 0; index < 3; index++) {
      fans.push(await signIn(plaza, `repost-rank-fan-${index}`));
    }

    // The three works receive 3, 2 and 1 reposts, respectively.
    for (const fan of fans) {
      expect((await fan.post(`/works/${works[2]}/repost`)).json).toEqual({ reposted: true });
    }
    for (const fan of fans.slice(0, 2)) {
      expect((await fan.post(`/works/${works[0]}/repost`)).json).toEqual({ reposted: true });
    }
    expect((await fans[0].post(`/works/${works[1]}/repost`)).json).toEqual({ reposted: true });

    const read = async (ascending = false) => {
      const reply = await plaza.call(
        "GET",
        `/ranking/reposts?limit=25${ascending ? "&ascending=true" : ""}`,
      );
      expect(reply.status, reply.text).toBe(200);
      expect(reply.json).toMatchObject({ period: "reposts", metric: "reposts" });
      return reply.json.works.filter((work: { workId: string }) => works.includes(work.workId));
    };

    expect((await read()).map((work: { workId: string }) => work.workId))
      .toEqual([works[2], works[0], works[1]]);
    expect((await read(true)).map((work: { workId: string }) => work.workId))
      .toEqual([works[1], works[0], works[2]]);

    for (const [workId, score] of [[works[0], 2], [works[1], 1], [works[2], 3]] as const) {
      await expect(getItem(plaza, { pk: `REPOST_RANKING#${workId}`, sk: "META" }))
        .resolves.toMatchObject({
          itemType: "REPOST_RANKING_SCORE",
          workId,
          score,
          gsi2pk: "REPOST_RANKING",
          gsi2sk: score,
        });
    }

    // Undoing reposts updates the score atomically; zero removes the index row.
    expect((await fans[0].post(`/works/${works[2]}/repost`)).json).toEqual({ reposted: false });
    await expect(getItem(plaza, { pk: `REPOST_RANKING#${works[2]}`, sk: "META" }))
      .resolves.toMatchObject({ score: 2, gsi2sk: 2 });
    expect((await fans[0].post(`/works/${works[1]}/repost`)).json).toEqual({ reposted: false });
    await expect(getItem(plaza, { pk: `REPOST_RANKING#${works[1]}`, sk: "META" }))
      .resolves.toBeUndefined();
    // Period rankings count the recommendations still standing in the
    // current JST window, like period bookmarks: works[2] and works[0]
    // hold 2 each now, works[1] was taken back to zero.
    for (const period of ["daily", "weekly", "monthly", "yearly"]) {
      const reply = await plaza.call(
        "GET", `/ranking/${period}?metric=reposts&limit=25`);
      expect(reply.status, reply.text).toBe(200);
      expect(reply.json).toMatchObject({ period, metric: "periodReposts" });
      const shown = reply.json.works.filter(
        (work: { workId: string }) => works.includes(work.workId));
      expect(shown.map((work: { workId: string }) => work.workId).sort())
        .toEqual([works[0], works[2]].sort());
      for (const work of shown) expect(work.periodRepostCount).toBe(2);
    }
    const badMetric = await plaza.call("GET", "/ranking/daily?metric=views");
    expect(badMetric.status).toBe(400);

    const remaining = (await read()).map((work: { workId: string }) => work.workId);
    expect(remaining).toHaveLength(2);
    expect(remaining).toEqual(expect.arrayContaining([works[0], works[2]]));
  }, 180_000);
});
