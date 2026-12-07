// The author name and icon have one source: the author's USER#{id}/META item
// (lib/authorProfiles.ts). A work never carries a copy, and every reply that
// lists works adds the current name with withAuthors/withAuthor. This reads
// the sources so a new route or a new copy cannot slip in unnoticed.
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";

const src = join(__dirname, "..", "src");

function sourceFiles(dir: string): string[] {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) return sourceFiles(path);
    return entry.name.endsWith(".ts") ? [path] : [];
  });
}

const withoutComments = (text: string) =>
  text.replace(/\/\*[\s\S]*?\*\//g, "").replace(/^\s*\/\/.*$/gm, "");

const relative = (path: string) => path.slice(src.length + 1);

describe("author name and icon come from the account only", () => {
  const files = sourceFiles(src);

  it("toPublicWork never puts a name or icon on a work", () => {
    const text = withoutComments(readFileSync(join(src, "api/routes/_publicWork.ts"), "utf8"));
    const body = text.slice(text.indexOf("export function toPublicWork"),
      text.indexOf("export function toUnavailableWork"));
    expect(body).not.toMatch(/channelName|channelAvatarUrl|channelInfoCachedAt/);
  });

  it("a new work row is written without a copy of the name", () => {
    const text = withoutComments(readFileSync(join(src, "api/routes/worksCreate.ts"), "utf8"));
    // The only mention is the account's own channel cache.
    const uses = [...text.matchAll(/channel(Name|AvatarUrl|InfoCachedAt)/g)].map((m) => m.index!);
    const cache = text.indexOf("cacheChannelInfo(auth.niarimUserId");
    expect(cache).toBeGreaterThan(0);
    for (const at of uses) {
      expect(at > cache && at < cache + 300, `worksCreate.ts at ${at}`).toBe(true);
    }
  });

  it("every route that lists works adds the current author", () => {
    const listing = files.filter((path) => {
      const text = withoutComments(readFileSync(path, "utf8"));
      return /\btoPublicWork\(|\btoOwnerWork\(/.test(text) && !path.endsWith("_publicWork.ts");
    });
    expect(listing.length).toBeGreaterThan(5);
    for (const path of listing) {
      const text = withoutComments(readFileSync(path, "utf8"));
      expect([relative(path), /\bwithAuthors?\(/.test(text)]).toEqual([relative(path), true]);
    }
  });

  it("only the account, admin and channel code read channelName", () => {
    const allowed = new Set([
      "api/routes/_publicWork.ts", // the empty name of an unavailable work
      "api/routes/admin.ts",
      "api/routes/follows.ts",
      "api/routes/reposts.ts", // the reposter's current name, from the account
      "api/routes/worksCreate.ts",
      "api/routes/worksLatest.ts", // search by the current name
      "api/routes/youtubeChannelRefresh.ts",
      "lib/auth.ts",
      "lib/authorProfiles.ts",
      "lib/moderationTriage.ts",
      "lib/types.ts",
      "lib/youtube.ts",
    ]);
    const readers = files
      .filter((path) => /channelName/.test(withoutComments(readFileSync(path, "utf8"))))
      .map(relative)
      .sort();
    expect(readers.filter((path) => !allowed.has(path))).toEqual([]);
  });
});
