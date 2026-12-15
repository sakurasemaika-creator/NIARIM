import '../models/ruler.dart';
import 'composition_guide_geometry.dart';

String _compositionLocale(String localeName, Map<String, String> values) =>
    values[localeName] ?? values[localeName.split('_').first] ?? values['en']!;

String compositionGuideSectionTitle(String localeName) =>
    _compositionLocale(localeName, const {
      'ja': '構図ガイド',
      'en': 'Composition guides',
      'fr': 'Guides de composition',
      'es': 'Guías de composición',
      'ko': '구도 가이드',
      'zh': '构图辅助线',
      'zh_Hant': '構圖輔助線',
    });

String compositionGuideName(String localeName, RulerType type) {
  final labels = switch (type) {
    RulerType.goldenSpiral => const {
      'ja': '黄金螺旋',
      'en': 'Golden spiral',
      'fr': 'Spirale dorée',
      'es': 'Espiral áurea',
      'ko': '황금 나선',
      'zh': '黄金螺旋',
      'zh_Hant': '黃金螺旋',
    },
    RulerType.phiGrid => const {
      'ja': '黄金比グリッド',
      'en': 'Phi grid',
      'fr': 'Grille phi',
      'es': 'Cuadrícula phi',
      'ko': '황금비 그리드',
      'zh': '黄金比例网格',
      'zh_Hant': '黃金比例網格',
    },
    RulerType.goldenTriangles => const {
      'ja': '黄金三角形',
      'en': 'Golden triangles',
      'fr': 'Triangles dorés',
      'es': 'Triángulos áureos',
      'ko': '황금 삼각형',
      'zh': '黄金三角形',
      'zh_Hant': '黃金三角形',
    },
    RulerType.ruleOfThirds => const {
      'ja': '三分割法',
      'en': 'Rule of thirds',
      'fr': 'Règle des tiers',
      'es': 'Regla de los tercios',
      'ko': '삼분할 구도',
      'zh': '三分法',
      'zh_Hant': '三分法',
    },
    RulerType.diagonalMethod => const {
      'ja': '対角線構図',
      'en': 'Diagonal method',
      'fr': 'Méthode diagonale',
      'es': 'Método diagonal',
      'ko': '대각선 구도',
      'zh': '对角线构图',
      'zh_Hant': '對角線構圖',
    },
    RulerType.dynamicSymmetry => const {
      'ja': 'ダイナミックシンメトリー',
      'en': 'Dynamic symmetry',
      'fr': 'Symétrie dynamique',
      'es': 'Simetría dinámica',
      'ko': '다이내믹 대칭',
      'zh': '动态对称',
      'zh_Hant': '動態對稱',
    },
    _ => const {'en': 'Composition guide'},
  };
  return _compositionLocale(localeName, labels);
}

String compositionGuideRotateTooltip(String localeName) =>
    _compositionLocale(localeName, const {
      'ja': '90°回転',
      'en': 'Rotate 90°',
      'fr': 'Pivoter de 90°',
      'es': 'Girar 90°',
      'ko': '90° 회전',
      'zh': '旋转90°',
      'zh_Hant': '旋轉90°',
    });

String compositionGuideFlipTooltip(String localeName) =>
    _compositionLocale(localeName, const {
      'ja': '左右反転',
      'en': 'Flip horizontally',
      'fr': 'Retourner horizontalement',
      'es': 'Voltear horizontalmente',
      'ko': '좌우 반전',
      'zh': '水平翻转',
      'zh_Hant': '水平翻轉',
    });

/// 操作時に縦横比が固定されるかを、定規パネル内に短く表示する。
String compositionGuideTransformHint(String localeName, RulerType type) {
  final fixed = compositionGuideLocksGoldenAspect(type);
  return _compositionLocale(
    localeName,
    fixed
        ? const {
            'ja': '黄金比を固定。移動・回転・比率を保ったサイズ変更ができます。',
            'en':
                'Golden ratio locked. Move, rotate and resize without distortion.',
            'fr':
                'Rapport doré verrouillé. Déplacez, pivotez et redimensionnez sans déformation.',
            'es':
                'Proporción áurea bloqueada. Mueve, gira y cambia el tamaño sin deformar.',
            'ko': '황금비 고정. 비율을 유지하며 이동, 회전, 크기 조절을 할 수 있습니다.',
            'zh': '锁定黄金比例，可移动、旋转并等比例调整大小。',
            'zh_Hant': '鎖定黃金比例，可移動、旋轉並等比例調整大小。',
          }
        : const {
            'ja': '縦横比は自由。四隅を別々に動かして形を調整できます。',
            'en':
                'Free aspect ratio. Drag each corner to adjust width and height.',
            'fr':
                'Format libre. Faites glisser chaque coin pour ajuster largeur et hauteur.',
            'es':
                'Proporción libre. Arrastra cada esquina para ajustar ancho y alto.',
            'ko': '비율 자유. 각 모서리를 드래그해 너비와 높이를 조절할 수 있습니다.',
            'zh': '自由比例，可分别拖动四角调整宽高。',
            'zh_Hant': '自由比例，可分別拖動四角調整寬高。',
          },
  );
}
