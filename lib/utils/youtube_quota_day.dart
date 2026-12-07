/// YouTubeのクォータの1日（作品広場の1日の投稿枠が戻る時刻）。
///
/// YouTube Data APIの1日のクォータ（動画のアップロードの100件/日を含む）は
/// 米国太平洋時間の0時に戻り、作品広場の投稿枠もサーバーが同じ0時で切り
/// 替える（`backend/src/lib/youtubeQuotaDay.ts`）。日本時間では、冬は17時、
/// 米国の夏時間の間は16時。
///
/// 戻る時刻はふつうサーバーが`resetsAt`で知らせる。これはそれを返さない
/// サーバーのときだけ使う、米国の夏時間の決まり（2007年から：3月の第2日曜の
/// 午前2時〔太平洋標準時〕から11月の第1日曜の午前2時〔太平洋夏時間〕まで
/// UTC−7、それ以外はUTC−8）だけで求めた時刻。
library;

/// [now]の後で、作品広場の1日の投稿枠が次に戻る時刻（次の米国太平洋時間の
/// 0時、UTC）。ちょうど0時の[now]には、その次の0時を返す。
DateTime nextYoutubeQuotaReset(DateTime now) {
  final utc = now.toUtc();
  // 太平洋時間の時計の値を、UTCの[DateTime]として持つ。
  final wall = utc.add(_pacificOffset(utc));
  final nextMidnight = DateTime.utc(wall.year, wall.month, wall.day + 1);
  // 0時は夏時間の切り替え（午前2時）に入らないので、日付だけで差が決まる。
  final daylight = _daylightSavingAtMidnight(
    nextMidnight.year,
    nextMidnight.month,
    nextMidnight.day,
  );
  return nextMidnight.add(Duration(hours: daylight ? 7 : 8));
}

/// [utc]の時点の太平洋時間とUTCの差（夏時間は−7時間、それ以外は−8時間）。
Duration _pacificOffset(DateTime utc) {
  final year = utc.year;
  // 午前2時（太平洋標準時）＝UTCの10時。
  final start = DateTime.utc(year, 3, _nthSunday(year, 3, 2), 10);
  // 午前2時（太平洋夏時間）＝UTCの9時。
  final end = DateTime.utc(year, 11, _nthSunday(year, 11, 1), 9);
  final daylight = !utc.isBefore(start) && utc.isBefore(end);
  return Duration(hours: daylight ? -7 : -8);
}

/// 太平洋時間の[year]年[month]月[day]日の0時が夏時間か（3月の第2日曜の
/// 翌日から11月の第1日曜まで）。
bool _daylightSavingAtMidnight(int year, int month, int day) {
  final date = DateTime.utc(year, month, day);
  final firstDaylightMidnight = DateTime.utc(
    year,
    3,
    _nthSunday(year, 3, 2) + 1,
  );
  final lastDaylightMidnight = DateTime.utc(year, 11, _nthSunday(year, 11, 1));
  return !date.isBefore(firstDaylightMidnight) &&
      !date.isAfter(lastDaylightMidnight);
}

/// [year]年[month]月の第[n]日曜の日。
int _nthSunday(int year, int month, int n) {
  final first = DateTime.utc(year, month);
  final toSunday = (DateTime.sunday - first.weekday) % DateTime.daysPerWeek;
  return 1 + toSunday + (n - 1) * DateTime.daysPerWeek;
}
