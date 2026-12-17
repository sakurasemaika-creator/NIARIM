// A Work Plaza community simulated over weeks with a fast-forwarded clock.
// The real API handler and the real scheduled-release worker run against
// DynamoDB Local; an independent model of every work, bookmark, flag, tag and
// report predicts what each public read must return, and every difference is
// recorded as a finding. Runs on LocalPlaza (the real handlers behind the
// local HTTP wrapper, the table from the CDK stack, local Google/YouTube).
// See backend/README.md「作品広場をローカルで動かして確かめる」.
import { vi } from "vitest";
import { type CapacityMeter, dynamoItemSize } from "./capacityMeter";
import type { LocalPlaza } from "./localPlaza";
import { setAttributes } from "./plazaActors";

export interface ApiReply<T = Record<string, any>> {
  status: number;
  body: T;
}
type Moderation = typeof import("../../src/lib/moderation");
type Dynamo = typeof import("../../src/lib/dynamo");
type PlazaIndexes = typeof import("../../src/lib/plazaIndexes");
type Period = "daily" | "weekly" | "monthly" | "yearly";
const PERIODS: Period[] = ["daily", "weekly", "monthly", "yearly"];
const MINUTE = 60_000;
const HOUR = 60 * MINUTE;
const DAY = 24 * HOUR;
const TOP = 50;

// ------------------------------------------------------------ the model ---

export interface SimScale {
  name: string;
  users: number;
  /** First simulated instant (ISO with offset). */
  start: string;
  days: number;
  postsPerDay: number;
  bookmarkActionsPerDay: number;
  repostsPerDay: number;
  followsPerDay: number;
  tagEditsPerDay: number;
  visibilityTogglesPerDay: number;
  flagEditsPerDay: number;
  reportsPerDay: number;
  moderationActionsPerDay: number;
  deletesPerDay: number;
  /** Works opened to play (the app asks for the playback status first). */
  opensPerDay: number;
  /** Full ranking check every N simulated hours (and at every boundary). */
  checkEveryHours: number;
}

export const SCALES: Record<string, SimScale> = {
  // A two-day run to try the harness quickly.
  smoke: {
    name: "smoke", users: 30, start: "2026-12-27T18:00:00+09:00", days: 2,
    postsPerDay: 20, bookmarkActionsPerDay: 300, repostsPerDay: 20, followsPerDay: 10,
    tagEditsPerDay: 30, visibilityTogglesPerDay: 6, flagEditsPerDay: 8,
    reportsPerDay: 12, moderationActionsPerDay: 3, deletesPerDay: 2, opensPerDay: 60, checkEveryHours: 3,
  },
  // A short run: 8 days over the ISO week 53, the month and the year.
  ci: {
    name: "ci", users: 60, start: "2026-12-27T12:00:00+09:00", days: 8,
    postsPerDay: 24, bookmarkActionsPerDay: 320, repostsPerDay: 25, followsPerDay: 20,
    tagEditsPerDay: 30, visibilityTogglesPerDay: 6, flagEditsPerDay: 8,
    reportsPerDay: 10, moderationActionsPerDay: 3, deletesPerDay: 1, opensPerDay: 120, checkEveryHours: 3,
  },
  // Six weeks with a larger community: every boundary of Dec–Jan.
  realistic: {
    name: "realistic", users: 360, start: "2026-11-30T09:00:00+09:00", days: 42,
    postsPerDay: 80, bookmarkActionsPerDay: 1800, repostsPerDay: 90, followsPerDay: 70,
    tagEditsPerDay: 90, visibilityTogglesPerDay: 15, flagEditsPerDay: 20,
    reportsPerDay: 15, moderationActionsPerDay: 4, deletesPerDay: 3, opensPerDay: 1500, checkEveryHours: 3,
  },
};

interface SimUser {
  index: number;
  sub: string;
  id: string;
  channelId: string;
  accessToken: string;
  weight: number;
  suspended: boolean;
  strikes: number;
  postsByPacificDay: Map<string, number>;
  blocked: Set<string>; // user ids this user blocked or is blocked by
  blocks: Set<string>; // user ids this user blocked
}

interface SimBookmark { at: number; counted: boolean }

interface SimWork {
  id: string;
  serial: number;
  author: SimUser;
  title: string;
  token: string;
  postedAt: number;
  published: boolean;
  privacy: "public" | "unlisted" | "private";
  scheduledAt?: number;
  hidden: boolean;
  autoHidden: boolean;
  strike: boolean;
  deleted: boolean;
  isShort: boolean;
  ai: boolean;
  tags: string[];
  locked: string[];
  bookmarks: Map<number, SimBookmark>; // by user index
  reposts: Set<number>;
  openReporters: Set<number>;
}

export interface Finding {
  kind: string;
  at: string;
  detail: string;
}

/** The JST windows, computed independently from src/lib/ranking.ts. */
export function oracleWindow(period: Period, ms: number): string {
  const jst = new Date(ms + 9 * HOUR);
  const y = jst.getUTCFullYear();
  const m = String(jst.getUTCMonth() + 1).padStart(2, "0");
  const d = String(jst.getUTCDate()).padStart(2, "0");
  if (period === "daily") return `${y}${m}${d}`;
  if (period === "monthly") return `${y}${m}`;
  if (period === "yearly") return `${y}`;
  // ISO week: the week (Monday first) belongs to the year of its Thursday.
  const dayStart = Date.UTC(y, jst.getUTCMonth(), jst.getUTCDate());
  const mondayBased = (new Date(dayStart).getUTCDay() + 6) % 7;
  const thursday = new Date(dayStart + (3 - mondayBased) * DAY);
  const isoYear = thursday.getUTCFullYear();
  const week = Math.floor((thursday.getTime() - Date.UTC(isoYear, 0, 1)) / (7 * DAY)) + 1;
  return `${isoYear}W${String(week).padStart(2, "0")}`;
}

const pacificDayFormat = new Intl.DateTimeFormat("en-CA", {
  timeZone: "America/Los_Angeles", year: "numeric", month: "2-digit", day: "2-digit",
});
export function pacificDay(ms: number): string {
  return pacificDayFormat.format(new Date(ms));
}

