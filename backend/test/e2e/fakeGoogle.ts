// Local stand-ins for the Google services the plaza backend calls. Nothing
// here is used by the deployed Lambda: the harness (localPlaza.ts) routes the
// production code's own `fetch` calls here instead of to Google.
import { createHash, createSign, generateKeyPairSync, randomBytes } from "node:crypto";
import { deflateSync } from "node:zlib";

const b64url = (data: Buffer | string) => Buffer.from(data).toString("base64url");

export interface MintClaims {
  sub: string;
  email?: string;
  emailVerified?: boolean;
  nonce?: string;
  /** Seconds since the epoch; defaults to now. */
  iat?: number;
  lifetimeSeconds?: number;
  audience?: string;
  issuer?: string;
}

/** Signs Google-shaped OpenID Connect ID tokens with a key only this process has. */
export class LocalGoogleIdentity {
  readonly kid = "local-" + randomBytes(6).toString("hex");
  private readonly keys = generateKeyPairSync("rsa", { modulusLength: 2048 });
  readonly publicKeyPem = this.keys.publicKey.export({ type: "spki", format: "pem" }).toString();

  constructor(readonly clientId: string) {}

  mint(claims: MintClaims): string {
    const iat = claims.iat ?? Math.floor(Date.now() / 1000);
    const payload = {
      iss: claims.issuer ?? "https://accounts.google.com",
      aud: claims.audience ?? this.clientId,
      azp: claims.audience ?? this.clientId,
      sub: claims.sub,
      iat,
      exp: iat + (claims.lifetimeSeconds ?? 3600),
      ...(claims.email ? { email: claims.email, email_verified: claims.emailVerified ?? true } : {}),
      ...(claims.nonce ? { nonce: claims.nonce } : {}),
    };
    const head = b64url(JSON.stringify({ alg: "RS256", kid: this.kid, typ: "JWT" }));
    const body = b64url(JSON.stringify(payload));
    const signer = createSign("RSA-SHA256");
    signer.update(`${head}.${body}`);
    return `${head}.${body}.${signer.sign(this.keys.privateKey).toString("base64url")}`;
  }
}

export interface FakeResponse {
  status: number;
  headers?: Record<string, string>;
  body?: string | Buffer;
}

export interface FakeRequest {
  method: string;
  url: URL;
  headers: Record<string, string>;
  body: Buffer;
}

interface Channel { channelId: string; title: string; avatarUrl: string }

export interface FakeVideo {
  id: string;
  channelId: string;
  publishedAt: string;
  title: string;
  privacyStatus: "public" | "unlisted" | "private";
  publishAt?: string;
  likeCount: number;
  commentCount: number;
  /** Returned by videos.batchGetStats only when set (it is often hidden). */
  viewCount?: number;
  bytes: number;
  deleted?: boolean;
}

/**
 * Standard-bucket quota units per call (YouTube Data API v3 quota table).
 * videos.insert and videos.batchGetStats have their own buckets (spec 29,
 * chapter 10) and are counted separately.
 */
const STANDARD_QUOTA_UNITS: Record<string, number> = {
  "videos.list": 1, "channels.list": 1, "videos.delete": 50, "commentThreads.list": 1,
};

/**
 * In-memory YouTube Data API v3 (videos.list/insert/delete, channels.list,
 * batchGetStats, commentThreads) with the access-token and API-key rules the
 * backend relies on: an access token sees its own private videos, an API key
 * sees only public and unlisted ones.
 */
export class FakeYouTube {
  readonly channels = new Map<string, Channel>(); // access token -> channel
  readonly videos = new Map<string, FakeVideo>();
  readonly calls: { method: string; auth: "token" | "key" | "none"; ids?: string }[] = [];
  private readonly uploads = new Map<string, { token: string; total: number; received: Buffer[]; meta: any }>();
  /** Shifts `publishedAt` of the next uploaded video (to test VIDEO_NOT_RECENT). */
  nextUploadPublishedAt?: string;
  /** oEmbed answers 503 for every video (an outage: no answer is trusted). */
  oembedDown = false;
  /** Videos oEmbed answers 503 for. */
  readonly oembedFailures = new Set<string>();
  /** videos.batchGetStats answers 503 (an outage of the statistics bucket). */
  statsDown = false;

