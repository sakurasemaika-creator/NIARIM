import {
  BatchGetCommand,
  type BatchGetCommandInput,
  type BatchGetCommandOutput,
} from "@aws-sdk/lib-dynamodb";
import { ddb, Keys, tableName } from "./dynamo";
import { TABLE_ITEM_TYPE } from "./types";
import { operatorNgCategory } from "./operatorNg";

/**
 * The author name and icon shown anywhere in the Work Plaza (latest, search,
 * tags, the author page, rankings, bookmarks, reposts, the owner's works,
 * create/update replies, the admin and report-review screens) come from one
 * place only: the author's `USER#{id}/META` item, the same values the admin
 * screen shows. A work never carries a copy of them (works posted before this
 * may still hold an old copy, which is never read), so a name the author
 * refreshes reaches every place at once.
 *
 * Each response reads the distinct authors of its works in one
 * eventually-consistent BatchGet (at most 100 keys per call, unprocessed keys
 * retried). A USER item is far below 4 KB, so an author costs 0.5 RCU, once
 * per response however many of their works it lists, and not at all while a
 * warm Lambda still remembers them ({@link CACHE_MS}).
 */
export interface AuthorProfile {
  channelName: string;
  channelAvatarUrl: string;
}

/** How long a warm Lambda reuses an author it read. */
export const CACHE_MS = 60_000;
const CACHE_LIMIT = 5_000;
const BATCH_LIMIT = 100;
const ATTEMPTS = 4;

const NO_PROFILE: AuthorProfile = { channelName: "", channelAvatarUrl: "" };
const cache = new Map<string, { profile: AuthorProfile; at: number }>();

/** Drop what this Lambda remembers about [authorId] (its name just changed). */
export function forgetAuthorProfile(authorId: string): void {
  cache.delete(authorId);
}

/** Tests only: start from an empty cache. */
export function clearAuthorProfileCache(): void {
  cache.clear();
}

function remember(authorId: string, profile: AuthorProfile, now: number): void {
  cache.delete(authorId);
  cache.set(authorId, { profile, at: now });
  while (cache.size > CACHE_LIMIT) {
    const oldest = cache.keys().next().value;
    if (oldest === undefined) break;
    cache.delete(oldest);
  }
}

function isAuthorId(id: unknown): id is string {
  return typeof id === "string" && id.length > 0 && id.length <= 64;
}

/**
 * The authors of [authorIds] this Lambda still remembers, without reading
 * anything (a caller that pays for each read decides what to read with it).
 */
export function rememberedAuthorProfiles(
  authorIds: Iterable<unknown>,
): Map<string, AuthorProfile> {
  const now = Date.now();
  const profiles = new Map<string, AuthorProfile>();
  for (const id of new Set(authorIds)) {
    if (!isAuthorId(id)) continue;
    const cached = cache.get(id);
    if (cached && now - cached.at < CACHE_MS) profiles.set(id, cached.profile);
  }
  return profiles;
}

/** Counts the authors a caller had to read from DynamoDB (cache misses). */
export interface AuthorReads {
  keys: number;
}

/**
 * The current name and icon of each author in [authorIds]. An account that
 * does not exist (or was erased) has an empty name. Throws when DynamoDB keeps
 * some keys unprocessed, so a reply never shows a blank name by accident.
 * [reads], when given, is increased by the number of authors read from
 * DynamoDB (0.5 RCU each).
 */
export async function authorProfiles(
  authorIds: Iterable<unknown>,
  reads?: AuthorReads,
): Promise<Map<string, AuthorProfile>> {
  const now = Date.now();
  const profiles = new Map<string, AuthorProfile>();
  const missing: string[] = [];
  for (const id of new Set(authorIds)) {
    if (!isAuthorId(id)) continue;
    const cached = cache.get(id);
    if (cached && now - cached.at < CACHE_MS) {
      profiles.set(id, cached.profile);
    } else {
      missing.push(id);
    }
  }
  const table = tableName();
  if (reads) reads.keys += missing.length;
  for (let start = 0; start < missing.length; start += BATCH_LIMIT) {
    const chunk = missing.slice(start, start + BATCH_LIMIT);
    let requests: BatchGetCommandInput["RequestItems"] | undefined = {
      [table]: {
        Keys: chunk.map(Keys.user),
        ProjectionExpression:
          "pk, itemType, channelName, channelAvatarUrl, erasureReceipt",
      },
    };
    const found = new Set<string>();
    for (let attempt = 0; attempt < ATTEMPTS && requests &&
         Object.keys(requests).length; attempt++) {
      if (attempt > 0) {
        await new Promise((resolve) => setTimeout(resolve, 25 << attempt));
      }
      const result: BatchGetCommandOutput = await ddb.send(
        new BatchGetCommand({ RequestItems: requests }),
      );
      for (const raw of result.Responses?.[table] ?? []) {
        const pk = typeof raw.pk === "string" ? raw.pk : "";
        if (!pk.startsWith("USER#")) continue;
        const id = pk.slice("USER#".length);
        const live = raw.itemType === TABLE_ITEM_TYPE.User && !raw.erasureReceipt;
        const profile: AuthorProfile = live
          ? {
            // 運営共通NGに当たる名前は表示しない（導入前に保存された
            // なりすまし名もここで落とす。管理画面は生の値を別に読む）。
            channelName: typeof raw.channelName === "string" &&
                !operatorNgCategory(raw.channelName, "username")
              ? raw.channelName
              : "",
            channelAvatarUrl:
              typeof raw.channelAvatarUrl === "string" ? raw.channelAvatarUrl : "",
          }
          : NO_PROFILE;
        profiles.set(id, profile);
        remember(id, profile, now);
        found.add(id);
      }
      const rest = result.UnprocessedKeys?.[table]?.Keys;
      requests = rest?.length
        ? { [table]: { ...requests![table], Keys: rest } }
        : undefined;
    }
    if (requests && Object.keys(requests).length) {
      throw new Error("Author names could not be read; retry the request");
    }
    for (const id of chunk) {
      if (!found.has(id)) {
        profiles.set(id, NO_PROFILE);
        remember(id, NO_PROFILE, now);
      }
    }
  }
  return profiles;
}

/**
 * The name and icon of each account in [ids] that still exists, read like
 * {@link authorProfiles} (one eventually consistent BatchGet, 0.5 RCU per
 * account not remembered). Accounts that do not exist or were erased are
 * left out, so a follow list never shows an empty row for them.
 */
export async function accountProfiles(
  ids: Iterable<unknown>,
): Promise<Map<string, AuthorProfile>> {
  const profiles = await authorProfiles(ids);
  for (const [id, profile] of profiles) {
    if (profile === NO_PROFILE) profiles.delete(id);
  }
  return profiles;
}

/** [works] with each author's current name and icon. */
export async function withAuthors<T extends { authorId: string }>(
  works: readonly T[],
): Promise<Array<T & AuthorProfile>> {
  const profiles = await authorProfiles(works.map((work) => work.authorId));
  return works.map((work) => ({
    ...work,
    ...(profiles.get(work.authorId) ?? NO_PROFILE),
  }));
}

/** [work] with its author's current name and icon. */
export async function withAuthor<T extends { authorId: string }>(
  work: T,
): Promise<T & AuthorProfile> {
  return (await withAuthors([work]))[0];
}
