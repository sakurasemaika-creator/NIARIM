import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/asset_tags.dart';
import '../models/custom_automation_builtin_presets.dart';
import '../models/filter_canvas_gizmo.dart';
import '../models/filter_def.dart';
import '../models/layer.dart';
import '../models/pixel_color_mode.dart';
import '../utils/duplicate_name.dart';
import '../utils/filter_display_name.dart';
import '../utils/saved_list_reader.dart';
import '../utils/tolerant_preferences.dart';
import '../utils/transfer_merge.dart';

/// A folder of the drawing-filter list (the user's own, as the brushes',
/// tones' and stamps' folders are).
class FilterFolder {
  const FilterFolder({
    required this.id,
    required this.name,
    this.isFavorite = false,
  });

  final String id;
  final String name;
  final bool isFavorite;

  FilterFolder copyWith({String? name, bool? isFavorite}) => FilterFolder(
    id: id,
    name: name ?? this.name,
    isFavorite: isFavorite ?? this.isFavorite,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'isFavorite': isFavorite,
  };

  factory FilterFolder.fromJson(Map<String, dynamic> j) => FilterFolder(
    id: j['id'] as String,
    name: j['name'] as String,
    isFavorite: j['isFavorite'] as bool? ?? false,
  );
}

class FilterService extends ChangeNotifier {
  static const _prefsKey = 'draw_filters';
  static const foldersKey = 'draw_filter_folders';
  static const _userOrderKey = 'draw_filters_user_order';
  static const _colorNoiseProfileKey = 'draw_filter_noise_color_profile';

  /// Set once the built-in auto line-art filter saved by an earlier version
  /// (whose ends always tapered by default) has had its taper switched off.
  static const autoLineartTaperOffKey = 'draw_filter_auto_lineart_taper_off_v1';
  static const filmGrainFilterId = 'Filter0010';
  static const prismFilterId = 'Filter0022';
  static const autoLineartFilterId = 'Filter0023';
  static const vhsNoiseFilterId = 'Filter0024';
  static const mosaicFilterId = 'Filter0026';
  static const genericNoiseFilterId = 'Filter0027';
  static const sphereShadingFilterId = 'Filter0028';
  static const watercolorBorderFilterId = 'Filter0029';
  static const monitorFilterId = 'Filter0030';
  static const valueFilterId = 'Filter0031';

  /// Dedicated film-grain and VHS tiles always keep their named effects.
  /// The general Noise tile and custom filters can change noise style.
  static NoiseStyle? dedicatedNoiseStyleFor(String id) {
    if (id == filmGrainFilterId) return NoiseStyle.filmGrain;
    if (id == vhsNoiseFilterId) return NoiseStyle.vhs;
    return null;
  }

  /// Legacy named presets remain private for saved settings and automations.
  static bool _isMergedNoisePreset(FilterDef f) =>
      f.id == filmGrainFilterId || f.id == vhsNoiseFilterId;

  FilterDef? _colorNoiseProfile;
  final List<FilterDef> _filters = [];
  String? _currentFilterId;
  FilterDef? _presetDraft;
  Future<void>? _lastStateWrite;
  Future<void>? _pendingPresetWrite;
  bool _disposed = false;
  String _searchQuery = '';
  bool _favoritesOnly = false;
  final List<FilterFolder> _folders = [];
  final List<String> _unreadableFolderEntries = [];
  // Whether the user has put the list in an order of their own (then the
  // recommended built-ins are no longer put first).
  bool _userOrder = false;
  final List<_FilterEditStep> _filterEditUndo = [];
  final List<_FilterEditStep> _filterEditRedo = [];
  int _editGroupDepth = 0;
  bool _editGroupRecorded = false;

  List<FilterDef> get filters =>
      List.unmodifiable(_filters.where((f) => !_isMergedNoisePreset(f)));

  /// 組み込みのうち、ほかの描画アプリに無いNIARIMならではのフィルター。
  /// フィルターの見本の一覧ではこの順で先に並べる。
  static const signatureFilterIds = [
    'Filter0023', // 自動線画
    'Filter0021', // 墨溜まり
    'Filter0020', // 背景馴染ませ
    watercolorBorderFilterId, // 水彩境界
    sphereShadingFilterId, // 球体陰影
    prismFilterId, // プリズム
    'Filter0017', // 眼鏡断層
    'Filter0019', // 質感変更
  ];

  /// [filters] in the order the filter gallery shows them: the signature
  /// built-ins ([signatureFilterIds]) first, then every other filter in its
  /// own order (the other built-ins, then the user's own filters as they
  /// were added). Every filter is in it once. Once the user has moved a
  /// filter ([moveInGallery]), the list is in the user's order.
  List<FilterDef> get galleryFilters {
    final all = filters;
    if (_userOrder) return all;
    final byId = {for (final f in all) f.id: f};
    final first = [for (final id in signatureFilterIds) ?byId[id]];
    final firstIds = {for (final f in first) f.id};
    return List.unmodifiable([
      ...first,
      for (final f in all)
        if (!firstIds.contains(f.id)) f,
    ]);
  }

  FilterDef? get currentFilter =>
      _presetDraft ??
      _filters.where((f) => f.id == _currentFilterId).firstOrNull;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// The user's folders, in the user's order.
  List<FilterFolder> get folders => List.unmodifiable(_folders);

  /// Whether the list is in an order the user chose.
  bool get inUserOrder => _userOrder;

  /// The named settings presets of [kind]. A duplicated ordinary filter
  /// is not one: it used to appear in this list too, and deleting it
  /// there was refused with the favourite message, which was not the
  /// reason (it is deleted from the filter list itself).
  List<FilterDef> savedSettingsFor(FilterKind kind) => [
    for (final filter in _filters)
      if (filter.kind == kind && filter.isSettingsPreset) filter,
  ];

  /// Deletes a saved settings preset. Returns false when [id] is not a
  /// settings preset, is built in, or is a favourite (favourites cannot be
  /// deleted, like the other asset panels).
  bool deleteSettingsPreset(String id) {
    final index = _filters.indexWhere((f) => f.id == id);
    if (index < 0 || !_filters[index].isSettingsPreset) return false;
    return removeFilter(id);
  }

  String get searchQuery => _searchQuery;
  bool get favoritesOnly => _favoritesOnly;
  bool get canUndoFilterEdit => _filterEditUndo.isNotEmpty;
  bool get canRedoFilterEdit => _filterEditRedo.isNotEmpty;

  List<FilterDef> get visibleFilters {
    return filters.where((f) {
      if (_favoritesOnly && !f.isFavorite) return false;
      if (_searchQuery.isEmpty) return true;
      return f.name.contains(_searchQuery);
    }).toList();
  }