  /** Units of the default 10,000/day bucket the calls so far would use. */
  standardQuotaUnits(): number {
    return this.calls.reduce((sum, c) => sum + (STANDARD_QUOTA_UNITS[c.method] ?? 0), 0);
  }

  count(method: string): number {
    return this.calls.filter((c) => c.method === method).length;
  }

  /** Links [accessToken] to a channel; linking again renames it (and, with
   * [avatarUrl], changes its icon). */
  linkChannel(accessToken: string, channelId: string, title: string, avatarUrl?: string): void {
    this.channels.set(accessToken, {
      channelId, title, avatarUrl: avatarUrl ?? `https://yt3.ggpht.com/local/${channelId}`,
    });
  }

  /** Adds a video as if it had been uploaded (for backend-only scenarios). */
  addVideo(video: Partial<FakeVideo> & { id: string; channelId: string }): FakeVideo {
    const v: FakeVideo = {
      publishedAt: new Date().toISOString(), title: `Video ${video.id}`,
      privacyStatus: "unlisted", likeCount: 0, commentCount: 0, bytes: 0, ...video,
    };
    this.videos.set(v.id, v);
    return v;
  }

  private static newId(): string {
    return randomBytes(9).toString("base64url").slice(0, 11);
  }

  private resource(v: FakeVideo) {
    return {
      kind: "youtube#video", id: v.id,
      snippet: {
        channelId: v.channelId, publishedAt: v.publishedAt, title: v.title,
        thumbnails: { default: { url: `https://i.ytimg.com/vi/${v.id}/default.jpg` },
          high: { url: `https://i.ytimg.com/vi/${v.id}/hqdefault.jpg` } },
      },
      status: { privacyStatus: v.privacyStatus, ...(v.publishAt ? { publishAt: v.publishAt } : {}) },
      statistics: { likeCount: String(v.likeCount), commentCount: String(v.commentCount) },
    };
  }

