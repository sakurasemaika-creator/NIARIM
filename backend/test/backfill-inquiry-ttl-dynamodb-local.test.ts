// The one-off script that gives inquiries stored before the one-year
// retention their `ttl`. It lists first and writes only with --write, sets the
// same time new inquiries get, changes nothing else and never prints personal
// details. Runs on DynamoDB Local only (skipped without
// NIARIM_PLAZA_E2E_DYNAMODB); nothing runs the script automatically.
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { getItem, putItem } from "./e2e/plazaActors";
import { inquiryDeleteAtEpochSeconds } from "../src/api/routes/inquiries";

const endpoint = localDynamoEndpoint();
const script = join(__dirname, "..", "scripts", "backfill-inquiry-ttl.mjs");

it("nothing runs the backfill automatically", () => {
  const pkg = readFileSync(join(__dirname, "..", "package.json"), "utf8");
  expect(pkg).not.toContain("backfill-inquiry-ttl");
});

describe.skipIf(!endpoint)("inquiry ttl backfill on DynamoDB Local", () => {
  let plaza: LocalPlaza;

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
  }, 120_000);
  afterAll(async () => {
    await plaza?.stop();
  });

  const inquiry = (id: string, receivedAt: string, extra: Record<string, unknown> = {}) => ({
    itemType: "INQUIRY", pk: "INQUIRY", sk: `INQUIRY#${id}`, id,
    name: "Private Person", email: "private.person@example.test", kind: "その他",
    subject: "Private subject", message: "Private message body ".repeat(80),
    attachments: [{ name: "private.png", type: "image/png", size: 1234 }],
    source: "form", toAddress: "support", status: "resolved",
    receivedAt, createdAt: receivedAt, gsi7pk: "INQUIRY_STATUS#resolved", gsi7sk: receivedAt,
    resolvedAt: receivedAt, resolvedBy: "moderator@example.test",
    ...extra,
  });

  const run = (...extra: string[]) => {
    const result = spawnSync(process.execPath,
      [script, "--table", plaza.tableName, "--pause-ms-per-wcu", "0", ...extra], {
        encoding: "utf8",
        env: {
          PATH: process.env.PATH ?? "",
          AWS_ENDPOINT_URL_DYNAMODB: endpoint!,
          AWS_ACCESS_KEY_ID: "local", AWS_SECRET_ACCESS_KEY: "local", AWS_REGION: "ap-northeast-1",
        },
      });
    const output = `${result.stdout}${result.stderr}`;
    for (const secret of ["Private", "private.person", "moderator@", "private.png"]) {
      expect(output).not.toContain(secret);
    }
    return { status: result.status, output };
  };

  it("lists, then sets received + 365 days only where ttl is missing", async () => {
    const recent = "2026-11-19T05:17:00.000Z";
    const old = "2025-10-01T00:00:00.000Z";
    await putItem(plaza, inquiry("11111111-1111-4111-8111-111111111111", recent));
    await putItem(plaza, inquiry("22222222-2222-4222-8222-222222222222", old, { source: "mail" }));
    await putItem(plaza, inquiry("33333333-3333-4333-8333-333333333333", recent, { ttl: 1_900_000_000 }));
    const keyOf = (id: string) => ({ pk: "INQUIRY", sk: `INQUIRY#${id}` });
    const before = await getItem(plaza, keyOf("11111111-1111-4111-8111-111111111111"));

    const dry = run();
    expect(dry.status).toBe(0);
    expect(dry.output).toContain("DRY RUN");
    expect(dry.output).toContain("already have ttl: 1, to set: 2");
    expect(dry.output).toContain("INQUIRY#11111111-1111-4111-8111-111111111111");
    expect(dry.output).toMatch(/write cost: about \d+ WCU on the table and \d+ WCU on GSI7/);
    expect(dry.output).toContain("(past: deleted by DynamoDB within a few days)");
    expect(dry.output).toContain("Nothing was written.");
    expect((await getItem(plaza, keyOf("11111111-1111-4111-8111-111111111111"))).ttl).toBeUndefined();

    const written = run("--write");
    expect(written.status).toBe(0);
    expect(written.output).toContain("done: set 2, skipped 0");
    const after = await getItem(plaza, keyOf("11111111-1111-4111-8111-111111111111"));
    expect(after.ttl).toBe(inquiryDeleteAtEpochSeconds(recent));
    // Only ttl changed.
    const { ttl: _ttl, ...rest } = after;
    expect(rest).toEqual(before);
    expect((await getItem(plaza, keyOf("22222222-2222-4222-8222-222222222222"))).ttl)
      .toBe(inquiryDeleteAtEpochSeconds(old));
    expect((await getItem(plaza, keyOf("33333333-3333-4333-8333-333333333333"))).ttl).toBe(1_900_000_000);

    const again = run();
    expect(again.output).toContain("already have ttl: 3, to set: 0");
  });

  it("asks for the table and writes nothing without it", () => {
    const result = spawnSync(process.execPath, [script], { encoding: "utf8" });
    expect(result.status).toBe(2);
  });
});
