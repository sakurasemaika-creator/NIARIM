// Runs the local Work Plaza for the app's end-to-end test (integration_test/
// plaza_e2e_test.dart). See backend/test/e2e/README.md for the whole run.
//
//   NIARIM_PLAZA_E2E_DYNAMODB=http://127.0.0.1:8701 \
//   NIARIM_PLAZA_E2E_DIR=/tmp/plaza-e2e node <bundled serve.cjs>
//
// Writes <dir>/ca.pem (the test CA the app trusts) and <dir>/plaza.json
// (ports), and serves until SIGTERM/SIGINT, then deletes its table.
import { execFileSync } from "node:child_process";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { GOOGLE_API_HOSTS, LocalPlaza, localDynamoEndpoint } from "./localPlaza";

function certificates(dir: string): { ca: string; key: string; cert: string } {
  mkdirSync(dir, { recursive: true });
  const run = (...args: string[]) => execFileSync("openssl", args, { stdio: "pipe" });
  const p = (name: string) => join(dir, name);
  run("req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2", "-subj", "/CN=NIARIM local e2e CA",
    "-keyout", p("ca.key"), "-out", p("ca.pem"),
    "-addext", "basicConstraints=critical,CA:TRUE", "-addext", "keyUsage=critical,keyCertSign");
  run("req", "-newkey", "rsa:2048", "-nodes", "-subj", "/CN=127.0.0.1", "-keyout", p("server.key"), "-out", p("server.csr"));
  const sans = ["IP:127.0.0.1", "DNS:localhost", ...[...GOOGLE_API_HOSTS].map((h) => `DNS:${h}`)];
  writeFileSync(p("server.ext"), `subjectAltName=${sans.join(",")}\nextendedKeyUsage=serverAuth\n`);
  run("x509", "-req", "-in", p("server.csr"), "-CA", p("ca.pem"), "-CAkey", p("ca.key"), "-CAcreateserial",
    "-days", "2", "-out", p("server.pem"), "-extfile", p("server.ext"));
  return { ca: readFileSync(p("ca.pem"), "utf8"), key: readFileSync(p("server.key"), "utf8"),
    cert: readFileSync(p("server.pem"), "utf8") };
}

async function main() {
  const dynamoEndpoint = localDynamoEndpoint();
  const dir = process.env.NIARIM_PLAZA_E2E_DIR;
  if (!dynamoEndpoint || !dir) {
    throw new Error("Set NIARIM_PLAZA_E2E_DYNAMODB (local only) and NIARIM_PLAZA_E2E_DIR");
  }
  const port = (name: string, fallback: number) => Number(process.env[name] ?? fallback);
  const tls = certificates(dir);
  const plaza = await new LocalPlaza({
    dynamoEndpoint,
    apiPort: port("NIARIM_PLAZA_E2E_HTTP_PORT", 8710),
    https: { port: port("NIARIM_PLAZA_E2E_HTTPS_PORT", 8711), key: tls.key, cert: tls.cert },
    googleApis: { port: port("NIARIM_PLAZA_E2E_GOOGLE_PORT", 8712),
      proxyPort: port("NIARIM_PLAZA_E2E_PROXY_PORT", 8713), key: tls.key, cert: tls.cert },
    controlPort: port("NIARIM_PLAZA_E2E_CONTROL_PORT", 8714),
    adminEmails: ["admin@example.test"],
    streamPollMs: 300,
  }).start();
  const info = {
    apiUrl: plaza.apiUrl, httpsUrl: plaza.httpsUrl, controlUrl: plaza.controlUrl,
    proxy: `127.0.0.1:${port("NIARIM_PLAZA_E2E_PROXY_PORT", 8713)}`,
    clientId: plaza.google.clientId, table: plaza.tableName, ca: join(dir, "ca.pem"),
  };
  writeFileSync(join(dir, "plaza.json"), JSON.stringify(info, null, 2));
  console.log(JSON.stringify(info));
  const stop = async () => {
    writeFileSync(join(dir, "captures.json"), JSON.stringify({
      fcm: plaza.fcm.messages, mail: plaza.mail.mails, streamFailures: plaza.streamFailures,
      youtubeCalls: plaza.youtube.calls, delivered: plaza.delivered, requests: plaza.requests,
    }, null, 2));
    await plaza.stop();
    process.exit(0);
  };
  process.on("SIGTERM", () => void stop());
  process.on("SIGINT", () => void stop());
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
