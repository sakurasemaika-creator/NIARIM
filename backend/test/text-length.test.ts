import { describe, expect, it } from "vitest";
import { exceedsGraphemes, graphemeLengthUpTo } from "../src/lib/textLength";

const graphemeLength = (text: string) => graphemeLengthUpTo(text, 10000);

// The app fields cap titles/tags/descriptions with Flutter's maxLength,
// which counts grapheme clusters. The server must count the same way:
// with UTF-16 `.length`, a 60-emoji title (60 characters, limit 100)
// uploaded to YouTube and was then refused with INVALID_TITLE.
describe("graphemeLengthUpTo / exceedsGraphemes", () => {
  it("counts plain and Japanese text as before", () => {
    expect(graphemeLength("")).toBe(0);
    expect(graphemeLength("abc")).toBe(3);
    expect(graphemeLength("手描きアニメーション")).toBe(10);
  });

  it("counts emoji as one character each", () => {
    expect(graphemeLength("🎨".repeat(100))).toBe(100);
    expect(graphemeLength("🎨".repeat(101))).toBe(101);
    expect(exceedsGraphemes("🎨".repeat(1000), 1000)).toBe(false);
    expect(exceedsGraphemes("🎨".repeat(1001), 1000)).toBe(true);
  });

  it("counts ZWJ and combining sequences as one character", () => {
    expect(graphemeLength("👨‍👩‍👧‍👦")).toBe(1);
    expect(graphemeLength("é")).toBe(1);
    expect(graphemeLength("🇯🇵")).toBe(1);
  });
});
