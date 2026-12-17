import { describe, expect, it } from "vitest";
import { ApiError } from "../src/lib/response";
import { parseJsonObject } from "../src/lib/request";
import {
  decodePageCursor,
  encodePageCursor,
  requestedPageSize,
} from "../src/lib/pagination";
import { graphemeLengthUpTo } from "../src/lib/textLength";

// Regressions from the 2026-12-17 parser fuzzing run: seeded mutations
// of request bodies and page cursors must only ever produce a value or
// an ApiError (400), never another exception type.
describe("request parsing under mutation", () => {
  let seed = 20261217;
  const rng = () =>
    (seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff;

  it("mutated JSON bodies yield an object or ApiError", () => {
    const base =
      '{"title":"abc","count":3,"tags":["a","b"],"nested":{"x":true}}';
    for (let i = 0; i < 2000; i++) {
      const chars = [...base];
      for (let k = 0; k < 1 + Math.floor(rng() * 6); k++) {
        chars[Math.floor(rng() * chars.length)] = String.fromCharCode(
          32 + Math.floor(rng() * 95),
        );
      }
      try {
        const value = parseJsonObject(chars.join(""));
        expect(typeof value).toBe("object");
        expect(Array.isArray(value)).toBe(false);
      } catch (error) {
        expect(error).toBeInstanceOf(ApiError);
      }
    }
  });

  it("deeply nested and huge bodies do not throw other errors", () => {
    for (const raw of [
      "[".repeat(10000) + "]".repeat(10000),
      '{"a":'.repeat(5000) + "1" + "}".repeat(5000),
      '{"__proto__":{"polluted":1}}',
    ]) {
      try {
        parseJsonObject(raw);
      } catch (error) {
        expect(error).toBeInstanceOf(ApiError);
      }
    }
    expect(({} as Record<string, unknown>).polluted).toBeUndefined();
  });

  it("mutated cursors yield string keys or ApiError", () => {
    const good = encodePageCursor({ pk: "USER#1", sk: "WORK#2" }, "scope-a")!;
    expect(decodePageCursor(good, "scope-a")).toEqual({
      pk: "USER#1",
      sk: "WORK#2",
    });
    expect(() => decodePageCursor(good, "scope-b")).toThrow(ApiError);
    const alphabet =
      "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    for (let i = 0; i < 2000; i++) {
      const chars = [...good];
      for (let k = 0; k < 1 + Math.floor(rng() * 4); k++) {
        chars[Math.floor(rng() * chars.length)] =
          alphabet[Math.floor(rng() * alphabet.length)];
      }
      try {
        const key = decodePageCursor(chars.join(""), "scope-a")!;
        expect(typeof key.pk).toBe("string");
        expect(typeof key.sk).toBe("string");
      } catch (error) {
        expect(error).toBeInstanceOf(ApiError);
      }
    }
  });

  it("page sizes stay within 1..25 or are ApiError", () => {
    for (const raw of ["0", "26", "-1", "2.5", "1e2", "0x10", "５", ""]) {
      try {
        const size = requestedPageSize(raw);
        expect(size).toBeGreaterThanOrEqual(1);
        expect(size).toBeLessThanOrEqual(25);
      } catch (error) {
        expect(error).toBeInstanceOf(ApiError);
      }
    }
  });

  it("grapheme counting stops just past the limit", () => {
    expect(graphemeLengthUpTo("🎨".repeat(1000), 10)).toBe(11);
    expect(graphemeLengthUpTo("\uD800\uDC00abc", 100)).toBe(4);
  });
});
