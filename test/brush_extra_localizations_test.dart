import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/l10n/brush_extra_localizations.dart';

void main() {
  test('brush setting labels are available in all seven supported locales', () {
    final cases = <(Locale, String)>[
      (const Locale('en'), 'Pressure response curve'),
      (const Locale('es'), 'Curva de respuesta a la presión'),
      (const Locale('fr'), 'Courbe de réponse à la pression'),
      (const Locale('ja'), '筆圧応答カーブ'),
      (const Locale('ko'), '필압 반응 곡선'),
      (const Locale('zh'), '笔压响应曲线'),
      (
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        '筆壓反應曲線',
      ),
    ];
    for (final (locale, expected) in cases) {
      final words = lookupAppLocalizations(locale);
      expect(words.brushPressureResponseCurveLabel, expected);
      expect(words.brushSurfaceTextureTitle, isNotEmpty);
      expect(words.brushDualTitle, isNotEmpty);
      expect(words.brushPanelDeleteConfirmTitle('Sample'), contains('Sample'));
      expect(words.brushExportFailedSnackbar('file error'), contains('file error'));
    }
  });
}
