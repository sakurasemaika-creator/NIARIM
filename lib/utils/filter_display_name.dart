import '../l10n/app_localizations.dart';
import '../models/filter_def.dart';
import '../services/filter_service.dart';
import 'duplicate_name.dart';
import 'value_filter_labels.dart';

/// Built-ins use the app's language. Custom names are kept as entered, and
/// copies use the localized copy suffix and number.
String filterDisplayName(AppLocalizations l10n, FilterDef filter) {
  if (filter.isSettingsPreset) return filter.name;
  final copy = copyNameParts(filter.name);
  final name = FilterService.usesBuiltInName(filter)
      ? _kindName(l10n, filter)
      : copy?.name ?? filter.name;
  return copy == null ? name : copyNameIn(l10n, name, copy.number);
}

String _kindName(AppLocalizations l10n, FilterDef filter) {
  if (filter.id == 'Filter0025') return l10n.filterNameInvert;
  // The unified Noise tile keeps its name across all three modes.
  if (filter.id == FilterService.genericNoiseFilterId) {
    return l10n.filterNameGenericNoise;
  }
  if (filter.kind == FilterKind.noise && filter.noiseStyle == NoiseStyle.vhs) {
    return l10n.filterNameVhsNoise;
  }
  return switch (filter.kind) {
    FilterKind.prism => l10n.filterNamePrism,
    FilterKind.gaussianBlur => l10n.filterNameGaussianBlur,
    FilterKind.lensBlur => l10n.filterNameLensBlur,
    FilterKind.animeStyle => l10n.filterNameAnimeStyle,
    FilterKind.outline => l10n.filterNameOutline,
    FilterKind.toneCurve => l10n.filterNameToneCurve,
    FilterKind.levels => l10n.filterNameLevels,
    FilterKind.sharpen => l10n.filterNameSharpen,
    FilterKind.unsharpMask => l10n.filterNameUnsharpMask,
    FilterKind.vignette => l10n.filterNameVignette,
    FilterKind.noise => l10n.filterNameNoise,
    FilterKind.retroAnime => l10n.filterNameRetroAnime,
    FilterKind.crt => l10n.filterNameCrt,
    FilterKind.colorAdjust => l10n.filterNameColorAdjust,
    FilterKind.value => valueFilterName(l10n.localeName),
    FilterKind.threshold => l10n.filterNameThreshold,
    FilterKind.fisheye => l10n.filterNameFisheye,
    FilterKind.chromaticAberration => l10n.filterNameChromaticAberration,
    FilterKind.lensDistortion => l10n.filterNameLensDistortion,
    FilterKind.pixelate => l10n.filterNamePixelate,
    FilterKind.mosaic => l10n.filterNameMosaic,
    FilterKind.auroraHologram => l10n.filterNameAuroraHologram,
    FilterKind.backgroundBlend => l10n.filterNameBackgroundBlend,
    FilterKind.inkPool => l10n.filterNameInkPool,
    FilterKind.autoLineart => l10n.filterNameAutoLineart,
    FilterKind.sphereShading => l10n.filterNameSphereShading,
    FilterKind.watercolorBorder => l10n.filterNameWatercolorBorder,
    FilterKind.monitor => l10n.filterNameMonitor,
  };
}

/// The name of the layer a filter that draws onto a new layer (outline,
/// ink pool, auto line art) makes from the layer called [sourceName].
String generatedLayerName(
  AppLocalizations l10n,
  String sourceName,
  FilterDef filter,
) => switch (filter.kind) {
  FilterKind.outline => l10n.filterOutlineLayerNameSuffix(sourceName),
  FilterKind.inkPool => l10n.filterInkPoolLayerNameSuffix(sourceName),
  FilterKind.autoLineart => l10n.filterAutoLineartLayerNameSuffix(sourceName),
  _ => '$sourceName ${filterDisplayName(l10n, filter)}',
};

/// Whether the search [query] finds [filter]: by its name, and for the Noise
/// tile also by the names of its kinds (Film grain, Color noise, VHS noise),
/// which are chosen inside it.
bool filterSearchMatches(
  AppLocalizations l10n,
  FilterDef filter,
  String query,
) {
  if (filterNameMatches(filterDisplayName(l10n, filter), query)) return true;
  if (filter.kind != FilterKind.noise) return false;
  return [
    l10n.filterNameNoise,
    l10n.filterNoiseColor,
    l10n.filterNameVhsNoise,
  ].any((name) => filterNameMatches(name, query));
}

/// Whether a filter named [name] is found by the search [query]: anywhere
/// in the name, regardless of case ("blur" finds Gaussian Blur).
bool filterNameMatches(String name, String query) {
  final wanted = query.trim().toLowerCase();
  return wanted.isEmpty || name.toLowerCase().contains(wanted);
}
