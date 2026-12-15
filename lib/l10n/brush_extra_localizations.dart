import 'app_localizations.dart';

/// Fallback strings for brush controls when a workflow compiles the checked-in
/// generated localization classes without first running `flutter gen-l10n`.
/// A matching generated instance member takes precedence over this extension.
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

  String get brushDynamicsTitle => _brushExtra('brushDynamicsTitle');
  String get brushDynamicsTiltSize => _brushExtra('brushDynamicsTiltSize');
  String get brushDynamicsTiltOpacity => _brushExtra('brushDynamicsTiltOpacity');
  String get brushDynamicsSpeedSize => _brushExtra('brushDynamicsSpeedSize');
  String get brushDynamicsSpeedOpacity => _brushExtra('brushDynamicsSpeedOpacity');
  String get brushDynamicsSpeedReference => _brushExtra('brushDynamicsSpeedReference');
  String get brushDualTitle => _brushExtra('brushDualTitle');
  String get brushDualPath => _brushExtra('brushDualPath');
  String get brushDualOff => _brushExtra('brushDualOff');
  String get brushDualScale => _brushExtra('brushDualScale');
  String get brushDualAngle => _brushExtra('brushDualAngle');
  String get brushDualBlend => _brushExtra('brushDualBlend');
  String get brushStrokeBlendMode => _brushExtra('brushStrokeBlendMode');
  String get brushStrokeBlendModeHelp => _brushExtra('brushStrokeBlendModeHelp');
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
  String brushExportFailedSnackbar(String error) =>
      _brushExtra('brushExportFailedSnackbar').replaceAll('{error}', error);
  String brushPanelDeleteConfirmTitle(String name) =>
      _brushExtra('brushPanelDeleteConfirmTitle').replaceAll('{name}', name);
}

