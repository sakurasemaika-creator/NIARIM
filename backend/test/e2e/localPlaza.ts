// A local copy of the Work Plaza backend: the real Lambda handlers from
// backend/src behind a small HTTP server, on DynamoDB Local, with the table,
// Lambda environment and stream filters taken from the CDK stack itself.
//
// Only the outside services are replaced, and only inside this process:
// - Google ID tokens: signed by LocalGoogleIdentity; google-auth-library's
//   certificate download is pointed at its public key (signature, audience,
//   issuer and expiry are still checked by the real library).
// - YouTube Data API, FCM and Resend: the production code's own `fetch` calls
//   are routed to FakeYouTube / FcmCapture / MailCapture.
// - SSM Parameter Store: a tiny local endpoint (AWS_ENDPOINT_URL_SSM).
// - DynamoDB Streams: the harness reads the local stream and calls the same
//   handlers the event source mappings call, with the same filters.
// Any other outside request fails, so a test can never reach AWS or Google.
import { createServer as createHttpServer, type IncomingMessage, type Server, type ServerResponse } from "node:http";
import { createServer as createHttpsServer } from "node:https";
import { connect as netConnect, type AddressInfo } from "node:net";
import type {
  APIGatewayProxyEventV2,
  APIGatewayProxyStructuredResultV2,
  DynamoDBRecord,
} from "aws-lambda";
import { FakeOAuth, FakeYouTube, FcmCapture, LocalGoogleIdentity, MailCapture, type FakeRequest, type FakeResponse, type MintClaims } from "./fakeGoogle";
import { matchesPattern, stackDefinitions } from "./stack";
// Types only: the sweep itself is imported once the environment is set.
import type { StatsSweepOptions, StatsSweepSummary } from "../../src/batch/statsSweep";

export interface LocalPlazaOptions {
  /** DynamoDB Local, e.g. http://127.0.0.1:8701 */
  dynamoEndpoint: string;
  /** HTTP port for the API (0 picks one). */
  apiPort?: number;
  /** HTTPS for the app: same API on this port with this certificate. */
  https?: { port: number; key: string; cert: string };
  /**
   * For the app's direct YouTube upload: an HTTPS server that answers as
   * www.googleapis.com (the certificate must name it) and an HTTP CONNECT
   * proxy that the app's test HttpOverrides send googleapis.com traffic to.
   */
  googleApis?: { port: number; proxyPort: number; key: string; cert: string };
  /** Test control endpoints (/__local/...) for clients that are not in this process. */
  controlPort?: number;
  /** Table name; a fresh one per run keeps runs apart on a shared DynamoDB Local. */
  tableName?: string;
  /** Moderator e-mail allowlist stored in the local SSM parameter. */
  adminEmails?: string[];
  /** Poll the stream in the background every N ms (for the app run). */
  streamPollMs?: number;
  /** Extra Lambda environment overrides (applied after the stack's). */
  environment?: Record<string, string>;
  /** Step of the index migration to build the table at (lib/plazaIndexLayout.ts);
   * default: NIARIM_PLAZA_INDEX_STAGE, else cdk.json. */
  indexStage?: number;
}

type ApiHandler = (event: APIGatewayProxyEventV2) => Promise<APIGatewayProxyStructuredResultV2>;
type StreamHandler = (event: { Records: DynamoDBRecord[] }) => Promise<{ batchItemFailures: { itemIdentifier: string }[] }>;

export const LOCAL_GOOGLE_CLIENT_ID = "niarim-local-e2e.apps.googleusercontent.com";
export const LOCAL_YOUTUBE_API_KEY = "local-youtube-api-key";
export const LOCAL_RESEND_KEY = "re_local_capture_only";
/** Hosts the app reaches directly (upload, thumbnails, avatars), served by the fake. */
export const GOOGLE_API_HOSTS = new Set(["www.googleapis.com", "youtube.googleapis.com", "i.ytimg.com", "yt3.ggpht.com"]);
// www.youtube.com: the oEmbed endpoint the daily status check asks.
const FAKE_HOSTS = new Set([
  ...GOOGLE_API_HOSTS, "www.youtube.com", "fcm.googleapis.com", "api.resend.com", "oauth2.googleapis.com",
]);

