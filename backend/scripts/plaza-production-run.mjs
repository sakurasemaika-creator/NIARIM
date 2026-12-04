#!/usr/bin/env node
// One real Work Plaza post on the PRODUCTION server, cleaned up at the end:
// sign in as a dedicated test Google account -> reserve -> upload a short
// unlisted test video to YouTube -> register it (hidden) -> check the owner's
// lists -> show it briefly and check latest / search / tag / author page /
// ranking visibility -> edit -> hide -> delete the YouTube video -> verify the
// video is gone and the work is out of every public place. A posted work is
// not deleted from inside NIARIM (owner decision 2026-12-04): the server
// refuses DELETE /works/{id}, so the work stays as the test account's private
// work. Every write is on the test account's own work.
//
// Disabled unless NIARIM_PROD_E2E_CONFIRM=post-and-delete-one-test-work.
// The owner's steps (test account, OAuth, network secret) are in
// backend/test/e2e/PRODUCTION_RUN.md. Tokens are never printed or saved.
import { execFileSync } from "node:child_process";
import { randomBytes } from "node:crypto";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

const CONFIRM = "post-and-delete-one-test-work";

/**
 * Runs the whole check once and returns { failed, workId, steps }. The CLI at
 * the bottom calls it with the environment; the local dry run
 * (test/plaza-e2e-production-run-dynamodb-local.test.ts) calls it against the
 * local plaza, whose in-process fakes answer for Google.
 */
