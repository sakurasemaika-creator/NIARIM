import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';

void main() {
  test('Value name and controls are localized in all app languages', () {
    const expected =
        <
          String,
          ({String name, String target, String amount, String luminance})
        >{
          'ja': (
            name: 'バリュー',
            target: '基準輝度',
            amount: '適用量',
            luminance: '輝度',
          ),
          'en': (
            name: 'Value',
            target: 'Target luminance',
            amount: 'Amount',
            luminance: 'Luminance',
          ),
          'fr': (
            name: 'Valeur',
            target: 'Luminance cible',
            amount: 'Intensité',
            luminance: 'Luminance',
          ),
          'es': (
            name: 'Valor',
            target: 'Luminancia de referencia',
            amount: 'Intensidad',
            luminance: 'Luminancia',
          ),
          'ko': (
            name: '밸류',
            target: '기준 휘도',
            amount: '적용량',
            luminance: '휘도',
          ),
          'zh': (name: '明度统一', target: '基准辉度', amount: '应用量', luminance: '辉度'),
          'zh-Hant': (
            name: '明度統一',
            target: '基準輝度',
            amount: '套用量',
            luminance: '輝度',
          ),
        };

    expect(
      AppLocalizations.supportedLocales.map((l) => l.toLanguageTag()).toSet(),
      expected.keys.toSet(),
    );
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = lookupAppLocalizations(locale);
      final labels = expected[locale.toLanguageTag()]!;
      expect(l10n.filterNameValue, labels.name, reason: locale.toString());
      expect(
        l10n.filterValueTargetLuminance,
        labels.target,
        reason: locale.toString(),
      );
      expect(l10n.filterValueAmount, labels.amount, reason: locale.toString());
      expect(l10n.filterValueDescription, isNotEmpty, reason: '$locale');
      // The colour-adjustment slider is luminance, not the aligning
      // Value, so the two are not confused.
      expect(
        l10n.filterColorAdjustValueLabel,
        labels.luminance,
        reason: locale.toString(),
      );
    }
  });
}