  handle(req: FakeRequest): FakeResponse {
    const path = req.url.pathname;
    const bearer = req.headers["authorization"]?.replace(/^Bearer\s+/i, "");
    const key = req.url.searchParams.get("key");
    const auth: "token" | "key" | "none" = bearer ? "token" : key ? "key" : "none";
    const channel = bearer ? this.channels.get(bearer) : undefined;
    const json = (status: number, body: unknown): FakeResponse => ({
      status, headers: { "content-type": "application/json; charset=UTF-8" }, body: JSON.stringify(body),
    });
    const unauthorized = () => json(401, { error: { code: 401, status: "UNAUTHENTICATED" } });

    // oEmbed (www.youtube.com, no key, no quota): 404 for a video that does
    // not exist, 401 for a private one, 200 otherwise.
    if (req.url.hostname === "www.youtube.com" && path === "/oembed") {
      const watch = new URL(req.url.searchParams.get("url") ?? "", "https://www.youtube.com");
      const id = watch.searchParams.get("v") ?? "";
      this.calls.push({ method: "oembed", auth, ids: id });
      if (this.oembedDown || this.oembedFailures.has(id)) {
        return { status: 503, headers: { "content-type": "text/plain" }, body: "Service Unavailable" };
      }
      const v = this.videos.get(id);
      if (!v || v.deleted) return { status: 404, headers: { "content-type": "text/plain" }, body: "Not Found" };
      if (v.privacyStatus === "private") {
        return { status: 401, headers: { "content-type": "text/plain" }, body: "Unauthorized" };
      }
      return json(200, { type: "video", title: v.title, provider_name: "YouTube" });
    }
    if (path === "/youtube/v3/videos" && req.method === "GET") {
      const ids = (req.url.searchParams.get("id") ?? "").split(",").filter(Boolean);
      this.calls.push({ method: "videos.list", auth, ids: ids.join(",") });
      if (auth === "none" || (bearer && !channel)) return unauthorized();
      const items = ids.map((id) => this.videos.get(id)).filter((v): v is FakeVideo => !!v && !v.deleted)
        .filter((v) => (v.privacyStatus !== "private") || channel?.channelId === v.channelId)
        .map((v) => this.resource(v));
      return json(200, { kind: "youtube#videoListResponse", items });
    }
    if (path === "/youtube/v3/videos:batchGetStats") {
      const ids = (req.url.searchParams.get("id") ?? "").split(",").filter(Boolean);
      this.calls.push({ method: "videos.batchGetStats", auth, ids: ids.join(",") });
      if (this.statsDown) return json(503, { error: { code: 503, status: "UNAVAILABLE" } });
      const items = ids.map((id) => this.videos.get(id))
        .filter((v): v is FakeVideo => !!v && !v.deleted && v.privacyStatus !== "private")
        .map((v) => ({ id: v.id, statistics: {
          ...(v.viewCount !== undefined ? { viewCount: String(v.viewCount) } : {}),
          likeCount: String(v.likeCount), commentCount: String(v.commentCount),
        } }));
      return json(200, { items, summary: {} });
    }
    if (path === "/youtube/v3/videos" && req.method === "DELETE") {
      const id = req.url.searchParams.get("id") ?? "";
      this.calls.push({ method: "videos.delete", auth, ids: id });
      if (!channel) return unauthorized();
      const v = this.videos.get(id);
      if (!v || v.deleted) return json(404, { error: { code: 404, status: "NOT_FOUND" } });
      if (v.channelId !== channel.channelId) return json(403, { error: { code: 403, status: "PERMISSION_DENIED" } });
      v.deleted = true;
      return { status: 204 };
    }
    if (path === "/youtube/v3/channels") {
      this.calls.push({ method: "channels.list", auth });
      if (!channel) return unauthorized();
      return json(200, { items: [{ id: channel.channelId, snippet: {
        title: channel.title, thumbnails: { default: { url: channel.avatarUrl } } } }] });
    }
    if (path === "/youtube/v3/commentThreads") {
      this.calls.push({ method: "commentThreads.list", auth });
      return json(200, { items: [] });
    }
    if (path === "/upload/youtube/v3/videos" && req.method === "POST") {
      this.calls.push({ method: "videos.insert", auth });
      if (!channel) return unauthorized();
      const total = Number(req.headers["x-upload-content-length"] ?? "0");
      const id = randomBytes(12).toString("hex");
      this.uploads.set(id, { token: bearer!, total, received: [],
        meta: JSON.parse(req.body.toString("utf8") || "{}") });
      return { status: 200, headers: {
        location: `https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&upload_id=${id}`,
      } };
    }
    if (path === "/upload/youtube/v3/videos" && req.method === "PUT") {
      const upload = this.uploads.get(req.url.searchParams.get("upload_id") ?? "");
      if (!upload || upload.token !== bearer) return unauthorized();
      const range = req.headers["content-range"] ?? "";
      if (!range.startsWith("bytes */")) upload.received.push(req.body);
      const have = upload.received.reduce((n, b) => n + b.length, 0);
      if (have < upload.total) {
        return { status: 308, headers: have > 0 ? { range: `bytes=0-${have - 1}` } : {} };
      }
      const meta = upload.meta ?? {};
      const v = this.addVideo({
        id: FakeYouTube.newId(),
        channelId: this.channels.get(upload.token)!.channelId,
        title: meta.snippet?.title ?? "Untitled",
        privacyStatus: meta.status?.privacyStatus ?? "private",
        publishAt: meta.status?.publishAt,
        publishedAt: this.nextUploadPublishedAt ?? new Date().toISOString(),
        bytes: have,
      });
      this.nextUploadPublishedAt = undefined;
      return json(200, this.resource(v));
    }
    if (req.url.hostname === "i.ytimg.com" || req.url.hostname === "yt3.ggpht.com") {
      return { status: 200, headers: { "content-type": "image/png" }, body: solidPng(path, 320, 180) };
    }
    return json(404, { error: { code: 404, message: `fake YouTube has no ${req.method} ${path}` } });
  }
}