export async function runProductionCheck({
  api: API, clientId: CLIENT_ID, refreshToken: REFRESH_TOKEN, expectedEmail,
  clientSecret: CLIENT_SECRET, video, report: REPORT,
}) {
  const EXPECTED_EMAIL = expectedEmail.toLowerCase();
  const run = `e2e${Date.now().toString(36)}${randomBytes(2).toString("hex")}`;
  const TITLE = `NIARIM E2E ${run}`;
  const TAG = `niarime2e${run}`.slice(0, 30);
  const steps = [];
  const state = { workId: undefined, reservationId: undefined, reservationUsed: false, videoUploaded: false };
  const redact = (text) => String(text)
    .replace(/ya29\.[\w.-]+/g, "ya29.<redacted>")
    .replace(/eyJ[\w-]+\.[\w-]+\.[\w-]+/g, "<jwt redacted>")
    .replace(/1\/\/[\w-]+/g, "<refresh redacted>");
  const log = (step, ok, detail = "") => {
    steps.push({ step, ok, detail: redact(detail).slice(0, 500), at: new Date().toISOString() });
    console.log(`${ok ? "ok  " : "FAIL"} ${step}${detail ? `  ${redact(detail).slice(0, 200)}` : ""}`);
  };
  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

  // ---------------------------------------------------------------- tokens
  let tokens; // { access, id, expiresAt }
  async function refreshTokens() {
    const body = new URLSearchParams({ grant_type: "refresh_token", refresh_token: REFRESH_TOKEN });
    if (CLIENT_SECRET) { body.set("client_id", CLIENT_ID); body.set("client_secret", CLIENT_SECRET); }
    const res = await fetch("https://oauth2.googleapis.com/token", {
      method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" }, body,
    });
    const json = await res.json().catch(() => ({}));
    if (!res.ok || !json.access_token || !json.id_token) {
      throw new Error(`token refresh failed: HTTP ${res.status} ${json.error ?? ""} ${json.error_description ?? ""}` +
        (json.id_token ? "" : " (no id_token: the refresh token must include the openid scope)"));
    }
    const claims = JSON.parse(Buffer.from(json.id_token.split(".")[1], "base64url").toString("utf8"));
    if (claims.aud !== CLIENT_ID) throw new Error("ID token audience is not NIARIM_PROD_E2E_CLIENT_ID");
    if (String(claims.email).toLowerCase() !== EXPECTED_EMAIL || claims.email_verified !== true) {
      throw new Error("the refresh token does not belong to NIARIM_PROD_E2E_EXPECTED_EMAIL; nothing was changed");
    }
    const scopes = String(json.scope ?? "");
    for (const needed of ["youtube.upload", "youtube.force-ssl"]) {
      if (!scopes.includes(needed)) throw new Error(`the refresh token lacks the ${needed} scope`);
    }
    tokens = { access: json.access_token, id: json.id_token, expiresAt: Date.now() + (json.expires_in ?? 3600) * 1000 };
  }
  async function fresh() {
    if (!tokens || tokens.expiresAt - Date.now() < 5 * 60_000) await refreshTokens();
    return tokens;
  }

  // -------------------------------------------------------------- requests
  async function api(method, path, { auth = true, body } = {}) {
    const headers = { ...(body !== undefined ? { "content-type": "application/json" } : {}) };
    if (auth) headers.authorization = `Bearer ${(await fresh()).id}`;
    const res = await fetch(API + path, {
      method, headers, body: body === undefined ? undefined : JSON.stringify(body),
      signal: AbortSignal.timeout(20_000),
    });
    const text = await res.text();
    let json;
    try { json = text ? JSON.parse(text) : undefined; } catch { json = undefined; }
    return { status: res.status, json, text };
  }
  async function youtube(method, url, init = {}) {
    return fetch(url, { ...init, method, signal: AbortSignal.timeout(120_000),
      headers: { ...(init.headers ?? {}), authorization: `Bearer ${(await fresh()).access}` } });
  }
  const ids = (reply) => (reply.json?.works ?? []).map((w) => w.workId);
  async function eventually(what, check, timeoutMs = 60_000) {
    const end = Date.now() + timeoutMs;
    let last;
    while (Date.now() < end) {
      last = await check();
      if (last === true) return true;
      await sleep(2_000);
    }
    throw new Error(`${what}: not true after ${timeoutMs / 1000}s (${JSON.stringify(last)?.slice(0, 200)})`);
  }

  function testVideo() {
    if (video) return readFileSync(video);
    const dir = mkdtempSync(join(tmpdir(), "niarim-e2e-"));
    const out = join(dir, "e2e.mp4");
    try {
      execFileSync("ffmpeg", ["-hide_banner", "-loglevel", "error", "-f", "lavfi", "-i",
        "testsrc2=duration=3:size=640x360:rate=12", "-pix_fmt", "yuv420p", out], { stdio: "pipe" });
      return readFileSync(out);
    } finally { rmSync(dir, { recursive: true, force: true }); }
  }

  async function uploadVideo(bytes) {
    const session = await youtube("POST",
      "https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status", {
        headers: { "content-type": "application/json; charset=UTF-8",
          "x-upload-content-length": String(bytes.length), "x-upload-content-type": "video/mp4" },
        body: JSON.stringify({
          snippet: { title: TITLE, description: "NIARIM automated end-to-end test. Deleted within minutes." },
          status: { privacyStatus: "unlisted", selfDeclaredMadeForKids: false, containsSyntheticMedia: false },
        }),
      });
    const location = session.headers.get("location");
    if (session.status !== 200 || !location) throw new Error(`upload session: HTTP ${session.status} ${await session.text()}`);
    const put = await youtube("PUT", location, {
      headers: { "content-type": "video/mp4", "content-range": `bytes 0-${bytes.length - 1}/${bytes.length}` },
      body: bytes,
    });
    if (put.status !== 200 && put.status !== 201) throw new Error(`upload: HTTP ${put.status} ${await put.text()}`);
    return (await put.json()).id;
  }

  async function youtubeVideoExists(id) {
    const res = await youtube("GET", `https://www.googleapis.com/youtube/v3/videos?part=status&id=${encodeURIComponent(id)}`);
    if (!res.ok) throw new Error(`videos.list: HTTP ${res.status}`);
    return ((await res.json()).items ?? []).length > 0;
  }

  // ------------------------------------------------------------------ main
  async function main() {
    await refreshTokens();
    log("sign-in (refresh token -> ID token for the NIARIM client, test account confirmed)", true);

    const me = await api("GET", "/me/works");
    if (me.status !== 200) throw new Error(`/me/works: ${me.status} ${me.text}`);
    const authorId = me.json.authorId;
    log("NIARIM account", true, `works before: ${me.json.works.length}`);
    const quota = await api("GET", "/me/post-quota");
    if (quota.status !== 200) throw new Error(`/me/post-quota: ${quota.status} ${quota.text}`);
    if (quota.json.remaining < 1) {
      throw new Error(`no post left today for the test account; try after ${quota.json.resetsAt}`);
    }
    log("post quota", true, JSON.stringify(quota.json));

    const reservation = await api("POST", "/me/post-reservations", { body: { requestId: `prod-${run}` } });
    if (reservation.status !== 201) throw new Error(`reservation: ${reservation.status} ${reservation.text}`);
    state.reservationId = reservation.json.reservationId;
    log("reserve", true);

    const videoId = await uploadVideo(testVideo());
    state.workId = videoId;
    state.videoUploaded = true;
    log("upload to YouTube (unlisted)", true, videoId);

    const created = await api("POST", "/works", { body: {
      youtubeVideoId: videoId, youtubeAccessToken: (await fresh()).access, reservationId: state.reservationId,
      title: TITLE, description: "NIARIM e2e", isNiarimPublished: false, isShort: false,
      containsGenerativeAiImageOrVideo: false,
    } });
    if (created.status !== 201) throw new Error(`register: ${created.status} ${created.text}`);
    state.reservationUsed = true;
    log("register (hidden in the Work Plaza)", true);

    // Owner-only places while hidden; public places must not have it.
    if (!ids(await api("GET", "/me/works")).includes(videoId)) throw new Error("not in my works");
    if (ids(await api("GET", "/works/latest", { auth: false })).includes(videoId)) throw new Error("hidden work is in latest");
    log("hidden: only in the owner's lists", true);

    const tag = await api("PATCH", `/works/${videoId}/tags`, { body: { action: "add", tag: TAG } });
    if (tag.status !== 200) throw new Error(`tag: ${tag.status} ${tag.text}`);
    const shown = await api("PATCH", `/works/${videoId}`, { body: { isNiarimPublished: true } });
    if (shown.status !== 200) throw new Error(`publish: ${shown.status} ${shown.text}`);
    const enc = encodeURIComponent;
    await eventually("latest (signed out)", async () => ids(await api("GET", "/works/latest?limit=25", { auth: false })).includes(videoId));
    await eventually("title search", async () =>
      ids(await api("GET", `/works/latest?limit=25&q=${enc(`"${TITLE.toLowerCase()}"`)}`, { auth: false })).includes(videoId));
    await eventually("tag search", async () =>
      ids(await api("GET", `/works/latest?limit=25&tagMode=true&exact=true&q=${enc(TAG)}`, { auth: false })).includes(videoId));
    await eventually("author page", async () =>
      ids(await api("GET", `/users/${authorId}/works?public=true`, { auth: false })).includes(videoId));
    // Only public works are ranked (decision A, 2026-12-03); the test video
    // is unlisted, so the ranking must leave it out.
    const visibility = await api("GET", `/ranking/visibility?ids=${videoId}`, { auth: false });
    if (visibility.json?.visibility?.[videoId] !== false) throw new Error("an unlisted work is ranked");
    const metadata = await api("GET", `/works/${videoId}/metadata`, { auth: false });
    if (metadata.status !== 200) throw new Error(`metadata: ${metadata.status}`);
    const playback = await api("GET", `/works/${videoId}/playback-status`, { auth: false });
    log("public: latest, title and tag search, author page, not ranked while unlisted, description", true,
      `playback-status=${playback.json?.status}`);

    const edited = await api("PATCH", `/works/${videoId}/metadata`, { body: { title: `${TITLE} v2`, description: "edited" } });
    if (edited.status !== 200) throw new Error(`edit: ${edited.status} ${edited.text}`);
    await eventually("edited title search", async () =>
      ids(await api("GET", `/works/latest?limit=25&q=${enc(`"${TITLE.toLowerCase()} v2"`)}`, { auth: false })).includes(videoId));
    const portrait = await api("PATCH", `/works/${videoId}`, { body: { isShort: true } });
    if (portrait.json?.work?.isShort !== true) throw new Error("orientation edit");
    await api("PATCH", `/works/${videoId}`, { body: { isShort: false } });
    log("edit: title, description, orientation", true);

    const hidden = await api("PATCH", `/works/${videoId}`, { body: { isNiarimPublished: false } });
    if (hidden.status !== 200) throw new Error(`hide: ${hidden.status}`);
    await eventually("gone from latest after hiding", async () =>
      !ids(await api("GET", "/works/latest?limit=25", { auth: false })).includes(videoId));
    log("hide again", true);

    try {
      await eventually("posting mission recorded", async () =>
        JSON.stringify((await api("GET", "/me/missions/activity")).json ?? {}).includes(videoId), 90_000);
      log("mission: work_posted recorded by the stream", true);
    } catch (error) {
      log("mission: work_posted recorded by the stream", false, String(error));
    }
  }

  async function cleanUp() {
    const { workId } = state;
    if (workId) {
      // NIARIM does not delete a posted work (the server refuses DELETE
      // /works/{id}); keep it private and delete the video on YouTube.
      if (state.reservationUsed) {
        const hide = await api("PATCH", `/works/${workId}`, { body: { isNiarimPublished: false } })
          .catch((e) => ({ status: 0, text: String(e) }));
        log("keep the work private in the Work Plaza", hide.status === 200, `HTTP ${hide.status}`);
      }
      if (state.videoUploaded && await youtubeVideoExists(workId).catch(() => true)) {
        const res = await youtube("DELETE", `https://www.googleapis.com/youtube/v3/videos?id=${encodeURIComponent(workId)}`);
        log("delete YouTube video", res.status === 204 || res.status === 404, `HTTP ${res.status}`);
      }
    }
    if (state.reservationId && !state.reservationUsed) {
      const res = await api("DELETE", `/me/post-reservations/${state.reservationId}`);
      log("cancel the unused reservation", res.status === 204, `HTTP ${res.status}`);
    }
  }

  async function verifyGone() {
    const { workId } = state;
    if (!workId) return true;
    const refused = await api("DELETE", `/works/${workId}`);
    const checks = {
      deleteRefused: refused.status === 403 && refused.json?.code === "WORK_DELETION_DISABLED",
      privateForOwner: state.reservationUsed
        ? (await api("GET", `/me/works/${workId}`)).json?.work?.isNiarimPublished === false
        : (await api("GET", `/me/works/${workId}`)).status === 404,
      notInLatest: !ids(await api("GET", "/works/latest?limit=25", { auth: false })).includes(workId),
      metadata404: (await api("GET", `/works/${workId}/metadata`, { auth: false })).status === 404,
      rankingHidden: (await api("GET", `/ranking/visibility?ids=${workId}`, { auth: false })).json?.visibility?.[workId] !== true,
      youtubeGone: !(await youtubeVideoExists(workId)),
    };
    const quota = await api("GET", "/me/post-quota");
    const ok = Object.values(checks).every(Boolean);
    log("verify: the YouTube video is gone and the work is out of every public place", ok,
      JSON.stringify({ ...checks, quotaUsed: quota.json?.used }));
    return ok;
  }

  let failed = false;
  try {
    await main();
  } catch (error) {
    failed = true;
    log("run", false, error instanceof Error ? error.message : String(error));
  } finally {
    try {
      await cleanUp();
      if (!(await verifyGone())) failed = true;
    } catch (error) {
      failed = true;
      log("clean up", false, `${error}. MANUAL CLEAN-UP: make the work ${state.workId ?? "(none)"} private in the app ` +
        "(自分の投稿 → 作品の設定 → NIARIM内で公開する: オフ) and delete the video in YouTube Studio for the test channel.");
    }
    if (REPORT) writeFileSync(REPORT, JSON.stringify({ run, api: API, workId: state.workId, failed, steps }, null, 2));
  }
  return { failed, workId: state.workId, steps };
}

