import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';

void main() {
  test('Value Filter name and controls are localized in all app languages', () {
    const expected =
        <
          String,
          ({String name, String target, String amount, String luminance})
        >{
          'ja': (
            name: 'バリューフィルター',
            target: '基準明度（V）',
            amount: '適用量',
            luminance: '輝度',
          ),
          'en': (
            name: 'Value Filter',
            target: 'Target brightness (V)',
            amount: 'Amount',
            luminance: 'Luminance',
          ),
          'fr': (
            name: 'Filtre de valeur',
            target: 'Luminosité cible (V)',
            amount: 'Intensité',
            luminance: 'Luminance',
          ),
          'es': (
            name: 'Filtro de valor',
            target: 'Brillo de referencia (V)',
            amount: 'Intensidad',
            luminance: 'Luminancia',
          ),
          'ko': (
            name: '밸류 필터',
            target: '기준 명도(V)',
            amount: '적용량',
            luminance: '휘도',
          ),
          'zh': (
            name: '明度统一',
            target: '基准明度（V）',
            amount: '应用量',
            luminance: '辉度',
          ),
          'zh-Hant': (
            name: '明度統一',
            target: '基準明度（V）',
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
        l10n.filterValueTargetBrightness,
        labels.target,
        reason: locale.toString(),
      );
      expect(l10n.filterValueAmount, labels.amount, reason: locale.toString());
      expect(l10n.filterValueDescription, isNotEmpty, reason: '$locale');
      // The colour-adjustment slider is luminance, distinct from the
      // Value Filter brightness (V), so the two are not confused.
      expect(
        l10n.filterColorAdjustValueLabel,
        labels.luminance,
        reason: locale.toString(),
      );
    }
  });
}
