import '../models/ruler.dart';

String _compositionLocale(String localeName, Map<String, String> values) =>
    values[localeName] ?? values[localeName.split('_').first] ?? values['en']!;

String compositionGuideSectionTitle(String localeName) =>
    _compositionLocale(localeName, const {
      'ja': '構図ガイド', 'en': 'Composition guides',
      'fr': 'Guides de composition', 'es': 'Guías de composición',
      'ko': '구도 가이드', 'zh': '构图辅助线', 'zh_Hant': '構圖輔助線',
    });

String compositionGuideName(String localeName, RulerType type) {
  final labels = switch (type) {
    RulerType.goldenSpiral => const {'ja':'黄金螺旋','en':'Golden spiral','fr':'Spirale dorée','es':'Espiral áurea','ko':'황금 나선','zh':'黄金螺旋','zh_Hant':'黃金螺旋'},
    RulerType.phiGrid => const {'ja':'黄金比グリッド','en':'Phi grid','fr':'Grille phi','es':'Cuadrícula phi','ko':'황금비 그리드','zh':'黄金比例网格','zh_Hant':'黃金比例網格'},
    RulerType.goldenTriangles => const {'ja':'黄金三角形','en':'Golden triangles','fr':'Triangles dorés','es':'Triángulos áureos','ko':'황금 삼각형','zh':'黄金三角形','zh_Hant':'黃金三角形'},
    RulerType.ruleOfThirds => const {'ja':'三分割法','en':'Rule of thirds','fr':'Règle des tiers','es':'Regla de los tercios','ko':'삼분할 구도','zh':'三分法','zh_Hant':'三分法'},
    RulerType.diagonalMethod => const {'ja':'対角線構図','en':'Diagonal method','fr':'Méthode diagonale','es':'Método diagonal','ko':'대각선 구도','zh':'对角线构图','zh_Hant':'對角線構圖'},
    RulerType.dynamicSymmetry => const {'ja':'ダイナミックシンメトリー','en':'Dynamic symmetry','fr':'Symétrie dynamique','es':'Simetría dinámica','ko':'다이내믹 대칭','zh':'动态对称','zh_Hant':'動態對稱'},
    _ => const {'en':'Composition guide'},
  };
  return _compositionLocale(localeName, labels);
}

String compositionGuideRotateTooltip(String localeName) =>
    _compositionLocale(localeName, const {'ja':'90°回転','en':'Rotate 90°','fr':'Pivoter de 90°','es':'Girar 90°','ko':'90° 회전','zh':'旋转90°','zh_Hant':'旋轉90°'});

String compositionGuideFlipTooltip(String localeName) =>
    _compositionLocale(localeName, const {'ja':'左右反転','en':'Flip horizontally','fr':'Retourner horizontalement','es':'Voltear horizontalmente','ko':'좌우 반전','zh':'水平翻转','zh_Hant':'水平翻轉'});