function isLocalHost(host: string): boolean {
  return host === "127.0.0.1" || host === "localhost" || host === "[::1]";
}

export class LocalPlaza {
  readonly google = new LocalGoogleIdentity(LOCAL_GOOGLE_CLIENT_ID);
  readonly youtube = new FakeYouTube();
  readonly fcm = new FcmCapture();
  readonly mail = new MailCapture();
  /** Google's token endpoint (refresh tokens), for the production-run dry run. */
  readonly oauth = new FakeOAuth(this.google, "local-client-secret");
  readonly ssm = new Map<string, string>();
  readonly streamFailures: { consumer: string; eventName?: string; itemType?: string; error: string }[] = [];
  /** Every API request through the wrapper (method, path, status), newest last. */
  readonly requests: { at: string; method: string; path: string; status: number }[] = [];
  /** Records delivered to each consumer (after the stack's filters). */
  readonly delivered: Record<string, number> = {};
  apiUrl = "";
  httpsUrl = "";
  controlUrl = "";
  tableName = "";

  private servers: Server[] = [];
  private originalFetch?: typeof fetch;
  private restorers: (() => void)[] = [];
  private shardIterators = new Map<string, string | null>();
  private streamArn?: string;
  private pollTimer?: NodeJS.Timeout;
  private draining?: Promise<number>;
  private apiHandler!: ApiHandler;
  private forgetYoutubeAnswers!: () => void;
  private consumers: { name: string; filters: unknown[]; handler: StreamHandler }[] = [];
  private accountErasure!: (event: unknown, context: { getRemainingTimeInMillis(): number }) => Promise<void>;
  private scheduledRelease!: () => Promise<void>;
  private youtubeStatusStep!: (now?: Date, apiKey?: string) => Promise<string>;
  private rankingSettlementStep!: (now?: Date) => Promise<string>;
  private statsSweepRun!: (options: StatsSweepOptions) => Promise<StatsSweepSummary>;
  private savedEnv: Record<string, string | undefined> = {};

  constructor(private readonly options: LocalPlazaOptions) {
    this.ssm.set("/niarim/moderation/resend-api-key", LOCAL_RESEND_KEY);
    // Production Lambdas carry only the parameter NAME
    // (YOUTUBE_API_KEY_PARAMETER, from the CDK stack environment below) and
    // read the key itself from SSM, so the dummy key must live in the local
    // SSM too. Seeding only the YOUTUBE_API_KEY environment variable is not
    // enough: youtubeApiKey() prefers the SSM path whenever a parameter
    // name is configured, and an unseeded local SSM made every YouTube
    // check answer YOUTUBE_NOT_CONFIGURED. The name is spelled out (like
    // the Resend parameter above) instead of imported, so this module does
    // not construct the production SSM client before the local endpoint is
    // in the environment; local-plaza-youtube-key.test.ts pins it to
    // YOUTUBE_API_KEY_PARAMETER in src/lib/youtubeApiKey.ts.
    this.ssm.set("/niarim/youtube/api-key", LOCAL_YOUTUBE_API_KEY);
  }