function mulberry32(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const TAGS = [
  "anime", "loop", "walkcycle", "sketch", "paper", "pixel", "cat", "dog", "rain",
  "night", "hero", "dance", "smear", "effect", "fire", "water", "wind", "test",
  "猫", "アニメ", "らくがき", "背景", "原画", "動画", "練習", "線画",
];

/** JST activity by hour (0 = midnight): quiet at night, busy in the evening. */
const DIURNAL = [0.5, 0.35, 0.2, 0.12, 0.1, 0.12, 0.25, 0.5, 0.7, 0.8, 0.85, 0.95,
  1.1, 1.0, 0.95, 0.95, 1.0, 1.15, 1.35, 1.6, 1.8, 1.9, 1.6, 1.0];

export interface SimDeps {
  plaza: LocalPlaza;
  meter: CapacityMeter;
  scale: SimScale;
  seed: number;
  log?: (line: string) => void;
}

export class PlazaRankingSim {
  readonly users: SimUser[] = [];
  readonly works: SimWork[] = [];
  readonly findings: Finding[] = [];
  readonly counts = new Map<string, number>();
  /** Ranking reads that ended with a different page set (info only). */
  readonly notes: string[] = [];
  private rand: () => number;
  /** Opens draw from their own stream, so the other actions make the same
   * random choices with or without them. */
  private readonly openRand: () => number;
  private now = 0;
  /** Viewers the ranking checks read as (one who blocked, one blocked). */
  private blockViewers: SimUser[] = [];
  private serial = 0;
  private requestSerial = 0;
  private youtubeDayCalls = new Map<string, number>();
  private readonly tokens = new Map<string, { bearer: string; iat: number }>();
  // Loaded after LocalPlaza.start(): the backend's AWS clients read the
  // local endpoints from the environment when their modules load.
  private moderation!: Moderation;
  private dynamo!: Dynamo;
  private indexes!: PlazaIndexes;

  constructor(private readonly deps: SimDeps) {
    this.rand = mulberry32(deps.seed);
    this.openRand = mulberry32(deps.seed ^ 0x5bd1e995);
  }

  // ---------------------------------------------------------- helpers ---

  private count(name: string, by = 1): void {
    this.counts.set(name, (this.counts.get(name) ?? 0) + by);
  }

  private find(kind: string, detail: string): void {
    this.findings.push({ kind, at: new Date(this.now).toISOString(), detail });
    this.deps.log?.(`FINDING ${kind} @${new Date(this.now).toISOString()}: ${detail}`);
  }

  private setClock(ms: number): void {
    this.now = ms;
    vi.setSystemTime(ms);
  }

  private pick<T>(items: readonly T[]): T {
    return items[Math.floor(this.rand() * items.length)];
  }

  private pickWeighted<T>(items: readonly T[], weight: (item: T) => number): T | undefined {
    let total = 0;
    for (const item of items) total += weight(item);
    if (total <= 0) return undefined;
    let r = this.rand() * total;
    for (const item of items) {
      r -= weight(item);
      if (r <= 0) return item;
    }
    return items[items.length - 1];
  }

  /** How many times an event with [perDay] occurrences happens this minute. */
  private draws(perDay: number): number {
    const hour = new Date(this.now + 9 * HOUR).getUTCHours();
    const mean = (perDay / 1440) * DIURNAL[hour];
    let n = 0;
    let p = this.rand();
    let threshold = Math.exp(-mean);
    while (p > threshold && n < 50) {
      n++;
      p *= this.rand();
    }
    return n;
  }

  private api<T = Record<string, any>>(
    label: string, method: string, path: string,
    user?: SimUser, options: { body?: unknown; query?: Record<string, string | undefined> } = {},
  ): Promise<ApiReply<T>> {
    const query = Object.entries(options.query ?? {})
      .filter((entry): entry is [string, string] => entry[1] !== undefined);
    const url = query.length ? `${path}?${new URLSearchParams(query)}` : path;
    return this.deps.meter.measure(label, async () => {
      const reply = await this.deps.plaza.call(method, url, {
        auth: user ? this.bearer(user) : undefined, body: options.body,
      });
      return { status: reply.status, body: (reply.json ?? {}) as T };
    });
  }

  /** An ID token valid at the simulated time, minted again every 30 minutes. */
  private bearer(user: SimUser): string {
    const now = Math.floor(this.now / 1000);
    const cached = this.tokens.get(user.sub);
    if (cached && now >= cached.iat && now - cached.iat < 1800) return cached.bearer;
    const iat = now - 1;
    const bearer = this.deps.plaza.bearer(user.sub, { iat });
    this.tokens.set(user.sub, { bearer, iat });
    return bearer;
  }

  /** Visible to the public: what every public list may show. */
  private visible(work: SimWork): boolean {
    return !work.deleted && work.published && !work.hidden &&
      (work.privacy === "public" || work.privacy === "unlisted");
  }

  /** Shown in the rankings: public and unlisted works alike (the ranking
   * is NIARIM's own; private and scheduled works never rank). */
  private rankable(work: SimWork): boolean {
    return this.visible(work);
  }

  /** The bookmark route's own "public" test (period scores count only then). */
  private bookmarkPublic(work: SimWork): boolean {
    return !work.deleted && work.published && !work.hidden && work.privacy !== "private";
  }

  private periodScore(work: SimWork, period: Period, at = this.now): number {
    const window = oracleWindow(period, at);
    let score = 0;
    for (const bookmark of work.bookmarks.values()) {
      if (bookmark.counted && oracleWindow(period, bookmark.at) === window) score++;
    }
    return score;
  }

  private blockedBetween(a: SimUser, b: SimUser): boolean {
    return a.blocked.has(b.id);
  }

  /** How a ranking slot reaches this viewer: a work whose author blocked the
   * viewer is a hidden slot (its place and side only), a work whose author
   * the viewer blocked comes whole and marked, any other work as it is. */
  private slotFor(viewer: SimUser | undefined, author: SimUser): "public" | "marked" | "hidden" {
    if (!viewer) return "public";
    if (author.blocks.has(viewer.id)) return "hidden";
    return viewer.blocks.has(author.id) ? "marked" : "public";
  }

  // ------------------------------------------------------------ setup ---

  async setup(): Promise<void> {
    this.moderation = await import("../../src/lib/moderation");
    this.dynamo = await import("../../src/lib/dynamo");
    this.indexes = await import("../../src/lib/plazaIndexes");
    this.setClock(Date.parse(this.deps.scale.start) - 2 * DAY);
    for (let i = 0; i < this.deps.scale.users; i++) {
      const sub = `local-sub-${this.deps.seed}-${i}`;
      const channelId = `UC${String(i).padStart(22, "0")}`;
      const accessToken = `ya29.local-${i}`;
      this.deps.plaza.youtube.linkChannel(accessToken, channelId, `Creator ${i}`);
      const user: SimUser = {
        index: i, sub, id: "", channelId, accessToken,
        // A few creators are much more active than the rest.
        weight: 1 / Math.pow(i + 1, 0.6),
        suspended: false, strikes: 0, postsByPacificDay: new Map(), blocked: new Set(), blocks: new Set(),
      };
      const reply = await this.api("me-works", "GET", "/me/works", user);
      if (reply.status !== 200 || typeof reply.body.authorId !== "string") {
        throw new Error(`could not create local user ${i}: ${reply.status}`);
      }
      user.id = reply.body.authorId;
      // Automatic hiding weighs reporters by account age/activity, and a
      // brand-new free account weighs 0. The model below hides a work at
      // three distinct reporters, so age every sim account past 30 days
      // (full weight 1.0, as established accounts) before the run starts.
      await setAttributes(this.deps.plaza, { pk: `USER#${user.id}`, sk: "META" }, {
        createdAt: new Date(Date.parse(this.deps.scale.start) - 31 * DAY).toISOString(),
      });
      this.users.push(user);
    }
    // A few blocks between users, both directions recorded on each side.
    for (let n = 0; n < Math.max(2, Math.floor(this.users.length / 25)); n++) {
      const a = this.pick(this.users);
      const b = this.pick(this.users);
      if (a === b || a.blocked.has(b.id)) continue;
      const reply = await this.api("block", "POST", "/blocks", a, { body: { blockedUserId: b.id } });
      if (reply.status !== 201) this.find("api", `block ${reply.status} ${JSON.stringify(reply.body)}`);
      a.blocked.add(b.id);
      b.blocked.add(a.id);
      a.blocks.add(b.id);
    }
    // Two quiet users the ranking checks read as: one who blocked the
    // busiest creator and one whom the second busiest creator blocked, so the
    // checks meet both kinds of redacted slot. Quiet users seldom act, so the
    // rest of the run changes little.
    const quiet = [...this.users].reverse();
    const outbound = quiet.find((u) => u.index > 1 && !this.blockedBetween(u, this.users[0]));
    const inbound = quiet.find((u) => u.index > 1 && u !== outbound && !this.blockedBetween(u, this.users[1]));
    for (const [a, b] of [[outbound, this.users[0]], [this.users[1], inbound]] as const) {
      if (!a || !b) continue;
      const reply = await this.api("block", "POST", "/blocks", a, { body: { blockedUserId: b.id } });
      if (reply.status !== 201) this.find("api", `block ${reply.status} ${JSON.stringify(reply.body)}`);
      a.blocked.add(b.id);
      b.blocked.add(a.id);
      a.blocks.add(b.id);
    }
    this.blockViewers = [outbound, inbound].filter((u): u is SimUser => !!u);
  }

  // ------------------------------------------------------------- run ---

  async run(): Promise<void> {
    const start = Date.parse(this.deps.scale.start);
    const end = start + this.deps.scale.days * DAY;
    const s = this.deps.scale;
    this.setClock(start);
    for (let t = start; t < end; t += MINUTE) {
      this.setClock(t);
      if (this.isJstMidnightMinute(t)) await this.boundaryCheck(t);
      await this.releaseTick();
      for (let n = this.draws(s.postsPerDay); n > 0; n--) await this.post();
      for (let n = this.draws(s.bookmarkActionsPerDay); n > 0; n--) await this.bookmark();
      for (let n = this.draws(s.repostsPerDay); n > 0; n--) await this.repost();
      for (let n = this.draws(s.followsPerDay); n > 0; n--) await this.follow();
      for (let n = this.draws(s.tagEditsPerDay); n > 0; n--) await this.editTags();
      for (let n = this.draws(s.visibilityTogglesPerDay); n > 0; n--) await this.toggleVisibility();
      for (let n = this.draws(s.flagEditsPerDay); n > 0; n--) await this.editFlags();
      for (let n = this.draws(s.reportsPerDay); n > 0; n--) await this.report();
      for (let n = this.draws(s.moderationActionsPerDay); n > 0; n--) await this.moderate();
      for (let n = this.draws(s.deletesPerDay); n > 0; n--) await this.deleteWork();
      const rand = this.rand;
      this.rand = this.openRand;
      try {
        for (let n = this.draws(s.opensPerDay); n > 0; n--) await this.open();
      } finally {
        this.rand = rand;
      }
      // The stream consumers (notifications, mission notices) run as on AWS,
      // well within the 15 minutes after which a notice is dropped as old.
      if ((t - start) % (5 * MINUTE) === 4 * MINUTE) await this.drainStream();
      if ((t - start) % (s.checkEveryHours * HOUR) === 30 * MINUTE) {
        await this.checkAllRankings();
      }
      if ((t - start) % (6 * HOUR) === 45 * MINUTE) await this.checkListsAndSearch();
      if ((t - start) % DAY === 50 * MINUTE) await this.checkRankingIndexInvariant();
    }
    await this.drainStream();
    await this.checkAllRankings();
    await this.checkListsAndSearch();
    await this.checkRankingIndexInvariant();
    for (const failure of this.deps.plaza.streamFailures) {
      this.find("stream", JSON.stringify(failure));
    }
    await this.checkReleaseNotices();
  }

  /** Each scheduled release is announced once, whatever the minute job did
   * (a missed tick, two at once). */
  private async checkReleaseNotices(): Promise<void> {
    const released = this.works.filter((w) => w.scheduledAt !== undefined && w.privacy === "public" && !w.deleted);
    for (const work of released) {
      const items = await this.deps.plaza.dynamo("Query", {
        TableName: this.deps.plaza.tableName,
        KeyConditionExpression: "pk = :pk AND begins_with(sk, :prefix)",
        FilterExpression: "kind = :kind AND workId = :work",
        ExpressionAttributeValues: {
          ":pk": { S: `USER#${work.author.id}` }, ":prefix": { S: "MISSION_ACTIVITY#" },
          ":kind": { S: "scheduledRelease" }, ":work": { S: work.id },
        },
        ConsistentRead: true,
      });
      if ((items.Items ?? []).length !== 1) {
        this.find("release-notice", `${work.id}: ${(items.Items ?? []).length} release notices`);
      }
    }
    this.count("check:release-notices", released.length);
  }

  private async drainStream(): Promise<void> {
    await this.deps.meter.measure("stream", () => this.deps.plaza.drain());
  }

  private isJstMidnightMinute(t: number): boolean {
    return (t + 9 * HOUR) % DAY === 0;
  }

  // ---------------------------------------------------------- actions ---

  private async post(): Promise<void> {
    const day = pacificDay(this.now);
    const fresh = this.users.filter((u) => !u.postsByPacificDay.get(day));
    // Mostly people with quota left; now and then someone tries again.
    const retry = this.rand() < 0.04;
    const user = retry
      ? this.pickWeighted(this.users, (u) => u.weight)
      : this.pickWeighted(fresh, (u) => u.weight);
    if (!user) return;
    const globalToday = this.youtubeDayCalls.get(day) ?? 0;
    const used = user.postsByPacificDay.get(day) ?? 0;
    const requestId = `sim-request-${++this.requestSerial}`;
    const reservation = await this.api("post:reserve", "POST", "/me/post-reservations", user, {
      body: { requestId },
    });
    const shouldRefuse = user.suspended ? "POSTING_SUSPENDED"
      : used >= 1 || globalToday >= 100 ? "POST_QUOTA_EXCEEDED" : undefined;
    if (shouldRefuse) {
      if (reservation.body.code !== shouldRefuse) {
        this.find("quota", `${user.index} expected ${shouldRefuse}, got ${reservation.status} ${reservation.body.code}`);
      }
      this.count(`post-refused:${shouldRefuse}`);
      return;
    }
    if (reservation.status !== 201) {
      this.find("quota", `reservation for ${user.index} refused: ${reservation.status} ${JSON.stringify(reservation.body)}`);
      return;
    }
    const serial = ++this.serial;
    const id = `s${serial.toString(36).padStart(10, "0")}`;
    const token = `t${serial.toString(36)}x`;
    const roll = this.rand();
    const scheduled = roll < 0.08;
    const unlisted = !scheduled && roll < 0.13;
    const published = this.rand() >= 0.05;
    const publishAt = scheduled
      ? Math.floor((this.now + HOUR + this.rand() * 30 * HOUR) / MINUTE) * MINUTE : undefined;
    const title = `Sim ${this.pick(["walk", "loop", "rain", "smile", "jump", "wave"])} ${token}`;
    this.deps.plaza.youtube.addVideo({
      id, channelId: user.channelId, title,
      publishedAt: new Date(this.now + 1000).toISOString(),
      privacyStatus: scheduled ? "private" : unlisted ? "unlisted" : "public",
      ...(publishAt ? { publishAt: new Date(publishAt).toISOString() } : {}),
    });
    this.setClock(this.now + 5000); // the upload took a few seconds
    const isShort = this.rand() < 0.3;
    const ai = this.rand() < 0.1;
    const created = await this.api("post:create", "POST", "/works", user, {
      body: {
        youtubeVideoId: id, youtubeAccessToken: user.accessToken, reservationId: reservation.body.reservationId,
        title, isShort, containsGenerativeAiImageOrVideo: ai, isNiarimPublished: published,
        ...(publishAt ? { scheduledPublishAt: new Date(publishAt).toISOString() } : {}),
      },
    });
    if (created.status !== 201) {
      this.find("post", `POST /works ${created.status} ${JSON.stringify(created.body)}`);
      return;
    }
    user.postsByPacificDay.set(day, used + 1);
    this.youtubeDayCalls.set(day, globalToday + 1);
    this.works.push({
      id, serial, author: user, title, token, postedAt: this.now,
      published, privacy: scheduled ? "private" : unlisted ? "unlisted" : "public",
      scheduledAt: publishAt, hidden: false, autoHidden: false, strike: false, deleted: false,
      isShort, ai, tags: [], locked: [], bookmarks: new Map(), reposts: new Set(), openReporters: new Set(),
    });
    this.count(scheduled ? "post:scheduled" : "post");
  }

  /** YouTube publishes scheduled videos on time; the minute worker notices. */
  private async releaseTick(): Promise<void> {
    for (const work of this.works) {
      if (work.privacy === "private" && work.scheduledAt !== undefined && work.scheduledAt <= this.now) {
        const video = this.deps.plaza.youtube.videos.get(work.id);
        if (video && video.privacyStatus === "private") video.privacyStatus = "public";
      }
    }
    // A tick is sometimes missed (an EventBridge retry gives up) and sometimes
    // delivered twice at once (at-least-once delivery).
    const roll = this.rand();
    if (roll < 0.03) { this.count("release-tick:missed"); return; }
    const pendingBefore = this.works.filter((w) => w.privacy === "private" && !w.deleted &&
      w.scheduledAt !== undefined && w.scheduledAt <= this.now);
    if (roll < 0.05) {
      await this.deps.meter.measure("release-tick", () =>
        Promise.all([this.deps.plaza.runScheduledRelease(), this.deps.plaza.runScheduledRelease()]));
      this.count("release-tick:doubled");
    } else {
      await this.deps.meter.measure("release-tick", () => this.deps.plaza.runScheduledRelease());
    }
    for (const work of pendingBefore.slice(0, 25)) {
      work.privacy = "public";
      work.postedAt = work.scheduledAt!;
      this.count("released");
    }
  }

  private visibleFor(user: SimUser): SimWork[] {
    return this.works.filter((w) => this.visible(w) && !this.blockedBetween(user, w.author));
  }

  private async bookmark(): Promise<void> {
    const user = this.pickWeighted(this.users, (u) => u.weight);
    if (!user) return;
    let work: SimWork | undefined;
    const mine = this.works.filter((w) => !w.deleted && w.bookmarks.has(user.index));
    if (mine.length && this.rand() < 0.14) {
      work = this.pick(mine);
    } else {
      const candidates = this.visibleFor(user);
      if (!candidates.length) return;
      work = this.rand() < 0.6
        ? this.pickWeighted(candidates, (w) => Math.pow(w.bookmarks.size + 1, 1.25))
        : this.pick(candidates.slice(-60));
    }
    if (!work) return;
    const had = work.bookmarks.has(user.index);
    const reply = await this.api("bookmark", "POST", `/works/${work.id}/bookmark`, user);
    if (reply.status !== 200 || reply.body.conflict) {
      this.find("bookmark", `${work.id} by ${user.index}: ${reply.status} ${JSON.stringify(reply.body)}`);
      return;
    }
    if (reply.body.bookmarked === had) {
      this.find("bookmark", `${work.id} by ${user.index}: expected bookmarked=${!had}`);
    }
    if (had) work.bookmarks.delete(user.index);
    else work.bookmarks.set(user.index, { at: this.now, counted: this.bookmarkPublic(work) });
    this.count(had ? "unbookmark" : "bookmark");
  }

  /**
   * A viewer opens a visible work to play it. The app first asks for the
   * playback status, which checks YouTube and stores the fresh counts.
   */
  private async open(): Promise<void> {
    const user = this.pickWeighted(this.users, (u) => u.weight);
    if (!user) return;
    const candidates = this.visibleFor(user);
    if (!candidates.length) return;
    const work = this.rand() < 0.6
      ? this.pickWeighted(candidates, (w) => Math.pow(w.bookmarks.size + 1, 1.25))
      : this.pick(candidates.slice(-60));
    if (!work) return;
    const viewer = this.rand() < 0.5 ? user : undefined;
    const reply = await this.api("playback", "GET", `/works/${work.id}/playback-status`, viewer);
    if (reply.status !== 200 || (reply.body.status !== "available" && reply.body.status !== "unavailable")) {
      this.find("playback", `${work.id}: ${reply.status} ${JSON.stringify(reply.body)}`);
      return;
    }
    this.count("playback");
  }

  private async repost(): Promise<void> {
    const user = this.pickWeighted(this.users, (u) => u.weight);
    if (!user) return;
    const candidates = this.visibleFor(user).filter((w) => w.author !== user);
    if (!candidates.length) return;
    const work = this.pick(candidates.slice(-120));
    const had = work.reposts.has(user.index);
    const reply = await this.api("repost", "POST", `/works/${work.id}/repost`, user);
    if (reply.status !== 200 || reply.body.conflict) {
      this.find("repost", `${work.id}: ${reply.status} ${JSON.stringify(reply.body)}`);
      return;
    }
    if (had) work.reposts.delete(user.index);
    else work.reposts.add(user.index);
    this.count("repost");
  }

  private async follow(): Promise<void> {
    const a = this.pickWeighted(this.users, (u) => u.weight);
    const b = this.pickWeighted(this.users, (u) => u.weight);
    if (!a || !b || a === b || this.blockedBetween(a, b)) return;
    const reply = await this.api("follow", "POST", `/users/${b.id}/follow`, a);
    if (reply.status !== 200) this.find("follow", `${reply.status} ${JSON.stringify(reply.body)}`);
    this.count("follow");
  }

  private async editTags(): Promise<void> {
    const editor = this.pickWeighted(this.users, (u) => u.weight);
    if (!editor) return;
    const own = this.rand() < 0.35;
    const pool = own
      ? this.works.filter((w) => w.author === editor && !w.deleted)
      : this.visibleFor(editor);
    if (!pool.length) return;
    const work = this.pick(pool.slice(-150));
    const isOwner = work.author === editor;
    const roll = this.rand();
    let body: Record<string, string>;
    let expect: { status: number; tags: string[]; locked: string[] };
    const tags = [...work.tags];
    const locked = [...work.locked];
    if (roll < 0.55 || !tags.length) {
      const tag = this.pick(TAGS);
      body = { action: "add", tag };
      expect = tags.includes(tag) ? { status: 200, tags, locked }
        : tags.length >= 10 ? { status: 400, tags, locked }
        : { status: 200, tags: [...tags, tag], locked };
    } else if (roll < 0.75) {
      const tag = this.pick(tags);
      body = { action: "remove", tag };
      expect = locked.includes(tag) ? { status: 403, tags, locked }
        : { status: 200, tags: tags.filter((t) => t !== tag), locked: locked.filter((t) => t !== tag) };
    } else if (roll < 0.9) {
      const tag = this.pick(tags);
      const newTag = this.pick(TAGS);
      body = { action: "rename", tag, newTag };
      expect = locked.includes(tag) && !isOwner ? { status: 403, tags, locked }
        : tag !== newTag && tags.includes(newTag) ? { status: 409, tags, locked }
        : { status: 200, tags: tags.map((t) => t === tag ? newTag : t), locked: locked.map((t) => t === tag ? newTag : t) };
    } else {
      const tag = this.pick(tags);
      const lock = !locked.includes(tag);
      body = { action: lock ? "lock" : "unlock", tag };
      expect = !isOwner ? { status: 403, tags, locked }
        : { status: 200, tags, locked: lock ? [...locked, tag] : locked.filter((t) => t !== tag) };
    }
    const reply = await this.api("tags", "PATCH", `/works/${work.id}/tags`, editor, { body });
    if (reply.status !== expect.status) {
      this.find("tags", `${JSON.stringify(body)} on ${work.id} by ${isOwner ? "owner" : "other"}: ${reply.status} (expected ${expect.status}) ${JSON.stringify(reply.body)}`);
      return;
    }
    work.tags = expect.tags;
    work.locked = expect.locked;
    if (reply.status === 200) {
      const got = reply.body.work as { tags: string[]; lockedTags: string[] };
      if (JSON.stringify(got.tags) !== JSON.stringify(expect.tags) ||
          JSON.stringify(got.lockedTags) !== JSON.stringify(expect.locked)) {
        this.find("tags", `${work.id} after ${JSON.stringify(body)}: ${JSON.stringify(got)} vs ${JSON.stringify(expect)}`);
        work.tags = got.tags;
        work.locked = got.lockedTags;
      }
    }
    this.count(`tags:${body.action}`);
  }

  private async toggleVisibility(): Promise<void> {
    const work = this.pick(this.works.filter((w) => !w.deleted).slice(-300));
    if (!work) return;
    const next = !work.published;
    const reply = await this.api("patch:visibility", "PATCH", `/works/${work.id}`, work.author, {
      body: { isNiarimPublished: next },
    });
    if (next && work.author.suspended) {
      if (reply.body.code !== "POSTING_SUSPENDED") {
        this.find("suspension", `publish by suspended ${work.author.index}: ${reply.status} ${reply.body.code}`);
      }
      this.count("patch:refused-suspended");
      return;
    }
    if (reply.status !== 200) {
      this.find("patch", `${work.id} isNiarimPublished=${next}: ${reply.status} ${JSON.stringify(reply.body)}`);
      return;
    }
    work.published = next;
    this.count(next ? "patch:publish" : "patch:unpublish");
  }

  private async editFlags(): Promise<void> {
    const work = this.pick(this.works.filter((w) => !w.deleted).slice(-300));
    if (!work) return;
    const roll = this.rand();
    const body = roll < 0.4 ? { isShort: !work.isShort }
      : roll < 0.8 ? { containsGenerativeAiImageOrVideo: !work.ai }
      : { title: `Renamed ${this.pick(["dawn", "dusk", "snow"])} ${work.token}` };
    const reply = await this.api("patch:flags", "PATCH", `/works/${work.id}`, work.author, { body });
    if (reply.status !== 200) {
      this.find("patch", `${work.id} ${JSON.stringify(body)}: ${reply.status} ${JSON.stringify(reply.body)}`);
      return;
    }
    if ("isShort" in body) work.isShort = body.isShort!;
    if ("containsGenerativeAiImageOrVideo" in body) work.ai = body.containsGenerativeAiImageOrVideo!;
    if ("title" in body) work.title = body.title!;
    this.count("patch:flags");
  }

  private async report(): Promise<void> {
    const reporter = this.pickWeighted(this.users, (u) => u.weight);
    if (!reporter) return;
    // Reports cluster on a few works, so some reach the weighted threshold
    // (three established reporters at weight 1.0 each; see setup()).
    const targets = this.visibleFor(reporter).filter((w) => w.author !== reporter);
    if (!targets.length) return;
    const work = this.rand() < 0.5
      ? this.pick(targets.filter((w) => w.openReporters.size > 0).concat(targets.slice(-3)))
      : this.pick(targets.slice(-40));
    const reply = await this.api("report", "POST", "/reports", reporter, {
      body: { workId: work.id, reason: "sim" },
    });
    if (reply.status === 429) { this.count("report:rate-limited"); return; }
    if (reply.status !== 201) {
      this.find("report", `${work.id}: ${reply.status} ${JSON.stringify(reply.body)}`);
      return;
    }
    work.openReporters.add(reporter.index);
    if (work.openReporters.size >= 3 && !work.hidden) {
      work.hidden = true;
      work.autoHidden = true;
      this.count("auto-hidden");
    }
    this.count("report");
  }

  /** The admin page's decisions, through the same library calls. */
  private async moderate(): Promise<void> {
    const reported = this.works.filter((w) => !w.deleted && w.openReporters.size > 0);
    const hidden = this.works.filter((w) => !w.deleted && w.hidden && w.strike);
    const roll = this.rand();
    if (hidden.length && roll < 0.25) {
      const work = this.pick(hidden);
      await this.deps.meter.measure("admin:unhide", () => this.moderation.unhideWork(work.id, "sim-admin"));
      work.hidden = false;
      work.strike = false;
      work.openReporters.clear();
      const author = work.author;
      author.strikes = Math.max(0, author.strikes - 1);
      if (author.suspended && author.strikes < 3) author.suspended = false;
      this.count("admin:unhide");
      return;
    }
    if (!reported.length) return;
    const work = this.pick(reported);
    const reports = await this.moderation.reportsForTarget(this.dynamo.Keys.work(work.id).pk);
    const open = reports.find((r) => r.status === "pending" || r.status === "reviewing");
    if (!open) {
      this.find("moderation", `${work.id} has no open report in the table`);
      return;
    }
    if (this.rand() < 0.5) {
      await this.deps.meter.measure("admin:dismiss", () => this.moderation.dismissReport({ pk: open.pk, sk: open.sk }, "sim-admin"));
      work.openReporters.clear();
      if (work.autoHidden) { work.hidden = false; work.autoHidden = false; }
      this.count("admin:dismiss");
    } else {
      await this.deps.meter.measure("admin:hide", () => this.moderation.hideReport({ pk: open.pk, sk: open.sk }, "sim-admin"));
      work.openReporters.clear();
      work.hidden = true;
      work.autoHidden = false;
      if (!work.strike) {
        work.strike = true;
        work.author.strikes++;
        if (work.author.strikes >= 3) work.author.suspended = true;
      }
      this.count("admin:hide");
    }
  }

  /** Owners cannot delete a posted work from NIARIM (owner decision 2026-12-04):
   * the server refuses, and the work stays as it was. */
  private async deleteWork(): Promise<void> {
    const work = this.pick(this.works.filter((w) => !w.deleted));
    if (!work) return;
    const reply = await this.api("delete", "DELETE", `/works/${work.id}`, work.author, { body: {} });
    if (reply.status !== 403 || reply.body?.code !== "WORK_DELETION_DISABLED") {
      this.find("delete", `${work.id}: ${reply.status} ${JSON.stringify(reply.body)}`);
      return;
    }
    this.count("delete refused");
  }

  // ----------------------------------------------------------- checks ---

  private expectedRanking(period: Period | "all", viewer?: SimUser, at = this.now) {
    const scored = this.works
      .filter((w) => this.rankable(w))
      .map((w) => ({ work: w, score: period === "all" ? w.bookmarks.size : this.periodScore(w, period, at) }))
      .filter((entry) => period === "all" || entry.score > 0)
      .sort((a, b) => b.score - a.score);
    // The public Top 50, the same slots for every viewer: blocks redact a
    // slot and never remove it, so places and pages do not move
    // (src/api/routes/ranking.ts).
    return scored.slice(0, TOP)
      .map((entry) => ({ ...entry, slot: this.slotFor(viewer, entry.work.author) }));
  }

  /** Reads every page of a ranking (cursors from the server). */
  private async readRanking(period: Period | "all", viewer?: SimUser, label = "ranking") {
    const path = `/ranking/${period === "all" ? "bookmarks" : period}`;
    const pages: Array<Record<string, any>> = [];
    let cursor: string | undefined;
    for (let page = 0; page < 4; page++) {
      const reply: ApiReply = await this.api(`${label}:${period}`, "GET", path, viewer, { query: { cursor } });
      if (reply.status !== 200) {
        this.find("ranking", `${path} cursor=${cursor}: ${reply.status} ${JSON.stringify(reply.body)}`);
        return undefined;
      }
      pages.push(reply.body);
      cursor = reply.body.nextCursor ?? undefined;
      if (!cursor) break;
    }
    return pages;
  }

  private compareRanking(period: Period | "all", works: Array<Record<string, any>>, viewer?: SimUser, at = this.now, context = ""): void {
    const expected = this.expectedRanking(period, viewer, at);
    const where = `${period}${viewer ? ` viewer=${viewer.index}` : ""}${context}`;
    const ids = works.map((w) => w.workId as string);
    if (new Set(ids).size !== ids.length) this.find("ranking-duplicate", `${where}: ${ids.length - new Set(ids).size} duplicate slots`);
    const byId = new Map(this.works.map((w) => [w.id, w]));
    // Every viewer reads the whole Top 50 in the same slots, so slot i holds
    // a work with the i-th score, and its place counts the works with a
    // higher score on its side.
    const want = expected.map((e) => e.score);
    if (works.length !== want.length) {
      this.find("membership", `${where}: ${works.length} slots, model ${want.length}`);
    }
    const placeOf = (score: number, isShort: boolean) =>
      1 + expected.filter((e) => e.work.isShort === isShort && e.score > score).length;
    let misplaced = false;
    works.forEach((item, i) => {
      const slotScore = want[i];
      if (typeof item.workId === "string" && item.workId.startsWith("ranking-hidden-")) {
        // A work whose author blocked the viewer: its slot, place and side.
        // Which work it stands for is checked against the signed-out list
        // (compareWithPublic): works tied at the 50th score may be ordered
        // either way, so the model cannot tell.
        if (item.workId !== `ranking-hidden-${i + 1}` || item.isUnavailable !== true ||
            item.title !== "" || item.authorId !== "" || item.channelName !== "" ||
            item.youtubeUrl !== "" || item.thumbnailUrl !== "" || item.bookmarkCount !== 0 ||
            item.periodBookmarkCount !== undefined || (item.tags as unknown[]).length !== 0 ||
            item.authorBlockedByViewer !== undefined) {
          this.find("hidden-slot", `${where}: slot ${i + 1} ${JSON.stringify(item)}`);
        }
        if (slotScore !== undefined && item.rankingPlace !== placeOf(slotScore, item.isShort === true)) {
          this.find("place", `${where}: hidden slot ${i + 1} place ${item.rankingPlace}, model ${placeOf(slotScore, item.isShort === true)}`);
        }
        return;
      }
      const work = byId.get(item.workId);
      if (!work || !this.rankable(work) || this.slotFor(viewer, work.author) === "hidden") {
        this.find("leak", `${where}: ${item.workId} is not visible (${work ? JSON.stringify({ published: work.published, hidden: work.hidden, deleted: work.deleted, privacy: work.privacy, blocked: this.slotFor(viewer, work.author) }) : "unknown"})`);
        return;
      }
      const marked = this.slotFor(viewer, work.author) === "marked";
      if ((item.authorBlockedByViewer === true) !== marked || (!marked && item.authorBlockedByViewer !== undefined)) {
        this.find("block-mark", `${where}: ${item.workId} authorBlockedByViewer ${item.authorBlockedByViewer}, model ${marked}`);
      }
      const score = period === "all" ? item.bookmarkCount : item.periodBookmarkCount;
      const model = period === "all" ? work.bookmarks.size : this.periodScore(work, period, at);
      if (score !== model) this.find("score", `${where}: ${item.workId} server ${score}, model ${model}`);
      if (item.bookmarkCount !== work.bookmarks.size) {
        this.find("bookmark-count", `${where}: ${item.workId} bookmarkCount ${item.bookmarkCount}, model ${work.bookmarks.size}`);
      }
      if (item.repostCount !== work.reposts.size) {
        this.find("repost-count", `${where}: ${item.workId} repostCount ${item.repostCount}, model ${work.reposts.size}`);
      }
      if (item.title !== work.title || item.isShort !== work.isShort ||
          item.containsGenerativeAiImageOrVideo !== work.ai ||
          JSON.stringify(item.tags) !== JSON.stringify(work.tags)) {
        this.find("stale-fields", `${where}: ${item.workId} ${JSON.stringify({ title: item.title, isShort: item.isShort, ai: item.containsGenerativeAiImageOrVideo, tags: item.tags })} vs model ${JSON.stringify({ title: work.title, isShort: work.isShort, ai: work.ai, tags: work.tags })}`);
      }
      if (!misplaced && model !== slotScore) {
        misplaced = true;
        this.find("order", `${where}: slot ${i + 1} (${item.workId}, ${model}), model ${slotScore}`);
      }
      if (item.rankingPlace !== placeOf(model, work.isShort)) {
        this.find("place", `${where}: ${item.workId} place ${item.rankingPlace}, model ${placeOf(model, work.isShort)}`);
      }
    });
  }

  /** A signed-in viewer's ranking holds the signed-out ranking's slots, read
   * just before with nothing changed in between: the same work in each slot
   * (marked if the viewer blocked its author) or, where its author blocked
   * the viewer, a hidden slot with the same place and side. */
  private compareWithPublic(viewer: SimUser, period: Period | "all", works: Array<Record<string, any>>, publicWorks: Array<Record<string, any>>): void {
    const where = `${period} viewer=${viewer.index}`;
    if (works.length !== publicWorks.length) {
      this.find("membership", `${where}: ${works.length} slots, signed out ${publicWorks.length}`);
    }
    const byId = new Map(this.works.map((w) => [w.id, w]));
    let marked = 0;
    let hidden = 0;
    publicWorks.forEach((pub, i) => {
      const item = works[i];
      if (!item) return;
      const work = byId.get(pub.workId);
      if (!work) return;
      const slot = this.slotFor(viewer, work.author);
      if (slot === "hidden") {
        hidden++;
        if (item.workId !== `ranking-hidden-${i + 1}` || item.rankingPlace !== pub.rankingPlace || item.isShort !== pub.isShort) {
          this.find("hidden-slot", `${where}: slot ${i + 1} ${JSON.stringify({ workId: item.workId, place: item.rankingPlace, isShort: item.isShort })}, signed out ${JSON.stringify({ workId: pub.workId, place: pub.rankingPlace, isShort: pub.isShort })}`);
        }
        return;
      }
      if (slot === "marked") marked++;
      if (item.workId !== pub.workId || item.rankingPlace !== pub.rankingPlace) {
        this.find("membership", `${where}: slot ${i + 1} ${item.workId} place ${item.rankingPlace}, signed out ${pub.workId} place ${pub.rankingPlace}`);
      }
    });
    this.count("check:viewer-marked", marked);
    this.count("check:viewer-hidden", hidden);
  }

  /** The check the app makes on a ranking it already shows agrees with the
   * ranking: works whose author blocked the viewer are not visible, works
   * whose author the viewer blocked are visible and marked. */
  private async checkVisibility(viewer: SimUser, period: Period | "all"): Promise<void> {
    const expected = this.expectedRanking(period, viewer);
    if (!expected.length) return;
    const reply = await this.api("ranking-visibility", "GET", "/ranking/visibility", viewer, {
      query: { ids: expected.map((e) => e.work.id).join(",") },
    });
    if (reply.status !== 200) {
      this.find("visibility", `viewer=${viewer.index}: ${reply.status} ${JSON.stringify(reply.body)}`);
      return;
    }
    const visibility = reply.body.visibility as Record<string, boolean>;
    const marked = new Set(reply.body.authorBlockedByViewer as string[]);
    for (const entry of expected) {
      if (visibility[entry.work.id] !== (entry.slot !== "hidden") ||
          marked.has(entry.work.id) !== (entry.slot === "marked")) {
        this.find("visibility", `viewer=${viewer.index} ${entry.work.id}: visible ${visibility[entry.work.id]} marked ${marked.has(entry.work.id)}, model ${entry.slot}`);
      }
    }
    this.count("check:viewer-visibility");
  }

  private async checkAllRankings(): Promise<void> {
    let weekly: Array<Record<string, any>> | undefined;
    for (const period of [...PERIODS, "all"] as const) {
      const pages = await this.readRanking(period);
      if (!pages) continue;
      const works = pages.flatMap((p) => p.works as Array<Record<string, any>>);
      if (period === "weekly") weekly = works;
      this.compareRanking(period, works);
      // Reading again without any change gives the same order (ties included).
      const again = await this.readRanking(period, undefined, "ranking-repeat");
      if (again) {
        const a = works.map((w) => w.workId).join(",");
        const b = again.flatMap((p) => p.works as Array<Record<string, any>>).map((w) => w.workId).join(",");
        if (a !== b) this.find("unstable-order", `${period}: two reads without a change differ`);
      }
      if (period !== "all") {
        const windowId = pages[0].windowId;
        if (windowId !== oracleWindow(period, this.now)) {
          this.find("window", `${period}: server window ${windowId}, JST window ${oracleWindow(period, this.now)}`);
        }
      }
    }
    // Signed-in viewers, one who blocked a creator and one a creator
    // blocked: the same slots and places as everyone, the first with the
    // blocked creator's works marked, the second with their slots only.
    for (const viewer of this.blockViewers) {
      const pages = await this.readRanking("weekly", viewer, "ranking-viewer");
      if (pages) {
        const works = pages.flatMap((p) => p.works as Array<Record<string, any>>);
        this.compareRanking("weekly", works, viewer);
        if (weekly) this.compareWithPublic(viewer, "weekly", works, weekly);
      }
      await this.checkVisibility(viewer, "weekly");
    }
    this.count("check:rankings");
  }

  /** Just before and just after a JST midnight: the window ends exactly
   * there, and a page fetched before it continues the same window. */
  private async boundaryCheck(midnight: number): Promise<void> {
    const before = midnight - 1500;
    this.setClock(before);
    const ending = PERIODS.filter((p) => oracleWindow(p, before) !== oracleWindow(p, midnight));
    const firstPages = new Map<Period, Record<string, any>>();
    for (const period of ending) {
      const reply = await this.api(`ranking:${period}`, "GET", `/ranking/${period}`);
      if (reply.status !== 200) { this.find("ranking", `${period} before midnight: ${reply.status}`); continue; }
      firstPages.set(period, reply.body);
      if (reply.body.windowId !== oracleWindow(period, before)) {
        this.find("window", `${period} at ${new Date(before).toISOString()}: ${reply.body.windowId}`);
      }
    }
    this.setClock(midnight + 500);
    for (const period of ending) {
      // A new window starts empty: no bookmark has been made in it yet.
      const fresh = await this.api(`ranking:${period}`, "GET", `/ranking/${period}`);
      if (fresh.status !== 200 || fresh.body.windowId !== oracleWindow(period, midnight) ||
          (fresh.body.works as unknown[]).length !== 0) {
        this.find("window", `${period} just after midnight: ${fresh.status} ${fresh.body.windowId} with ${(fresh.body.works as unknown[] | undefined)?.length} works`);
      }
      // The second page of the list read before midnight.
      const first = firstPages.get(period);
      if (!first?.nextCursor) continue;
      const second = await this.api(`ranking:${period}`, "GET", `/ranking/${period}`, undefined, {
        query: { cursor: first.nextCursor },
      });
      if (second.status !== 200) {
        this.find("page-window", `${period} page 2 across midnight: ${second.status} ${JSON.stringify(second.body)}`);
        continue;
      }
      const works = [...first.works, ...second.body.works] as Array<Record<string, any>>;
      this.compareRanking(period, works, undefined, before, " (page 2 read after midnight)");
      if (second.body.windowId !== undefined && second.body.windowId !== first.windowId) {
        this.find("page-window", `${period}: page 1 from ${first.windowId}, page 2 from ${second.body.windowId}`);
      }
      this.count("check:midnight-pages");
    }
    this.setClock(midnight);
    this.count("check:midnight");
  }

  private async searchAll(query: Record<string, string>): Promise<string[] | undefined> {
    const found: string[] = [];
    let cursor: string | undefined;
    for (let page = 0; page < 200; page++) {
      const reply: ApiReply = await this.api("search", "GET", "/works/latest", undefined, { query: { ...query, cursor } });
      if (reply.status !== 200) {
        this.find("search", `${JSON.stringify(query)}: ${reply.status} ${JSON.stringify(reply.body)}`);
        return undefined;
      }
      found.push(...(reply.body.works as Array<{ workId: string }>).map((w) => w.workId));
      cursor = reply.body.nextCursor ?? undefined;
      if (!cursor) return found;
    }
    this.find("search", `${JSON.stringify(query)} did not finish in 200 pages`);
    return found;
  }

  private async checkListsAndSearch(): Promise<void> {
    const visibleWorks = this.works.filter((w) => this.visible(w));
    // Tag search (exact) for tags that are in use and one that is not.
    const used = [...new Set(this.works.flatMap((w) => w.tags))];
    for (const tag of [...used.slice(0, 2), this.pick(TAGS)]) {
      const found = await this.searchAll({ q: tag, tagMode: "true", exact: "true" });
      if (!found) continue;
      const want = visibleWorks.filter((w) => w.tags.some((t) => t.toLowerCase() === tag.toLowerCase()))
        .map((w) => w.id).sort();
      if (JSON.stringify([...found].sort()) !== JSON.stringify(want)) {
        this.find("search", `tag ${tag}: ${found.length} found, model ${want.length}`);
      }
    }
    // A title search that names a non-public work must not find it.
    const hiddenOnes = this.works.filter((w) => !w.deleted && !this.visible(w)).slice(-3);
    for (const work of [...hiddenOnes, ...visibleWorks.slice(-1)]) {
      const found = await this.searchAll({ q: work.token });
      if (!found) continue;
      const want = this.visible(work) ? [work.id] : [];
      if (JSON.stringify(found) !== JSON.stringify(want)) {
        this.find(this.visible(work) ? "search" : "leak", `title search ${work.token}: ${JSON.stringify(found)} vs ${JSON.stringify(want)}`);
      }
    }
    // The newest page.
    const latest = await this.api("latest", "GET", "/works/latest");
    if (latest.status === 200) {
      const want = [...visibleWorks].sort((a, b) => b.postedAt - a.postedAt || b.id.localeCompare(a.id))
        .slice(0, 25).map((w) => w.id);
      const got = (latest.body.works as Array<{ workId: string }>).map((w) => w.workId);
      if (JSON.stringify([...got].sort()) !== JSON.stringify([...want].sort())) {
        this.find("latest", `newest page ${got.length} vs model ${want.length}: missing ${want.filter((id) => !got.includes(id)).slice(0, 5)}, extra ${got.filter((id) => !want.includes(id)).slice(0, 5)}`);
      }
    }
    // An author's public list, and the author's own list.
    const author = this.pick(this.users.filter((u) => this.works.some((w) => w.author === u)));
    if (author) {
      const pub: string[] = [];
      let cursor: string | undefined;
      for (let page = 0; page < 50; page++) {
        const reply: ApiReply = await this.api("author-works", "GET", `/users/${author.id}/works`, undefined, { query: { cursor } });
        if (reply.status !== 200) { this.find("author", `${reply.status}`); break; }
        pub.push(...(reply.body.works as Array<{ workId: string }>).map((w) => w.workId));
        cursor = reply.body.nextCursor ?? undefined;
        if (!cursor) break;
      }
      const want = this.works.filter((w) => w.author === author && this.visible(w)).map((w) => w.id).sort();
      if (JSON.stringify([...pub].sort()) !== JSON.stringify(want)) {
        this.find(pub.some((id) => !want.includes(id)) ? "leak" : "author", `author ${author.index} public list ${pub.length} vs model ${want.length}`);
      }
      const own: string[] = [];
      cursor = undefined;
      for (let page = 0; page < 50; page++) {
        const reply: ApiReply = await this.api("me-works", "GET", "/me/works", author, { query: { cursor } });
        if (reply.status !== 200) { this.find("author", `me/works ${reply.status}`); break; }
        own.push(...(reply.body.works as Array<{ workId: string }>).map((w) => w.workId));
        cursor = reply.body.nextCursor ?? undefined;
        if (!cursor) break;
      }
      const ownWant = this.works.filter((w) => w.author === author && !w.deleted).map((w) => w.id).sort();
      if (JSON.stringify([...own].sort()) !== JSON.stringify(ownWant)) {
        this.find("author", `author ${author.index} own list ${own.length} vs model ${ownWant.length}`);
      }
    }
    this.count("check:lists");
  }

  /** Every work in the bookmark-ranking index sorts by its bookmark count,
   * and no work's index keys disagree (scripts/repair-work-index-keys.ts). */
  private async checkRankingIndexInvariant(): Promise<void> {
    let cursor: Record<string, unknown> | undefined;
    let drift = 0;
    let first = "";
    do {
      // Whichever ranking index this stage has (lean or legacy): the sort key
      // from the index, the count from the table.
      const page = await this.indexes.queryPlazaIndex("ranking", {
        KeyConditionExpression: "gsi2pk = :pk",
        ExpressionAttributeValues: { ":pk": "BOOKMARK_RANKING" },
        ...(cursor ? { ExclusiveStartKey: cursor } : {}),
      });
      const works = await this.indexes.readWorksById(
        page.items.map((entry) => entry.workId ?? ""), { consistent: true });
      for (const entry of page.items) {
        const work = works.get(entry.workId ?? "");
        if (!work || entry.gsi2sk !== work.bookmarkCount) {
          drift++;
          first ||= `${entry.workId}: gsi2sk ${entry.gsi2sk}, bookmarkCount ${work?.bookmarkCount}, hidden ${work?.moderationHidden === true}`;
        }
      }
      cursor = page.lastEvaluatedKey;
    } while (cursor);
    if (drift) this.find("gsi2-drift", `${drift} works sort by a stale count; first ${first}`);
    const { inspectWorkIndexKeys } = await import("../../scripts/repair-work-index-keys");
    const { unmarshall } = await import("@aws-sdk/util-dynamodb");
    let start: unknown;
    do {
      const page = await this.deps.plaza.dynamo("Scan", {
        TableName: this.deps.plaza.tableName, ExclusiveStartKey: start,
        FilterExpression: "itemType = :work", ExpressionAttributeValues: { ":work": { S: "WORK" } },
      });
      for (const raw of page.Items ?? []) {
        for (const finding of inspectWorkIndexKeys(unmarshall(raw))) {
          this.find("index-keys", `${finding.pk}: ${finding.kind} (${finding.detail})`);
        }
      }
      start = page.LastEvaluatedKey;
    } while (start);
    this.count("check:index");
  }

  /** Item sizes by type in the table at the end of the run, and the size the
   * retired statistics batch's precomputed Top 50 item would have. */
  async itemSizes() {
    // Items without an itemType are told apart by the start of their key.
    const byType = new Map<string, { sizes: number[]; withTtl: number }>();
    let start: unknown;
    do {
      const page = await this.deps.plaza.dynamo("Scan", {
        TableName: this.deps.plaza.tableName, ExclusiveStartKey: start,
      });
      for (const item of page.Items ?? []) {
        const type = item.itemType?.S ?? `(none) ${String(item.pk?.S ?? "").split("#")[0]}`;
        const entry = byType.get(type) ?? { sizes: [], withTtl: 0 };
        entry.sizes.push(dynamoItemSize(item));
        if (item.ttl?.N !== undefined) entry.withTtl++;
        byType.set(type, entry);
      }
      start = page.LastEvaluatedKey;
    } while (start);
    const sizes = Object.fromEntries([...byType].sort().map(([type, { sizes: list, withTtl }]) => [type, {
      count: list.length,
      withTtl,
      averageBytes: Math.round(list.reduce((a, b) => a + b, 0) / list.length),
      maxBytes: Math.max(...list),
    }]));
    const entries = Array.from({ length: 50 }, (_, i) => ({
      M: { workId: { S: `s${String(i).padStart(10, "0")}` }, score: { N: String(1_000_000 - i) } },
    }));
    const snapshot = dynamoItemSize({
      pk: { S: "RANKINGSNAPSHOT#MONTHLY" }, sk: { S: "META" }, itemType: { S: "RANKING_SNAPSHOT" },
      period: { S: "monthly" }, windowId: { S: "202701" }, entries: { L: entries },
      computedAt: { S: new Date(0).toISOString() },
    });
    return { byType: sizes, rankingSnapshotTop50Bytes: snapshot };
  }

  summary() {
    return {
      scale: this.deps.scale,
      seed: this.deps.seed,
      users: this.users.length,
      works: this.works.length,
      visibleWorks: this.works.filter((w) => this.visible(w)).length,
      activeBookmarks: this.works.reduce((n, w) => n + w.bookmarks.size, 0),
      counts: Object.fromEntries([...this.counts].sort()),
      youtubeCalls: Object.fromEntries(Object.entries(this.deps.plaza.youtube.calls
        .reduce<Record<string, number>>((n, c) => ({ ...n, [c.method]: (n[c.method] ?? 0) + 1 }), {}))),
      youtubeStandardQuotaUnits: this.deps.plaza.youtube.standardQuotaUnits(),
      streamDelivered: this.deps.plaza.delivered,
      findings: this.findings,
    };
  }
}
