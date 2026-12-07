// ランキングのミッションの文言と、サーバーが記録した順位（閉じた期間と
// 順位）を画面の文にする読み方。
//
// ランキングのミッションは、日本時間で区切ったデイリー・週間・月間・年間の
// ブックマークランキングが閉じたときの順位で判定する。期間は`20261227`・
// `2026W53`（ISOの週）・`202612`・`2026`の形でサーバーから届き、画面には
// その期間の日付で出す。形の崩れた記録は出さない（作った順位を見せない）。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/utils/ranking_window.dart';

Map<String, Object?> _raw(
  String period,
  String windowId, {
  Object? place = 3,
  Object? bookmarks = 31,
}) => {
  'period': period,
  'windowId': windowId,
  'place': place,
  'periodBookmarks': bookmarks,
};

/// [locale]のAppLocalizations（日付の書き方の表も読んだもの）。
Future<AppLocalizations> _l10n(WidgetTester tester, String locale) async {
  late AppLocalizations l10n;
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(locale),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          l10n = AppLocalizations.of(context)!;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return l10n;
}

String _window(AppLocalizations l10n, Map<String, Object?> raw) =>
    RankingPlacement.parse(raw)!.windowLabel(l10n);

void main() {
  test('サーバーの記録のうち、閉じた期間と順位のそろったものだけを読む', () {
    final good = RankingPlacement.parse(_raw('weekly', '2026W53'))!;
    expect(good.period, 'weekly');
    expect(good.windowId, '2026W53');
    expect(good.place, 3);
    expect(good.periodBookmarks, 31);
    // JSONの数は小数の形でも同じ値なら読む。
    expect(
      RankingPlacement.parse(
        _raw('daily', '20261227', place: 3.0, bookmarks: 31.0),
      )?.place,
      3,
    );
    for (final bad in <Object?>[
      null,
      'x',
      const <Object?>[],
      _raw('alltime', '2026'),
      _raw('daily', '20260230'),
      _raw('daily', '2026-12-27'),
      _raw('weekly', '2027W53'),
      _raw('weekly', '2026W00'),
      _raw('weekly', '2026w05'),
      _raw('monthly', '202613'),
      _raw('monthly', '202600'),
      _raw('yearly', '26'),
      _raw('daily', '20261227', place: 0),
      _raw('daily', '20261227', place: 2.5),
      _raw('daily', '20261227', place: '3'),
      _raw('daily', '20261227', bookmarks: 0),
      _raw('daily', '20261227', bookmarks: null),
    ]) {
      expect(RankingPlacement.parse(bad), isNull, reason: '$bad');
    }
    // 同じ期間・同じ順位・同じ件数だけを同じ記録とみなす。
    expect(
      good.sameAs(RankingPlacement.parse(_raw('weekly', '2026W53'))!),
      isTrue,
    );
    expect(
      good.sameAs(RankingPlacement.parse(_raw('weekly', '2026W52'))!),
      isFalse,
    );
  });

  testWidgets('期間はその期間の日付で出す（日本語・ISOの週・うるう年）', (tester) async {
    final l10n = await _l10n(tester, 'ja');
    expect(_window(l10n, _raw('daily', '20261227')), '2026年12月27日のデイリーランキング');
    // 2026年は木曜日に始まるのでISOの第53週があり、2027年1月3日（日）まで。
    expect(
      _window(l10n, _raw('weekly', '2026W53')),
      '2026年12月28日〜2027年1月3日の週間ランキング',
    );
    // 2026年の第1週は2025年12月29日（月）から。
    expect(
      _window(l10n, _raw('weekly', '2026W01')),
      '2025年12月29日〜2026年1月4日の週間ランキング',
    );
    expect(_window(l10n, _raw('daily', '20280229')), '2028年2月29日のデイリーランキング');
    expect(_window(l10n, _raw('monthly', '202612')), '2026年12月の月間ランキング');
    expect(_window(l10n, _raw('yearly', '2026')), '2026年の年間ランキング');

    final weekly = RankingPlacement.parse(_raw('weekly', '2026W53'))!;
    expect(weekly.periodLabel(l10n), '週間');
    expect(
      l10n.creatorMissionRankAchievedIn(
        weekly.windowLabel(l10n),
        weekly.place,
        weekly.periodBookmarks,
      ),
      '達成した順位：2026年12月28日〜2027年1月3日の週間ランキングで3位'
      '（期間中のブックマーク31件）',
    );
    expect(
      l10n.creatorMissionRankAchievedShort(weekly.periodLabel(l10n), 3),
      '週間ランキング3位で達成',
    );
    expect(
      l10n.creatorMissionRankBestShort(l10n.communityRankingPeriodDaily, 1),
      '最高順位：デイリーランキング1位',
    );
  });

  testWidgets('日本語の目標と達成条件の文', (tester) async {
    final l10n = await _l10n(tester, 'ja');
    expect(l10n.creatorMissionNamedRank('夏の空', 1), '夏の空がブックマークランキング1位になる');
    expect(l10n.creatorMissionNamedRank('夏の空', 10), '夏の空がブックマークランキング10位以内に入る');
    final one = l10n.creatorMissionRankRule(1, 50);
    expect(one, contains('期間が終わった時点の順位が1位になり、'));
    expect(one, contains('ブックマークが50件以上あれば達成です。'));
    final ten = l10n.creatorMissionRankRule(10, 15);
    expect(ten, contains('期間が終わった時点の順位が10位以内に入り、'));
    expect(ten, contains('ブックマークが15件以上あれば達成です。'));
    expect(ten, contains('横画面と縦画面の作品は別々に数え'));
    expect(ten, contains('期間が終わって10分ほどたつと確定します。'));
    // 以前の決まり（全体の公開作品数・上位の割合・今の順位）は出さない。
    for (final old in ['小数点以下切り捨て', '公開作品が', '上位', '現在の順位', '48時間']) {
      expect(ten, isNot(contains(old)), reason: old);
    }
    expect(l10n.creatorMissionRankClaimRule, contains('同じ作品の同じ順位の報酬は1回だけ'));
    expect(l10n.creatorMissionRankNotShownButton, 'ランキングに出ていません');
  });

  // 7言語で、期間・順位・件数の文がその言語の書き方になる。
  const expected = <String, List<String>>{
    'en': [
      'Achieved: #3 in the weekly ranking for Dec 28, 2026 – Jan 3, 2027 '
          '(31 bookmarks in that period)',
      'Best so far: #1 in the daily ranking for Dec 27, 2026 '
          '(1 bookmark in that period)',
      'Achieved at #3 (Monthly)',
    ],
    'es': [
      'Logrado: puesto 3 en la clasificación semanal del 28 dic 2026 al '
          '3 ene 2027 (31 marcadores en ese periodo)',
      'Mejor resultado hasta ahora: puesto 1 en la clasificación diaria del '
          '27 dic 2026 (1 marcador en ese periodo)',
      'Logrado en el puesto 3 (Mensual)',
    ],
    'fr': [
      'Objectif atteint : 3e place dans le classement hebdomadaire du '
          '28 déc. 2026 au 3 janv. 2027 (31 favoris sur la période)',
      'Meilleur classement à ce jour : 1re place dans le classement '
          'quotidien du 27 déc. 2026 (1 favori sur la période)',
      'Atteint à la 3e place (Mensuel)',
    ],
    'ko': [
      '달성한 순위: 2026년 12월 28일~2027년 1월 3일 주간 랭킹에서 3위 (기간 중 북마크 31개)',
      '지금까지의 최고 순위: 2026년 12월 27일 일간 랭킹에서 1위 (기간 중 북마크 1개)',
      '월간 랭킹 3위로 달성',
    ],
    'zh': [
      '达成名次：2026年12月28日至2027年1月3日的每周排行榜第3名（期间内收藏31个）',
      '目前最高名次：2026年12月27日的每日排行榜第1名（期间内收藏1个）',
      '以月度排行榜第3名达成',
    ],
  };
  for (final MapEntry(key: locale, value: lines) in expected.entries) {
    testWidgets('期間・順位・件数の文（$locale）', (tester) async {
      final l10n = await _l10n(tester, locale);
      final weekly = RankingPlacement.parse(_raw('weekly', '2026W53'))!;
      final daily = RankingPlacement.parse(
        _raw('daily', '20261227', place: 1, bookmarks: 1),
      )!;
      final monthly = RankingPlacement.parse(_raw('monthly', '202612'))!;
      expect([
        l10n.creatorMissionRankAchievedIn(
          weekly.windowLabel(l10n),
          weekly.place,
          weekly.periodBookmarks,
        ),
        l10n.creatorMissionRankBestIn(
          daily.windowLabel(l10n),
          daily.place,
          daily.periodBookmarks,
        ),
        l10n.creatorMissionRankAchievedShort(
          monthly.periodLabel(l10n),
          monthly.place,
        ),
      ], lines);
    });
  }

  testWidgets('繁体字は週・期間の字が繁体字', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hant',
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            final l10n = AppLocalizations.of(context)!;
            final weekly = RankingPlacement.parse(_raw('weekly', '2026W53'))!;
            return Text(
              l10n.creatorMissionRankAchievedIn(
                weekly.windowLabel(l10n),
                weekly.place,
                weekly.periodBookmarks,
              ),
              textDirection: TextDirection.ltr,
            );
          },
        ),
      ),
    );
    final text = tester.widget<Text>(find.bySubtype<Text>()).data!;
    expect(text, startsWith('達成名次：'));
    expect(text, contains('每週排行榜第3名'));
    expect(text, contains('期間內收藏31個'));
  });
}
