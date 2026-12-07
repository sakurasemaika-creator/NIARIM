// People and places of the local Work Plaza: signed-in accounts with a linked
// YouTube channel, a post made the way the app makes it (reserve -> upload
// to YouTube -> register), and a look at every place a work can appear.
import { randomBytes } from "node:crypto";
import type { LocalPlaza } from "./localPlaza";
import type { MintClaims } from "./fakeGoogle";

export interface Reply { status: number; json: any; text: string }

export class Actor {
  id = "";
  constructor(
    readonly plaza: LocalPlaza,
    readonly name: string,
    readonly sub: string,
    readonly email: string,
    readonly youtubeToken: string,
    readonly channelId: string,
  ) {}

  auth(extra: Omit<MintClaims, "sub"> = {}): string {
    return this.plaza.bearer(this.sub, { email: this.email, ...extra });
  }

  get(path: string): Promise<Reply> { return this.plaza.call("GET", path, { auth: this.auth() }); }
  post(path: string, body?: unknown): Promise<Reply> {
    return this.plaza.call("POST", path, { auth: this.auth(), body: body ?? {} });
  }
  patch(path: string, body: unknown): Promise<Reply> { return this.plaza.call("PATCH", path, { auth: this.auth(), body }); }
  put(path: string, body: unknown): Promise<Reply> { return this.plaza.call("PUT", path, { auth: this.auth(), body }); }
  del(path: string, body?: unknown): Promise<Reply> {
    return this.plaza.call("DELETE", path, { auth: this.auth(), body });
  }
}

/** Signs a Google account in (the first call creates the NIARIM account). */
export async function signIn(plaza: LocalPlaza, name: string): Promise<Actor> {
  const suffix = randomBytes(4).toString("hex");
  const a = new Actor(plaza, name, `google-${name}-${suffix}`, `${name}.${suffix}@example.test`,
    `ya29.local-${name}-${suffix}`, `UC${name}${suffix}`.padEnd(24, "x").slice(0, 24));
  plaza.youtube.linkChannel(a.youtubeToken, a.channelId, `${name} ${suffix} channel`);
  const me = await a.get("/me/works");
  if (me.status !== 200) throw new Error(`sign-in ${name}: ${me.status} ${me.text}`);
  a.id = me.json.authorId;
  return a;
}

export interface PostOptions {
  title?: string;
  description?: string;
  privacyStatus?: "public" | "unlisted" | "private";
  scheduledPublishAt?: string;
  isNiarimPublished?: boolean;
  isShort?: boolean;
  containsGenerativeAiImageOrVideo?: boolean;
  /** false = the older app's path without a reservation. */
  reserve?: boolean;
  /** Overrides the YouTube publishedAt of the uploaded video. */
  publishedAt?: string;
  requestId?: string;
}

export interface Posted {
  reservation?: Reply;
  register: Reply;
  workId: string;
}

/**
 * Posts like the app: POST /me/post-reservations, resumable upload to
 * YouTube (the fake, through the same fetch the app's HTTP client would hit),
 * then POST /works with the reservation.
 */
export async function post(a: Actor, options: PostOptions = {}): Promise<Posted> {
  let reservationId: string | undefined;
  let reservation: Reply | undefined;
  if (options.reserve !== false) {
    reservation = await a.post("/me/post-reservations",
      { requestId: options.requestId ?? randomBytes(8).toString("hex") });
    if (reservation.status !== 201) return { reservation, register: reservation, workId: "" };
    reservationId = reservation.json.reservationId;
  }
  const videoId = await upload(a, {
    title: options.title ?? `${a.name} work`,
    privacyStatus: options.privacyStatus ?? "unlisted",
    publishAt: options.scheduledPublishAt,
    publishedAt: options.publishedAt,
  });
  const register = await a.post("/works", {
    youtubeVideoId: videoId,
    youtubeAccessToken: a.youtubeToken,
    ...(reservationId ? { reservationId } : {}),
    ...(options.title ? { title: options.title } : {}),
    description: options.description ?? "",
    isShort: options.isShort ?? false,
    isNiarimPublished: options.isNiarimPublished ?? true,
    containsGenerativeAiImageOrVideo: options.containsGenerativeAiImageOrVideo ?? false,
    ...(options.scheduledPublishAt ? { scheduledPublishAt: options.scheduledPublishAt } : {}),
    projectFps: 12, projectFrameCount: 24, projectWorkSeconds: 600,
    projectCanvasWidth: 1920, projectCanvasHeight: 1080,
  });
  return { reservation, register, workId: videoId };
}

