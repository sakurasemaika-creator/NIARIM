/**
 * YouTubeのクォータの1日（11章）。
 *
 * YouTube Data APIの1日のクォータ（`videos.insert`の専用の100件/日を含む。
 * 10章）は、米国太平洋時間（America/Los_Angeles）の0時に戻る。NIARIMの
 * 投稿枠（利用者ごと・全体の100件）はこれに合わせ、同じ0時で切り替える。
 * 日本時間では、冬は17時、米国の夏時間（3月の第2日曜〜11月の第1日曜）の
 * 間は16時。
 *
 * 夏時間の切り替えは現地の午前2時なので、0時がずれたり2回来たりする日は無い
 * （切り替えの日は1日が23時間・25時間になるだけ）。
 */

const PACIFIC_TIME_ZONE = "America/Los_Angeles";

const pacificClock = new Intl.DateTimeFormat("en-US", {
  timeZone: PACIFIC_TIME_ZONE,
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  second: "2-digit",
  hourCycle: "h23",
});

interface WallClock {
  year: number;
  month: number;
  day: number;
  hour: number;
  minute: number;
  second: number;
}

/** [at]の太平洋時間の日付と時刻。 */
function pacificWallClock(at: Date): WallClock {
  const parts: Record<string, number> = {};
  for (const part of pacificClock.formatToParts(at)) {
    if (part.type !== "literal") parts[part.type] = Number(part.value);
  }
  return {
    year: parts.year,
    month: parts.month,
    day: parts.day,
    // Some ICU builds write midnight as 24 even with h23.
    hour: parts.hour === 24 ? 0 : parts.hour,
    minute: parts.minute,
    second: parts.second,
  };
}

/** [at]での太平洋時間とUTCの差（ミリ秒。冬は−8時間、夏時間は−7時間）。 */
function pacificOffsetMs(at: Date): number {
  const wall = pacificWallClock(at);
  const wallAsUtc = Date.UTC(
    wall.year,
    wall.month - 1,
    wall.day,
    wall.hour,
    wall.minute,
    wall.second,
  );
  const wholeSeconds = Math.floor(at.getTime() / 1000) * 1000;
  return wallAsUtc - wholeSeconds;
}

const pad2 = (value: number) => String(value).padStart(2, "0");

/**
 * [now]が入っているYouTubeのクォータの1日（太平洋時間の日付、yyyymmdd）。
 * 投稿枠のカウンターのキーに使う。
 */
export function youtubeQuotaDay(now: Date = new Date()): string {
  const wall = pacificWallClock(now);
  return `${wall.year}${pad2(wall.month)}${pad2(wall.day)}`;
}

/**
 * [now]の後で、YouTubeのクォータが次に戻る時刻（次の太平洋時間の0時）。
 * ちょうど0時の[now]には、その次の0時（24時間後。切り替えの日は23・25時間後）
 * を返す。
 */
export function nextYoutubeQuotaReset(now: Date = new Date()): Date {
  const wall = pacificWallClock(now);
  // 次の日の0時を、太平洋時間の時計の値のままUTCとして置き、差を引いて直す。
  // 0時は夏時間の切り替え（午前2時）に入らないので、2回で決まる。
  const nextMidnightWall = Date.UTC(wall.year, wall.month - 1, wall.day + 1);
  let at = nextMidnightWall + 8 * 60 * 60 * 1000;
  for (let i = 0; i < 3; i++) {
    const corrected = nextMidnightWall - pacificOffsetMs(new Date(at));
    if (corrected === at) break;
    at = corrected;
  }
  return new Date(at);
}
