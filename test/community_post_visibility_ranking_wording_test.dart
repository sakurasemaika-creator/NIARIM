// 公開範囲の説明にランキング参加可否を書かないことの見張り。
//
// 限定公開（作品広場にのみ投稿）も全体公開もブックマークランキングに
// 参加できるため、投稿画面・YouTube設定画面の公開範囲の説明で
// ランキングに触れる必要がない。全体公開が条件のように読める文も残さない。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _locales = ['ja', 'en', 'es', 'fr', 'ko', 'zh', 'zh_Hant'];

/// 言語ごとの「ランキング」を指す語。
const _rankingWords = <String, List<String>>{
  'ja': ['ランキング'],
  'en': ['ranking', 'Ranking'],
  'es': ['clasificación', 'Ranking'],
  'fr': ['classement', 'Classement'],
  'ko': ['랭킹'],
  'zh': ['排名', '排行榜'],
  'zh_Hant': ['排名', '排行榜'],
};

Map<String, String> _values(String locale) {
  final data =
      json.decode(File('lib/l10n/app_$locale.arb').readAsStringSync())
          as Map<String, dynamic>;
  return {
    for (final MapEntry(:key, :value) in data.entries)
      if (!key.startsWith('@') && value is String) key: value,
  };
}

void main() {
  test('公開範囲の説明にランキング参加可否を書かない', () {
    for (final locale in _locales) {
      final values = _values(locale);
      for (final key in const [
        'communityPostVisibilityUnlistedHelp',
        'communityPostVisibilityPublicHelp',
        'communityVisibilityPublishedDesc',
      ]) {
        final text = values[key]!;
        for (final word in _rankingWords[locale]!) {
          expect(
            text,
            isNot(contains(word)),
            reason: '$locale $key にランキングの文言が残っています: $text',
          );
        }
      }
      // ランキングに出ていない理由も、YouTubeの公開状態を条件にしない。
      expect(
        values['creatorMissionRankNotInRankings'],
        isNot(contains('YouTube')),
        reason: '$locale creatorMissionRankNotInRankings',
      );
    }
  });
}
