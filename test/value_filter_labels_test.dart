import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/utils/value_filter_labels.dart';

void main() {
  test('Value Filter name and controls are localized in all app languages', () {
    const expected = <String, ({String name, String target, String amount})>{
      'ja': (
        name: 'バリューフィルター',
        target: '基準色',
        amount: '適用量',
      ),
      'en': (
        name: 'Value Filter',
        target: 'Target colour',
        amount: 'Amount',
      ),
      'fr': (
        name: 'Filtre de valeur',
        target: 'Couleur cible',
        amount: 'Intensité',
      ),
      'es': (
        name: 'Filtro de valor',
        target: 'Color objetivo',
        amount: 'Intensidad',
      ),
      'ko': (
        name: '밸류 필터',
        target: '기준 색상',
        amount: '적용량',
      ),
      'zh': (
        name: '明度统一',
        target: '目标颜色',
        amount: '应用量',
      ),
      'zh_Hant': (
        name: '明度統一',
        target: '目標顏色',
        amount: '套用量',
      ),
    };

    for (final entry in expected.entries) {
      final locale = entry.key;
      final labels = entry.value;
      expect(valueFilterName(locale), labels.name, reason: locale);
      expect(valueFilterTargetLabel(locale), labels.target, reason: locale);
      expect(valueFilterAmountLabel(locale), labels.amount, reason: locale);
      expect(valueFilterDescription(locale), isNotEmpty, reason: locale);
    }
  });

  test('regional and script locale names use the intended language labels', () {
    expect(valueFilterTargetLabel('fr_CA'), valueFilterTargetLabel('fr'));
    expect(valueFilterTargetLabel('zh_Hans'), valueFilterTargetLabel('zh'));
    expect(
      valueFilterTargetLabel('zh_Hant'),
      isNot(valueFilterTargetLabel('zh')),
    );
  });
}
