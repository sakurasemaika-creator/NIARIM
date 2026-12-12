// ヘルプ文言をHP（help-topics）と同期し、廃止UI名・位置を書かない見張り。
//
// HP監査（2026-12-13）で、オパール・特典の入口と新規プロジェクト/
// フォルダ作成の説明からハンバーガーメニュー（三本線）・＋ボタン/
// フローティングボタンの位置指定を除いた中立文にした。アプリ側
// ヘルプ（help-topics同期元）も同じ文言にし、次回同期で戻らないようにする。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _locales = ['ja', 'en', 'es', 'fr', 'ko', 'zh', 'zh_Hant'];

/// 言語ごとの、除去した位置・UI名の断片。
const _removedFragments = <String, List<String>>{
  'ja': ['三本線', '画面右下の＋ボタン'],
  'en': ['three lines', '+ button in the bottom right'],
  'es': ['tres líneas', 'botón flotante permite'],
  'fr': ['trois traits', 'bouton flottant permet'],
  'ko': ['줄 세 개', '오른쪽 아래의 ＋ 버튼'],
  'zh': ['三条横线', '悬浮按钮选择'],
  'zh_Hant': ['三條橫線', '右下角的＋按鈕'],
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
  test('ヘルプの入口説明に廃止UI名・位置を書かない', () {
    for (final locale in _locales) {
      final values = _values(locale);
      for (final key in const ['helpOpalRewardsDesc', 'helpHomeScreenDesc']) {
        final text = values[key]!;
        for (final fragment in _removedFragments[locale]!) {
          expect(
            text,
            isNot(contains(fragment)),
            reason: '$locale $key に旧文言が残っています: $text',
          );
        }
      }
    }
  });
}