  async start(): Promise<this> {
    const defs = stackDefinitions(this.options.indexStage);
    this.tableName = this.options.tableName ?? `niarim-plaza-e2e-${Date.now()}`;
    if (this.options.adminEmails?.length) {
      this.ssm.set("/niarim/moderation/admin-emails", this.options.adminEmails.join(","));
    }

    // The control/SSM server starts first so its port can go into the env.
    const control = createHttpServer((req, res) => void this.onControl(req, res));
    await listen(control, this.options.controlPort ?? 0);
    this.servers.push(control);
    this.controlUrl = `http://127.0.0.1:${(control.address() as AddressInfo).port}`;

    // Production Lambda environment from the stack, then local endpoints.
    const env: Record<string, string> = {};
    for (const vars of Object.values(defs.environments)) {
      for (const [name, value] of Object.entries(vars)) {
        if (typeof value === "string") env[name] = value;
      }
    }
    Object.assign(env, {
      TABLE_NAME: this.tableName,
      GOOGLE_CLIENT_ID: LOCAL_GOOGLE_CLIENT_ID,
      YOUTUBE_API_KEY: LOCAL_YOUTUBE_API_KEY,
      AWS_REGION: "ap-northeast-1",
      AWS_DEFAULT_REGION: "ap-northeast-1",
      AWS_ACCESS_KEY_ID: "local",
      AWS_SECRET_ACCESS_KEY: "local",
      AWS_SESSION_TOKEN: "",
      AWS_EC2_METADATA_DISABLED: "true",
      AWS_ENDPOINT_URL_DYNAMODB: this.options.dynamoEndpoint,
      AWS_ENDPOINT_URL_SSM: this.controlUrl,
      // Any other AWS client goes nowhere.
      AWS_ENDPOINT_URL: "http://127.0.0.1:9",
      // The statistics sweep tries a failed YouTube call again at once.
      STATS_SWEEP_RETRY_DELAY_MS: "0",
      ...this.options.environment,
    });
    for (const [name, value] of Object.entries(env)) {
      this.savedEnv[name] = process.env[name];
      process.env[name] = value;
    }
    delete process.env.AWS_PROFILE;

    await this.patchOutsideServices();
    await this.createTable(defs.table);

    // Import the handlers only now: their AWS clients read the env at load.
    const api = await import("../../src/api/handler");
    const worker = await import("../../src/batch/moderationWorker");
    const erasure = await import("../../src/batch/accountErasure");
    const release = await import("../../src/batch/scheduledRelease");
    const statusCheck = await import("../../src/batch/youtubeStatusCheck");
    const settlement = await import("../../src/batch/rankingSettlement");
    const sweep = await import("../../src/batch/statsSweep");
    const { youtubeStatusCanaryVideoId } = await import("../../src/lib/youtubeStatus");
    this.apiHandler = api.handler as unknown as ApiHandler;
    // The tests change the fake YouTube between requests and expect the next
    // open to see it, so the five-minute playback answer cache starts empty
    // on every request here (its own test covers the cache).
    this.forgetYoutubeAnswers = (await import("../../src/api/routes/worksPlaybackStatus"))
      .clearPlaybackStatusCacheForTest;
    this.accountErasure = erasure.handler as any;
    this.scheduledRelease = release.handler;
    this.youtubeStatusStep = statusCheck.runYoutubeStatusCheckStep;
    this.rankingSettlementStep = settlement.runRankingSettlementStep;
    this.statsSweepRun = sweep.runStatsSweep;
    // The always-public reference video every status request carries.
    this.youtube.addVideo({
      id: youtubeStatusCanaryVideoId(), channelId: "UC_reference_channel", privacyStatus: "public",
      publishedAt: "2005-04-24T03:31:52.000Z",
    });
    const byFunction: Record<string, StreamHandler> = {
      "niarim-api": api.handler as unknown as StreamHandler,
      "niarim-moderation-worker": worker.handler as unknown as StreamHandler,
    };
    for (const consumer of defs.streamConsumers) {
      const handler = byFunction[consumer.functionName];
      if (!handler) throw new Error(`no local handler for stream consumer ${consumer.functionName}`);
      this.consumers.push({ name: consumer.functionName, filters: consumer.filters, handler });
    }

    const api1 = createHttpServer((req, res) => void this.onApi(req, res));
    await listen(api1, this.options.apiPort ?? 0);
    this.servers.push(api1);
    this.apiUrl = `http://127.0.0.1:${(api1.address() as AddressInfo).port}`;

    if (this.options.https) {
      const tls = createHttpsServer({ key: this.options.https.key, cert: this.options.https.cert },
        (req, res) => void this.onApi(req, res));
      await listen(tls, this.options.https.port);
      this.servers.push(tls);
      this.httpsUrl = `https://127.0.0.1:${this.options.https.port}`;
    }
    if (this.options.googleApis) {
      const g = this.options.googleApis;
      const tls = createHttpsServer({ key: g.key, cert: g.cert },
        (req, res) => void this.onGoogleApis(req, res));
      await listen(tls, g.port);
      this.servers.push(tls);
      const proxy = createHttpServer((_req, res) => { res.writeHead(405); res.end(); });
      proxy.on("connect", (req, socket, head) => {
        const [host] = (req.url ?? "").split(":");
        if (!GOOGLE_API_HOSTS.has(host)) {
          socket.end("HTTP/1.1 403 Forbidden\r\n\r\n");
          return;
        }
        const upstream = netConnect(g.port, "127.0.0.1", () => {
          socket.write("HTTP/1.1 200 Connection Established\r\n\r\n");
          if (head.length) upstream.write(head);
          upstream.pipe(socket);
          socket.pipe(upstream);
        });
        upstream.on("error", () => socket.destroy());
        socket.on("error", () => upstream.destroy());
      });
      await listen(proxy, g.proxyPort);
      this.servers.push(proxy);
    }

    if (this.options.streamPollMs) {
      const tick = async () => {
        try { await this.drain(); } catch (error) {
          this.streamFailures.push({ consumer: "poller", error: String(error) });
        }
        this.pollTimer = setTimeout(tick, this.options.streamPollMs);
      };
      this.pollTimer = setTimeout(tick, this.options.streamPollMs);
    }
    return this;
  }