/** The app's resumable upload (session + one PUT), against the fake YouTube. */
export async function upload(a: Actor, video: {
  title: string; privacyStatus: string; publishAt?: string; publishedAt?: string;
}): Promise<string> {
  if (video.publishedAt) a.plaza.youtube.nextUploadPublishedAt = video.publishedAt;
  const bytes = Buffer.from("local test video " + randomBytes(16).toString("hex"));
  const session = await fetch(
    "https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status", {
      method: "POST",
      headers: {
        authorization: `Bearer ${a.youtubeToken}`,
        "content-type": "application/json; charset=UTF-8",
        "x-upload-content-length": String(bytes.length),
        "x-upload-content-type": "video/mp4",
      },
      body: JSON.stringify({
        snippet: { title: video.title },
        status: { privacyStatus: video.privacyStatus, containsSyntheticMedia: false,
          selfDeclaredMadeForKids: false, ...(video.publishAt ? { publishAt: video.publishAt } : {}) },
      }),
    });
  const location = session.headers.get("location");
  if (session.status !== 200 || !location) throw new Error(`upload session ${session.status}`);
  const put = await fetch(location, {
    method: "PUT",
    headers: { authorization: `Bearer ${a.youtubeToken}`, "content-type": "video/mp4",
      "content-range": `bytes 0-${bytes.length - 1}/${bytes.length}` },
    body: bytes,
  });
  if (put.status !== 200) throw new Error(`upload ${put.status}`);
  return ((await put.json()) as { id: string }).id;
}

/** Where a work shows up, for one reader (undefined = signed out). */
export interface Presence {
  latest: boolean;
  searchTitle: boolean;
  searchTag?: boolean;
  authorPage: boolean;
  rankingAll: boolean;
  rankingBookmarks: boolean;
  rankingReposts: boolean;
  rankingPeriods: Record<string, boolean>;
  rankingVisibility: boolean;
  metadata: number;
  playback: string;
}

const PERIODS = ["daily", "weekly", "monthly", "yearly"] as const;

export async function presence(
  plaza: LocalPlaza, work: { workId: string; authorId: string; title: string; tag?: string },
  reader?: Actor,
): Promise<Presence> {
  const call = (path: string) => plaza.call("GET", path, reader ? { auth: reader.auth() } : {});
  const ids = (r: Reply) => new Set<string>((r.json?.works ?? []).map((w: any) => w.workId));
  const has = async (path: string) => {
    const r = await call(path);
    if (r.status !== 200) throw new Error(`${path}: ${r.status} ${r.text}`);
    return ids(r).has(work.workId);
  };
  const enc = encodeURIComponent;
  const periods: Record<string, boolean> = {};
  for (const p of PERIODS) periods[p] = await has(`/ranking/${p}`);
  const vis = await call(`/ranking/visibility?ids=${work.workId}`);
  return {
    latest: await has("/works/latest?limit=25"),
    searchTitle: await has(`/works/latest?limit=25&q=${enc(`"${work.title.toLowerCase()}"`)}`),
    ...(work.tag ? { searchTag: await has(`/works/latest?limit=25&tagMode=true&exact=true&q=${enc(work.tag)}`) } : {}),
    authorPage: await has(`/users/${work.authorId}/works?public=true`),
    rankingAll: await has("/ranking/all"),
    rankingBookmarks: await has("/ranking/bookmarks"),
    rankingReposts: await has("/ranking/reposts"),
    rankingPeriods: periods,
    rankingVisibility: vis.json?.visibility?.[work.workId] === true,
    metadata: (await call(`/works/${work.workId}/metadata`)).status,
    playback: (await call(`/works/${work.workId}/playback-status`)).json?.status,
  };
}

