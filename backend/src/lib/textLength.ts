/**
 * Character counts the way the app's text fields count them: Unicode
 * grapheme clusters (Flutter's `maxLength` and `characters`). Counting
 * UTF-16 code units (`string.length`) instead refused titles the form had
 * accepted — 51 emoji are 51 characters in the field but 102 code units —
 * and for a post that refusal arrived only after the video was already on
 * YouTube.
 */
const segmenter = new Intl.Segmenter(undefined, { granularity: "grapheme" });

/** The number of grapheme clusters in [text], stopping once past [limit]. */
export function graphemeLengthUpTo(text: string, limit: number): number {
  let count = 0;
  for (const _segment of segmenter.segment(text)) {
    count += 1;
    if (count > limit) return count;
  }
  return count;
}

/** Whether [text] is longer than [limit] grapheme clusters. */
export function exceedsGraphemes(text: string, limit: number): boolean {
  return graphemeLengthUpTo(text, limit) > limit;
}