  async stop(): Promise<void> {
    if (this.pollTimer) clearTimeout(this.pollTimer);
    await this.draining?.catch(() => undefined);
    await Promise.all(this.servers.map((s) => new Promise<void>((resolve) => {
      s.closeAllConnections?.();
      s.close(() => resolve());
    })));
    this.servers = [];
    await this.dynamo("DeleteTable", { TableName: this.tableName }).catch(() => undefined);
    for (const restore of this.restorers.reverse()) restore();
    this.restorers = [];
    for (const [name, value] of Object.entries(this.savedEnv)) {
      if (value === undefined) delete process.env[name];
      else process.env[name] = value;
    }
  }

  // ---------------------------------------------------------------- clients

  /** Mints an ID token for a Google account (`sub`) and returns its header. */
  bearer(sub: string, extra: Omit<MintClaims, "sub"> = {}): string {
    return `Bearer ${this.google.mint({ sub, ...extra })}`;
  }

  /** Calls the local API over HTTP (a real request through the wrapper). */
  async call(method: string, path: string, init: { auth?: string; body?: unknown; headers?: Record<string, string> } = {}) {
    const res = await (this.originalFetch ?? fetch)(this.apiUrl + path, {
      method,
      headers: {
        ...(init.auth ? { authorization: init.auth } : {}),
        ...(init.body !== undefined ? { "content-type": "application/json" } : {}),
        ...init.headers,
      },
      body: init.body === undefined ? undefined : JSON.stringify(init.body),
    });
    const text = await res.text();
    let json: any;
    try { json = text ? JSON.parse(text) : undefined; } catch { json = undefined; }
    return { status: res.status, json, text, headers: res.headers };
  }

  // --------------------------------------------------------------- batches

  /** One run of the account-erasure minute job (EventBridge rule). */
  async runAccountErasure(): Promise<void> {
    await this.accountErasure({}, { getRemainingTimeInMillis: () => 40_000 });
  }

  /** One run of the scheduled-release minute job. */
  async runScheduledRelease(): Promise<void> {
    await this.scheduledRelease();
  }

  /**
   * One whole daily YouTube status check pass, as the minute ticks would run
   * it (one page per tick, ticks one minute apart from `start`). `start`
   * defaults to 04:00 JST of a JST day after the latest pass. At most
   * `maxTicks` ticks run (a pass over N plaza works takes about N / 49).
   */
  async runYoutubeStatusCheck(start?: Date, maxTicks = 200): Promise<string[]> {
    let now = start ?? this.nextStatusCheckMorning();
    const outcomes: string[] = [];
    for (let tick = 0; tick < maxTicks; tick++) {
      const outcome = await this.youtubeStatusStep(now, LOCAL_YOUTUBE_API_KEY);
      outcomes.push(outcome);
      if (outcome !== "checked") break;
      const state = await this.dynamo("GetItem", {
        TableName: this.tableName,
        Key: { pk: { S: "BATCHSTATE#YOUTUBE_STATUS" }, sk: { S: "META" } },
        ConsistentRead: true,
      }) as { Item?: { stage?: { S?: string } } };
      if (state.Item?.stage?.S === "done") break;
      now = new Date(now.getTime() + 60_000);
    }
    return outcomes;
  }

