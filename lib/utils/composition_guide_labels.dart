import '../l10n/app_localizations.dart';
import '../models/ruler.dart';
import 'composition_guide_geometry.dart';

/// Localized composition-guide labels. The wording lives in the ARB files
/// (lib/l10n/app_*.arb) so the fallback-font subsets cover every character.
String compositionGuideSectionTitle(AppLocalizations l10n) =>
    l10n.compositionGuideTitle;

String compositionGuideName(AppLocalizations l10n, RulerType type) =>
    switch (type) {
      RulerType.goldenSpiral => l10n.compositionGuideGoldenSpiral,
      RulerType.phiGrid => l10n.compositionGuidePhiGrid,
      RulerType.goldenTriangles => l10n.compositionGuideGoldenTriangles,
      RulerType.ruleOfThirds => l10n.compositionGuideRuleOfThirds,
      RulerType.diagonalMethod => l10n.compositionGuideDiagonalMethod,
      RulerType.dynamicSymmetry => l10n.compositionGuideDynamicSymmetry,
      _ => l10n.compositionGuideTitle,
    };

String compositionGuideRotateTooltip(AppLocalizations l10n) =>
    l10n.compositionGuideRotate90;

String compositionGuideFlipTooltip(AppLocalizations l10n) =>
    l10n.compositionGuideFlipHorizontal;

/// 操作時に縦横比が固定されるかを、定規パネル内に短く表示する。
String compositionGuideTransformHint(AppLocalizations l10n, RulerType type) =>
    compositionGuideLocksGoldenAspect(type)
        ? l10n.compositionGuideHintLocked
        : l10n.compositionGuideHintFree;
