import 'app_localizations.dart';

/// Fallback labels for brush controls missing from older generated localization
/// snapshots. A generated instance getter takes precedence if one is added.
extension BrushExtraLocalizations on AppLocalizations {
  int get _brushLanguageIndex {
    final locale = localeName.replaceAll('-', '_');
    if (locale.startsWith('zh_Hant')) return 6;
    if (locale.startsWith('zh')) return 5;
    if (locale.startsWith('ko')) return 4;
    if (locale.startsWith('ja')) return 3;
    if (locale.startsWith('fr')) return 2;
    if (locale.startsWith('es')) return 1;
    return 0;
  }

  String _brushExtra(String key) =>
      _brushExtraTranslations[key]![_brushLanguageIndex];

  String get brushPressureResponseCurveLabel => _brushExtra('brushPressureResponseCurveLabel');
  String get brushPressureResponseCurveHint => _brushExtra('brushPressureResponseCurveHint');
  String get brushRandomVariationTitle => _brushExtra('brushRandomVariationTitle');
  String get brushRandomSizeJitterLabel => _brushExtra('brushRandomSizeJitterLabel');
  String get brushRandomOpacityJitterLabel => _brushExtra('brushRandomOpacityJitterLabel');
  String get brushRandomRotationJitterLabel => _brushExtra('brushRandomRotationJitterLabel');
  String get brushRandomPositionXLabel => _brushExtra('brushRandomPositionXLabel');
  String get brushRandomPositionYLabel => _brushExtra('brushRandomPositionYLabel');
  String get brushRandomHueJitterLabel => _brushExtra('brushRandomHueJitterLabel');
  String get brushRandomSaturationJitterLabel => _brushExtra('brushRandomSaturationJitterLabel');
  String get brushRandomBrightnessJitterLabel => _brushExtra('brushRandomBrightnessJitterLabel');
  String get brushSurfaceTextureTitle => _brushExtra('brushSurfaceTextureTitle');
  String get brushSurfaceTextureHelp => _brushExtra('brushSurfaceTextureHelp');
  String get brushSurfaceTextureAddButton => _brushExtra('brushSurfaceTextureAddButton');
  String get brushSurfaceTextureRemoveButton => _brushExtra('brushSurfaceTextureRemoveButton');
  String get brushSurfaceTextureStrengthLabel => _brushExtra('brushSurfaceTextureStrengthLabel');
  String get brushSurfaceTextureScaleLabel => _brushExtra('brushSurfaceTextureScaleLabel');
}

const _brushExtraTranslations = <String, List<String>>{
  'brushPressureResponseCurveLabel': [
    'Pressure response curve',
    'Curva de respuesta a la presión',
    'Courbe de réponse à la pression',
    '筆圧応答カーブ',
    '필압 반응 곡선',
    '笔压响应曲线',
    '筆壓反應曲線'
  ],
  'brushPressureResponseCurveHint': [
    'Drag the control points to shape how stylus pressure changes the brush.',
    'Arrastra los puntos para ajustar cómo la presión del lápiz modifica el pincel.',
    'Faites glisser les points pour définir l\'effet de la pression du stylet sur le pinceau.',
    '制御点を動かして、筆圧に対するブラシの変化を調整します。',
    '제어점을 움직여 펜 압력에 따른 브러시 반응을 조정하세요。',
    '拖动控制点，调整笔压对笔刷效果的影响。',
    '拖曳控制點，調整筆壓對筆刷效果的影響。'
  ],
  'brushRandomVariationTitle': [
    'Random variation',
    'Variación aleatoria',
    'Variation aléatoire',
    'ランダム変化',
    '무작위 변화',
    '随机变化',
    '隨機變化'
  ],
  'brushRandomSizeJitterLabel': [
    'Size jitter',
    'Variación de tamaño',
    'Variation de taille',
    'サイズジッター',
    '크기 지터',
    '大小抖动',
    '大小抖動'
  ],
  'brushRandomOpacityJitterLabel': [
    'Opacity jitter',
    'Variación de opacidad',
    'Variation d’opacité',
    '不透明度ジッター',
    '불투명도 지터',
    '不透明度抖动',
    '不透明度抖動'
  ],
  'brushRandomRotationJitterLabel': [
    'Rotation jitter',
    'Variación de rotación',
    'Variation de rotation',
    '回転ジッター',
    '회전 지터',
    '旋转抖动',
    '旋轉抖動'
  ],
  'brushRandomPositionXLabel': [
    'Horizontal position jitter',
    'Desplazamiento horizontal aleatorio',
    'Décalage horizontal aléatoire',
    '位置ジッター（横）',
    '가로 위치 지터',
    '水平位置抖动',
    '水平位置抖動'
  ],
  'brushRandomPositionYLabel': [
    'Vertical position jitter',
    'Desplazamiento vertical aleatorio',
    'Décalage vertical aléatoire',
    '位置ジッター（縦）',
    '세로 위치 지터',
    '垂直位置抖动',
    '垂直位置抖動'
  ],
  'brushRandomHueJitterLabel': [
    'Hue jitter',
    'Variación del tono',
    'Variation de teinte',
    '色相ジッター',
    '색조 지터',
    '色相抖动',
    '色相抖動'
  ],
  'brushRandomSaturationJitterLabel': [
    'Saturation jitter',
    'Variación de saturación',
    'Variation de saturation',
    '彩度ジッター',
    '채도 지터',
    '饱和度抖动',
    '飽和度抖動'
  ],
  'brushRandomBrightnessJitterLabel': [
    'Brightness jitter',
    'Variación de brillo',
    'Variation de luminosité',
    '明度ジッター',
    '밝기 지터',
    '明度抖动',
    '明度抖動'
  ],
  'brushSurfaceTextureTitle': [
    'Surface texture',
    'Textura de superficie',
    'Texture de surface',
    '表面テクスチャ',
    '표면 텍스처',
    '表面纹理',
    '表面紋理'
  ],
  'brushSurfaceTextureHelp': [
    'Use an image texture to vary ink coverage independently of the brush tip.',
    'Usa una imagen de textura para variar la cobertura de tinta independientemente de la punta.',
    'Utilisez une image de texture pour moduler l’encrage indépendamment de la pointe du pinceau.',
    'ブラシ先端とは別に画像テクスチャを重ね、インクの乗り方を調整します。',
    '브러시 끝 모양과 별도로 이미지 텍스처를 적용해 잉크가 묻는 정도를 조절합니다.',
    '使用独立于笔刷笔尖的图像纹理，调节墨迹覆盖效果。',
    '使用獨立於筆刷筆尖的圖像紋理，調整墨跡覆蓋效果。'
  ],
  'brushSurfaceTextureAddButton': [
    'Add texture',
    'Añadir textura',
    'Ajouter une texture',
    'テクスチャを追加',
    '텍스처 추가',
    '添加纹理',
    '新增紋理'
  ],
  'brushSurfaceTextureRemoveButton': [
    'Remove texture',
    'Quitar textura',
    'Supprimer la texture',
    'テクスチャを削除',
    '텍스처 제거',
    '移除纹理',
    '移除紋理'
  ],
  'brushSurfaceTextureStrengthLabel': [
    'Texture strength',
    'Intensidad de textura',
    'Intensité de la texture',
    'テクスチャの強さ',
    '텍스처 강도',
    '纹理强度',
    '紋理強度'
  ],
  'brushSurfaceTextureScaleLabel': [
    'Texture scale',
    'Escala de textura',
    'Échelle de la texture',
    'テクスチャの拡大率',
    '텍스처 배율',
    '纹理缩放',
    '紋理縮放'
  ]
};