  /**
   * The ranking-mission settlement as the minute ticks run it (one step per
   * tick, ticks one minute apart from `start`), until a tick finds nothing
   * to do. Returns the outcome of every tick.
   */
  async runRankingSettlement(start: Date, maxTicks = 40): Promise<string[]> {
    const outcomes: string[] = [];
    for (let tick = 0; tick < maxTicks; tick++) {
      const outcome = await this.rankingSettlementStep(new Date(start.getTime() + tick * 60_000));
      outcomes.push(outcome);
      if (outcome === "idle") break;
    }
    return outcomes;
  }

  /**
   * The hourly statistics sweep at `now`: runs one after another as the
   * Lambda chains them, until no due work or unfinished table walk is left
   * (at most `maxRuns`). The pace is lifted so a run never waits; the units
   * each run used are in its summary. Returns every run's summary.
   */
  async runStatsSweep(now: Date, maxRuns = 20): Promise<StatsSweepSummary[]> {
    const summaries: StatsSweepSummary[] = [];
    for (let link = 0; link < maxRuns; link++) {
      const summary = await this.statsSweepRun({
        now, chain: false, chainLink: link,
        pace: { tableReadPerSecond: 1e9, tableWritePerSecond: 1e9, indexWritePerSecond: 1e9 },
      });
      summaries.push(summary);
      if (summary.leaseBusy || !(summary.backlog || summary.passPending)) break;
    }
    return summaries;
  }

  /** One tick of the ranking-mission settlement at `now`. */
  rankingSettlementTick(now: Date): Promise<string> {
    return this.rankingSettlementStep(now);
  }

  private statusCheckDays = 0;

  private nextStatusCheckMorning(): Date {
    // 04:00 JST (19:00 UTC the day before), one JST day later per pass.
    const today = new Date(Date.now() + 9 * 3_600_000);
    const day = Date.UTC(today.getUTCFullYear(), today.getUTCMonth(), today.getUTCDate());
    return new Date(day + (++this.statusCheckDays) * 86_400_000 - 5 * 3_600_000);
  }

  // ---------------------------------------------------------------- stream

  /**
   * Delivers every new stream record to each consumer whose filters match,
   * one record per invocation (batchSize 1), and repeats until the stream is
   * quiet (consumers write records that other consumers read). Returns the
   * number of records read.
   */
  drain(): Promise<number> {
    if (this.draining) return this.draining.then(() => this.drain());
    const run = (async () => {
      let total = 0;
      for (let quiet = 0; quiet < 2;) {
        const records = await this.readStream();
        total += records.length;
        if (records.length === 0) { quiet++; continue; }
        quiet = 0;
        for (const record of records) await this.deliver(record);
      }
      return total;
    })();
    this.draining = run;
    return run.finally(() => { if (this.draining === run) this.draining = undefined; });
  }

  private async deliver(record: DynamoDBRecord): Promise<void> {
    for (const consumer of this.consumers) {
      if (consumer.filters.length && !consumer.filters.some((p) => matchesPattern(p, record))) continue;
      this.delivered[consumer.name] = (this.delivered[consumer.name] ?? 0) + 1;
      let lastError = "";
      for (let attempt = 0; attempt < 3; attempt++) {
        try {
          const result = await consumer.handler({ Records: [record] });
          if (!result?.batchItemFailures?.length) { lastError = ""; break; }
          lastError = "batchItemFailures";
        } catch (error) {
          lastError = error instanceof Error ? `${error.name}: ${error.message}` : String(error);
        }
      }
      if (lastError) {
        this.streamFailures.push({
          consumer: consumer.name, eventName: record.eventName,
          itemType: record.dynamodb?.NewImage?.itemType?.S, error: lastError,
        });
      }
    }
  }

