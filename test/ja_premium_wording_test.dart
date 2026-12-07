// 日本語の表示では、会員の名前を「プレミアム」とカタカナで書く（実際に使う
// 大きさの画面で見つけた、2026-12-06）。
//
// オパール・特典の画面の4つの文だけが「Premium会員として全特典を利用中」
// 「Premium（月額・年額）を見る」のように英字で書かれ、すぐ隣の「プレミアム
// 会員になる」と同じ物に見えなかった。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Japanese strings call the membership プレミアム, not Premium', () {
    final arb =
        jsonDecode(File('lib/l10n/app_ja.arb').readAsStringSync())
            as Map<String, dynamic>;
    final english = <String>[
      for (final MapEntry(:key, :value) in arb.entries)
        if (!key.startsWith('@') &&
            value is String &&
            value.toLowerCase().contains('premium'))
          '$key: $value',
    ];
    expect(english, isEmpty);
  });
}
