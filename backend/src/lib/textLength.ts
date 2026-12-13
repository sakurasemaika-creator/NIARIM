/**
 * Length in grapheme clusters — what a person counts as characters, and
 * what the app's input fields enforce with Flutter's `maxLength`.
 *
 * `String.length` counts UTF-16 code units instead: a title of 60 emoji
 * is 60 characters in the field (limit 100) but 120 by `.length`, so it
 * passed the form, uploaded to YouTube, and was then refused here with
 * INVALID_TITLE — a registration that could never succeed. Counting the
 * same way on both sides keeps the boundary where the form shows it.
 */
const segmenter =
  typeof Intl !== "undefined" && "Segmenter" in Intl
    ? new Intl.Segmenter(undefined, { granularity: "grapheme" })
    : null;

export function graphemeLength(text: string): number {
  if (!segmenter) return [...text].length;
  let count = 0;
  for (const _segment of segmenter.segment(text)) count++;
  return count;
}