  private async readStream(): Promise<DynamoDBRecord[]> {
    if (!this.streamArn) {
      const table = await this.dynamo("DescribeTable", { TableName: this.tableName });
      this.streamArn = table.Table.LatestStreamArn;
    }
    const stream = await this.streams("DescribeStream", { StreamArn: this.streamArn });
    const out: DynamoDBRecord[] = [];
    for (const shard of stream.StreamDescription.Shards ?? []) {
      let iterator = this.shardIterators.get(shard.ShardId);
      if (iterator === null) continue; // closed and read to the end
      if (iterator === undefined) {
        iterator = (await this.streams("GetShardIterator", {
          StreamArn: this.streamArn, ShardId: shard.ShardId, ShardIteratorType: "TRIM_HORIZON",
        })).ShardIterator as string;
      }
      const page = await this.streams("GetRecords", { ShardIterator: iterator, Limit: 1000 });
      this.shardIterators.set(shard.ShardId, page.NextShardIterator ?? null);
      for (const r of page.Records ?? []) {
        out.push({ ...r, eventSourceARN: this.streamArn });
      }
    }
    return out;
  }

  // ------------------------------------------------------------- internals

  private async patchOutsideServices(): Promise<void> {
    // Google ID token verification: only the certificate download changes.
    const gal = await import("google-auth-library");
    const proto = gal.OAuth2Client.prototype as any;
    const originalCerts = proto.getFederatedSignonCertsAsync;
    const identity = this.google;
    proto.getFederatedSignonCertsAsync = async function () {
      return { certs: { [identity.kid]: identity.publicKeyPem }, format: "PEM" };
    };
    this.restorers.push(() => { proto.getFederatedSignonCertsAsync = originalCerts; });

    // FCM: the keyless AWS->Google federation cannot run here; hand push.ts
    // a client whose token the FCM capture accepts.
    const authProto = gal.GoogleAuth.prototype as any;
    const originalFromJson = authProto.fromJSON;
    authProto.fromJSON = function () {
      return { getAccessToken: async () => ({ token: "local-fcm-access-token" }) };
    };
    this.restorers.push(() => { authProto.fromJSON = originalFromJson; });

    // Outside HTTP: only the fakes; everything that is not local fails.
    const original = globalThis.fetch;
    this.originalFetch = original;
    const route = async (input: string | URL | Request, init?: RequestInit): Promise<Response> => {
      const request = new Request(input as any, init);
      const url = new URL(request.url);
      if (isLocalHost(url.hostname)) return original(input as any, init);
      if (!FAKE_HOSTS.has(url.hostname)) {
        throw new Error(`local plaza: blocked outside request to ${url.hostname}`);
      }
      const fake: FakeRequest = {
        method: request.method, url,
        headers: Object.fromEntries([...request.headers].map(([k, v]) => [k.toLowerCase(), v])),
        body: Buffer.from(await request.arrayBuffer()),
      };
      const answer = this.answerFake(fake);
      return new Response(answer.status === 204 ? null : answer.body ?? null, {
        status: answer.status, headers: answer.headers,
      });
    };
    globalThis.fetch = route as typeof fetch;
    this.restorers.push(() => { globalThis.fetch = original; });
  }

  private answerFake(req: FakeRequest): FakeResponse {
    if (req.url.hostname === "fcm.googleapis.com") return this.fcm.handle(req);
    if (req.url.hostname === "api.resend.com") return this.mail.handle(req);
    if (req.url.hostname === "oauth2.googleapis.com") return this.oauth.handle(req);
    return this.youtube.handle(req);
  }

  private async createTable(table: ReturnType<typeof stackDefinitions>["table"]): Promise<void> {
    await this.dynamo("CreateTable", {
      TableName: this.tableName,
      BillingMode: "PAY_PER_REQUEST",
      KeySchema: table.keySchema,
      AttributeDefinitions: table.attributeDefinitions,
      GlobalSecondaryIndexes: table.globalSecondaryIndexes,
      StreamSpecification: { StreamEnabled: true, StreamViewType: table.streamViewType },
    });
    for (let i = 0; i < 100; i++) {
      const d = await this.dynamo("DescribeTable", { TableName: this.tableName });
      if (d.Table.TableStatus === "ACTIVE") break;
      await new Promise((r) => setTimeout(r, 100));
    }
    if (table.ttlAttribute) {
      await this.dynamo("UpdateTimeToLive", {
        TableName: this.tableName,
        TimeToLiveSpecification: { Enabled: true, AttributeName: table.ttlAttribute },
      });
    }
  }

