// The local Work Plaza replaces Google, YouTube, FCM, Resend and AWS only
// inside the test process. These checks keep it that way: the deployed
// Lambda code never imports the harness, the stack's Lambda environments
// carry no endpoint overrides, and the production run script does nothing
// unless it is explicitly confirmed.
import { execFileSync } from "node:child_process";
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { expect, it } from "vitest";
import { stackDefinitions } from "./e2e/stack";

const SYNTH_TIMEOUT_MS = 60_000;

function sources(dir: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? sources(path) : path.endsWith(".ts") ? [path] : [];
  });
}

it("the deployed handlers never import the local plaza harness or its fakes", () => {
  const root = join(__dirname, "..");
  for (const file of [...sources(join(root, "src")), ...sources(join(root, "lib")), ...sources(join(root, "bin"))]) {
    const text = readFileSync(file, "utf8");
    expect(text, file).not.toMatch(/test\/e2e|localPlaza|fakeGoogle|FakeYouTube|LocalGoogleIdentity/);
  }
});

it("no Lambda in the stack points an AWS client or Google at another endpoint", () => {
  const { environments } = stackDefinitions();
  expect(Object.keys(environments)).toContain("niarim-api");
  for (const [name, env] of Object.entries(environments)) {
    for (const key of Object.keys(env)) {
      expect(key, name).not.toMatch(/^AWS_ENDPOINT_URL|^NIARIM_PLAZA_E2E|^NIARIM_PROD_E2E/);
    }
  }
}, SYNTH_TIMEOUT_MS);

it("the production run script does nothing without the explicit confirmation", () => {
  const script = join(__dirname, "..", "scripts", "plaza-production-run.mjs");
  const clean = Object.fromEntries(Object.entries(process.env)
    .filter(([key]) => !key.startsWith("NIARIM_PROD_E2E_")));
  for (const confirm of [undefined, "yes", "1", "true"]) {
    const out = execFileSync(process.execPath, [script], {
      env: { ...clean, ...(confirm ? { NIARIM_PROD_E2E_CONFIRM: confirm } : {}),
        // Any outside request would fail fast instead of reaching Google or AWS.
        HTTPS_PROXY: "http://127.0.0.1:9", HTTP_PROXY: "http://127.0.0.1:9", NODE_USE_ENV_PROXY: "1" },
      encoding: "utf8",
    });
    expect(out).toContain("disabled");
  }
});