const _brushExtraTranslations = <String, List<String>>{
  'brushDynamicsTitle': [
    "Tilt and speed dynamics",
    "Dinámica de inclinación y velocidad",
    "Dynamique d’inclinaison et de vitesse",
    "傾き・描画速度による変化",
    "기울기 및 그리기 속도 반응",
    "倾斜与绘画速度动态",
    "傾斜與繪圖速度動態"
  ],
  'brushDynamicsTiltSize': [
    "Size response to pen tilt",
    "Respuesta del tamaño a la inclinación",
    "Réponse de la taille à l’inclinaison",
    "ペンの傾きによるサイズ変化",
    "펜 기울기에 따른 크기 변화",
    "笔倾斜对大小的影响",
    "筆傾斜對大小的影響"
  ],
  'brushDynamicsTiltOpacity': [
    "Opacity response to pen tilt",
    "Respuesta de la opacidad a la inclinación",
    "Réponse de l’opacité à l’inclinaison",
    "ペンの傾きによる不透明度変化",
    "펜 기울기에 따른 불투명도 변화",
    "笔倾斜对不透明度的影响",
    "筆傾斜對不透明度的影響"
  ],
  'brushDynamicsSpeedSize': [
    "Size response to drawing speed",
    "Respuesta del tamaño a la velocidad",
    "Réponse de la taille à la vitesse",
    "描画速度によるサイズ変化",
    "그리기 속도에 따른 크기 변화",
    "绘画速度对大小的影响",
    "繪圖速度對大小的影響"
  ],
  'brushDynamicsSpeedOpacity': [
    "Opacity response to drawing speed",
    "Respuesta de la opacidad a la velocidad",
    "Réponse de l’opacité à la vitesse",
    "描画速度による不透明度変化",
    "그리기 속도에 따른 불투명도 변화",
    "绘画速度对不透明度的影响",
    "繪圖速度對不透明度的影響"
  ],
  'brushDynamicsSpeedReference': [
    "Speed reference",
    "Velocidad de referencia",
    "Vitesse de référence",
    "速度変化の基準",
    "속도 기준값",
    "速度参考值",
    "速度參考值"
  ],
  'brushDualTitle': [
    "Dual brush",
    "Pincel doble",
    "Pinceau double",
    "デュアルブラシ",
    "듀얼 브러시",
    "双重笔刷",
    "雙重筆刷"
  ],
  'brushDualPath': [
    "Secondary tip image",
    "Imagen de punta secundaria",
    "Image de pointe secondaire",
    "副ブラシ画像",
    "보조 브러시 이미지",
    "副笔尖图像",
    "副筆尖圖像"
  ],
  'brushDualOff': [
    "Off",
    "Desactivado",
    "Désactivé",
    "使用しない",
    "사용 안 함",
    "关闭",
    "關閉"
  ],
  'brushDualScale': [
    "Secondary tip scale",
    "Escala de la punta secundaria",
    "Échelle de la pointe secondaire",
    "副ブラシのサイズ",
    "보조 브러시 크기",
    "副笔尖缩放",
    "副筆尖縮放"
  ],
  'brushDualAngle': [
    "Secondary tip angle",
    "Ángulo de la punta secundaria",
    "Angle de la pointe secondaire",
    "副ブラシの角度",
    "보조 브러시 각도",
    "副笔尖角度",
    "副筆尖角度"
  ],
  'brushDualBlend': [
    "Secondary tip combination",
    "Combinación de puntas",
    "Combinaison des pointes",
    "副ブラシの合成",
    "보조 브러시 합성",
    "副笔尖合成",
    "副筆尖合成"
  ],
  'brushStrokeBlendMode': [
    "Stroke blend mode",
    "Modo de fusión del trazo",
    "Mode de fusion du trait",
    "ストロークの合成モード",
    "스트로크 혼합 모드",
    "笔画混合模式",
    "筆畫混合模式"
  ],
  'brushStrokeBlendModeHelp': [
    "Applied to ordinary brush strokes. Watercolor and oil keep their own paint mixing.",
    "Se aplica a los trazos normales. La acuarela y el óleo conservan su propia mezcla de pintura.",
    "Appliqué aux traits classiques. L’aquarelle et l’huile conservent leur propre mélange.",
    "通常のブラシ描画に適用します。水彩・油彩の混色はそれぞれの設定を優先します。",
    "일반 브러시 스트로크에 적용됩니다. 수채화와 유화는 자체 물감 혼합 방식을 유지합니다.",
    "应用于普通笔刷笔画。水彩和油画仍使用各自的颜料混合方式。",
    "套用於一般筆刷筆畫。水彩與油畫仍使用各自的顏料混合方式。"
  ],
  'brushPressureResponseCurveLabel': [
    "Pressure response curve",
    "Curva de respuesta a la presión",
    "Courbe de réponse à la pression",
    "筆圧応答カーブ",
    "필압 반응 곡선",
    "笔压响应曲线",
    "筆壓反應曲線"
  ],
  'brushPressureResponseCurveHint': [
    "Drag the control points to shape how stylus pressure changes the brush.",
    "Arrastra los puntos para ajustar cómo la presión del lápiz modifica el pincel.",
    "Faites glisser les points pour définir l'effet de la pression du stylet sur le pinceau.",
    "制御点を動かして、筆圧に対するブラシの変化を調整します。",
    "제어점을 움직여 펜 압력에 따른 브러시 반응을 조정하세요。",
    "拖动控制点，调整笔压对笔刷效果的影响。",
    "拖曳控制點，調整筆壓對筆刷效果的影響。"
  ],
  'brushRandomVariationTitle': [
    "Random variation",
    "Variación aleatoria",
    "Variation aléatoire",
    "ランダム変化",
    "무작위 변화",
    "随机变化",
    "隨機變化"
  ],
  'brushRandomSizeJitterLabel': [
    "Size jitter",
    "Variación de tamaño",
    "Variation de taille",
    "サイズジッター",
    "크기 지터",
    "大小抖动",
    "大小抖動"
  ],
  'brushRandomOpacityJitterLabel': [
    "Opacity jitter",
    "Variación de opacidad",
    "Variation d’opacité",
    "不透明度ジッター",
    "불투명도 지터",
    "不透明度抖动",
    "不透明度抖動"
  ],
  'brushRandomRotationJitterLabel': [
    "Rotation jitter",
    "Variación de rotación",
    "Variation de rotation",
    "回転ジッター",
    "회전 지터",
    "旋转抖动",
    "旋轉抖動"
  ],
  'brushRandomPositionXLabel': [
    "Horizontal position jitter",
    "Desplazamiento horizontal aleatorio",
    "Décalage horizontal aléatoire",
    "位置ジッター（横）",
    "가로 위치 지터",
    "水平位置抖动",
    "水平位置抖動"
  ],
  'brushRandomPositionYLabel': [
    "Vertical position jitter",
    "Desplazamiento vertical aleatorio",
    "Décalage vertical aléatoire",
    "位置ジッター（縦）",
    "세로 위치 지터",
    "垂直位置抖动",
    "垂直位置抖動"
  ],
  'brushRandomHueJitterLabel': [
    "Hue jitter",
    "Variación del tono",
    "Variation de teinte",
    "色相ジッター",
    "색조 지터",
    "色相抖动",
    "色相抖動"
  ],
  'brushRandomSaturationJitterLabel': [
    "Saturation jitter",
    "Variación de saturación",
    "Variation de saturation",
    "彩度ジッター",
    "채도 지터",
    "饱和度抖动",
    "飽和度抖動"
  ],
  'brushRandomBrightnessJitterLabel': [
    "Brightness jitter",
    "Variación de brillo",
    "Variation de luminosité",
    "明度ジッター",
    "밝기 지터",
    "明度抖动",
    "明度抖動"
  ],
  'brushSurfaceTextureTitle': [
    "Surface texture",
    "Textura de superficie",
    "Texture de surface",
    "表面テクスチャ",
    "표면 텍스처",
    "表面纹理",
    "表面紋理"
  ],
  'brushSurfaceTextureHelp': [
    "Use an image texture to vary ink coverage independently of the brush tip.",
    "Usa una imagen de textura para variar la cobertura de tinta independientemente de la punta.",
    "Utilisez une image de texture pour moduler l’encrage indépendamment de la pointe du pinceau.",
    "ブラシ先端とは別に画像テクスチャを重ね、インクの乗り方を調整します。",
    "브러시 끝 모양과 별도로 이미지 텍스처를 적용해 잉크가 묻는 정도를 조절합니다.",
    "使用独立于笔刷笔尖的图像纹理，调节墨迹覆盖效果。",
    "使用獨立於筆刷筆尖的圖像紋理，調整墨跡覆蓋效果。"
  ],
  'brushSurfaceTextureAddButton': [
    "Add texture",
    "Añadir textura",
    "Ajouter une texture",
    "テクスチャを追加",
    "텍스처 추가",
    "添加纹理",
    "新增紋理"
  ],
  'brushSurfaceTextureRemoveButton': [
    "Remove texture",
    "Quitar textura",
    "Supprimer la texture",
    "テクスチャを削除",
    "텍스처 제거",
    "移除纹理",
    "移除紋理"
  ],
  'brushSurfaceTextureStrengthLabel': [
    "Texture strength",
    "Intensidad de textura",
    "Intensité de la texture",
    "テクスチャの強さ",
    "텍스처 강도",
    "纹理强度",
    "紋理強度"
  ],
  'brushSurfaceTextureScaleLabel': [
    "Texture scale",
    "Escala de textura",
    "Échelle de la texture",
    "テクスチャの拡大率",
    "텍스처 배율",
    "纹理缩放",
    "紋理縮放"
  ],
  'brushExportFailedSnackbar': [
    "Failed to export brush: {error}",
    "Error al exportar el pincel: {error}",
    "Échec de l’exportation du pinceau : {error}",
    "ブラシの書き出しに失敗しました: {error}",
    "브러시 내보내기에 실패했습니다: {error}",
    "画笔导出失败：{error}",
    "筆刷匯出失敗：{error}"
  ],
  'brushPanelDeleteConfirmTitle': [
    "Delete “{name}”?",
    "¿Eliminar «{name}»?",
    "Supprimer « {name} » ?",
    "「{name}」を削除しますか？",
    "“{name}”을(를) 삭제할까요?",
    "要删除“{name}”吗？",
    "要刪除「{name}」嗎？"
  ]
};