  private async awsJson(target: string, body: unknown): Promise<any> {
    const res = await (this.originalFetch ?? fetch)(this.options.dynamoEndpoint, {
      method: "POST",
      headers: {
        "content-type": "application/x-amz-json-1.0",
        "x-amz-target": target,
        authorization: "AWS4-HMAC-SHA256 Credential=local/20260101/ap-northeast-1/dynamodb/aws4_request, SignedHeaders=host, Signature=0",
      },
      body: JSON.stringify(body),
    });
    const json = await res.json();
    if (!res.ok) throw new Error(`${target}: ${JSON.stringify(json)}`);
    return json;
  }

  dynamo(action: string, body: unknown): Promise<any> {
    return this.awsJson(`DynamoDB_20120810.${action}`, body);
  }

  private streams(action: string, body: unknown): Promise<any> {
    return this.awsJson(`DynamoDBStreams_20120810.${action}`, body);
  }

  private async onApi(req: IncomingMessage, res: ServerResponse): Promise<void> {
    try {
      const body = await readBody(req);
      const url = new URL(req.url ?? "/", "http://local");
      const headers: Record<string, string> = {};
      for (const [k, v] of Object.entries(req.headers)) {
        if (v !== undefined) headers[k.toLowerCase()] = Array.isArray(v) ? v.join(",") : v;
      }
      const query: Record<string, string> = {};
      for (const [k, v] of url.searchParams) query[k] = k in query ? `${query[k]},${v}` : v;
      const textual = /json|text|x-www-form-urlencoded/.test(headers["content-type"] ?? "") || body.length === 0;
      const event: APIGatewayProxyEventV2 = {
        version: "2.0",
        routeKey: "$default",
        rawPath: url.pathname,
        rawQueryString: url.search.slice(1),
        headers,
        queryStringParameters: Object.keys(query).length ? query : undefined,
        requestContext: {
          accountId: "anonymous", apiId: "local", domainName: "local", domainPrefix: "local",
          http: {
            method: req.method ?? "GET", path: url.pathname, protocol: "HTTP/1.1",
            sourceIp: "127.0.0.1", userAgent: headers["user-agent"] ?? "",
          },
          requestId: Math.random().toString(16).slice(2), routeKey: "$default", stage: "$default",
          time: new Date().toUTCString(), timeEpoch: Date.now(),
        },
        body: body.length ? (textual ? body.toString("utf8") : body.toString("base64")) : undefined,
        isBase64Encoded: body.length > 0 && !textual,
      } as APIGatewayProxyEventV2;
      this.forgetYoutubeAnswers();
      const result = await this.apiHandler(event);
      this.requests.push({ at: new Date().toISOString(), method: req.method ?? "GET",
        path: url.pathname, status: result.statusCode ?? 200 });
      if (this.requests.length > 5000) this.requests.splice(0, 1000);
      const out = result.isBase64Encoded && result.body
        ? Buffer.from(result.body, "base64") : Buffer.from(result.body ?? "", "utf8");
      res.writeHead(result.statusCode ?? 200, result.headers as Record<string, string>);
      res.end(out);
    } catch (error) {
      res.writeHead(502, { "content-type": "text/plain" });
      res.end(`local plaza wrapper error: ${error}`);
    }
  }

  private async onGoogleApis(req: IncomingMessage, res: ServerResponse): Promise<void> {
    const body = await readBody(req);
    const headers: Record<string, string> = {};
    for (const [k, v] of Object.entries(req.headers)) if (typeof v === "string") headers[k] = v;
    const answer = this.answerFake({
      method: req.method ?? "GET",
      url: new URL(req.url ?? "/", `https://${(req.headers.host ?? "www.googleapis.com").split(":")[0]}`),
      headers, body,
    });
    res.writeHead(answer.status, answer.headers);
    res.end(answer.body ?? "");
  }