/** True when the work is in none of the public places for this reader. */
export function hiddenEverywhere(p: Presence): boolean {
  return !p.latest && !p.searchTitle && !p.searchTag && !p.authorPage && !p.rankingAll &&
    !p.rankingBookmarks && !p.rankingReposts && !Object.values(p.rankingPeriods).some(Boolean) && !p.rankingVisibility;
}

/** Puts a raw attribute on an item (for states only time or AWS produce). */
export async function setAttributes(plaza: LocalPlaza, key: { pk: string; sk: string },
  values: Record<string, unknown>): Promise<void> {
  const names: Record<string, string> = {};
  const vals: Record<string, unknown> = {};
  const sets: string[] = [];
  Object.entries(values).forEach(([k, v], i) => {
    names[`#a${i}`] = k;
    vals[`:v${i}`] = toAttr(v);
    sets.push(`#a${i} = :v${i}`);
  });
  await plaza.dynamo("UpdateItem", {
    TableName: plaza.tableName,
    Key: { pk: { S: key.pk }, sk: { S: key.sk } },
    UpdateExpression: `SET ${sets.join(", ")}`,
    ExpressionAttributeNames: names,
    ExpressionAttributeValues: vals,
  });
}

/** Puts a whole item (for records only Google can sign, such as an AdMob receipt). */
export async function putItem(plaza: LocalPlaza, item: Record<string, unknown>): Promise<void> {
  await plaza.dynamo("PutItem", {
    TableName: plaza.tableName,
    Item: Object.fromEntries(Object.entries(item).map(([k, v]) => [k, toAttr(v)])),
  });
}

export async function getItem(plaza: LocalPlaza, key: { pk: string; sk: string }): Promise<any> {
  const r = await plaza.dynamo("GetItem", {
    TableName: plaza.tableName, Key: { pk: { S: key.pk }, sk: { S: key.sk } }, ConsistentRead: true,
  });
  return r.Item ? fromAttrMap(r.Item) : undefined;
}

export async function queryPartition(plaza: LocalPlaza, pk: string): Promise<any[]> {
  const r = await plaza.dynamo("Query", {
    TableName: plaza.tableName, KeyConditionExpression: "pk = :pk",
    ExpressionAttributeValues: { ":pk": { S: pk } }, ConsistentRead: true,
  });
  return (r.Items ?? []).map(fromAttrMap);
}

export async function scanAll(plaza: LocalPlaza): Promise<any[]> {
  const out: any[] = [];
  let start: unknown;
  do {
    const r = await plaza.dynamo("Scan", { TableName: plaza.tableName, ExclusiveStartKey: start });
    out.push(...(r.Items ?? []).map(fromAttrMap));
    start = r.LastEvaluatedKey;
  } while (start);
  return out;
}

function toAttr(v: unknown): any {
  if (v === null) return { NULL: true };
  if (typeof v === "string") return { S: v };
  if (typeof v === "number") return { N: String(v) };
  if (typeof v === "boolean") return { BOOL: v };
  if (Array.isArray(v)) return { L: v.map(toAttr) };
  return { M: Object.fromEntries(Object.entries(v as object).map(([k, x]) => [k, toAttr(x)])) };
}

export function fromAttr(a: any): any {
  if ("S" in a) return a.S;
  if ("N" in a) return Number(a.N);
  if ("BOOL" in a) return a.BOOL;
  if ("NULL" in a) return null;
  if ("L" in a) return a.L.map(fromAttr);
  if ("M" in a) return fromAttrMap(a.M);
  if ("SS" in a) return a.SS;
  return a;
}

export function fromAttrMap(m: Record<string, any>): Record<string, any> {
  return Object.fromEntries(Object.entries(m).map(([k, v]) => [k, fromAttr(v)]));
}
