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

/// 演出フィルターヘルプ（entry46）に最新仕様が入っている見張り。
/// カスタム散らしのオン・オフと、保存一覧のメニュー操作。
const _effectFilterFragments = <String, List<String>>{
  'ja': ['カスタム散らし', '各項目はオン・オフでき', '複製・編集・名前の変更・削除'],
  'en': [
    'custom scatter',
    'switched on or off',
    'duplicated, edited, renamed or deleted',
  ],
  'es': ['activar o desactivar', 'duplicar, editar, renombrar o eliminar'],
  'fr': ['activé ou désactivé', 'dupliqués, modifiés, renommés ou supprimés'],
  'ko': ['켜고 끌 수 있으며', '복제·편집·이름 변경·삭제'],
  'zh': ['开启或关闭', '复制、编辑、重命名或删除'],
  'zh_Hant': ['開啟或關閉', '複製、編輯、重新命名或刪除'],
};

/// 2026-12-25 ヘルプ・tips実仕様照合で直した主張の見張り。
/// テーマ28プリセット・自由組み合わせ、Premium価格とWindows購入未提供、
/// 自動操作の特典要否、セピア単体項目なし、演出フィルターにグローなし。
const _automationBenefitFragments = <String, String>{
  'ja': '特典が有効であることが必要',
  'en': 'active automation benefit',
  'es': 'beneficio de automatización activo',
  'fr': 'avantage d’automatisation actif',
  'ko': '자동 조작 특전이 유효',
  'zh': '有效的自动操作特典',
  'zh_Hant': '有效的自動操作特典',
};

const _noSepiaFragments = <String, String>{
  'ja': 'セピア単体の項目はありません',
  'en': 'no standalone sepia item',
  'es': 'No hay un elemento sepia independiente',
  'fr': 'pas d’élément sépia autonome',
  'ko': '세피아 단독 항목은 없습니다',
  'zh': '没有单独的棕褐色',
  'zh_Hant': '沒有單獨的棕褐色',
};

const _glowFragments = <String, String>{
  'ja': 'グロー',
  'en': 'glow',
  'es': 'resplandor',
  'fr': 'lueur',
  'ko': '글로우',
  'zh': '辉光',
  'zh_Hant': '光暈',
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

  test('演出フィルターヘルプにカスタム散らしの最新仕様がある', () {
    for (final locale in _locales) {
      final text = _values(locale)['helpEffectFilterDesc']!;
      for (final fragment in _effectFilterFragments[locale]!) {
        expect(text, contains(fragment), reason: '$locale: $fragment');
      }
    }
  });

  test('ヘルプ・tipsの主張が実仕様と合っている', () {
    for (final locale in _locales) {
      final values = _values(locale);
      expect(
        values['helpThemeSettingsDesc'],
        contains('28'),
        reason: '$locale theme presets',
      );
      expect(
        values['helpDrawingFilterDesc'],
        contains('28'),
        reason: '$locale drawing filters',
      );
      expect(
        values['helpPremiumEntryDesc'],
        contains('550'),
        reason: '$locale premium price',
      );
      expect(
        values['helpPremiumEntryDesc'],
        contains('Windows'),
        reason: '$locale premium windows',
      );
      expect(
        values['helpCustomAutomationDesc'],
        contains(_automationBenefitFragments[locale]),
        reason: '$locale automation benefit',
      );
      expect(
        values['tipsOfficialAutomationPresetsDesc'],
        contains(_automationBenefitFragments[locale]),
        reason: '$locale official automation benefit',
      );
      for (final key in const [
        'tipsToneCurveSepiaDesc',
        'tipsSepiaVignetteDesc',
      ]) {
        expect(
          values[key],
          contains(_noSepiaFragments[locale]),
          reason: '$locale $key',
        );
      }
      expect(
        values['helpEffectFilterDesc'],
        isNot(contains(_glowFragments[locale])),
        reason: '$locale effect filter glow',
      );
    }
  });
}