  /** Local SSM (AWS_ENDPOINT_URL_SSM) and test controls for out-of-process clients. */
  private async onControl(req: IncomingMessage, res: ServerResponse): Promise<void> {
    const body = await readBody(req);
    const send = (status: number, value: unknown) => {
      res.writeHead(status, { "content-type": "application/json" });
      res.end(JSON.stringify(value));
    };
    const target = req.headers["x-amz-target"];
    if (typeof target === "string" && target.startsWith("AmazonSSM.")) {
      const { Name } = JSON.parse(body.toString("utf8") || "{}");
      const value = this.ssm.get(Name);
      if (target !== "AmazonSSM.GetParameter" || value === undefined) {
        res.writeHead(400, { "content-type": "application/x-amz-json-1.1" });
        res.end(JSON.stringify({ __type: "ParameterNotFound", message: "not found" }));
        return;
      }
      res.writeHead(200, { "content-type": "application/x-amz-json-1.1" });
      res.end(JSON.stringify({ Parameter: { Name, Type: "SecureString", Value: value, Version: 1 } }));
      return;
    }
    try {
      const input = body.length ? JSON.parse(body.toString("utf8")) : {};
      switch (`${req.method} ${(req.url ?? "").split("?")[0]}`) {
        case "POST /__local/id-token":
          return send(200, { idToken: this.google.mint(input) });
        case "POST /__local/youtube/channel":
          this.youtube.linkChannel(input.accessToken, input.channelId, input.title);
          return send(200, {});
        case "POST /__local/youtube/video":
          return send(200, this.youtube.addVideo(input));
        case "POST /__local/youtube/privacy": {
          const v = this.youtube.videos.get(input.id);
          if (!v) return send(404, {});
          v.privacyStatus = input.privacyStatus;
          return send(200, v);
        }
        case "GET /__local/requests":
          return send(200, this.requests);
        case "GET /__local/youtube/videos":
          return send(200, [...this.youtube.videos.values()]);
        case "GET /__local/captures":
          return send(200, { fcm: this.fcm.messages, mail: this.mail.mails,
            streamFailures: this.streamFailures, youtubeCalls: this.youtube.calls });
        case "POST /__local/drain":
          return send(200, { records: await this.drain() });
        case "POST /__local/run/account-erasure":
          await this.runAccountErasure();
          return send(200, {});
        case "POST /__local/run/scheduled-release":
          await this.runScheduledRelease();
          return send(200, {});
        case "POST /__local/run/youtube-status-check":
          return send(200, { outcomes: await this.runYoutubeStatusCheck() });
        case "POST /__local/dynamo":
          return send(200, await this.dynamo(input.action, input.body));
        default:
          return send(404, { error: "unknown control" });
      }
    } catch (error) {
      return send(500, { error: String(error) });
    }
  }
}

function listen(server: Server, port: number): Promise<void> {
  return new Promise((resolve, reject) => {
    server.once("error", reject);
    server.listen(port, "127.0.0.1", () => resolve());
  });
}

function readBody(req: IncomingMessage): Promise<Buffer> {
  return new Promise((resolve, reject) => {
    const chunks: Buffer[] = [];
    let size = 0;
    req.on("data", (chunk: Buffer) => {
      size += chunk.length;
      if (size > 256 * 1024 * 1024) { reject(new Error("body too large")); req.destroy(); return; }
      chunks.push(chunk);
    });
    req.on("end", () => resolve(Buffer.concat(chunks)));
    req.on("error", reject);
  });
}

/** DynamoDB Local endpoint for the opt-in tests, or undefined to skip them. */
export function localDynamoEndpoint(): string | undefined {
  const value = process.env.NIARIM_PLAZA_E2E_DYNAMODB;
  return value && /^https?:\/\/(127\.0\.0\.1|localhost)(:\d+)?\/?$/.test(value) ? value.replace(/\/$/, "") : undefined;
}
