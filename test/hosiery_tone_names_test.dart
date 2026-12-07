import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/l10n/creative_preset_labels.dart';
import 'package:niarim/models/tone.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ストッキング・タイツのトーンの名前（所有者の判断、2026-11-28「日本では
/// 30デニール未満をストッキング、30以上をタイツと呼ぶ→これ採用して翻訳版では
/// ここの基準もそれそれの国に合わせてほしい」）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String label(String locale, String savedName) {
    final parts = locale.split('_');
    final words = lookupAppLocalizations(
      parts.length == 1
          ? Locale(parts.first)
          : Locale.fromSubtags(
              languageCode: parts.first,
              scriptCode: parts.last,
            ),
    );
    return creativePresetLabel(words, savedName, builtIn: true);
  }

  test('どの言語も、その国の呼び方とデニールの境目で名前を出す', () {
    const saved = {
      10: 'ストッキング 10デニール',
      20: 'ストッキング 20デニール',
      30: 'タイツ 30デニール',
      40: 'タイツ 40デニール',
      60: 'タイツ 60デニール',
      80: 'タイツ 80デニール',
    };
    const expected = {
      'ja': [
        'ストッキング 10デニール',
        'ストッキング 20デニール',
        'タイツ 30デニール',
        'タイツ 40デニール',
        'タイツ 60デニール',
        'タイツ 80デニール',
      ],
      'en': [
        'Pantyhose 10D',
        'Pantyhose 20D',
        'Pantyhose 30D',
        'Tights 40D',
        'Tights 60D',
        'Tights 80D',
      ],
      'es': [
        'Medias 10D',
        'Medias 20D',
        'Medias 30D',
        'Medias opacas 40D',
        'Medias opacas 60D',
        'Medias opacas 80D',
      ],
      'fr': [
        'Collant voile 10D',
        'Collant voile 20D',
        'Collant semi-opaque 30D',
        'Collant semi-opaque 40D',
        'Collant opaque 60D',
        'Collant opaque 80D',
      ],
      'ko': ['스타킹 10D', '스타킹 20D', '스타킹 30D', '스타킹 40D', '타이츠 60D', '타이츠 80D'],
      'zh': ['丝袜 10D', '丝袜 20D', '丝袜 30D', '丝袜 40D', '打底袜 60D', '打底袜 80D'],
      'zh_Hant': ['絲襪 10D', '絲襪 20D', '褲襪 30D', '褲襪 40D', '褲襪 60D', '褲襪 80D'],
    };
    for (final MapEntry(key: locale, value: names) in expected.entries) {
      expect(
        [for (final name in saved.values) label(locale, name)],
        names,
        reason: locale,
      );
    }
    // A name saved before 30 denier became タイツ reads the same.
    for (final locale in expected.keys.where((l) => l != 'ja')) {
      expect(
        label(locale, 'ストッキング 30デニール'),
        label(locale, 'タイツ 30デニール'),
        reason: locale,
      );
    }
  });

  test('組み込みの名前は30デニールからタイツ', () async {
    SharedPreferences.setMockInitialValues({});
    final service = ToneService();
    await service.init();
    final names = {
      for (final tone in service.tones)
        if (tone.name.contains('デニール')) tone.id: tone.name,
    };
    expect(names, {
      'Tone0010': 'ストッキング 10デニール',
      'Tone0011': 'ストッキング 20デニール',
      'Tone0012': 'タイツ 30デニール',
      'Tone0013': 'タイツ 40デニール',
      'Tone0014': 'タイツ 60デニール',
      'Tone0015': 'タイツ 80デニール',
    });
    service.dispose();
  });

  test('前の版の保存の組み込みは新しい名前になり、利用者の名前はそのまま', () async {
    SharedPreferences.setMockInitialValues({
      'tones': [
        jsonEncode(
          const Tone(
            id: 'Tone0012',
            name: 'ストッキング 30デニール',
            texturePath: 'assets/tones/Tone0012.png',
            isFavorite: true,
          ).toJson(),
        ),
        // A copy made before the change keeps its own name, and its pattern
        // still comes from the bundled image.
        jsonEncode(
          const Tone(
            id: 'Tone1700000000000',
            name: 'ストッキング 30デニール (コピー)',
            patternName: 'ストッキング 30デニール',
          ).toJson(),
        ),
        jsonEncode(
          const Tone(
            id: 'Tone1700000000001',
            name: '私の脚',
            patternName: 'ストッキング 30デニール',
            texturePath: 'assets/tones/Tone0012.png',
          ).toJson(),
        ),
      ],
      'tone_grouped_presets_v1': true,
    });
    final service = ToneService();
    await service.init();
    Tone byId(String id) => service.tones.singleWhere((t) => t.id == id);
    expect(byId('Tone0012').name, 'タイツ 30デニール');
    expect(byId('Tone0012').isFavorite, isTrue);
    expect(byId('Tone1700000000000').name, 'ストッキング 30デニール (コピー)');
    expect(byId('Tone1700000000000').texturePath, 'assets/tones/Tone0012.png');
    expect(byId('Tone1700000000001').name, '私の脚');
    service.dispose();

    // The new names are saved, so the next start reads them as they are.
    final prefs = await SharedPreferences.getInstance();
    final saved = [
      for (final raw in prefs.getStringList('tones')!)
        Tone.fromJson(jsonDecode(raw) as Map<String, dynamic>),
    ];
    expect(saved.singleWhere((t) => t.id == 'Tone0012').name, 'タイツ 30デニール');
  });
}
