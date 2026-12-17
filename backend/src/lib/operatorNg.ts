import { forbidden } from "./response";

/**
 * 運営共通のNG判定（作品タイトル・概要欄・タグ・ユーザー名）。
 *
 * 作者が作品ごとに決めるタグNGワード（routes/tags.ts）とは別物で、こちらは
 * 運営が全作品・全ユーザーに共通で適用する。ただし広いNGリストは入れない:
 * 「死亡」「殺す」「事故」「大麻」「エッチ」のような語は物語のタイトルや
 * 地名・技法名にも普通に現れるため、単語だけでは弾かず、既存の通報・巡回
 * （moderation.ts）に委ねる。ここで即ブロックするのは、誤判定がほぼ無い
 * 次の3カテゴリだけ。
 *
 * 1. impersonation: NIARIM/MIRANIMA の運営・公式なりすまし
 *    （ブランド名と「公式/運営/official」等の近接、ユーザー名では
 *    ブランド名単独や「運営」単独も）。
 * 2. illegal: 明らかな違法物の名称・違法行為の勧誘フレーズ
 *    （児童ポルノ等の名称、闇バイト募集、薬物・銃器の販売勧誘など）。
 *    物語で使われる単語（殺す・死亡・暴力など）は含めない。
 * 3. personalInfo: メールアドレス・電話番号等の個人情報の形式。
 *
 * リストはDBではなくこのファイルの設定として持つ。判定は正規化
 * （NFKC・小文字化・ラテン文字のアクセント除去・カタカナ→ひらがな・
 * 空白や区切り記号の除去）した文字列への部分一致で、空白や記号を挟む
 * 言い換え（「NIARIM 公式」「児 童 ポ ル ノ」）も同じに扱う。
 * 拒否文言にもエラーにも、該当した語自体は含めない（言い換え回避防止）。
 */

export type OperatorNgField = "title" | "description" | "tag" | "username";
export type OperatorNgCategory =
  | "impersonation"
  | "illegal"
  | "personalInfo";

/** エラーコード（アプリ側は7言語文言へ対応させる）。 */
export const OPERATOR_NG_CODE = "OPERATOR_NG_BLOCKED";