const invokedDirectly = process.argv[1] &&
  import.meta.url === pathToFileURL(process.argv[1]).href;
if (invokedDirectly) {
  const env = process.env;
  if (env.NIARIM_PROD_E2E_CONFIRM !== CONFIRM) {
    console.log(`plaza-production-run: disabled (set NIARIM_PROD_E2E_CONFIRM=${CONFIRM} to run).`);
    process.exit(0);
  }
  const required = (name) => {
    const value = env[name]?.trim();
    if (!value) throw new Error(`${name} is required (see backend/test/e2e/PRODUCTION_RUN.md)`);
    return value;
  };
  const api = required("NIARIM_PROD_E2E_API").replace(/\/$/, "");
  if (!/^https:\/\/[a-z0-9]+\.lambda-url\.[a-z0-9-]+\.on\.aws$/.test(api)) {
    throw new Error("NIARIM_PROD_E2E_API must be the Lambda Function URL (https://<id>.lambda-url.<region>.on.aws)");
  }
  const report = env.NIARIM_PROD_E2E_REPORT ?? join(process.cwd(), "plaza-production-run.json");
  const result = await runProductionCheck({
    api,
    clientId: required("NIARIM_PROD_E2E_CLIENT_ID"),
    refreshToken: required("NIARIM_PROD_E2E_REFRESH_TOKEN"),
    expectedEmail: required("NIARIM_PROD_E2E_EXPECTED_EMAIL"),
    // Optional: only when the client secret is not injected by the network secret.
    clientSecret: env.NIARIM_PROD_E2E_CLIENT_SECRET?.trim(),
    video: env.NIARIM_PROD_E2E_VIDEO,
    report,
  });
  console.log(`report: ${report}`);
  process.exit(result.failed ? 1 : 0);
}
