import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { badRequest, ok } from "../../lib/response";
import { decodePageCursor, encodePageCursor, requestedPageSize } from "../../lib/pagination";
import type { WorkItem } from "../../lib/types";
import { TABLE_ITEM_TYPE } from "../../lib/types";
import {
  type AuthorReads, authorProfiles, rememberedAuthorProfiles, withAuthors,
} from "../../lib/authorProfiles";
import { isOnSide, plazaSideParam } from "../../lib/plazaSide";
import { blockedFromViewer } from "./blocks";
import { toPublicWork } from "./_publicWork";
import { queryPlazaIndex, readWorksById, type PlazaIndexEntry } from "../../lib/plazaIndexes";

/** Author names one search reply may read from the table (0.5 RCU each). */
const NAME_READ_BUDGET = 25;

/**
 * GSI4 keyset paging. Each reply contains at most 25 works, even for search.
 * Search scans bounded 25-item Dynamo pages, so it never loads all works.
 * The cursor advances over scanned items, not just matched ones.
 * Always re-read candidates from the primary table with strong consistency:
 * GSI4 may lag a privacy change and must not leak its cached metadata.
 */
export async function getLatestWorks(event: APIGatewayProxyEventV2) {
  const qp = event.queryStringParameters ?? {};
  const limit = requestedPageSize(qp.limit);
  const query = (qp.q ?? "").trim().toLowerCase();
  // Bound the term-matching work one request can demand: a query is a
  // handful of words, never thousands of terms to test against every
  // scanned work (anonymous searches are not rate-limited per account).
  if (query.length > 200) {
    badRequest("検索語が長すぎます", "SEARCH_QUERY_TOO_LONG");
  }
  const tagMode = qp.tagMode === "true";
  const exact = qp.exact === "true";
  // One side of the plaza (landscape or portrait works) when `side` is given.
  // The index copy decides which works are read again; the fresh copy is
  // checked again, so a work whose side just changed is not shown on its
  // old side.
  const side = plazaSideParam(qp.side);
  const scope = `latest|${query}|${tagMode}|${exact}${side ? `|${side}` : ""}`;
  let key = decodePageCursor(qp.cursor, scope);
  const blocked = await blockedFromViewer(event);
  const terms = searchTerms(query);
  // The author part of a search matches the author's current name (their
  // USER item). Only works a title or tag cannot decide need it; a warm
  // Lambda reuses the names it remembers, and one reply reads at most
  // NAME_READ_BUDGET names from the table. When that runs out the reply
  // stops before the first work it cannot decide, and its cursor continues
  // from there, so the next reply goes on without skipping a work.
  const names = new Map<string, string>();
  const nameReads: AuthorReads = { keys: 0 };
  const needsName = (work: Searchable) =>
    // An authorId the profile reader cannot look up (over 64 characters,
    // damaged or legacy data) must not hold the page up forever: its name
    // is simply unknown, like an erased author's.
    typeof work.authorId === "string" && work.authorId.length <= 64 &&
    isOnSide(work, side) &&
    matchesSearch(work, terms, tagMode, exact, undefined) === undefined &&
    !names.has(work.authorId);
  const learn = (profiles: Map<string, { channelName: string }>) => {
    for (const [id, profile] of profiles) names.set(id, profile.channelName);
  };
  const readNames = async (items: Searchable[], budget: number) => {
    const unknown = () => items.filter(needsName).map((work) => work.authorId as string);
    learn(rememberedAuthorProfiles(unknown()));
    const missing = [...new Set(unknown())].slice(0, Math.max(0, budget));
    if (missing.length) learn(await authorProfiles(missing, nameReads));
  };
  const matches = (work: Searchable) =>
    matchesSearch(work, terms, tagMode, exact, names.get(work.authorId ?? "") ?? "") === true;
  const works: WorkItem[] = [];
  // Bound Lambda read cost even for a rare query with few matches: at most
  // 10 index pages and NAME_READ_BUDGET names per reply.
  let more = true;
  for (let scan = 0; scan < 10 && works.length < limit && more; scan++) {
    const result = await queryPlazaIndex("latest", {
      KeyConditionExpression: "gsi4pk = :pk",
      ExpressionAttributeValues: { ":pk": "LATEST" },
      ScanIndexForward: false,
      Limit: limit - works.length,
      ...(key ? { ExclusiveStartKey: key } : {}),
    });
    const indexed = result.items;
    let decided = indexed;
    if (query) {
      await readNames(indexed, NAME_READ_BUDGET - nameReads.keys);
      const stop = indexed.findIndex(needsName);
      if (stop >= 0) decided = indexed.slice(0, stop);
    }
    // A search reads again (strongly consistent, for privacy) only the works
    // whose indexed copy matches; each is matched again on the fresh copy,
    // so a stale index entry neither shows a work nor adds one. Without this
    // a search for a rare word read up to 250 works per request.
    const listed = decided.filter((c) => typeof c.title === "string" && isOnSide(c, side));
    const candidates = query ? listed.filter(matches)
      : side ? decided.filter((c) => isOnSide(c, side)) : decided;
    const active = await currentPublicWorks(candidates);
    // A fresh copy whose title no longer matches may need its author's name.
    if (query) await readNames([...active.values()], Number.POSITIVE_INFINITY);
    for (const candidate of candidates) {
      const work = active.get(candidate.workId ?? "");
      if (work && !blocked.has(work.authorId) && isOnSide(work, side) &&
          (!query || matches(work))) works.push(work);
    }
    if (decided.length < indexed.length) {
      // Out of names: continue right after the last work this reply decided.
      const last = decided[decided.length - 1];
      if (last) key = latestIndexKey(last);
      more = true;
      break;
    }
    key = result.lastEvaluatedKey;
    more = Boolean(key);
  }
  return ok({
    works: await withAuthors(works.map(toPublicWork)),
    nextCursor: more ? encodePageCursor(key, scope) : null,
  });
}