/** A small one-colour PNG whose colour comes from [seed] (thumbnails, avatars). */
export function solidPng(seed: string, width: number, height: number): Buffer {
  const [r, g, b] = createHash("sha256").update(seed).digest();
  const row = Buffer.alloc(1 + width * 3);
  for (let x = 0; x < width; x++) row.set([r, g, b], 1 + x * 3);
  const raw = Buffer.concat(Array.from({ length: height }, () => row));
  const crcTable = Array.from({ length: 256 }, (_, n) => {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    return c >>> 0;
  });
  const crc = (buf: Buffer) => {
    let c = 0xffffffff;
    for (const byte of buf) c = crcTable[(c ^ byte) & 0xff] ^ (c >>> 8);
    return (c ^ 0xffffffff) >>> 0;
  };
  const chunk = (type: string, data: Buffer) => {
    const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
    const body = Buffer.concat([Buffer.from(type, "ascii"), data]);
    const sum = Buffer.alloc(4); sum.writeUInt32BE(crc(body));
    return Buffer.concat([len, body, sum]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0); ihdr.writeUInt32BE(height, 4);
  ihdr.set([8, 2, 0, 0, 0], 8);
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk("IHDR", ihdr), chunk("IDAT", deflateSync(raw)), chunk("IEND", Buffer.alloc(0))]);
}

/** Every FCM HTTP v1 send the backend made, decoded. */
export class FcmCapture {
  readonly messages: { projectId: string; message: any }[] = [];
  /** Tokens FCM should answer UNREGISTERED for. */
  readonly unregistered = new Set<string>();

  handle(req: FakeRequest): FakeResponse {
    const match = /^\/v1\/projects\/([^/]+)\/messages:send$/.exec(req.url.pathname);
    if (!match || req.method !== "POST") return { status: 404 };
    const message = JSON.parse(req.body.toString("utf8")).message;
    this.messages.push({ projectId: match[1], message });
    if (this.unregistered.has(message.token)) {
      return { status: 404, headers: { "content-type": "application/json" }, body: JSON.stringify({
        error: { code: 404, status: "NOT_FOUND", details: [{
          "@type": "type.googleapis.com/google.firebase.fcm.v1.FcmError", errorCode: "UNREGISTERED" }] } }) };
    }
    return { status: 200, headers: { "content-type": "application/json" },
      body: JSON.stringify({ name: `projects/${match[1]}/messages/${randomBytes(4).toString("hex")}` }) };
  }
}

/** Every Resend e-mail the moderation worker sent. */
export class MailCapture {
  readonly mails: { from: string; to: string[]; subject: string; text: string; apiKey?: string }[] = [];

  handle(req: FakeRequest): FakeResponse {
    if (req.url.pathname !== "/emails" || req.method !== "POST") return { status: 404 };
    const body = JSON.parse(req.body.toString("utf8"));
    this.mails.push({ ...body, apiKey: req.headers["authorization"]?.replace(/^Bearer\s+/, "") });
    return { status: 200, headers: { "content-type": "application/json" },
      body: JSON.stringify({ id: randomBytes(8).toString("hex") }) };
  }
}

/**
 * Google's OAuth token endpoint for refresh tokens (the production run's
 * sign-in): returns an access token and an ID token for the registered
 * account. The client authenticates with HTTP Basic or with client_id and
 * client_secret in the body, like Google accepts.
 */
export class FakeOAuth {
  readonly accounts = new Map<string, { sub: string; email: string; accessToken: string; scope: string }>();
  readonly requests: { basic: boolean }[] = [];

  constructor(readonly identity: LocalGoogleIdentity, readonly clientSecret: string) {}

  handle(req: FakeRequest): FakeResponse {
    if (req.url.pathname !== "/token" || req.method !== "POST") return { status: 404 };
    const form = new URLSearchParams(req.body.toString("utf8"));
    const basic = req.headers["authorization"]?.startsWith("Basic ")
      ? Buffer.from(req.headers["authorization"].slice(6), "base64").toString("utf8") : undefined;
    const [clientId, secret] = basic ? basic.split(":") : [form.get("client_id"), form.get("client_secret")];
    this.requests.push({ basic: Boolean(basic) });
    const json = (status: number, body: unknown): FakeResponse => ({
      status, headers: { "content-type": "application/json" }, body: JSON.stringify(body) });
    if (clientId !== this.identity.clientId || secret !== this.clientSecret) {
      return json(401, { error: "invalid_client" });
    }
    const account = this.accounts.get(form.get("refresh_token") ?? "");
    if (form.get("grant_type") !== "refresh_token" || !account) return json(400, { error: "invalid_grant" });
    return json(200, {
      access_token: account.accessToken, expires_in: 3599, token_type: "Bearer", scope: account.scope,
      id_token: this.identity.mint({ sub: account.sub, email: account.email }),
    });
  }
}