  /// The filters the app comes with, at their initial settings.
  static List<FilterDef> get builtInFilters =>
      _defaultFilters().where((f) => !_isMergedNoisePreset(f)).toList();

  static List<FilterDef> _defaultFilters() => const [
    FilterDef(
      id: 'Filter0001',
      name: 'ガウスぼかし',
      kind: FilterKind.gaussianBlur,
      strength: 8,
    ),
    FilterDef(
      id: 'Filter0002',
      name: 'レンズぼかし',
      kind: FilterKind.lensBlur,
      strength: 8,
    ),
    FilterDef(
      id: 'Filter0003',
      name: 'アニメ風加工',
      kind: FilterKind.animeStyle,
      colorLevels: 6,
      edgeStrength: 0.4,
    ),
    FilterDef(id: 'Filter0004', name: 'トーンカーブ', kind: FilterKind.toneCurve),
    FilterDef(id: 'Filter0005', name: 'レベル補正', kind: FilterKind.levels),
    FilterDef(
      id: 'Filter0006',
      name: '縁取り',
      kind: FilterKind.outline,
      outlineColor: 0xFF000000,
      outlineWidth: 6,
    ),
    FilterDef(
      id: 'Filter0007',
      name: 'シャープ',
      kind: FilterKind.sharpen,
      strength: 50,
    ),
    FilterDef(
      id: 'Filter0008',
      name: 'アンシャープマスク',
      kind: FilterKind.unsharpMask,
      strength: 4,
      edgeStrength: 1.0,
    ),
    FilterDef(
      id: 'Filter0009',
      name: '周辺減光',
      kind: FilterKind.vignette,
      strength: 50,
    ),
    FilterDef(
      id: filmGrainFilterId,
      name: 'フィルムグレイン',
      kind: FilterKind.noise,
      strength: 15,
    ),
    FilterDef(
      id: 'Filter0011',
      name: 'レトロアニメ',
      kind: FilterKind.retroAnime,
      strength: 60,
    ),
    FilterDef(
      id: 'Filter0012',
      name: 'ブラウン管',
      kind: FilterKind.crt,
      strength: 50,
    ),
    FilterDef(
      id: 'Filter0014',
      name: '二値化',
      kind: FilterKind.threshold,
      thresholdValue: 128,
    ),
    FilterDef(
      id: 'Filter0015',
      name: '魚眼レンズ',
      kind: FilterKind.fisheye,
      strength: 50,
    ),
    FilterDef(
      id: 'Filter0016',
      name: '色収差',
      kind: FilterKind.chromaticAberration,
      strength: 8,
    ),
    FilterDef(
      id: 'Filter0017',
      name: '眼鏡断層',
      kind: FilterKind.lensDistortion,
      strength: -50,
    ),
    FilterDef(
      id: 'Filter0018',
      name: 'ドット絵',
      kind: FilterKind.pixelate,
      strength: 8,
      colorLevels: 6,
      pixelExplicitColors: [
        0xFF000000,
        0xFFFFFFFF,
        0xFFFF0000,
        0xFFFFFF00,
        0xFF0000FF,
        0xFF00FF00,
      ],
    ),
    FilterDef(
      id: 'Filter0019',
      name: '質感変更',
      kind: FilterKind.auroraHologram,
      strength: 100,
    ),
    FilterDef(
      id: 'Filter0020',
      name: '背景馴染ませ',
      kind: FilterKind.backgroundBlend,
    ),
    FilterDef(
      id: 'Filter0021',
      name: '墨溜まり',
      kind: FilterKind.inkPool,
      inkPoolColor: 0xFF000000,
      inkPoolRange: 12,
      inkPoolCenterWidth: 6,
    ),
    FilterDef(
      id: autoLineartFilterId,
      name: '自動線画',
      kind: FilterKind.autoLineart,
      autoLineartRoughWidth: 12,
      autoLineartOutputWidth: 2,
      autoLineartTaperLength: 8,
      autoLineartSmoothing: 5,
      autoLineartColor: 0xFF000000,
    ),
    FilterDef(
      id: prismFilterId,
      name: 'プリズム',
      kind: FilterKind.prism,
      prismBlurPx: 17,
      prismDirectionDegrees: 90,
    ),
    FilterDef(
      id: vhsNoiseFilterId,
      name: 'VHSノイズ',
      kind: FilterKind.noise,
      noiseStyle: NoiseStyle.vhs,
      strength: 35,
      caSaturation: 35,
      caBrightness: 35,
      caContrast: 25,
      thresholdValue: 1984,
    ),
    FilterDef(
      id: 'Filter0025',
      name: '色反転',
      kind: FilterKind.toneCurve,
      toneCurvePreset: ToneCurvePreset.invert,
    ),
    FilterDef(
      id: mosaicFilterId,
      name: 'モザイク',
      kind: FilterKind.mosaic,
      strength: 8,
    ),
    FilterDef(
      id: genericNoiseFilterId,
      name: 'ノイズ',
      kind: FilterKind.noise,
      noiseStyle: NoiseStyle.color,
      strength: 15,
    ),
    FilterDef(
      id: sphereShadingFilterId,
      name: '球体陰影',
      kind: FilterKind.sphereShading,
    ),
    FilterDef(
      id: watercolorBorderFilterId,
      name: '水彩境界',
      kind: FilterKind.watercolorBorder,
    ),
    FilterDef(id: monitorFilterId, name: 'モニター風', kind: FilterKind.monitor),
    FilterDef(
      id: valueFilterId,
      name: 'バリューそろえ',
      kind: FilterKind.value,
      strength: 100,
      valueFilterLuminance: 128,
      valueFilterSaturation: 0,
    ),
  ];

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.readStringList(_prefsKey);
    // 読めない値・読めない項目があった保存は、起動では書き換えない。
    var intact = !prefs.holdsUnreadableStringList(_prefsKey);
    _filters.clear();
    SavedListCarryOver.remember(_prefsKey, const []);
    _colorNoiseProfile = null;
    final savedColor = prefs.readString(_colorNoiseProfileKey);
    if (savedColor != null) {
      try {
        final json = jsonDecode(savedColor) as Map<String, dynamic>;
        if (FilterDef.hasKnownKind(json)) {
          final profile = FilterDef.fromJson(json);
          if (profile.kind == FilterKind.noise &&
              profile.noiseStyle == NoiseStyle.color) {
            _colorNoiseProfile = profile;
          }
        }
      } catch (_) {
        // A damaged optional profile must not prevent opening a project.
      }
    }
    if (raw == null) {
      _filters.addAll(_defaultFilters());
      // 読めない型の値が入っているときは、既定の内容で動かすだけで
      // 保存は書き換えない。
      if (!prefs.containsKey(_prefsKey)) await _persist();
    } else {
      var migratedFilterState = false;
      _filters.addAll(
        // 1件ずつ読む（読めない1件で起動を止めない）。
        readSavedJsonList<FilterDef?>(
          raw,
          (json) {
            // A filter kind that has been removed from the app is dropped
            // rather than shown as some other filter under its old name.
            if (!FilterDef.hasKnownKind(json)) {
              migratedFilterState = true;
              return null;
            }
            final saved = FilterDef.fromJson(json);
            final filter = _upToDate(saved);
            if (!identical(filter, saved)) migratedFilterState = true;
            return filter;
          },
          onSkipped: () => intact = false,
          listKey: _prefsKey,
        ).whereType<FilterDef>(),
      );
      final existingIds = _filters.map((f) => f.id).toSet();
      final missing = _defaultFilters().where(
        (f) => !existingIds.contains(f.id),
      );
      if (missing.isNotEmpty) _filters.addAll(missing);
      if ((missing.isNotEmpty || migratedFilterState) && intact) {
        await _persist();
      }
    }
    // 自動線画の入り抜きは既定で切る。前の版が保存した組み込みの自動線画は
    // 入り抜きが入ったままなので1回だけ切り、その後に利用者が入れた入り抜きは
    // 残す。読めない保存があるときは書かず、次の起動でもう一度確かめる。
    if (prefs.readBool(autoLineartTaperOffKey) != true) {
      final at = _filters.indexWhere((f) => f.id == autoLineartFilterId);
      if (at >= 0 && _filters[at].autoLineartTaper) {
        _filters[at] = _filters[at].copyWith(autoLineartTaper: false);
        if (intact) await _persist();
      }
      if (intact) await prefs.setBool(autoLineartTaperOffKey, true);
    }
    final index = _filters.indexWhere((f) => f.id == genericNoiseFilterId);
    // Merge old stars into Noise, then clear hidden stars so unstar stays.
    final inheritedStar = _filters.any(
      (f) => _isMergedNoisePreset(f) && f.isFavorite,
    );
    if (index >= 0 && inheritedStar) {
      _filters[index] = _filters[index].copyWith(isFavorite: true);
      for (var i = 0; i < _filters.length; i++) {
        if (_isMergedNoisePreset(_filters[i]) && _filters[i].isFavorite) {
          _filters[i] = _filters[i].copyWith(isFavorite: false);
        }
      }
      if (intact) await _persist();
    }
    if (index >= 0 && _filters[index].noiseStyle == NoiseStyle.color) {
      _colorNoiseProfile = _filters[index];
    }
    _colorNoiseProfile ??= _defaultFilters().firstWhere(
      (f) => f.id == genericNoiseFilterId,
    );
    _folders.clear();
    _unreadableFolderEntries.clear();
    final foldersRaw = prefs.readStringList(foldersKey);
    if (foldersRaw != null) {
      _folders.addAll(
        readSavedJsonList(
          foldersRaw,
          FilterFolder.fromJson,
          unreadable: _unreadableFolderEntries,
        ),
      );
    }
    _userOrder = prefs.readBool(_userOrderKey) ?? false;
    _currentFilterId = null;
    _presetDraft = null;
  }

  /// [filter] read the way this version reads a filter saved by an older
  /// one (the same instance when nothing changes): the prism's old default
  /// blur and direction, auto line art's old smoothing scale, and the effect
  /// kept under the named film-grain and VHS tiles.
  static FilterDef _upToDate(FilterDef filter) {
    var next = filter;
    if (next.id == prismFilterId) {
      final usesLegacyDefaults =
          next.prismBlurPx == 8 && next.prismDirectionDegrees == 45;
      if (next.kind != FilterKind.prism || usesLegacyDefaults) {
        next = next.copyWith(
          kind: FilterKind.prism,
          prismBlurPx: usesLegacyDefaults ? 17 : next.prismBlurPx,
          prismDirectionDegrees: usesLegacyDefaults
              ? 90
              : next.prismDirectionDegrees,
        );
      }
    }
    if (next.kind == FilterKind.autoLineart && next.autoLineartSmoothing > 10) {
      next = next.copyWith(
        autoLineartSmoothing: (next.autoLineartSmoothing / 10)
            .round()
            .clamp(0, 10)
            .toDouble(),
      );
    }
    final dedicatedStyle = next.kind == FilterKind.noise
        ? dedicatedNoiseStyleFor(next.id)
        : null;
    if (dedicatedStyle != null && next.noiseStyle != dedicatedStyle) {
      // Older versions could save a different effect under the named
      // film-grain or VHS tile. Preserve all other edited parameters.
      next = next.copyWith(noiseStyle: dedicatedStyle);
    }
    return next;
  }

  Future<void> _persist() {
    final write = _writeState(_pendingPresetWrite);
    _lastStateWrite = _settled(write);
    return write;
  }

  Future<void> _writeState(Future<void>? pendingPreset) async {
    if (pendingPreset != null) await pendingPreset;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setSavedJsonList(
      _prefsKey,
      _filters.map((f) => jsonEncode(f.toJson())).toList(),
    );
    final color = _colorNoiseProfile;
    if (color != null) {
      await prefs.setString(_colorNoiseProfileKey, jsonEncode(color.toJson()));
    }
  }

  static Future<void> _settled(Future<void> write) =>
      write.then<void>((_) {}, onError: (Object _, StackTrace _) {});

  /// The saved settings preset of [kind] called [name], if there is one.
  FilterDef? settingsPresetNamed(FilterKind kind, String name) {
    final trimmed = name.trim();
    for (final filter in _filters) {
      if (filter.isSettingsPreset &&
          filter.kind == kind &&
          filter.name == trimmed) {
        return filter;
      }
    }
    return null;
  }

  /// A named snapshot in the same library used by transfer and sharing.
  /// With [overwrite], a saved preset of the same kind and name keeps its
  /// identity (id, favourite, tags, folder) and takes [source]'s settings
  /// instead of a second, numbered copy being added.
  Future<void> saveSettingsPreset(
    FilterDef source,
    String name, {
    bool overwrite = false,
  }) {
    // Sliders and other quick edits keep their usual write timing. Wait for
    // them before saving a named snapshot, and hold later writes until its
    // success or failure has been reflected in the service.
    final write = Future.wait<void>([
      ?_lastStateWrite,
      ?_pendingPresetWrite,
    ]).then((_) => _saveSettingsPreset(source, name, overwrite: overwrite));
    late final Future<void> settled;
    settled = _settled(write).whenComplete(() {
      if (identical(_pendingPresetWrite, settled)) _pendingPresetWrite = null;
    });
    _pendingPresetWrite = settled;
    return write;
  }

  Future<void> _saveSettingsPreset(
    FilterDef source,
    String name, {
    bool overwrite = false,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(name, 'name');
    final prefs = await SharedPreferences.getInstance();
    final baseId = 'custom_${DateTime.now().microsecondsSinceEpoch}';
    var id = baseId;
    for (var suffix = 2; _filters.any((f) => f.id == id); suffix++) {
      id = '${baseId}_$suffix';
    }
    final existing = overwrite
        ? settingsPresetNamed(source.kind, trimmed)
        : null;
    final preset = existing == null
        ? source.copyWith(
            id: id,
            name: uniqueNumberedName(trimmed, _filters.map((f) => f.name)),
            isFavorite: false,
            isSettingsPreset: true,
          )
        : source.copyWith(
            id: existing.id,
            name: existing.name,
            isFavorite: existing.isFavorite,
            isSettingsPreset: true,
            tags: existing.tags,
            folderId: existing.folderId,
            clearFolder: existing.folderId == null,
          );
    final next = existing == null
        ? [..._filters, preset]
        : [
            for (final filter in _filters)
              if (filter.id == existing.id) preset else filter,
          ];
    try {
      final saved = await prefs.setSavedJsonList(
        _prefsKey,
        next.map((f) => jsonEncode(f.toJson())).toList(),
      );
      if (!saved) throw StateError('Could not save the filter settings');
    } catch (_) {
      await prefs.reload();
      rethrow;
    }
    _filters
      ..clear()
      ..addAll(next);
    if (!_disposed) notifyListeners();
  }

  FilterDef? _filterForEdit(String id) => _presetDraft?.id == id
      ? _presetDraft
      : _filters.where((f) => f.id == id).firstOrNull;

  FilterDef _editableFilterAt(int index) {
    final stored = _filters[index];
    return _presetDraft?.id == stored.id ? _presetDraft! : stored;
  }

  void _storeEditedFilter(int index, FilterDef filter) {
    if (filter.isSettingsPreset && filter.id == _currentFilterId) {
      _presetDraft = filter;
    } else {
      _keepBeforeEdit(_filters[index]);
      _filters[index] = filter;
      _persist();
    }
  }

  /// One Noise tile restores distinct settings for film, color, and VHS.
  /// The old IDs remain readable for earlier saved and recorded operations.
  void selectNoiseStyle(String id, NoiseStyle style) {
    final filter = _filterForEdit(id);
    if (filter == null || filter.kind != FilterKind.noise) return;
    if (filter.noiseStyle == style) return;
    if (id != genericNoiseFilterId) {
      updateFilterParams(id, noiseStyle: style);
      return;
    }

    if (filter.noiseStyle == NoiseStyle.color) {
      _keepNoiseProfileBeforeEdit();
      _colorNoiseProfile = filter;
    } else {
      final previousId = filter.noiseStyle == NoiseStyle.vhs
          ? vhsNoiseFilterId
          : filmGrainFilterId;
      final previousIndex = _filters.indexWhere((f) => f.id == previousId);
      if (previousIndex >= 0) {
        _keepBeforeEdit(_filters[previousIndex]);
        _filters[previousIndex] = _filters[previousIndex].copyWith(
          strength: filter.strength,
          noiseSeed: filter.noiseSeed,
          caSaturation: filter.caSaturation,
          caBrightness: filter.caBrightness,
          caContrast: filter.caContrast,
        );
      }
    }

    final profile = style == NoiseStyle.color
        ? _colorNoiseProfile
        : _filters
              .where(
                (f) =>
                    f.id ==
                    (style == NoiseStyle.vhs
                        ? vhsNoiseFilterId
                        : filmGrainFilterId),
              )
              .firstOrNull;
    if (profile == null) {
      updateFilterParams(id, noiseStyle: style);
    } else {
      updateFilterParams(
        id,
        noiseStyle: style,
        strength: profile.strength,
        noiseSeed: profile.noiseSeed,
        caSaturation: profile.caSaturation,
        caBrightness: profile.caBrightness,
        caContrast: profile.caContrast,
      );
    }
  }

  /// The filters as they were before the open filter's settings changed
  /// (by id), while a filter is open: the values stay only when it is
  /// applied ([keepFilterEdits]); cancelling, closing it or choosing another
  /// filter puts them back (the owner's choice, 2026-11-27).
  final Map<String, FilterDef> _beforeEdit = {};
  bool _noiseProfileKept = false;
  FilterDef? _noiseProfileBeforeEdit;

  void _keepBeforeEdit(FilterDef filter) {
    if (_currentFilterId == null) return;
    _beforeEdit.putIfAbsent(filter.id, () => filter);
  }

  void _keepNoiseProfileBeforeEdit() {
    if (_currentFilterId == null || _noiseProfileKept) return;
    _noiseProfileKept = true;
    _noiseProfileBeforeEdit = _colorNoiseProfile;
  }

  /// Keeps the open filter's changed settings (it was applied).
  void keepFilterEdits() {
    _beforeEdit.clear();
    _noiseProfileKept = false;
    _noiseProfileBeforeEdit = null;
  }

  /// Puts back the settings changed since the filter was opened. Its name
  /// and favourite are not settings: they stay as they are now.
  void _restoreBeforeEdit() {
    if (_noiseProfileKept) _colorNoiseProfile = _noiseProfileBeforeEdit;
    var restored = false;
    for (final MapEntry(key: id, value: before) in _beforeEdit.entries) {
      final index = _filters.indexWhere((f) => f.id == id);
      if (index < 0) continue;
      final now = _filters[index];
      _filters[index] = before.copyWith(
        name: now.name,
        isFavorite: now.isFavorite,
        tags: now.tags,
        folderId: now.folderId,
        clearFolder: now.folderId == null,
      );
      restored = true;
    }
    keepFilterEdits();
    _filterEditUndo.clear();
    _filterEditRedo.clear();
    if (restored) _persist();
  }

  void selectFilter(String id) {
    if (_currentFilterId != id) _restoreBeforeEdit();
    _currentFilterId = id;
    _presetDraft = null;
    _filterEditUndo.clear();
    _filterEditRedo.clear();
    notifyListeners();
  }

  void clearCurrentFilter() {
    if (_currentFilterId == null) return;
    _restoreBeforeEdit();
    _currentFilterId = null;
    _presetDraft = null;
    notifyListeners();
  }

  void updateFilterParams(
    String id, {
    double? strength,
    NoiseStyle? noiseStyle,
    int? noiseSeed,
    int? colorLevels,
    double? edgeStrength,
    int? inputBlack,
    int? inputWhite,
    double? inputGamma,
    int? outputBlack,
    int? outputWhite,
    List<double>? levelsRed,
    List<double>? levelsGreen,
    List<double>? levelsBlue,
    ToneCurvePreset? toneCurvePreset,
    List<double>? toneCurvePoints,
    List<double>? toneCurveRedPoints,
    List<double>? toneCurveGreenPoints,
    List<double>? toneCurveBluePoints,
    int? outlineColor,
    double? outlineWidth,
    int? vignetteColor,
    double? vignetteRange,
    double? caSaturation,
    double? caBrightness,
    double? caContrast,
    double? caValue,
    double? valueFilterLuminance,
    double? valueFilterSaturation,
    double? thresholdValue,
    double? lensCenterOffsetX,
    double? lensCenterOffsetY,
    double? fisheyeRadius,
    double? fisheyeCenterX,
    double? fisheyeCenterY,
    double? chromaticShiftX,
    double? chromaticShiftY,
    double? chromaticShiftZ,
    PixelColorMode? pixelColorMode,
    List<int>? pixelExplicitColors,
    bool? pixelDither,
    bool? pixelArtByDots,
    double? crtAberration,
    double? crtBleed,
    double? animeBorderWidth,
    double? animeBorderThreshold,
    double? outlineErosion,
    double? hologramBrightness,
    double? hologramSaturation,
    AuroraHologramPreset? hologramPreset,
    bool? hologramKeepLines,
    bool? hologramAutoRelief,
    int? bgBlendColor,
    double? bgBlendDirection,
    double? bgBlendLength,
    double? bgBlendBlur,
    bool? bgBlendAutoLight,
    double? bgBlendStrength,
    double? bgBlendLightStrength,
    double? bgBlendShadowStrength,
    double? bgBlendAmbientStrength,
    double? bgBlendReflectionStrength,
    double? bgBlendColorBleed,
    double? bgBlendSoftness,
    double? bgBlendSecondaryStrength,
    double? bgBlendMaterialProtection,
    double? bgBlendToneMatch,
    double? bgBlendSamplingBand,
    int? bgBlendLightColor,
    int? bgBlendAmbientColor,
    int? bgBlendShadowColor,
    int? bgBlendReflectionColor,
    bool? bgBlendShowAnalysis,
    int? inkPoolColor,
    double? inkPoolRange,
    double? inkPoolCenterWidth,
    double? inkPoolMaxAngle,
    double? autoLineartRoughWidth,
    double? autoLineartOutputWidth,
    double? autoLineartTaperLength,
    bool? autoLineartTaper,
    double? autoLineartSmoothing,
    int? autoLineartColor,
    double? prismBlurPx,
    double? prismDirectionDegrees,
    int? sphereShadowColor,
    int? sphereLightColor,
    LayerBlendMode? sphereShadowBlend,
    LayerBlendMode? sphereLightBlend,
    bool? sphereCombined,
    LayerBlendMode? sphereCombinedBlend,
    double? sphereLightX,
    double? sphereLightY,
    double? sphereLightWidth,
    double? sphereLightHeight,
    double? sphereLightBlur,
    double? sphereShadowBlur,
    double? watercolorBorderRange,
    double? watercolorBorderBlur,
    double? watercolorBorderOpacity,
    double? watercolorBorderDarken,
    bool? watercolorBorderColorEdges,
    double? monitorSize,
    double? monitorDistance,
    double? monitorGlow,
    double? monitorVignette,
  }) {
    final idx = _filters.indexWhere((f) => f.id == id);
    if (idx < 0) return;
    final before = _editableFilterAt(idx);
    final after = before.copyWith(
      strength: strength,
      noiseStyle:
          (before.kind == FilterKind.noise
              ? dedicatedNoiseStyleFor(before.id)
              : null) ??
          noiseStyle,
      noiseSeed: noiseSeed,
      colorLevels: colorLevels,
      edgeStrength: edgeStrength,
      inputBlack: inputBlack,
      inputWhite: inputWhite,
      inputGamma: inputGamma,
      outputBlack: outputBlack,
      outputWhite: outputWhite,
      levelsRed: levelsRed,
      levelsGreen: levelsGreen,
      levelsBlue: levelsBlue,
      toneCurvePreset: toneCurvePreset,
      toneCurvePoints: toneCurvePoints,
      toneCurveRedPoints: toneCurveRedPoints,
      toneCurveGreenPoints: toneCurveGreenPoints,
      toneCurveBluePoints: toneCurveBluePoints,
      outlineColor: outlineColor,
      outlineWidth: outlineWidth,
      vignetteColor: vignetteColor,
      vignetteRange: vignetteRange,
      caSaturation: caSaturation,
      caBrightness: caBrightness,
      caContrast: caContrast,
      caValue: caValue,
      valueFilterLuminance: valueFilterLuminance,
      valueFilterSaturation: valueFilterSaturation,
      thresholdValue: thresholdValue,
      lensCenterOffsetX: lensCenterOffsetX,
      lensCenterOffsetY: lensCenterOffsetY,
      fisheyeRadius: fisheyeRadius,
      fisheyeCenterX: fisheyeCenterX,
      fisheyeCenterY: fisheyeCenterY,
      chromaticShiftX: chromaticShiftX,
      chromaticShiftY: chromaticShiftY,
      chromaticShiftZ: chromaticShiftZ,
      pixelColorMode: pixelColorMode,
      pixelExplicitColors: pixelExplicitColors,
      pixelDither: pixelDither,
      pixelArtByDots: pixelArtByDots,
      crtAberration: crtAberration,
      crtBleed: crtBleed,
      animeBorderWidth: animeBorderWidth,
      animeBorderThreshold: animeBorderThreshold,
      outlineErosion: outlineErosion,
      hologramBrightness: hologramBrightness,
      hologramSaturation: hologramSaturation,
      hologramPreset: hologramPreset,
      hologramKeepLines: hologramKeepLines,
      hologramAutoRelief: hologramAutoRelief,
      bgBlendColor: bgBlendColor,
      bgBlendDirection: bgBlendDirection,
      bgBlendLength: bgBlendLength,
      bgBlendBlur: bgBlendBlur,
      bgBlendAutoLight: bgBlendAutoLight,
      bgBlendStrength: bgBlendStrength,
      bgBlendLightStrength: bgBlendLightStrength,
      bgBlendShadowStrength: bgBlendShadowStrength,
      bgBlendAmbientStrength: bgBlendAmbientStrength,
      bgBlendReflectionStrength: bgBlendReflectionStrength,
      bgBlendColorBleed: bgBlendColorBleed,
      bgBlendSoftness: bgBlendSoftness,
      bgBlendSecondaryStrength: bgBlendSecondaryStrength,
      bgBlendMaterialProtection: bgBlendMaterialProtection,
      bgBlendToneMatch: bgBlendToneMatch,
      bgBlendSamplingBand: bgBlendSamplingBand,
      bgBlendLightColor: bgBlendLightColor,
      bgBlendAmbientColor: bgBlendAmbientColor,
      bgBlendShadowColor: bgBlendShadowColor,
      bgBlendReflectionColor: bgBlendReflectionColor,
      bgBlendShowAnalysis: bgBlendShowAnalysis,
      inkPoolColor: inkPoolColor,
      inkPoolRange: inkPoolRange,
      inkPoolCenterWidth: inkPoolCenterWidth,
      inkPoolMaxAngle: inkPoolMaxAngle,
      autoLineartRoughWidth: autoLineartRoughWidth,
      autoLineartOutputWidth: autoLineartOutputWidth,
      autoLineartTaperLength: autoLineartTaperLength,
      autoLineartTaper: autoLineartTaper,
      autoLineartSmoothing: autoLineartSmoothing,
      autoLineartColor: autoLineartColor,
      prismBlurPx: prismBlurPx,
      prismDirectionDegrees: prismDirectionDegrees,
      sphereShadowColor: sphereShadowColor,
      sphereLightColor: sphereLightColor,
      sphereShadowBlend: sphereShadowBlend,
      sphereLightBlend: sphereLightBlend,
      sphereCombined: sphereCombined,
      sphereCombinedBlend: sphereCombinedBlend,
      sphereLightX: sphereLightX,
      sphereLightY: sphereLightY,
      sphereLightWidth: sphereLightWidth,
      sphereLightHeight: sphereLightHeight,
      sphereLightBlur: sphereLightBlur,
      sphereShadowBlur: sphereShadowBlur,
      watercolorBorderRange: watercolorBorderRange,
      watercolorBorderBlur: watercolorBorderBlur,
      watercolorBorderOpacity: watercolorBorderOpacity,
      watercolorBorderDarken: watercolorBorderDarken,
      watercolorBorderColorEdges: watercolorBorderColorEdges,
      monitorSize: monitorSize,
      monitorDistance: monitorDistance,
      monitorGlow: monitorGlow,
      monitorVignette: monitorVignette,
    );
    if (jsonEncode(after.toJson()) == jsonEncode(before.toJson())) return;
    // Inside an edit group (one drag) only the first change is recorded, so
    // Undo takes the whole drag back in one step.
    if (_editGroupDepth == 0 || !_editGroupRecorded) {
      _pushUndo(_FilterEditStep.settings(before));
      _editGroupRecorded = _editGroupDepth > 0;
    }
    _storeEditedFilter(idx, after);
    notifyListeners();
  }

  /// Moves what [id]'s filter shows on the canvas (see [filterCanvasGizmoFor])
  /// to [gizmo], on a canvas of this size: sphere shading's light, the
  /// fisheye's centre. Kept within the ranges its sliders show.
  void moveCanvasGizmo(
    String id,
    FilterCanvasGizmo gizmo,
    int canvasWidth,
    int canvasHeight,
  ) {
    final filter = _filterForEdit(id);
    if (filter == null || canvasWidth <= 0 || canvasHeight <= 0) return;
    final x = gizmo.center.dx / canvasWidth * 100;
    final y = gizmo.center.dy / canvasHeight * 100;
    switch (filter.kind) {
      case FilterKind.sphereShading:
        final side = canvasWidth < canvasHeight ? canvasWidth : canvasHeight;
        updateFilterParams(
          id,
          sphereLightX: x.clamp(0, 100).toDouble(),
          sphereLightY: y.clamp(0, 100).toDouble(),
          sphereLightWidth: ((gizmo.radiusX ?? 0) * 200 / side)
              .clamp(1, 200)
              .toDouble(),
          sphereLightHeight: ((gizmo.radiusY ?? 0) * 200 / side)
              .clamp(1, 200)
              .toDouble(),
        );
      case FilterKind.fisheye:
        final halfDiagonal =
            math.sqrt(canvasWidth * canvasWidth + canvasHeight * canvasHeight) /
            2;
        updateFilterParams(
          id,
          fisheyeCenterX: (x - 50).clamp(-50, 50).toDouble(),
          fisheyeCenterY: (y - 50).clamp(-50, 50).toDouble(),
          fisheyeRadius: gizmo.reach == null
              ? null
              : (gizmo.reach! / halfDiagonal * 100).clamp(1, 100).toDouble(),
        );
      default:
        break;
    }
  }

  /// Starts a run of edits (a drag on a slider or a curve) that Undo takes
  /// back in one step. Calls nest; every call needs an [endFilterEditGroup].
  void beginFilterEditGroup() {
    if (_editGroupDepth++ == 0) _editGroupRecorded = false;
  }

  void endFilterEditGroup() {
    if (_editGroupDepth > 0) _editGroupDepth--;
  }

  void _pushUndo(_FilterEditStep step) {
    _filterEditUndo.add(step);
    if (_filterEditUndo.length > 100) _filterEditUndo.removeAt(0);
    _filterEditRedo.clear();
  }

  /// Adds an edit kept outside the filter's settings (auto line art's
  /// hand-moved control points) to the filter's Undo history, in order with
  /// the settings' own steps: Undo calls [undo], Redo calls [redo].
  void recordFilterEdit({
    required VoidCallback undo,
    required VoidCallback redo,
  }) {
    if (_currentFilterId == null) return;
    _pushUndo(_FilterEditStep.external(undo, redo));
    notifyListeners();
  }

  void undoFilterEdit() {
    final id = _currentFilterId;
    if (id == null || _filterEditUndo.isEmpty) return;
    final idx = _filters.indexWhere((f) => f.id == id);
    if (idx < 0) return;
    final step = _filterEditUndo.removeLast();
    final settings = step.settings;
    if (settings == null) {
      step.undo!();
      _filterEditRedo.add(step);
    } else {
      _filterEditRedo.add(_FilterEditStep.settings(_editableFilterAt(idx)));
      _storeEditedFilter(idx, settings);
    }
    notifyListeners();
  }

  void redoFilterEdit() {
    final id = _currentFilterId;
    if (id == null || _filterEditRedo.isEmpty) return;
    final idx = _filters.indexWhere((f) => f.id == id);
    if (idx < 0) return;
    final step = _filterEditRedo.removeLast();
    final settings = step.settings;
    if (settings == null) {
      step.redo!();
      _filterEditUndo.add(step);
    } else {
      _filterEditUndo.add(_FilterEditStep.settings(_editableFilterAt(idx)));
      _storeEditedFilter(idx, settings);
    }
    notifyListeners();
  }

  /// 引き継ぎ（.niatra）の端末保存データで受け取った描画フィルター（保存と
  /// 同じ1件ずつのJSON）を、この端末の一覧へ合わせる。この端末で変えた値は
  /// 黙って失わない（決まりは[mergeTransferredItems]）：
  /// - 組み込みのフィルターの値は、使うたびに変わる最後に使った値（ブラシの
  ///   太さと同じ）。この端末で出荷時のままならもう1台で変えた値にし、
  ///   この端末でも変えていればこの端末の値のまま（複製は足さない。両方で
  ///   使っていると、行き来するたびに同じ種類のフィルターが増えた）。
  /// - もう1台で複製したフィルターは足す。同じIDで値が違えば（後でどちらかで
  ///   変えた）、この端末の版を残し、もう1台の版を複製として足す。
  /// - お気に入りはどちらかで付けていれば付ける。
  /// - ノイズの種類ごとの設定（フィルムグレイン・VHSの隠れたフィルター）は
  ///   この端末のまま（お気に入りだけを合わせる）。
  /// 足した複製は、フィルターの一覧に出る名前（[filterDisplayName]：種類の
  /// 名前に「(コピー)」と番号）で[copyNames]の知らせへ書く。古い版の値は、
  /// この端末の保存と同じく今の版の値として読む。変えたときだけ保存する。
  Future<void> mergeTransferred(
    List<String> saved, {
    required TransferCopyNames copyNames,
    List<String> folders = const [],
  }) async {
    // The other device's folders this device does not have (by id) come
    // first, so its filters keep their folder; a filter in a folder that
    // did not come along is in none.
    var foldersChanged = false;
    for (final folder in readSavedJsonList(folders, FilterFolder.fromJson)) {
      if (_folders.any((f) => f.id == folder.id)) continue;
      _folders.add(folder);
      foldersChanged = true;
    }
    if (foldersChanged) {
      await _persistFolders();
      notifyListeners();
    }
    final folderIds = {for (final f in _folders) f.id};
    final incoming =
        readSavedJsonList<FilterDef?>(
          saved,
          (json) => FilterDef.hasKnownKind(json)
              ? _upToDate(FilterDef.fromJson(json))
              : null,
        ).whereType<FilterDef>().map((f) {
          return folderIds.contains(f.folderId) || f.folderId == null
              ? f
              : f.copyWith(clearFolder: true);
        }).toList();
    final added = <FilterDef>[];
    // 前の読み込みでもう1台の版を足した複製（名前を変えていても見つける）。
    final copies = await TransferCopyRecord.read(
      TransferCopyRecord.drawFilters,
    );
    final changed = mergeTransferredItems(
      _filters,
      incoming,
      TransferMergeRules<FilterDef>(
        idOf: (f) => f.id,
        nameOf: (f) => f.name,
        contentOf: (f) => f.toJson()
          ..remove('id')
          ..remove('name')
          ..remove('isFavorite')
          ..remove('tags')
          ..remove('folderId'),
        duplicateContentOf: (f) => f.toJson()
          ..remove('id')
          ..remove('name')
          ..remove('isFavorite')
          ..remove('tags')
          ..remove('folderId')
          ..['builtIn'] = isBuiltIn(f.id),
        organizationOf: (f) =>
            (favorite: f.isFavorite, tags: f.tags, folderId: f.folderId),
        withOrganization: (f, o) => f.copyWith(
          isFavorite: o.favorite,
          tags: o.tags,
          folderId: o.folderId,
          clearFolder: o.folderId == null,
        ),
        asCopy: (f, id, name) {
          final copy = f.copyWith(id: id, name: name);
          added.add(copy);
          return copy;
        },
        newId: (attempt) =>
            'custom_${DateTime.now().microsecondsSinceEpoch}_$attempt',
        copyNames: TransferCopyNames(copyNames.l10n),
        shippedOf: (id) => _shippedFilters[id],
        organizationOnly: (id) =>
            id == filmGrainFilterId || id == vhsNoiseFilterId,
        keepsLocalOnConflict: isBuiltIn,
      ),
      copies: copies,
    );
    await copies.save();
    final l10n = copyNames.l10n;
    for (final copy in added) {
      copyNames.report?.addedCopies.add(filterDisplayName(l10n, copy));
    }
    if (!changed) return;
    await _persist();
    notifyListeners();
  }

  static final Map<String, FilterDef> _shippedFilters = {
    for (final filter in _defaultFilters()) filter.id: filter,
  };

  void toggleFavorite(String id) {
    final idx = _filters.indexWhere((f) => f.id == id);
    if (idx >= 0) {
      _filters[idx] = _filters[idx].copyWith(
        isFavorite: !_filters[idx].isFavorite,
      );
      notifyListeners();
      _persist();
    }
  }

  /// The filters inside the official automations, by id, with their
  /// shipped names.
  static final Map<String, String> _automationShippedFilterNames = {
    for (final preset in CustomAutomationBuiltinPresets.all())
      for (final step in preset.steps)
        if (step.args['filter'] case final Map raw)
          if (raw['id'] case final String id) id: '${raw['name']}',
  };

  static final Set<String> _builtInIds = _defaultFilters()
      .map((f) => f.id)
      .toSet();
  bool isBuiltIn(String id) => _builtInIds.contains(id);

  static bool usesBuiltInName(FilterDef filter) {
    if (_builtInIds.contains(filter.id)) return true;
    // A filter inside an official automation ("Color Adjustment" of the
    // analog line-art extraction) is shipped too, though it is not in the list.
    if (_automationShippedFilterNames[filter.id] == filter.name) return true;
    final baseName = copySourceName(filter.name) ?? filter.name;
    // Copies saved while the value-alignment filter was called バリュー揃え
    // (or バリュー / バリューフィルター before that) keep the built-in name.
    if (filter.kind == FilterKind.value &&
        (baseName == 'バリュー揃え' ||
            baseName == 'バリュー' ||
            baseName == 'バリューフィルター')) {
      return true;
    }
    return _shippedFilters.values.any(
      (builtin) => builtin.kind == filter.kind && builtin.name == baseName,
    );
  }

  void addFilter(FilterDef filter, {bool select = true}) {
    _filters.add(filter);
    if (select) {
      _currentFilterId = filter.id;
      _presetDraft = null;
    }
    notifyListeners();
    _persist();
  }

  void duplicateFilter(String id) {
    final idx = _filters.indexWhere((f) => f.id == id);
    if (idx < 0) return;
    final source = _filters[idx];
    final copy = source.copyWith(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      name: fallbackCopyName(source.name, _filters.map((f) => f.name)),
      isFavorite: false,
    );
    _filters.insert(idx + 1, copy);
    notifyListeners();
    _persist();
  }

  void renameFilter(String id, String name) {
    final trimmed = name.trim();
    if (isBuiltIn(id) || trimmed.isEmpty) return;
    final idx = _filters.indexWhere((f) => f.id == id);
    if (idx < 0 || _filters[idx].name == trimmed) return;
    _filters[idx] = _filters[idx].copyWith(
      name: uniqueNumberedName(
        trimmed,
        _filters.where((f) => f.id != id).map((f) => f.name),
      ),
    );
    notifyListeners();
    _persist();
  }

  bool removeFilter(String id) {
    if (isBuiltIn(id)) return false;
    final idx = _filters.indexWhere((f) => f.id == id);
    if (idx < 0 || _filters[idx].isFavorite) return false;
    _filters.removeAt(idx);
    if (_currentFilterId == id) {
      _currentFilterId = _filters.firstOrNull?.id;
      _presetDraft = null;
    }
    notifyListeners();
    _persist();
    return true;
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setFavoritesOnly(bool value) {
    _favoritesOnly = value;
    notifyListeners();
  }

  /// Moves [id] to [index] in the list as it is shown ([galleryFilters];
  /// [index] is its place once it has been taken out). From then on the
  /// list is in the user's order ([inUserOrder]).
  void moveInGallery(String id, int index) {
    final order = galleryFilters.toList();
    final from = order.indexWhere((f) => f.id == id);
    if (from < 0) return;
    final to = index.clamp(0, order.length - 1);
    if (from == to) return;
    order.insert(to, order.removeAt(from));
    _putInOrder(order);
    _userOrder = true;
    notifyListeners();
    _persist();
    _persistUserOrder();
  }

  /// Puts the list back in the order the app comes with: the recommended
  /// built-ins first, then the other built-ins, then the user's own filters
  /// in the order they are in now.
  void resetGalleryOrder() {
    if (!_userOrder) return;
    final builtInOrder = {
      for (final (i, f) in _defaultFilters().indexed) f.id: i,
    };
    final shown = filters.toList();
    final builtIns = shown.where((f) => builtInOrder.containsKey(f.id)).toList()
      ..sort((a, b) => builtInOrder[a.id]!.compareTo(builtInOrder[b.id]!));
    _putInOrder([
      ...builtIns,
      for (final f in shown)
        if (!builtInOrder.containsKey(f.id)) f,
    ]);
    _userOrder = false;
    notifyListeners();
    _persist();
    _persistUserOrder();
  }

  /// [order] (every shown filter once) written over the shown filters'
  /// places in the saved list (the hidden noise presets keep theirs).
  void _putInOrder(List<FilterDef> order) {
    var next = 0;
    for (var i = 0; i < _filters.length; i++) {
      if (!_isMergedNoisePreset(_filters[i])) {
        _filters[i] = order[next++];
      }
    }
  }

  Future<void> _persistUserOrder() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_userOrderKey, _userOrder);
  }

  Future<void> _persistFolders() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(foldersKey, [
      for (final folder in _folders) jsonEncode(folder.toJson()),
      ..._unreadableFolderEntries,
    ]);
  }

  /// The tags of [id] (replacing the ones it has). Built-in filters can
  /// carry tags too: how the user sorts the list is their own.
  void setTags(String id, List<String> tags) {
    final idx = _filters.indexWhere((f) => f.id == id);
    if (idx < 0) return;
    _filters[idx] = _filters[idx].copyWith(tags: normalizeTags(tags));
    notifyListeners();
    _persist();
  }

  /// Every tag in use, the most used first (then by name), counted without
  /// telling capitals from small letters (the first spelling is shown).
  List<String> allTags() {
    final count = <String, int>{};
    final display = <String, String>{};
    for (final f in filters) {
      for (final tag in f.tags) {
        final key = tag.toLowerCase();
        count[key] = (count[key] ?? 0) + 1;
        display.putIfAbsent(key, () => tag);
      }
    }
    final keys = count.keys.toList()
      ..sort((a, b) {
        final c = count[b]!.compareTo(count[a]!);
        return c != 0 ? c : a.compareTo(b);
      });
    return [for (final key in keys) display[key]!];
  }

  Future<FilterFolder> createFolder(String name) async {
    final folder = FilterFolder(
      id: 'FilterFolder${DateTime.now().microsecondsSinceEpoch}',
      name: name,
    );
    _folders.add(folder);
    notifyListeners();
    await _persistFolders();
    return folder;
  }

  Future<void> renameFolder(String id, String name) async {
    final idx = _folders.indexWhere((f) => f.id == id);
    if (idx < 0) return;
    _folders[idx] = _folders[idx].copyWith(name: name);
    notifyListeners();
    await _persistFolders();
  }

  void toggleFolderFavorite(String id) {
    final idx = _folders.indexWhere((f) => f.id == id);
    if (idx < 0) return;
    _folders[idx] = _folders[idx].copyWith(
      isFavorite: !_folders[idx].isFavorite,
    );
    notifyListeners();
    _persistFolders();
  }

  /// [newIndex] is the place before taking the folder out (as the other
  /// lists' reorder methods).
  void reorderFolder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    final folder = _folders.removeAt(oldIndex);
    _folders.insert(newIndex, folder);
    notifyListeners();
    _persistFolders();
  }

  /// Removes the folder; its filters stay, in no folder.
  Future<void> deleteFolder(String id) async {
    _folders.removeWhere((f) => f.id == id);
    for (var i = 0; i < _filters.length; i++) {
      if (_filters[i].folderId == id) {
        _filters[i] = _filters[i].copyWith(clearFolder: true);
      }
    }
    notifyListeners();
    // The filters first: if this stops half-way, the folder is still there
    // to delete again.
    await _persist();
    await _persistFolders();
  }

  void moveToFolder(String filterId, String? folderId) {
    final idx = _filters.indexWhere((f) => f.id == filterId);
    if (idx < 0) return;
    _filters[idx] = _filters[idx].copyWith(
      folderId: folderId,
      clearFolder: folderId == null,
    );
    notifyListeners();
    _persist();
  }

  void reorderFilter(String id, int newIndex) {
    final displayed = filters.toList();
    final oldIndex = displayed.indexWhere((f) => f.id == id);
    if (oldIndex < 0) return;
    final target = newIndex.clamp(0, displayed.length - 1);
    if (oldIndex == target) return;
    final item = displayed.removeAt(oldIndex);
    displayed.insert(target, item);
    var next = 0;
    for (var i = 0; i < _filters.length; i++) {
      if (!_isMergedNoisePreset(_filters[i])) {
        _filters[i] = displayed[next++];
      }
    }
    notifyListeners();
    _persist();
  }
}

/// One step of the filter editor's Undo history: either the filter's
/// settings as they were, or an edit kept outside them with its own way
/// back and forth.
class _FilterEditStep {
  const _FilterEditStep.settings(FilterDef this.settings)
    : undo = null,
      redo = null;

  const _FilterEditStep.external(VoidCallback this.undo, VoidCallback this.redo)
    : settings = null;

  final FilterDef? settings;
  final VoidCallback? undo;
  final VoidCallback? redo;
}
