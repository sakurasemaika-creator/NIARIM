/// Localized labels for Value Filter.
String _valueLocale(String localeName, Map<String, String> values) =>
    values[localeName] ?? values[localeName.split('_').first] ?? values['en']!;

String valueFilterName(String localeName) => _valueLocale(localeName, const {
  'ja': 'バリューフィルター',
  'en': 'Value Filter',
  'fr': 'Filtre de valeur',
  'es': 'Filtro de valor',
  'ko': '밸류 필터',
  'zh': '明度统一',
  'zh_Hant': '明度統一',
});

String valueFilterTargetLabel(String localeName) =>
    _valueLocale(localeName, const {
      'ja': '基準色',
      'en': 'Target color',
      'fr': 'Couleur cible',
      'es': 'Color objetivo',
      'ko': '기준 색상',
      'zh': '目标颜色',
      'zh_Hant': '目標顏色',
    });

String valueFilterAmountLabel(String localeName) =>
    _valueLocale(localeName, const {
      'ja': '適用量',
      'en': 'Amount',
      'fr': 'Intensité',
      'es': 'Intensidad',
      'ko': '적용량',
      'zh': '应用量',
      'zh_Hant': '套用量',
    });

String valueFilterDescription(
  String localeName,
) => _valueLocale(localeName, const {
  'ja': '色相と色味をできるだけ保ちながら、指定した基準色の明るさに揃えます。',
  'en':
      'Matches luminance to the target while preserving hue and color as far as the sRGB gamut allows.',
  'fr':
      'Aligne la luminosité sur la cible en préservant autant que possible la couleur.',
  'es':
      'Iguala la luminosidad al objetivo conservando el color en la medida posible.',
  'ko': '색상과 채도를 가능한 한 유지하면서 기준 색상의 밝기에 맞춥니다.',
  'zh': '尽可能保留色相和色彩，将相对亮度统一到目标值。',
  'zh_Hant': '盡可能保留色相與色彩，將相對亮度統一至目標值。',
});
