import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/filter_def.dart';
import 'package:niarim/utils/filter_display_name.dart';

void main() {
  test('Value name and controls are localized in all app languages', () {
    const expected =
        <
          String,
          ({String name, String target, String amount, String luminance})
        >{
          'ja': (
            name: 'バリューそろえ',
            target: '基準輝度',
            amount: '適用量',
            luminance: '輝度',
          ),
          'en': (
            name: 'Value Alignment',
            target: 'Target luminance',
            amount: 'Amount',
            luminance: 'Luminance',
          ),
          'fr': (
            name: 'Alignement de valeur',
            target: 'Luminance cible',
            amount: 'Intensité',
            luminance: 'Luminance',
          ),
          'es': (
            name: 'Alineación de valor',
            target: 'Luminancia de referencia',
            amount: 'Intensidad',
            luminance: 'Luminancia',
          ),
          'ko': (
            name: '밸류 맞추기',
            target: '기준 휘도',
            amount: '적용량',
            luminance: '휘도',
          ),
          'zh': (name: '明度对齐', target: '基准辉度', amount: '应用量', luminance: '辉度'),
          'zh-Hant': (
            name: '明度對齊',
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

  test('a copy saved under the old name shows the new built-in name', () {
    final l10n = lookupAppLocalizations(const Locale('ja'));
    for (final oldName in ['バリュー揃え', 'バリュー', 'バリューフィルター']) {
      final copy = FilterDef(
        id: 'custom_old_value',
        name: oldName,
        kind: FilterKind.value,
      );
      expect(filterDisplayName(l10n, copy), 'バリューそろえ', reason: oldName);
    }
  });
}