/** 照合用に文字列を潰す（個人情報パターンは潰す前の形で別に見る）。 */
function compact(value: string): string {
  return value
    .normalize("NFKC")
    .toLowerCase()
    // ラテン文字のアクセントだけ落とす（administración → administracion）。
    // 日本語の濁点結合文字（U+3099等）は範囲外なので残る。
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .normalize("NFC")
    // カタカナ→ひらがな（ポルノ／ぽるの、バイト／ばいとを同一視）。
    .replace(/[ァ-ヶ]/g, (ch) =>
      String.fromCharCode(ch.charCodeAt(0) - 0x60),
    )
    // 空白・ゼロ幅・区切り記号を落とす（挟み込み回避を同じ判定にする）。
    .replace(
      /[\s\u200b-\u200d\ufeff・･\-_—~〜*＊/\\|｜:：;；,.。、!！?？'"“”‘’()（）[\]【】{}<>〈〉«»#＃@+＋=＝]/g,
      "",
    );
}

const BRAND = "(?:niarim|miranima|にありむ|みらにま)";
// 7言語（ja/en/es/fr/ko/zh/zh_Hant）の「公式・運営・管理・サポート」相当。
const OFFICIAL_WORDS = [
  "公式", "運営", "管理者", "事務局", "サポート", "official", "admin",
  "administrator", "support", "staff", "oficial", "administracion",
  "soporte", "officiel", "administration", "assistance", "공식", "운영",
  "관리자", "官方", "运营", "營運", "管理员", "管理員",
].map(compact);
const OFFICIAL = `(?:${OFFICIAL_WORDS.join("|")})`;
// ブランド名と公式系の語が近接する形だけをなりすましとみなす。
// 「公式」単独のタイトル（自分の公式作品など）や「NIARIMファン」は通す。
const IMPERSONATION = new RegExp(
  `${BRAND}.{0,4}${OFFICIAL}|${OFFICIAL}.{0,4}${BRAND}`,
);
// ユーザー名は表示そのものが名乗りになるため少しだけ厳しくする:
// ブランド名単独、「運営」「事務局」を含む名乗り、公式系の語単独。
const USERNAME_EXACT = new Set(
  ["niarim", "miranima", "にありむ", "みらにま", ...OFFICIAL_WORDS].map(
    compact,
  ),
);
const USERNAME_CONTAINS = ["運営", "事務局"].map(compact);

/**
 * 明らかな違法系のフレーズ（単語ではなく名称・勧誘の形）。
 * 児童性的搾取物の名称は7言語、その他は ja/en 中心。
 */
const ILLEGAL_PHRASES = [
  // 児童性的搾取物の名称（ja/en/es/fr/ko/zh/zh_Hant）。
  "児童ポルノ", "幼児ポルノ", "児童買春", "児童売春",
  "child porn", "child pornography",
  "pornografía infantil", "pornographie infantile", "pédopornographie",
  "아동 포르노", "아동성착취물", "儿童色情", "兒童色情",
  // 犯罪の勧誘・斡旋。
  "闇バイト募集", "闇バイト紹介", "受け子募集", "出し子募集", "かけ子募集",
  "口座売買", "銀行口座販売", "銀行口座売ります",
  "偽造免許証販売", "偽造パスポート販売",
  "売春斡旋", "売春募集", "援交募集", "援助交際募集",
  "盗撮動画販売", "リベンジポルノ販売",
].map(compact);

// 薬物・銃器は単語では弾かない（大麻は地名・神札、銃は物語にも出る）。
// 販売勧誘の形（売ります／販売します／販売中／譲ります／買えます）だけ。
const ILLEGAL_SALE = new RegExp(
  "(?:覚醒剤|大麻|麻薬|こかいん|へろいん|拳銃|銃器).{0,6}" +
    "(?:売ります|販売します|販売中|譲ります|譲渡します|買えます|購入できます)",
);
const ILLEGAL_SALE_EN =
  /(?:sell|selling|buy).{0,10}(?:meth|cocaine|heroin|fentanyl)/;

const EMAIL = /[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}/;
// 電話番号候補（区切りあり／なし・国際形式）。桁数で最終判定する。
const PHONE_CANDIDATES = [
  /\+\d{1,3}[- ]?(?:\d[- ]?){7,}\d/g,
  /(?<!\d)0\d{1,4}[- ]\d{1,4}[- ]\d{4}(?!\d)/g,
  /(?<!\d)0\d{9,10}(?!\d)/g,
];
// カード番号・マイナンバー等の4桁区切り（区切りなしの数字列は弾かない）。
const GROUPED_NUMBER = /(?<!\d)(?:\d{4}[- ]){2,3}\d{4}(?!\d)/;

function hasPersonalInfo(value: string): boolean {
  const text = value.normalize("NFKC").toLowerCase();
  if (EMAIL.test(text)) return true;
  if (GROUPED_NUMBER.test(text)) return true;
  for (const pattern of PHONE_CANDIDATES) {
    pattern.lastIndex = 0; // /g 正規表現の状態を呼び出し間で持ち越さない
    for (const match of text.matchAll(pattern)) {
      const digits = match[0].replace(/\D/g, "").length;
      // 日本の電話番号は10〜11桁、国際形式は国番号込みで9〜15桁。
      if (
        match[0].startsWith("+")
          ? digits >= 9 && digits <= 15
          : digits >= 10 && digits <= 11
      ) {
        return true;
      }
    }
  }
  return false;
}

/**
 * [text] が運営共通NGに該当すればそのカテゴリ、しなければ null。
 * [field] が "username" のときだけ、なりすまし判定を少し厳しくする。
 */
export function operatorNgCategory(
  text: string,
  field: OperatorNgField,
): OperatorNgCategory | null {
  if (!text) return null;
  if (hasPersonalInfo(text)) return "personalInfo";
  const flat = compact(text);
  if (IMPERSONATION.test(flat)) return "impersonation";
  if (
    field === "username" &&
    (USERNAME_EXACT.has(flat) ||
      USERNAME_CONTAINS.some((word) => flat.includes(word)))
  ) {
    return "impersonation";
  }
  if (
    ILLEGAL_PHRASES.some((phrase) => flat.includes(phrase)) ||
    ILLEGAL_SALE.test(flat) ||
    ILLEGAL_SALE_EN.test(flat)
  ) {
    return "illegal";
  }
  return null;
}

/** 該当すれば403で弾く。該当した語は文言に含めない。 */
export function assertOperatorNgAllowed(
  text: string,
  field: OperatorNgField,
): void {
  if (operatorNgCategory(text, field)) {
    forbidden(
      "使用できない表現が含まれています。内容を変更してください",
      OPERATOR_NG_CODE,
    );
  }
}
