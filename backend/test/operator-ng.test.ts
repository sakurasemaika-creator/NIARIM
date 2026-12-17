import { beforeEach, describe, expect, it, vi } from "vitest";
import { GetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";

const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({ niarimUserId: "Nauthor" })),
}));
import {
  operatorNgCategory,
  type OperatorNgField,
} from "../src/lib/operatorNg";
import { updateTags } from "../src/api/routes/tags";
import { updateWorkMetadata } from "../src/api/routes/workMetadata";

const fields: OperatorNgField[] = ["title", "description", "tag", "username"];

describe("operator NG: ordinary story wording passes", () => {
  // 参考リスト（Qiita/ニコニコ運営NG等）の広い語は採用していない。
  // 物語タイトル・地名・技法名として普通に現れるものは全フィールドで通る。
  const allowed = [
    "死亡フラグが立つ話",
    "殺すつもりはなかった",
    "事故物件の幽霊",
    "暴力と平和について",
    "大麻比古神社への旅", // 地名・神社名
    "神宮大麻のお札",
    "エッチング技法の解説",
    "パチンコ屋の日常",
    "ウルトラマンコスモス風アニメ",
    "セックス・ピストルズ風バンドの話",
    "R-18指定の映画レビュー",
    "変態仮面へのオマージュ",
    "死ねと言われた日",
    "公式グッズを作ってみた", // ブランド名なしの「公式」は通す
    "NIARIMファンの集い", // ファン名乗りはなりすましではない
    "MIRANIMA作品のファンアート",
    "2026年12月17日の記録",
    "第090話 最終回",
    "連絡はプロフィールのリンクから",
  ];
  it.each(allowed)("%s", (text) => {
    for (const field of fields) {
      expect(operatorNgCategory(text, field), field).toBeNull();
    }
  });
});

describe("operator NG: impersonation", () => {
  const blocked = [
    "NIARIM公式",
    "NIARIM 公式アカウント",
    "公式NIARIM",
    "MIRANIMA運営",
    "NIARIMサポート窓口",
    "NIARIM official",
    "official MIRANIMA support",
    "NIARIM oficial",
    "NIARIM administración",
    "MIRANIMA officiel",
    "NIARIM 공식",
    "NIARIM 운영",
    "NIARIM官方",
    "MIRANIMA營運",
    "にありむ公式",
  ];
  it.each(blocked)("%s", (text) => {
    for (const field of fields) {
      expect(operatorNgCategory(text, field), field).toBe("impersonation");
    }
  });

  it("username alone is stricter than a title", () => {
    expect(operatorNgCategory("NIARIM", "username")).toBe("impersonation");
    expect(operatorNgCategory("運営", "username")).toBe("impersonation");
    expect(operatorNgCategory("公式", "username")).toBe("impersonation");
    expect(operatorNgCategory("NIARIM", "title")).toBeNull();
    expect(operatorNgCategory("運営の裏側", "title")).toBeNull();
    expect(operatorNgCategory("NIARIMファン", "username")).toBeNull();
  });
});

describe("operator NG: clearly illegal phrases", () => {
  const blocked = [
    "児童ポルノ",
    "児 童 ポ ル ノ",
    "child porn",
    "pornografía infantil",
    "pédopornographie",
    "아동 포르노",
    "儿童色情",
    "兒童色情",
    "闇バイト募集",
    "受け子募集しています",
    "銀行口座売ります",
    "覚醒剤売ります",
    "大麻販売中",
    "sell cocaine here",
  ];
  it.each(blocked)("%s", (text) => {
    for (const field of fields) {
      expect(operatorNgCategory(text, field), field).toBe("illegal");
    }
  });

  it("drug and weapon words alone pass (story, place, news-like titles)", () => {
    expect(operatorNgCategory("大麻の歴史", "title")).toBeNull();
    expect(operatorNgCategory("拳銃を持った少女", "title")).toBeNull();
    expect(operatorNgCategory("麻薬捜査官の物語", "title")).toBeNull();
  });
});

describe("operator NG: personal information patterns", () => {
  const blocked = [
    "連絡先は taro@example.com です",
    "090-1234-5678 に電話して",
    "09012345678",
    "03-1234-5678",
    "+81 90-1234-5678",
    "1234-5678-9012-3456",
  ];
  it.each(blocked)("%s", (text) => {
    for (const field of fields) {
      expect(operatorNgCategory(text, field), field).toBe("personalInfo");
    }
  });
});

const work = {
  itemType: "WORK",
  pk: "WORK#abcdefghijk",
  sk: "META",
  workId: "abcdefghijk",
  authorId: "Nauthor",
  title: "Work",
  tags: ["作画"],
  lockedTags: [],
  tagNgWords: [],
  isNiarimPublished: true,
  youtubePrivacyStatus: "public",
  moderationHidden: false,
};
const event = (body: object) =>
  ({ headers: {}, body: JSON.stringify(body) }) as APIGatewayProxyEventV2;

beforeEach(() => {
  send.mockReset();
  process.env.TABLE_NAME = "test-table";
  send.mockImplementation(async (command) => {
    if (command instanceof GetCommand) return { Item: { ...work } };
    if (command instanceof UpdateCommand) {
      const values = command.input.ExpressionAttributeValues ?? {};
      return {
        Attributes: {
          ...work,
          tags: values[":tags"] ?? work.tags,
          lockedTags: values[":lockedTags"] ?? work.lockedTags,
          tagNgWords: values[":tagNgWords"] ?? [],
        },
      };
    }
    return {};
  });
});

describe("operator NG: routes", () => {
  it("blocks adding an operator-NG tag, distinct from the author's list", async () => {
    await expect(
      updateTags(event({ action: "add", tag: "NIARIM公式" }), work.workId),
    ).rejects.toMatchObject({ statusCode: 403, code: "OPERATOR_NG_BLOCKED" });
  });

  it("blocks renaming a tag into an operator-NG tag", async () => {
    await expect(
      updateTags(
        event({ action: "rename", tag: "作画", newTag: "090-1234-5678" }),
        work.workId,
      ),
    ).rejects.toMatchObject({ statusCode: 403, code: "OPERATOR_NG_BLOCKED" });
  });

  it("lets an ordinary story tag through", async () => {
    const result = await updateTags(
      event({ action: "add", tag: "死亡フラグ" }),
      work.workId,
    );
    expect(result.statusCode).toBe(200);
  });

  it("blocks title/description edits before any write", async () => {
    await expect(
      updateWorkMetadata(
        event({ title: "MIRANIMA運営からのお知らせ", description: "" }),
        work.workId,
      ),
    ).rejects.toMatchObject({ statusCode: 403, code: "OPERATOR_NG_BLOCKED" });
    await expect(
      updateWorkMetadata(
        event({ title: "普通のタイトル", description: "連絡先 taro@example.com" }),
        work.workId,
      ),
    ).rejects.toMatchObject({ statusCode: 403, code: "OPERATOR_NG_BLOCKED" });
    expect(
      send.mock.calls.some(([c]) => c instanceof UpdateCommand),
    ).toBe(false);
  });
});