/** The latest-index position of [entry], to start the next page right after it. */
function latestIndexKey(entry: PlazaIndexEntry<"latest">): Record<string, unknown> {
  return { pk: entry.pk, sk: entry.sk, gsi4pk: entry.gsi4pk, gsi4sk: entry.gsi4sk };
}

/**
 * GSI results can contain recently hidden or deleted works. Query results
 * are only identifiers/order hints; only META records read again supply
 * public titles, thumbnails and search data. They are read eventually
 * consistently, with works hidden in the last minutes read again strongly
 * (readWorksById "list"), so a hidden work never comes back.
 */
async function currentPublicWorks(candidates: PlazaIndexEntry<"latest">[]): Promise<Map<string, WorkItem>> {
  const ids = [...new Set(candidates.map(c => c.workId).filter(
    (id): id is string => typeof id === "string" &&
      /^[A-Za-z0-9_-]{11}$/.test(id),
  ))];
  if (!ids.length) return new Map();
  const visible = new Map<string, WorkItem>();
  for (const raw of (await readWorksById(ids, { consistent: "list" })).values()) {
    const work = raw as WorkItem;
    if (work.itemType === TABLE_ITEM_TYPE.Work &&
        work.isNiarimPublished && !work.moderationHidden &&
        (work.youtubePrivacyStatus === "public" ||
         work.youtubePrivacyStatus === "unlisted")) {
      visible.set(work.workId, work);
    }
  }
  return visible;
}

/** What a search reads of a work: its index entry, or the work read again. */
type Searchable = Partial<Pick<WorkItem, "title" | "tags" | "authorId" | "isShort">>;

interface SearchTerm {
  negative: boolean;
  term: string;
}

function searchTerms(query: string): SearchTerm[] {
  return (query.match(/-?"[^"]+"|-?\S+/g) ?? []).map((raw) => {
    const negative = raw.startsWith("-") && raw.length > 1;
    return {
      negative,
      term: (negative ? raw.slice(1) : raw).replace(/"/g, "").replace(/^[#\uFF03]+/, ""),
    };
  });
}

/**
 * Whether [work] matches every term. [author] is the author's current name;
 * when it is not known yet (undefined) the answer is undefined if the name
 * could still change it, so the caller reads names only for those works.
 */
function matchesSearch(
  work: Searchable, terms: SearchTerm[], tagMode: boolean, exact: boolean,
  author: string | undefined,
): boolean | undefined {
  if (!terms.length) return true;
  const title = (work.title ?? "").toLowerCase();
  const name = author?.toLowerCase();
  let unknown = false;
  for (const { negative, term } of terms) {
    // A term that is only "#" (or an empty quote) matches nothing, as in
    // the app: "".includes would otherwise match every title and tag.
    if (!term) {
      if (!negative) return false;
      continue;
    }
    const foundTag = (work.tags ?? []).some((tag) => {
      const normalized = tag.trim().toLowerCase().replace(/^[#＃\s]+/, "").trim();
      return exact ? normalized === term : normalized.includes(term);
    });
    let found: boolean | undefined;
    if (tagMode) {
      found = foundTag;
    } else if (foundTag || (exact ? title === term : title.includes(term))) {
      found = true;
    } else if (name === undefined) {
      found = undefined;
    } else {
      found = exact ? name === term : name.includes(term);
    }
    if (found === undefined) {
      unknown = true;
    } else if (negative ? found : !found) {
      return false;
    }
  }
  return unknown ? undefined : true;
}
