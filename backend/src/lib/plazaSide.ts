import { badRequest } from "./response";

/**
 * The two sides of the plaza: works in landscape and works in portrait
 * (`isShort`, decided from the video's shape when it is posted). Every list
 * of the app shows one side at a time; the latest and ranking routes take
 * `side=landscape|portrait` so the website can show one side as well.
 */
export type PlazaSide = "landscape" | "portrait";

/** The `side` query parameter, or undefined when it is not given. */
export function plazaSideParam(raw: string | undefined): PlazaSide | undefined {
  if (raw === undefined || raw === "") return undefined;
  if (raw === "landscape" || raw === "portrait") return raw;
  badRequest("作品の画面の向きの指定が不正です", "INVALID_PLAZA_SIDE");
}

/** Whether [work] belongs to [side] (every work, when no side is given). */
export function isOnSide(work: { isShort?: unknown }, side: PlazaSide | undefined): boolean {
  return side === undefined || (work.isShort === true) === (side === "portrait");
}
