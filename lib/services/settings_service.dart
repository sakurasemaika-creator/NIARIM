import 'community_notice.dart';

import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/canvas_dock_panel.dart';
import '../models/canvas_size_preset.dart';
import '../models/home_list_filters.dart';
import '../models/toolbar_item.dart';
import '../utils/app_error_reporter.dart';
import '../utils/app_locale.dart';
import '../utils/saved_list_reader.dart';
import '../utils/tolerant_preferences.dart';
import '../utils/transfer_merge.dart';

class SettingsService extends ChangeNotifier {
  /// 端末の言語の並び。表示言語を一度も選んでいないときは、ここから決める
  /// （テストでは日本語の端末に差し替える。`test/flutter_test_config.dart`）。
  @visibleForTesting
  static List<Locale> Function() deviceLocales = () =>
      PlatformDispatcher.instance.locales;

  /// The choices the settings screens offer. A damaged saved or
  /// transferred value outside them is not a choice the user made: the
  /// default is used and the saved value is left alone (the undo limit
  /// already works this way).
  static const Set<int> defaultFpsChoices = {8, 12, 24};
  static const Set<int> trashAutoDeleteChoices = {0, 30, 60, 90};
  static const Set<String> languageChoices = {
    'ja',
    'en',
    'zh',
    'ko',
    'zh_Hant',
    'fr',
    'es',
  };

  /// [value] kept inside [min]..[max]; a non-finite value (NaN survives
  /// `clamp`) becomes [fallback].
  static double _finiteClamp(
    double? value,
    double fallback,
    double min,
    double max,
  ) => value == null || !value.isFinite ? fallback : value.clamp(min, max);

  int _defaultFps = 12;
  int _undoLimit = 50;
  int _trashAutoDeleteDays = 0;
  String _language = 'ja';
  bool _pushNotificationsEnabled = true;
  bool get pushNotificationsEnabled => _pushNotificationsEnabled;
  final _disabledPushCategories = <CommunityPushCategory>{};

  bool pushEnabledFor(CommunityPushCategory category) =>
      !_disabledPushCategories.contains(category);

  Future<void> setPushCategory(
    CommunityPushCategory category,
    bool value,
  ) async {
    if (value == pushEnabledFor(category)) return;
    if (value) {
      _disabledPushCategories.remove(category);
    } else {
      _disabledPushCategories.add(category);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(category.preferenceKey, value);
  }

  Future<void> setPushNotificationsEnabled(bool value) async {
    if (_pushNotificationsEnabled == value) return;
    _pushNotificationsEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('push_notifications_enabled', value);
  }

  // 描画領域初期値（ホーム画面設定）
  bool _defaultDrawingAreaEnabled = false;
  double _defaultDrawingAreaScale = 2.0;
  // PC/DeXモードの手動切替（ワークスペース設定）。
  // null=自動（画面幅で判定）、true/false=手動で強制ON/OFF。
  bool? _forcePcMode;
  // 左利きモード：ONの場合、キャンバスのドッキングパネルを
  // 左右反転して配置する。
  bool _isLeftHanded = false;
  bool _lassoSnapToLines = false;
  // Maximum consecutive line-art pixels that the lasso snap may cross as an
  // intentional small break in the contour. Stored globally with other app
  // settings so users can tune it to their line-art style.
  int _lassoGapTolerancePx = 6;
  bool _selectionReferenceAllVisible = false;
  // ツールバー編集（表示するツールをチェックボックスで選択・ドラッグで並び替え）
  List<ToolbarItemId> _toolbarOrder = List.of(kDefaultToolbarOrder);
  Set<ToolbarItemId> _hiddenToolbarItems = {};
  // Five persistent visual sizes; applies to the toolbar's real hit cells.
  int _toolbarSizeLevel = 3;
  final _toolThickness = <String, double>{};
  final _toolOpacities = <String, int>{};
  // How strongly the finger (warp), blur and mosaic tools work (1-100).
  final _toolStrengths = <String, int>{};

  // 指先・ぼかし・モザイクの太さ・度合いスライダーを、ツールごとに
  // 一度だけ自動で開いたかどうか。開いたら true を保存し、次からは
  // 折りたたみのまま（アプリを再起動しても残る）。
  final _strengthSliderSeen = <String, bool>{};

  /// [tool] の度合いスライダーを自動展開で一度でも開いたかどうか。
  bool strengthSliderSeen(String tool) => _strengthSliderSeen[tool] ?? false;

  /// [tool] の度合いスライダーを自動展開で開いたことを覚える。
  Future<void> rememberStrengthSliderSeen(String tool) async {
    if (_strengthSliderSeen[tool] == true) return;
    _strengthSliderSeen[tool] = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('strength_slider_seen_$tool', true);
  }

  int? toolStrength(String tool) => _toolStrengths[tool];

  Future<void> rememberToolStrength(String tool, int value) async {
    if (value < 1 || value > 100 || _toolStrengths[tool] == value) return;
    _toolStrengths[tool] = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('tool_strength_$tool', _toolStrengths[tool]!);
  }

  int? toolOpacity(String tool) => _toolOpacities[tool];

  Future<void> rememberToolOpacity(String tool, int value) async {
    if (value < 0 || value > 100 || _toolOpacities[tool] == value) return;
    _toolOpacities[tool] = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('tool_opacity_$tool', _toolOpacities[tool]!);
  }

  double? toolThickness(String tool) => _toolThickness[tool];

  Future<void> rememberToolThickness(String tool, double value) async {
    if (!value.isFinite || value <= 0) return;
    // The thickness slider runs to 500; a damaged saved value beyond it
    // would put the slider's value outside its range.
    final next = value.clamp(0.0, 500.0);
    if (_toolThickness[tool] == next) return;
    _toolThickness[tool] = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('tool_thickness_$tool', _toolThickness[tool]!);
  }

  // Last visible set of PC dock windows, shared across all projects and
  // restored on every canvas open. Mobile overlay state stays independent.
  Set<CanvasDockPanel> _defaultDockedPanels = {
    CanvasDockPanel.penSubTool,
    CanvasDockPanel.colorPicker,
    CanvasDockPanel.canvasPreview,
    CanvasDockPanel.layer,
  };

  int get defaultFps => _defaultFps;
  int get undoLimit => _undoLimit;
  int get trashAutoDeleteDays => _trashAutoDeleteDays;
  String get language => _language;
  bool get defaultDrawingAreaEnabled => _defaultDrawingAreaEnabled;
  double get defaultDrawingAreaScale => _defaultDrawingAreaScale;
  bool? get forcePcMode => _forcePcMode;
  bool get isLeftHanded => _isLeftHanded;

  /// The lasso selection follows the line art near the drawn path.
  bool get lassoSnapToLines => _lassoSnapToLines;

  /// Maximum gap, in canvas pixels, that line-art snapping may bridge.
  int get lassoGapTolerancePx => _lassoGapTolerancePx;

  /// The selection tools look at every visible layer rather than only the
  /// working one.
  bool get selectionReferenceAllVisible => _selectionReferenceAllVisible;
  List<ToolbarItemId> get toolbarOrder => List.unmodifiable(_toolbarOrder);
  int get toolbarSizeLevel => _toolbarSizeLevel;

  static double toolbarIconScaleForLevel(int level) =>
      switch (level.clamp(1, 5)) {
        1 => 0.75,
        2 => 0.88,
        3 => 1.0,
        4 => 1.15,
        _ => 1.3,
      };

  Future<void> setToolbarSizeLevel(int level) async {
    final next = level.clamp(1, 5);
    if (_toolbarSizeLevel == next) return;
    _toolbarSizeLevel = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('toolbar_size_level', next);
    notifyListeners();
  }

  Set<ToolbarItemId> get hiddenToolbarItems =>
      Set.unmodifiable(_hiddenToolbarItems);
  Set<CanvasDockPanel> get defaultDockedPanels =>
      Set.unmodifiable(_defaultDockedPanels);

  // ─── バケツ塗り詳細設定（設定画面「バケツ塗り」） ───────────────────────
  // 許容誤差：クリックした位置の色からどこまで色差を許容して同一領域とみなすか
  double _bucketTolerance = 30.0;
  // 拡張px：フラッドフィルで検出した領域を境界の外側へ何px広げるか
  // （線画とのわずかな隙間・塗り残しをカバーする）
  int _bucketExpandPx = 0;
  // 線の下まで潜る：拡張分を線画の上から上書きせず、既存ピクセルの背後へ
  // 塗り色を合成する（線の見た目を保ったまま隙間だけを塗り色で埋める）
  bool _bucketFillUnderLine = false;

  double get bucketTolerance => _bucketTolerance;
  int get bucketExpandPx => _bucketExpandPx;
  bool get bucketFillUnderLine => _bucketFillUnderLine;

  Future<void> setBucketTolerance(double value) async {
    _bucketTolerance = _finiteClamp(value, 30.0, 0.0, 100.0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('bucket_tolerance', _bucketTolerance);
    notifyListeners();
  }

  Future<void> setBucketExpandPx(int value) async {
    _bucketExpandPx = value.clamp(0, 10);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('bucket_expand_px', _bucketExpandPx);
    notifyListeners();
  }

  Future<void> setBucketFillUnderLine(bool value) async {
    _bucketFillUnderLine = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('bucket_fill_under_line', value);
    notifyListeners();
  }

  // 途切れた線をつないで塗る：始点と終点が離れた線や、ほかの線の手前で
  // 止まった線を、塗る範囲を決めるときだけつなぐ（絵は変えない）。既定は
  // オフ（今までどおりの塗り）。
  bool _bucketJoinOpenStrokes = false;
  bool get bucketJoinOpenStrokes => _bucketJoinOpenStrokes;

  Future<void> setBucketJoinOpenStrokes(bool value) async {
    if (_bucketJoinOpenStrokes == value) return;
    _bucketJoinOpenStrokes = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('bucket_join_open_strokes', value);
    notifyListeners();
  }

  // ─── 投げ縄塗りの「囲って塗る」 ─────────────────────────────────────
  // 線画と塗りの隙間を埋める（0〜100）：レイヤーの画素の不透明度が
  // [lassoFillLineAlphaLimit]より大きいと線。既定の0は、少しでも色のある
  // 画素が線（以前からの塗り方）。
  double _lassoFillLineGap = 0;
  bool _lassoFillJoinOpenStrokes = false;

  double get lassoFillLineGap => _lassoFillLineGap;
  bool get lassoFillJoinOpenStrokes => _lassoFillJoinOpenStrokes;

  /// 線とみなす不透明度の下限（これより大きいと線）：0で少しでも色の
  /// ある画素、100で254（完全に不透明な画素だけ）。
  int get lassoFillLineAlphaLimit => (_lassoFillLineGap / 100 * 254).round();

  Future<void> setLassoFillLineGap(double value) async {
    final next = value.isFinite ? value.clamp(0.0, 100.0) : 0.0;
    if (_lassoFillLineGap == next) return;
    _lassoFillLineGap = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('lasso_fill_line_gap', next);
    notifyListeners();
  }

  Future<void> setLassoFillJoinOpenStrokes(bool value) async {
    if (_lassoFillJoinOpenStrokes == value) return;
    _lassoFillJoinOpenStrokes = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('lasso_fill_join_open_strokes', value);
    notifyListeners();
  }

  // ─── 自動塗りの一括実行のフレーム範囲 ─────────────────────────────────
  // 作品ごとに、最後に選んだ開始・終了のフレームの番号（タイムラインの
  // フレーム一覧と同じ1から）。
  final Map<String, (int, int)> _autofillFrameRanges = {};

  /// [projectId]で最後に選んだ自動塗りのフレーム範囲（1からの番号）。
  /// 選んだことが無ければnull。
  (int, int)? autofillFrameRangeOf(String projectId) =>
      _autofillFrameRanges[projectId];

  Future<void> setAutofillFrameRange(
    String projectId,
    int start,
    int end,
  ) async {
    final first = math.max(1, math.min(start, end));
    final last = math.max(first, math.max(start, end));
    if (_autofillFrameRanges[projectId] == (first, last)) return;
    _autofillFrameRanges[projectId] = (first, last);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'autofill_frame_ranges_v1',
      jsonEncode({
        for (final entry in _autofillFrameRanges.entries)
          entry.key: [entry.value.$1, entry.value.$2],
      }),
    );
    notifyListeners();
  }

  // ─── 長押しスポイト（設定画面「ジェスチャー」） ─────────────────────────
  // ペン・消しゴムでの描画中、指を動かさず一定時間押し続けるとその場の色を
  // スポイトのように拾う機能のON/OFFと保持秒数。既定はON。
  bool _holdEyedropperEnabled = true;
  double _holdEyedropperSeconds = 0.5;

  bool get holdEyedropperEnabled => _holdEyedropperEnabled;
  double get holdEyedropperSeconds => _holdEyedropperSeconds;

  Future<void> setHoldEyedropperEnabled(bool value) async {
    _holdEyedropperEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hold_eyedropper_enabled', value);
    notifyListeners();
  }

  Future<void> setHoldEyedropperSeconds(double value) async {
    _holdEyedropperSeconds = _finiteClamp(value, 0.5, 0.2, 3.0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('hold_eyedropper_seconds', _holdEyedropperSeconds);
    notifyListeners();
  }

  // ─── 書き出しの形式（最後に選んだもの） ───────────────────────────────
  // 作品の書き出しとメイキング動画の書き出しは、それぞれ最後に選んだ形式で
  // 始まる（以前は開くたびにMP4へ戻った）。形式の名前（ExportFormat・
  // MakingExportFormatのname）で持ち、読めない値は無いものとして画面の既定
  // （MP4）にする。画面が開いたときに読むだけなので、変えても知らせない。
  String? _exportFormat;
  String? _makingExportFormat;

  // 書き出しの設定（プリセット・カスタムFPS・大きさ・画質）も最後に選んだ
  // ものを覚える（以前は開くたびに標準・等倍へ戻った）。名前・数で持ち、
  // 読めない値は画面の既定にする。大きさは等倍に対する割合（1・2/3・1/2）を
  // 千分率の整数で持つ。
  String? _exportPreset;
  int? _exportCustomFps;
  int? _exportSizeSharePermille;
  String? _exportQuality;

  /// 最後に選んだ書き出しプリセットの名前（ExportPresetのname）。
  String? get exportPreset => _exportPreset;

  /// 「カスタム」で最後に選んだFPS。
  int? get exportCustomFps => _exportCustomFps;

  /// 最後に選んだ書き出しの大きさ（等倍に対する割合）。
  double? get exportSizeShare => _exportSizeSharePermille == null
      ? null
      : _exportSizeSharePermille! / 1000;

  /// 最後に選んだ画質の名前（ExportQualityのname）。
  String? get exportQuality => _exportQuality;

  Future<void> setExportPreset(String name) async {
    if (_exportPreset == name) return;
    _exportPreset = name;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('export_preset', name);
  }

  Future<void> setExportCustomFps(int fps) async {
    // The export screen's custom range; keep the saved value inside it.
    final next = fps.clamp(12, 60);
    if (_exportCustomFps == next) return;
    _exportCustomFps = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('export_custom_fps', next);
  }

  Future<void> setExportSizeShare(double share) async {
    // NaN/infinity would throw in round(); a share is a fraction of 1.
    if (!share.isFinite || share <= 0 || share > 1) return;
    final permille = (share * 1000).round();
    if (_exportSizeSharePermille == permille) return;
    _exportSizeSharePermille = permille;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('export_size_share_permille', permille);
  }

  Future<void> setExportQuality(String name) async {
    if (_exportQuality == name) return;
    _exportQuality = name;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('export_quality', name);
  }

  /// 作品の書き出しで最後に選んだ形式の名前（選んだことが無ければnull）。
  String? get exportFormat => _exportFormat;

  /// メイキング動画の書き出しで最後に選んだ形式の名前。
  String? get makingExportFormat => _makingExportFormat;

  Future<void> setExportFormat(String name) async {
    if (_exportFormat == name) return;
    _exportFormat = name;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('export_format', name);
  }

  Future<void> setMakingExportFormat(String name) async {
    if (_makingExportFormat == name) return;
    _makingExportFormat = name;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('making_export_format', name);
  }

  // ─── タイムラインモードのプレビュー欄の高さ ───────────────────────────
  // プレビュー下端のドラッグハンドルで変更できる、プレビュー欄が占める
  // 縦方向の割合（0.0〜1.0）。プロジェクトごとではなくアプリ全体で共通の
  // 設定として保存するため、作業を中断したり別のプロジェクトへ移動しても
  // 最後に設定した位置が引き継がれる。
  double _timelinePreviewHeightFraction = 0.42;
  bool _timelinePreviewHeightChosen = false;

  /// The range the saved fraction is kept in.
  static const double minTimelinePreviewFraction = 0.18;
  static const double maxTimelinePreviewFraction = 0.7;

  double get timelinePreviewHeightFraction => _timelinePreviewHeightFraction;

  /// Whether the preview height was set with the grip (saved). Until then the
  /// preview keeps the default layout, which leaves the tracks a quarter of
  /// the room; a chosen height may take more of it.
  bool get timelinePreviewHeightChosen => _timelinePreviewHeightChosen;

  Future<void> setTimelinePreviewHeightFraction(double value) async {
    _timelinePreviewHeightFraction = _finiteClamp(
      value,
      0.42,
      minTimelinePreviewFraction,
      maxTimelinePreviewFraction,
    );
    _timelinePreviewHeightChosen = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(
      'timeline_preview_height_fraction',
      _timelinePreviewHeightFraction,
    );
    notifyListeners();
  }

  // ─── タイムラインモードの各素材トラックの高さ ─────────────────────────
  // 動画・音源などのタイムライントラック1行の高さを1〜5の5段階で
  // 調整する（ワークスペース設定「タイムライン表示」）。既定は見やすさを
  // 優先して大きめの4段階目にしている。
  int _timelineTrackHeightLevel = 4;

  int get timelineTrackHeightLevel => _timelineTrackHeightLevel;

  /// レベル（1〜5）を実際のトラック高さ（px）へ変換する。
  static double trackHeightForLevel(int level) {
    const heights = {1: 28.0, 2: 36.0, 3: 44.0, 4: 52.0, 5: 60.0};
    return heights[level.clamp(1, 5)]!;
  }

  Future<void> setTimelineTrackHeightLevel(int value) async {
    _timelineTrackHeightLevel = value.clamp(1, 5);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      'timeline_track_height_level',
      _timelineTrackHeightLevel,
    );
    notifyListeners();
  }

  // Widths and window heights are shared physical workspace dimensions,
  // not project state. Before any customization only, handedness can mirror
  // which initial panel group occupies either side.
  // Per-window heights are global workspace settings, not project state.
  final Map<CanvasDockPanel, double> _desktopPanelHeights = {};

  // Collapsing a dock keeps it open and preserves its width, height and order.
  // The collapsed side tab is restored on the next launch.
  final Set<CanvasDockPanel> _collapsedDesktopDocks = {};
  // This preference is independent from the user-controlled/persisted folds.
  // Automatic folds are transient and calculated from the available height.
  bool _desktopDockAutoCollapseEnabled = true;
  // Before the user edits the workspace, handedness selects the initial side.
  // Once edited, the physical left/right positions are saved and no longer
  // follow handedness changes. This state is global, never project-specific.
  bool _desktopDockLayoutCustomized = false;
  bool get desktopDockLayoutCustomized => _desktopDockLayoutCustomized;

  /// ドックは物理左右ではなく役割で持つ（所有者の依頼、2026-12-18）：
  /// [_toolOptionDockOrder]はツール連動ドック、[_rightDockOrder]は
  /// ユーザー共通ドック。物理配置は利き手で決まり、左利きでは
  /// ツール連動が右・共通が左に来る。カスタマイズ後も同じで、
  /// 利き手を切り替えればドック自体が左右入れ替わる。
  bool get toolDockOnRight => _isLeftHanded;

  // The role-migration record held a value of another type at startup.
  // Startup leaves it as it was (and re-derives the role layout in memory
  // from the saved physical lists each time); the first dock edit the user
  // makes writes the record in its proper type, because that edit saves
  // the role lists themselves.
  bool _desktopDockRoleRecordUnreadable = false;

  /// Mark the workspace as customized before the first user edit.
  Future<void> _pinDesktopDockLayout() async {
    if (_desktopDockRoleRecordUnreadable) {
      _desktopDockRoleRecordUnreadable = false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('desktop_dock_role_based', true);
    }
    if (_desktopDockLayoutCustomized) return;
    _desktopDockLayoutCustomized = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('desktop_dock_layout_customized', true);
    await prefs.setStringList(
      'tool_option_dock_order',
      _toolOptionDockOrder.map((p) => p.name).toList(),
    );
    await prefs.setStringList(
      'right_dock_order',
      _rightDockOrder.map((p) => p.name).toList(),
    );
    await prefs.setDouble('desktop_tool_panel_width', _desktopToolPanelWidth);
    await prefs.setDouble('desktop_panel_width', _desktopPanelWidth);
  }

  bool get desktopDockAutoCollapseEnabled => _desktopDockAutoCollapseEnabled;

  Future<void> setDesktopDockAutoCollapseEnabled(bool enabled) async {
    if (_desktopDockAutoCollapseEnabled == enabled) return;
    _desktopDockAutoCollapseEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('desktop_dock_auto_collapse_enabled', enabled);
  }

  bool isDesktopDockCollapsed(CanvasDockPanel panel) =>
      _collapsedDesktopDocks.contains(panel);

  Future<void> setDesktopDockCollapsed(
    CanvasDockPanel panel,
    bool collapsed,
  ) async {
    final changed = collapsed
        ? _collapsedDesktopDocks.add(panel)
        : _collapsedDesktopDocks.remove(panel);
    if (!changed) return;
    await _pinDesktopDockLayout();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'desktop_collapsed_docks',
      _collapsedDesktopDocks.map((p) => p.name).toList(),
    );
  }

  /// All expanded windows in a dock column share the same horizontal size.
  /// Legacy per-window width calls use the panel's CURRENT column so old
  /// workspace settings cannot re-introduce mismatched widths.
  double desktopDockWidth(CanvasDockPanel panel, {required bool right}) =>
      right ? desktopPanelWidth : desktopToolPanelWidth;

  Future<void> setDesktopDockWidth(CanvasDockPanel panel, double width) =>
      rightDockOrder.contains(panel)
      ? setDesktopPanelWidth(width)
      : setDesktopToolPanelWidth(width);

  /// 窓ごとの既定の高さ（本文）。カラーピッカーはカラーサークル
  /// （PC密度で176→144→120px）と色履歴の先頭が見える分で足りるので、
  /// ほかの窓より低く始める（216→184→156px。所有者の依頼、2026-12-11・
  /// 2026-12-17）。つまみで変えた高さは保存され、そちらが優先される
  /// （保存済みレイアウトは変えない。既定値だけを変える）。
  static double defaultDesktopDockHeight(CanvasDockPanel panel) =>
      switch (panel) {
        // 色の窓は環120pxの下に履歴とパレット1行まで見える高さで始める
        // （156pxでは「最近使った色」が半分に切れ、履歴・パレットが
        // 見えなかった。2026-12-21監査）。
        CanvasDockPanel.colorPicker => 244.0,
        CanvasDockPanel.brushParams => 64.0,
        // 設定系の窓は内容の高さぴったりで始める（余白で埋めない）。
        CanvasDockPanel.eraser => 64.0,
        CanvasDockPanel.blur || CanvasDockPanel.shape => 104.0,
        // 選択の窓は「変形適用」までスクロールなしで見える高さで始める
        // （300pxではドック幅240pxで適用ボタンが折り返しの下に隠れた。
        // 340pxでも手法のチップが折り返すと適用ボタンが下端の外に出た
        // ので、折り返し1段分を足した高さにする）。
        CanvasDockPanel.selection => 440.0,
        CanvasDockPanel.transform => 200.0,
        CanvasDockPanel.fill => 360.0,
        CanvasDockPanel.text => 400.0,
        CanvasDockPanel.ruler => 176.0,
        _ => 260.0,
      };

  double desktopDockHeight(CanvasDockPanel panel) =>
      _desktopPanelHeights[panel] ?? defaultDesktopDockHeight(panel);

  /// 利用者がつまみで決めた高さがあるか。無い窓は既定の高さで開く
  /// （ナビゲーターはドック幅と絵の縦横比から既定の高さを決める）。
  bool hasDesktopDockHeight(CanvasDockPanel panel) =>
      _desktopPanelHeights.containsKey(panel);

  Future<void> setDesktopDockHeight(CanvasDockPanel panel, double value) async {
    await _pinDesktopDockLayout();
    final height = _finiteClamp(
      value,
      defaultDesktopDockHeight(panel),
      140.0,
      700.0,
    );
    _desktopPanelHeights[panel] = height;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'desktop_dock_heights',
      jsonEncode({
        for (final entry in _desktopPanelHeights.entries)
          entry.key.name: entry.value,
      }),
    );
  }

  double _desktopPanelWidth = 280.0;

  /// 共通ドックの列幅（物理左右によらない）。
  double get desktopPanelWidth => _desktopPanelWidth;

  Future<void> setDesktopPanelWidth(double value) async {
    await _pinDesktopDockLayout();
    _desktopPanelWidth = _finiteClamp(value, 280.0, 200.0, 480.0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('desktop_panel_width', _desktopPanelWidth);
    notifyListeners();
  }

  // ツール連動ドックの列幅（物理左右によらない）。
  double _desktopToolPanelWidth = 240.0;

  double get desktopToolPanelWidth => _desktopToolPanelWidth;

  Future<void> setDesktopToolPanelWidth(double value) async {
    await _pinDesktopDockLayout();
    _desktopToolPanelWidth = _finiteClamp(value, 240.0, 200.0, 480.0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('desktop_tool_panel_width', _desktopToolPanelWidth);
    notifyListeners();
  }

  // Initial LEFT column order (brush etc.). Once edited it is the user's
  // saved physical left-side order, regardless of panel type or handedness.
  // デフォルトはカラーピッカー窓が上、ペン窓が下（所有者の依頼、
  // 2026-12-18。以前はペン窓が上だった）。
  static const List<CanvasDockPanel> _defaultToolOptionDockOrder = [
    CanvasDockPanel.colorPicker,
    CanvasDockPanel.penSubTool,
    CanvasDockPanel.brushParams,
    CanvasDockPanel.eraser,
    CanvasDockPanel.fill,
    CanvasDockPanel.selection,
    CanvasDockPanel.transform,
    CanvasDockPanel.blur,
    CanvasDockPanel.shape,
    CanvasDockPanel.text,
    CanvasDockPanel.onionSkin,
    CanvasDockPanel.ruler,
    CanvasDockPanel.filter,
    CanvasDockPanel.quickTool,
    CanvasDockPanel.colorAdjust,
  ];
  List<CanvasDockPanel> _toolOptionDockOrder = List.of(
    _defaultToolOptionDockOrder,
  );

  /// ツール連動ドックの基準の並び（役割の並び。物理左右は利き手で決まる）。
  List<CanvasDockPanel> get toolOptionDockOrder =>
      List.unmodifiable(_toolOptionDockOrder);

  Future<void> setToolOptionDockOrder(List<CanvasDockPanel> order) async {
    await _pinDesktopDockLayout();
    _toolOptionDockOrder = uniqueCanonicalCanvasDocks(order);
    // 窓は左右どちらか一方にだけ置く。反対側に残すと、読み直したときに
    // 先に読んだ側が取り、こちらの並びから消えてしまう。
    _rightDockOrder.removeWhere(_toolOptionDockOrder.contains);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'tool_option_dock_order',
      _toolOptionDockOrder.map((e) => e.name).toList(),
    );
    await prefs.setStringList(
      'right_dock_order',
      _rightDockOrder.map((e) => e.name).toList(),
    );
    notifyListeners();
  }

  Future<void> resetToolOptionDockOrder() =>
      setToolOptionDockOrder(_defaultToolOptionDockOrder);

  // Initial right column order. Once edited it is the user's saved physical
  // right-side order.
  static const List<CanvasDockPanel> _defaultRightDockOrder = [
    CanvasDockPanel.canvasPreview,
    CanvasDockPanel.layer,
    CanvasDockPanel.reference,
  ];
  List<CanvasDockPanel> _rightDockOrder = List.of(_defaultRightDockOrder);

  // A workspace preset saved before the reference dock had no placement for it.
  // Keep it available even before those restored preferences have been reloaded.
  List<CanvasDockPanel> get _rightDockOrderWithReference {
    if (_toolOptionDockOrder.contains(CanvasDockPanel.reference) ||
        _rightDockOrder.contains(CanvasDockPanel.reference)) {
      return _rightDockOrder;
    }
    return [..._rightDockOrder, CanvasDockPanel.reference];
  }

  /// 共通ドックの並び（役割の並び。物理左右は利き手で決まる）。
  List<CanvasDockPanel> get rightDockOrder =>
      List.unmodifiable(_rightDockOrderWithReference);

  Future<void> setRightDockOrder(List<CanvasDockPanel> order) async {
    await _pinDesktopDockLayout();
    _rightDockOrder = uniqueCanonicalCanvasDocks(order);
    _toolOptionDockOrder.removeWhere(_rightDockOrder.contains);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'right_dock_order',
      _rightDockOrder.map((e) => e.name).toList(),
    );
    await prefs.setStringList(
      'tool_option_dock_order',
      _toolOptionDockOrder.map((e) => e.name).toList(),
    );
    notifyListeners();
  }

  Future<void> resetRightDockOrder() =>
      setRightDockOrder(_defaultRightDockOrder);

  /// Reset the entire shared PC workspace. The chosen handedness then decides
  /// the initial placement again, until the user customizes it.
  Future<void> resetDesktopWorkspaceLayout() async {
    _desktopDockLayoutCustomized = false;
    _toolOptionDockOrder = List.of(_defaultToolOptionDockOrder);
    _rightDockOrder = List.of(_defaultRightDockOrder);
    _desktopToolPanelWidth = 240.0;
    _desktopPanelWidth = 280.0;
    _desktopPanelHeights.clear();
    _collapsedDesktopDocks.clear();
    _toolDockLayouts.clear();
    _defaultDockedPanels = {
      CanvasDockPanel.penSubTool,
      CanvasDockPanel.colorPicker,
      CanvasDockPanel.canvasPreview,
      CanvasDockPanel.layer,
    };
    _desktopDockAutoCollapseEnabled = true;
    final prefs = await SharedPreferences.getInstance();
    if (_desktopDockRoleRecordUnreadable) {
      _desktopDockRoleRecordUnreadable = false;
      await prefs.setBool('desktop_dock_role_based', true);
    }
    await prefs.setBool('desktop_dock_layout_customized', false);
    await prefs.setStringList(
      'tool_option_dock_order',
      _toolOptionDockOrder.map((p) => p.name).toList(),
    );
    await prefs.setStringList(
      'right_dock_order',
      _rightDockOrder.map((p) => p.name).toList(),
    );
    await prefs.setDouble('desktop_tool_panel_width', 240.0);
    await prefs.setDouble('desktop_panel_width', 280.0);
    await prefs.setString('desktop_dock_heights', '{}');
    await prefs.setString('tool_dock_layouts', '{}');
    await prefs.setStringList('desktop_collapsed_docks', []);
    await prefs.setStringList(
      'default_docked_panels',
      _defaultDockedPanels.map((p) => p.name).toList(),
    );
    await prefs.setBool('desktop_dock_auto_collapse_enabled', true);
    notifyListeners();
  }

  /// Reset order alone to the CURRENT handedness' default physical sides.
  /// Preserve sizes/visibility and keep the result pinned as a custom layout.
  Future<void> resetDesktopDockOrderToHandedDefaults() async {
    await _pinDesktopDockLayout();
    _toolOptionDockOrder = List.of(_defaultToolOptionDockOrder);
    _rightDockOrder = List.of(_defaultRightDockOrder);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'tool_option_dock_order',
      _toolOptionDockOrder.map((p) => p.name).toList(),
    );
    await prefs.setStringList(
      'right_dock_order',
      _rightDockOrder.map((p) => p.name).toList(),
    );
    notifyListeners();
  }

  /// Move a dock window within or between columns, persist its position.
  /// Settings screen and canvas use these same global order lists.
  Future<void> moveDesktopDockPanel(
    CanvasDockPanel panel, {
    required bool toRight,
    CanvasDockPanel? before,
  }) async {
    // [toRight] means the common dock (role), not a physical side.
    // Callers convert the physical drop side through handedness.
    await _pinDesktopDockLayout();
    panel = canonicalCanvasDock(panel);
    before = before == null ? null : canonicalCanvasDock(before);
    final left = List<CanvasDockPanel>.of(_toolOptionDockOrder)..remove(panel);
    final right = List<CanvasDockPanel>.of(_rightDockOrder)..remove(panel);
    final target = toRight ? right : left;
    final insertIndex = before == null ? -1 : target.indexOf(before);
    target.insert(insertIndex < 0 ? target.length : insertIndex, panel);
    // Notify once so an empty column is removed immediately without
    // exposing an intermediate, half-moved layout to either UI.
    _toolOptionDockOrder = left;
    _rightDockOrder = right;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'tool_option_dock_order',
      left.map((p) => p.name).toList(),
    );
    await prefs.setStringList(
      'right_dock_order',
      right.map((p) => p.name).toList(),
    );
  }

  // 左ドック（ツールオプションドック）全体はツールに連動し、並び・
  // 表示/非表示・列幅をツールごとに保存する（所有者の依頼、2026-12-18）。
  // 右ドックはツールやプロジェクトで変えない共通の1設定
  // （rightDockOrderとdefaultDockedPanelsの右側分）のまま。
  // 全体の左右割り当て（toolOptionDockOrder/rightDockOrder）は従来どおり
  // 基準として残し、ツール別配置はその左側分の並び替え・開閉・幅を持つ。
  final Map<String, ToolDockLayout> _toolDockLayouts = {};

  /// 保存済みのツール別配置（未保存のツールは含まない）。
  Map<String, ToolDockLayout> get toolDockLayouts =>
      Map.unmodifiable(_toolDockLayouts);

  /// ワークスペースプリセットへ保存するためのJSON形式。
  Map<String, Map<String, dynamic>> get toolDockLayoutsJson => {
    for (final entry in _toolDockLayouts.entries)
      entry.key: entry.value.toJson(),
  };

  static double? _toolDockWidth(double? width) =>
      width == null || !width.isFinite ? null : width.clamp(200.0, 480.0);

  /// [tool]のツール連動ドック配置。保存があればそれを尊重し、無ければ
  /// 「やること」単位の既定構成（所有者の依頼、2026-12-18）を生成する。
  /// 共通ドックにあるパネルは、保存配置に残っていてもこちらには出さない。
  /// カラーピッカーは色を使うツールだけに出す（消しゴム・選択・変形・
  /// ぼかし・テキスト・フィルター・色調には出さない）。
  ToolDockLayout leftDockLayoutForTool(String tool) {
    final common = rightDockOrder.toSet();
    final basis = uniqueCanonicalCanvasDocks(
      toolOptionDockOrder,
    ).where((panel) => !common.contains(panel)).toList();
    final saved = _toolDockLayouts[tool];
    if (saved != null) {
      final order = uniqueCanonicalCanvasDocks(
        saved.order,
      ).where((panel) => !common.contains(panel)).toList();
      final visible = saved.visible
          .map(canonicalCanvasDock)
          .where(order.contains)
          .toSet();
      // 現在ツール連動側に割り当てられているのに保存配置に無いパネル
      // （共通から移した・新しく増えた等）は末尾へ非表示で補う。
      // 保存済みの表示集合を勝手に広げない。ただし太さ・不透明度の窓は
      // 以前ドック列下部に固定表示されていたものなので、保存配置に
      // まだ無い（＝窓化より前の保存）ペン・定規では、ペン窓の下に
      // 表示して補う。窓化後に利用者が隠した保存では並びに残るので、
      // ここでは表示に戻さない。
      final brushParamsIsNew =
          (tool == 'pen' || tool == 'ruler') &&
          !saved.order.contains(CanvasDockPanel.brushParams) &&
          !common.contains(CanvasDockPanel.brushParams);
      for (final panel in basis) {
        if (!order.contains(panel)) order.add(panel);
      }
      if (brushParamsIsNew) {
        order.remove(CanvasDockPanel.brushParams);
        final penIndex = order.indexOf(CanvasDockPanel.penSubTool);
        order.insert(
          penIndex >= 0 ? penIndex + 1 : order.length,
          CanvasDockPanel.brushParams,
        );
        visible.add(CanvasDockPanel.brushParams);
      }
      return ToolDockLayout(
        order: order,
        visible: visible,
        width: _toolDockWidth(saved.width),
      );
    }
    // 既定構成：そのツールの専用窓（複数可）だけを表示する。並びは
    // 基準の並びを尊重する（カラーピッカーがペン窓の上、という既定の
    // 上下を保つ）。基準に無い窓は先頭側へ補う。
    final panels = switch (tool) {
      'pen' => [
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.penSubTool,
        CanvasDockPanel.brushParams,
      ],
      'eraser' => [CanvasDockPanel.eraser],
      'bucket' ||
      'lasso' => [CanvasDockPanel.fill, CanvasDockPanel.colorPicker],
      'eyedropper' => [CanvasDockPanel.colorPicker],
      'selectRect' ||
      'selectLasso' ||
      'selectMagicWand' => [CanvasDockPanel.selection],
      'move' || 'meshTransform' => [CanvasDockPanel.transform],
      'finger' || 'blur' || 'mosaic' => [CanvasDockPanel.blur],
      'shape' => [CanvasDockPanel.shape, CanvasDockPanel.colorPicker],
      'text' => [CanvasDockPanel.text],
      'ruler' => [
        CanvasDockPanel.ruler,
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.penSubTool,
        CanvasDockPanel.brushParams,
      ],
      'filter' => [CanvasDockPanel.filter],
      'colorAdjust' => [CanvasDockPanel.colorAdjust],
      // pan（手のひら）は一時ツールで直前を維持する側が処理する。
      // ここに来たら描く構成を既定にする。
      _ => [
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.penSubTool,
        CanvasDockPanel.brushParams,
      ],
    };
    final wanted = panels.where((panel) => !common.contains(panel)).toList();
    // 表示窓は構成の順（専用窓が先、カラーは後。ペンだけカラーが上）。
    final order = <CanvasDockPanel>[
      ...wanted,
      for (final panel in basis)
        if (!wanted.contains(panel)) panel,
    ];
    return ToolDockLayout(order: order, visible: wanted.toSet());
  }

  /// 保存する形へ整える：正規化・重複除去し、右ドックのパネルは
  /// 左配置から外す。表示指定だけあって並びに無いパネルは末尾へ補う。
  ToolDockLayout _normalizeToolDockLayout(ToolDockLayout layout) {
    final right = rightDockOrder.toSet();
    final order = uniqueCanonicalCanvasDocks(
      layout.order,
    ).where((panel) => !right.contains(panel)).toList();
    final visible = <CanvasDockPanel>{};
    for (final panel in uniqueCanonicalCanvasDocks(layout.visible)) {
      if (right.contains(panel)) continue;
      if (!order.contains(panel)) order.add(panel);
      visible.add(panel);
    }
    return ToolDockLayout(
      order: order,
      visible: visible,
      width: _toolDockWidth(layout.width),
    );
  }

  Future<void> _persistToolDockLayouts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tool_dock_layouts', jsonEncode(toolDockLayoutsJson));
  }

  /// [tool]の左ドック配置を保存する。
  Future<void> saveToolDockLayout(String tool, ToolDockLayout layout) async {
    await _pinDesktopDockLayout();
    _toolDockLayouts[tool] = _normalizeToolDockLayout(layout);
    notifyListeners();
    await _persistToolDockLayouts();
  }

  /// ワークスペースプリセット適用用：ツール別配置を丸ごと入れ替える。
  Future<void> replaceToolDockLayouts(
    Map<String, Map<String, dynamic>> layouts,
  ) async {
    await _pinDesktopDockLayout();
    _toolDockLayouts
      ..clear()
      ..addEntries(
        layouts.entries.map(
          (entry) => MapEntry(
            entry.key,
            _normalizeToolDockLayout(ToolDockLayout.fromJson(entry.value)),
          ),
        ),
      );
    notifyListeners();
    await _persistToolDockLayouts();
  }

  /// キャンバス上での窓の移動。左側の並び・開閉は[tool]の配置として
  /// 保存し、右側は共通の1設定として保存する。移動した窓は移動先で
  /// 表示する（ドラッグや窓メニューで動かせるのは表示中の窓だけ）。
  /// 既存の[moveDesktopDockPanel]は設定プレビュー用に残す。
  Future<void> moveDesktopDockPanelForTool(
    String tool,
    CanvasDockPanel panel, {
    required bool toRight,
    CanvasDockPanel? before,
  }) async {
    await _pinDesktopDockLayout();
    panel = canonicalCanvasDock(panel);
    before = before == null ? null : canonicalCanvasDock(before);
    if (before == panel) before = null;
    final layout = leftDockLayoutForTool(tool);
    final leftOrder = List<CanvasDockPanel>.of(layout.order)..remove(panel);
    final leftVisible = Set<CanvasDockPanel>.of(layout.visible)..remove(panel);
    if (toRight) {
      // 全体の左右割り当てからも外す（残すと再起動時の読み込みで
      // 左が先に取り、右へ移した窓が左へ戻ってしまう）。
      _toolOptionDockOrder.remove(panel);
      final right = List<CanvasDockPanel>.of(_rightDockOrder)..remove(panel);
      final insertIndex = before == null ? -1 : right.indexOf(before);
      right.insert(insertIndex < 0 ? right.length : insertIndex, panel);
      _rightDockOrder = right;
      _defaultDockedPanels = {..._defaultDockedPanels, panel};
      // すでに右にある窓の右内での並び替えでは、左配置を新規に
      // 固定しない（そのツールの既定生成を生かしたままにする）。
      if (_toolDockLayouts.containsKey(tool) || layout.order.contains(panel)) {
        _toolDockLayouts[tool] = ToolDockLayout(
          order: leftOrder,
          visible: leftVisible,
          width: layout.width,
        );
      }
    } else {
      _rightDockOrder.remove(panel);
      // 全体の左割り当てにも入れる（入れないと再起動時の読み込みで
      // 既定の側へ戻ってしまう）。他ツールの配置には補完で現れる。
      if (!_toolOptionDockOrder.contains(panel)) {
        final insertIndex = before == null
            ? -1
            : _toolOptionDockOrder.indexOf(before);
        _toolOptionDockOrder.insert(
          insertIndex < 0 ? _toolOptionDockOrder.length : insertIndex,
          panel,
        );
      }
      final insertIndex = before == null ? -1 : leftOrder.indexOf(before);
      leftOrder.insert(insertIndex < 0 ? leftOrder.length : insertIndex, panel);
      leftVisible.add(panel);
      _toolDockLayouts[tool] = ToolDockLayout(
        order: leftOrder,
        visible: leftVisible,
        width: layout.width,
      );
      // defaultDockedPanelsは触らない。右で表示していた窓は基準の
      // 表示集合に残り、他ツールの既定生成・補完でも表示される。
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'tool_option_dock_order',
      _toolOptionDockOrder.map((p) => p.name).toList(),
    );
    await prefs.setStringList(
      'right_dock_order',
      _rightDockOrder.map((p) => p.name).toList(),
    );
    await prefs.setStringList(
      'default_docked_panels',
      _defaultDockedPanels.map((p) => p.name).toList(),
    );
    await _persistToolDockLayouts();
  }

  // マウス・スタイラス（ペンタブ等）の接続検出フラグ。ポインティング
  // デバイスの接続を一度でも検知したら、以後アプリ終了までtrueを保持する
  // （永続化はしない）。app.dartのListenerがポインターイベントのkindを
  // 渡して更新する。
  bool _hasNonTouchPointer = false;

  bool get hasNonTouchPointer => _hasNonTouchPointer;

  void notifyPointerDeviceSeen(PointerDeviceKind kind) {
    final isNonTouch =
        kind == PointerDeviceKind.mouse ||
        kind == PointerDeviceKind.trackpad ||
        kind == PointerDeviceKind.stylus ||
        kind == PointerDeviceKind.invertedStylus;
    if (isNonTouch && !_hasNonTouchPointer) {
      _hasNonTouchPointer = true;
      notifyListeners();
    }
  }

  // ─── キャンバスのフレーム一覧・ツールバーの開閉（向き別） ─────────────
  // スマホ表示の段の畳み状態を縦向き・横向きで別々に覚える。nullは未設定
  // （初回は開いた状態。ただし高さ500px未満の横向きスマホでは、入場時に
  // フレーム一覧を自動で畳む。ユーザーが開閉したらその向きの値として
  // 保存され、次回からそちらが優先される）。
  bool? _canvasFrameStripOpenPortrait;
  bool? _canvasFrameStripOpenLandscape;
  bool? _canvasToolbarOpenPortrait;
  bool? _canvasToolbarOpenLandscape;

  bool? canvasFrameStripOpen({required bool landscape}) => landscape
      ? _canvasFrameStripOpenLandscape
      : _canvasFrameStripOpenPortrait;

  bool? canvasToolbarOpen({required bool landscape}) =>
      landscape ? _canvasToolbarOpenLandscape : _canvasToolbarOpenPortrait;

  Future<void> setCanvasFrameStripOpen({
    required bool landscape,
    required bool open,
  }) async {
    if (landscape) {
      _canvasFrameStripOpenLandscape = open;
    } else {
      _canvasFrameStripOpenPortrait = open;
    }
    final prefs = await SharedPreferences.getInstance();
    if (landscape) {
      await prefs.setBool('canvas_frame_strip_open_landscape', open);
    } else {
      await prefs.setBool('canvas_frame_strip_open_portrait', open);
    }
  }

  Future<void> setCanvasToolbarOpen({
    required bool landscape,
    required bool open,
  }) async {
    if (landscape) {
      _canvasToolbarOpenLandscape = open;
    } else {
      _canvasToolbarOpenPortrait = open;
    }
    final prefs = await SharedPreferences.getInstance();
    if (landscape) {
      await prefs.setBool('canvas_toolbar_open_landscape', open);
    } else {
      await prefs.setBool('canvas_toolbar_open_portrait', open);
    }
  }

  // ─── 新規プロジェクト画面のカスタムキャンバスサイズプリセット ─────────
  List<CanvasSizePreset> _customSizePresets = [];

  List<CanvasSizePreset> get customSizePresets =>
      List.unmodifiable(_customSizePresets);

  Future<void> _persistCustomSizePresets() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setSavedJsonList(
      'custom_size_presets',
      _customSizePresets.map((p) => jsonEncode(p.toJson())).toList(),
    );
  }

  /// 引き継ぎ（.niatra）の端末保存データで受け取ったキャンバスの大きさ
  /// （保存と同じ1件ずつのJSON）を、この端末の一覧へ足す。この端末の大きさは
  /// 書き換えない（同じIDで大きさか名前が違えば、受け取った方を「名前
  /// (コピー)」として足す。決まりは[mergeTransferredItems]）。受け取った
  /// 大きさは、起動時の読み込みと同じく範囲に収めてから比べる（以前の版が
  /// 保存した範囲外の大きさは保存に残り、ファイルにもそのまま入る。収めずに
  /// 足すと上限を超えた作品を作れ、起動し直すと収まるので、同じファイルの
  /// 読み直しで複製が増える）。
  Future<void> mergeTransferredCanvasSizes(
    List<String> saved, {
    required TransferCopyNames copyNames,
  }) async {
    final presets = List<CanvasSizePreset>.of(_customSizePresets);
    // 前の読み込みでもう1台の版を足した複製（名前を変えていても見つける）。
    final copies = await TransferCopyRecord.read(
      TransferCopyRecord.canvasSizes,
    );
    final changed = mergeTransferredItems(
      presets,
      [
        for (final p in readSavedJsonList(saved, CanvasSizePreset.fromJson))
          p.copyWith(
            width: clampCanvasEdge(p.width),
            height: clampCanvasEdge(p.height),
          ),
      ],
      TransferMergeRules<CanvasSizePreset>(
        idOf: (p) => p.id,
        nameOf: (p) => p.name,
        contentOf: (p) => p.toJson()
          ..remove('id')
          ..remove('name'),
        organizationOf: (_) =>
            (favorite: false, tags: const [], folderId: null),
        withOrganization: (p, _) => p,
        asCopy: (p, id, name) =>
            CanvasSizePreset.fromJson({...p.toJson(), 'id': id, 'name': name}),
        newId: (attempt) =>
            'size_${DateTime.now().microsecondsSinceEpoch}_$attempt',
        copyNames: copyNames,
      ),
      copies: copies,
    );
    await copies.save();
    if (!changed) return;
    _customSizePresets = presets;
    await _persistCustomSizePresets();
    notifyListeners();
  }

  /// 幅・高さはキャンバスの範囲（[kMinCanvasEdge]〜[kMaxCanvasEdge]）に
  /// 収めて保存する（範囲外のサイズを保存すると、そのサイズで上限を超えた
  /// 作品を作れた）。
  String _freshSizePresetId() {
    final base = 'size_${DateTime.now().microsecondsSinceEpoch}';
    var id = base;
    for (var n = 2; _customSizePresets.any((p) => p.id == id); n++) {
      id = '${base}_$n';
    }
    return id;
  }

  Future<void> addCustomSizePreset(String name, int width, int height) async {
    _customSizePresets = [
      ..._customSizePresets,
      CanvasSizePreset(
        id: _freshSizePresetId(),
        name: name,
        width: clampCanvasEdge(width),
        height: clampCanvasEdge(height),
      ),
    ];
    await _persistCustomSizePresets();
    notifyListeners();
  }

  Future<void> updateCustomSizePreset(
    String id, {
    String? name,
    int? width,
    int? height,
  }) async {
    _customSizePresets = _customSizePresets
        .map(
          (p) => p.id == id
              ? p.copyWith(
                  name: name,
                  width: width == null ? null : clampCanvasEdge(width),
                  height: height == null ? null : clampCanvasEdge(height),
                )
              : p,
        )
        .toList();
    await _persistCustomSizePresets();
    notifyListeners();
  }

  Future<void> duplicateCustomSizePreset(String id, String newName) async {
    final source = _customSizePresets.where((p) => p.id == id).firstOrNull;
    if (source == null) return;
    _customSizePresets = [
      ..._customSizePresets,
      CanvasSizePreset(
        id: _freshSizePresetId(),
        name: newName,
        width: source.width,
        height: source.height,
      ),
    ];
    await _persistCustomSizePresets();
    notifyListeners();
  }

  Future<void> removeCustomSizePreset(String id) async {
    _customSizePresets = _customSizePresets.where((p) => p.id != id).toList();
    await _persistCustomSizePresets();
    notifyListeners();
  }

  Future<void> reorderCustomSizePresets(int oldIndex, int newIndex) async {
    // The list may have shrunk while a drag was in flight.
    if (oldIndex < 0 ||
        oldIndex >= _customSizePresets.length ||
        newIndex < 0 ||
        newIndex > _customSizePresets.length) {
      return;
    }
    final list = List<CanvasSizePreset>.from(_customSizePresets);
    final item = list.removeAt(oldIndex);
    list.insert(newIndex > oldIndex ? newIndex - 1 : newIndex, item);
    _customSizePresets = list;
    await _persistCustomSizePresets();
    notifyListeners();
  }

  // ─── エンドカードのプレミアム既定設定 ─────────────────────────────────
  // 作品に個別設定がない場合の既定値。有効な特典がある間に適用する。
  bool _endCardDefaultHiddenForPremium = true;

  bool get endCardDefaultHiddenForPremium => _endCardDefaultHiddenForPremium;

  Future<void> setEndCardDefaultHiddenForPremium(bool value) async {
    _endCardDefaultHiddenForPremium = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('endcard_default_hidden_for_premium', value);
    notifyListeners();
  }

  GestureAction _twoFingerTap = GestureAction.undo;
  GestureAction _threeFingerTap = GestureAction.redo;
  GestureAction _fourOrMoreFingerTap = GestureAction.none;
  GestureAction _twoFingerSwipe = GestureAction.frameMove;
  GestureAction _longPress = GestureAction.eyedropper;

  GestureAction get twoFingerTap => _twoFingerTap;
  GestureAction get threeFingerTap => _threeFingerTap;
  GestureAction get fourOrMoreFingerTap => _fourOrMoreFingerTap;
  GestureAction get twoFingerSwipe => _twoFingerSwipe;
  GestureAction get longPress => _longPress;

  // ─── ペン入力設定（筆圧ON/OFF・筆圧カーブ・ペンボタン） ─────────────
  // 筆圧ON/OFFはアプリ全体の入力状態。各ブラシはON/OFF両プロファイルを
  // 常に保持し、この設定によって描画時に使用する側だけを切り替える。
  // 筆圧カーブもアプリ全体に適用される。
  bool _palmRejectionEnabled = true;
  // App-wide pressure activation. Brushes always store both ON/OFF profiles;
  // this flag selects which profile is active while drawing.
  bool _penPressureEnabled = true;
  PenPressureCurve _penPressureCurve = PenPressureCurve.normal;
  // 手ぶれ補正の強さ（0〜100、0で補正しない）。ブラシごとではなくアプリの
  // すべてのブラシに同じ強さで効く（所有者の指定、2026-11-27）。
  int _strokeStabilization = 0;
  GestureAction _penButton1 = GestureAction.eraserToggle;
  GestureAction _penButton2 = GestureAction.eyedropper;

  bool get palmRejectionEnabled => _palmRejectionEnabled;
  bool get penPressureEnabled => _penPressureEnabled;
  int get strokeStabilization => _strokeStabilization;
  PenPressureCurve get penPressureCurve => _penPressureCurve;
  GestureAction get penButton1 => _penButton1;
  GestureAction get penButton2 => _penButton2;

  /// 筆圧カーブに応じて生の筆圧値（0.0〜1.0）を補正する（
  /// 筆圧カーブはアプリ全体に適用）。弱＝立ち上がりを緩やかに、
  /// 強＝立ち上がりを鋭くする指数カーブ。カスタムのみ、_customPressurePoints
  /// を結ぶ折れ線で補間する。
  double applyPressureCurve(double rawPressure) {
    // A non-finite reading is no pressure, not a NaN brush size.
    final p = rawPressure.isFinite ? rawPressure.clamp(0.0, 1.0) : 0.0;
    if (_penPressureCurve == PenPressureCurve.custom) {
      return _evalCustomCurve(p);
    }
    final exponent = switch (_penPressureCurve) {
      PenPressureCurve.weak => 1.6,
      PenPressureCurve.normal => 1.0,
      PenPressureCurve.strong => 0.6,
      PenPressureCurve.custom => 1.0, // 到達しない（上でハンドリング済み）
    };
    if (exponent == 1.0) return p;
    return math.pow(p, exponent).toDouble();
  }

  double _evalCustomCurve(double x) {
    final points = _customPressurePoints;
    if (x <= points.first.$1) return points.first.$2;
    if (x >= points.last.$1) return points.last.$2;
    var left = 0;
    var right = points.length - 1;
    while (right - left > 1) {
      final middle = (left + right) ~/ 2;
      if (x <= points[middle].$1) {
        right = middle;
      } else {
        left = middle;
      }
    }
    final (x0, y0) = points[left];
    final (x1, y1) = points[right];
    final t = (x - x0) / (x1 - x0);
    return y0 + (y1 - y0) * t;
  }

  /// カスタム筆圧カーブの制御点（x=筆圧、y=反映される太さ・不透明度の
  /// 倍率、いずれも0.0〜1.0）。x昇順に並べる。yは自由に上げ下げできる。
  /// 先頭（x=0）・末尾（x=1）は常に存在し、xは動かせない
  /// （0〜1全域をカバーするため）。デフォルトは対角線（傾き1）の2点のみ。
  List<(double, double)> _customPressurePoints = const [(0.0, 0.0), (1.0, 1.0)];
  List<(double, double)> get customPressurePoints =>
      List.unmodifiable(_customPressurePoints);

  Future<void> setPalmRejectionEnabled(bool value) async {
    _palmRejectionEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('palm_rejection_enabled', value);
    notifyListeners();
  }

  /// スライダーを動かしている間は[save]をfalseにして画面だけ合わせ、離した
  /// ときに保存する（動かしている間に何十回も書かない）。
  Future<void> setStrokeStabilization(int value, {bool save = true}) async {
    final next = value.clamp(0, 100);
    if (next != _strokeStabilization) {
      _strokeStabilization = next;
      notifyListeners();
    }
    if (!save) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('stroke_stabilization', next);
  }

  Future<void> setPenPressureEnabled(bool value) async {
    _penPressureEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pen_pressure_enabled', value);
    notifyListeners();
  }

  Future<void> setPenPressureCurve(PenPressureCurve curve) async {
    _penPressureCurve = curve;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pen_pressure_curve', curve.name);
    notifyListeners();
  }

  Future<void> _persistCustomPressurePoints() async {
    final prefs = await SharedPreferences.getInstance();
    final flat = _customPressurePoints.expand((p) => [p.$1, p.$2]).toList();
    await prefs.setStringList(
      'pen_pressure_custom_points',
      flat.map((v) => v.toString()).toList(),
    );
  }

  // Only reserve a numerical margin while dragging beside another point.
  static const double _pressureDragMargin = 0.000001;

  /// Adds an interior point when there is room between its neighbors.
  Future<void> addCustomPressurePoint(double x, double y) async {
    if (!x.isFinite || !y.isFinite) return;
    final points = List<(double, double)>.from(_customPressurePoints);
    final next = points.indexWhere((point) => point.$1 > x);
    if (next <= 0 || x <= points[next - 1].$1) return;
    points.insert(next, (x, y.clamp(0.0, 1.0)));
    _customPressurePoints = points;
    await _persistCustomPressurePoints();
    notifyListeners();
  }

  /// 制御点を移動する。先頭・末尾（index 0・最後）はxを固定しyのみ動かす。
  /// 中間点は前後の制御点の間からxが出ないようクランプする。
  Future<void> moveCustomPressurePoint(int index, double x, double y) async {
    final points = List<(double, double)>.from(_customPressurePoints);
    if (index < 0 || index >= points.length || !x.isFinite || !y.isFinite) {
      return;
    }
    final isEndpoint = index == 0 || index == points.length - 1;
    final clampedY = y.clamp(0.0, 1.0);
    if (isEndpoint) {
      points[index] = (points[index].$1, clampedY);
    } else {
      final left = points[index - 1].$1;
      final right = points[index + 1].$1;
      final currentX = points[index].$1;
      final minX = math.min(currentX, left + _pressureDragMargin);
      final maxX = math.max(currentX, right - _pressureDragMargin);
      points[index] = (x.clamp(minX, maxX), clampedY);
    }
    _customPressurePoints = points;
    await _persistCustomPressurePoints();
    notifyListeners();
  }

  /// 中間の制御点を削除する（先頭・末尾は削除不可）。
  Future<void> removeCustomPressurePoint(int index) async {
    if (index <= 0 || index >= _customPressurePoints.length - 1) return;
    final points = List<(double, double)>.from(_customPressurePoints)
      ..removeAt(index);
    _customPressurePoints = points;
    await _persistCustomPressurePoints();
    notifyListeners();
  }

  /// 筆圧カーブをデフォルト（対角線の2点のみ）へリセットする（ユーザー
  /// 指示：誤って点を増やしすぎた時に簡単に戻せるようにするため）。
  Future<void> resetCustomPressureCurve() async {
    _customPressurePoints = const [(0.0, 0.0), (1.0, 1.0)];
    await _persistCustomPressurePoints();
    notifyListeners();
  }

  Future<void> setPenButton(int buttonNumber, GestureAction action) async {
    final prefs = await SharedPreferences.getInstance();
    if (buttonNumber == 1) {
      _penButton1 = action;
      await prefs.setString('pen_button_1', action.name);
    } else {
      _penButton2 = action;
      await prefs.setString('pen_button_2', action.name);
    }
    notifyListeners();
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    const prefix = 'tool_thickness_';
    for (final key in prefs.getKeys().where((key) => key.startsWith(prefix))) {
      final value = prefs.readDouble(key);
      if (value != null && value.isFinite && value > 0) {
        _toolThickness[key.substring(prefix.length)] = value.clamp(0.0, 500.0);
      }
    }
    const opacityPrefix = 'tool_opacity_';
    _toolOpacities.clear();
    for (final key in prefs.getKeys().where(
      (key) => key.startsWith(opacityPrefix),
    )) {
      final value = prefs.readInt(key);
      if (value != null && value >= 0 && value <= 100) {
        _toolOpacities[key.substring(opacityPrefix.length)] = value;
      }
    }
    const strengthPrefix = 'tool_strength_';
    _toolStrengths.clear();
    for (final key in prefs.getKeys().where(
      (key) => key.startsWith(strengthPrefix),
    )) {
      final value = prefs.readInt(key);
      if (value != null && value >= 1 && value <= 100) {
        _toolStrengths[key.substring(strengthPrefix.length)] = value;
      }
    }
    const strengthSliderSeenPrefix = 'strength_slider_seen_';
    _strengthSliderSeen.clear();
    for (final key in prefs.getKeys().where(
      (key) => key.startsWith(strengthSliderSeenPrefix),
    )) {
      if (prefs.readBool(key) == true) {
        _strengthSliderSeen[key.substring(strengthSliderSeenPrefix.length)] =
            true;
      }
    }
    final savedFps = prefs.readInt('default_fps');
    _defaultFps = savedFps != null && defaultFpsChoices.contains(savedFps)
        ? savedFps
        : 12;
    _exportFormat = prefs.readString('export_format');
    _makingExportFormat = prefs.readString('making_export_format');
    _exportPreset = prefs.readString('export_preset');
    _exportCustomFps = prefs.readInt('export_custom_fps')?.clamp(12, 60);
    final savedShare = prefs.readInt('export_size_share_permille');
    _exportSizeSharePermille =
        savedShare != null && savedShare > 0 && savedShare <= 1000
        ? savedShare
        : null;
    _exportQuality = prefs.readString('export_quality');
    _pushNotificationsEnabled =
        prefs.readBool('push_notifications_enabled') ?? true;
    _disabledPushCategories
      ..clear()
      ..addAll(
        CommunityPushCategory.values.where(
          (category) => prefs.readBool(category.preferenceKey) == false,
        ),
      );
    // 0以下は取り消しの上限として使えない（負の数は起動を止めていた）。
    // 未設定と同じに扱い、保存は書き換えない。
    final savedUndoLimit = prefs.readInt('undo_limit');
    // A damaged huge limit is effectively unlimited history (memory);
    // the offered choices top out at 200, allow generous headroom only.
    _undoLimit = savedUndoLimit != null && savedUndoLimit > 0
        ? savedUndoLimit.clamp(1, 1000)
        : 50;
    // An unlisted retention (say 1 day from a damaged transfer) would
    // permanently delete trashed works at the next sweep; only the
    // offered choices run, anything else is off.
    final savedTrashDays = prefs.readInt('trash_auto_delete');
    _trashAutoDeleteDays =
        savedTrashDays != null &&
            trashAutoDeleteChoices.contains(savedTrashDays)
        ? savedTrashDays
        : 0;
    // 選んだことが無ければ端末の言語に合わせる（保存はしない。選ぶまでは
    // 起動のたびに端末の言語から決め直すので、端末の言語を変えると次の
    // 起動からそれに従う。アプリを開いている間は変わらない）。以前は端末の
    // 言語に関係なく日本語で始まっていた。
    final savedLanguage = prefs.readString('language');
    _language = savedLanguage != null && languageChoices.contains(savedLanguage)
        ? savedLanguage
        : appLanguageCodeFor(deviceLocales());
    _defaultDrawingAreaEnabled =
        prefs.readBool('default_drawing_area_enabled') ?? false;
    _defaultDrawingAreaScale = _finiteClamp(
      prefs.readDouble('default_drawing_area_scale'),
      2.0,
      1.0,
      10.0,
    );
    _isFirstLaunch = prefs.readBool('first_launch') ?? true;
    // -1=自動（未設定）、0=OFF、1=ON
    final pcModeValue = prefs.readInt('force_pc_mode') ?? -1;
    _forcePcMode = pcModeValue == -1 ? null : pcModeValue == 1;
    _isLeftHanded = prefs.readBool('is_left_handed') ?? false;
    _lassoSnapToLines = prefs.readBool('lasso_snap_to_lines') ?? false;
    _lassoGapTolerancePx = (prefs.readInt('lasso_gap_tolerance_px') ?? 6).clamp(
      0,
      12,
    );
    _selectionReferenceAllVisible =
        prefs.readBool('selection_reference_all_visible') ?? false;
    _bucketTolerance = _finiteClamp(
      prefs.readDouble('bucket_tolerance'),
      30.0,
      0.0,
      100.0,
    );
    _bucketExpandPx = (prefs.readInt('bucket_expand_px') ?? 0).clamp(0, 10);
    _bucketFillUnderLine = prefs.readBool('bucket_fill_under_line') ?? false;
    _bucketJoinOpenStrokes =
        prefs.readBool('bucket_join_open_strokes') ?? false;
    final lassoLineGap = prefs.readDouble('lasso_fill_line_gap') ?? 0;
    _lassoFillLineGap = lassoLineGap.isFinite
        ? lassoLineGap.clamp(0.0, 100.0)
        : 0;
    _lassoFillJoinOpenStrokes =
        prefs.readBool('lasso_fill_join_open_strokes') ?? false;
    _autofillFrameRanges.clear();
    final rawFrameRanges = prefs.readString('autofill_frame_ranges_v1');
    if (rawFrameRanges != null) {
      try {
        final decoded = jsonDecode(rawFrameRanges);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final range = entry.value;
            if (entry.key is! String || range is! List || range.length != 2) {
              continue;
            }
            final [start, end] = range;
            if (start is! num || end is! num) continue;
            if (!start.isFinite || !end.isFinite) continue;
            // Frame numbers are 1 or more; a project has far fewer frames
            // than this, and the dialog fits the range to the scene anyway.
            const most = 1000000;
            final first = start.clamp(1, most).round();
            final last = end.clamp(first, most).round();
            _autofillFrameRanges[entry.key as String] = (first, last);
          }
        }
      } on FormatException {
        // Ignore a malformed saved range: the dialog starts from the scene.
      }
    }
    _holdEyedropperEnabled = prefs.readBool('hold_eyedropper_enabled') ?? true;
    _holdEyedropperSeconds = _finiteClamp(
      prefs.readDouble('hold_eyedropper_seconds'),
      0.5,
      0.2,
      3.0,
    );
    final savedPreviewFraction = prefs.readDouble(
      'timeline_preview_height_fraction',
    );
    _timelinePreviewHeightFraction = _finiteClamp(
      savedPreviewFraction,
      0.42,
      minTimelinePreviewFraction,
      maxTimelinePreviewFraction,
    );
    _timelinePreviewHeightChosen =
        savedPreviewFraction != null && savedPreviewFraction.isFinite;
    _timelineTrackHeightLevel =
        (prefs.readInt('timeline_track_height_level') ?? 4).clamp(1, 5);
    _canvasFrameStripOpenPortrait = prefs.readBool(
      'canvas_frame_strip_open_portrait',
    );
    _canvasFrameStripOpenLandscape = prefs.readBool(
      'canvas_frame_strip_open_landscape',
    );
    _canvasToolbarOpenPortrait = prefs.readBool('canvas_toolbar_open_portrait');
    _canvasToolbarOpenLandscape = prefs.readBool(
      'canvas_toolbar_open_landscape',
    );
    _desktopPanelWidth = _finiteClamp(
      prefs.readDouble('desktop_panel_width'),
      280.0,
      200.0,
      480.0,
    );
    // A pre-release saved order without the new flag is a user customization.
    // A newly installed app follows handedness only until its first edit.
    _desktopDockLayoutCustomized =
        prefs.readBool('desktop_dock_layout_customized') ??
        (prefs.readStringList('tool_option_dock_order') != null ||
            prefs.readStringList('right_dock_order') != null);
    _desktopDockAutoCollapseEnabled =
        prefs.readBool('desktop_dock_auto_collapse_enabled') ?? true;
    _collapsedDesktopDocks.clear();
    final savedCollapsed = prefs.readStringList('desktop_collapsed_docks');
    if (savedCollapsed != null) {
      final byName = CanvasDockPanel.values.asNameMap();
      _collapsedDesktopDocks.addAll(
        savedCollapsed.map((name) => byName[name]).whereType<CanvasDockPanel>(),
      );
    }
    // Legacy per-window widths are intentionally ignored. The persisted
    // left/right column widths below are now the only source of truth.
    _desktopPanelHeights.clear();
    final rawDockHeights = prefs.readString('desktop_dock_heights');
    if (rawDockHeights != null) {
      try {
        final decoded = jsonDecode(rawDockHeights);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final panel = CanvasDockPanel.values.asNameMap()[entry.key];
            final value = entry.value;
            if (panel != null && value is num) {
              if (value.isFinite) {
                _desktopPanelHeights[panel] = value.toDouble().clamp(140, 700);
              }
            }
          }
        }
      } on FormatException {
        // Ignore malformed saved workspace dimensions.
      }
    }
    _desktopToolPanelWidth = _finiteClamp(
      prefs.readDouble('desktop_tool_panel_width'),
      240.0,
      200.0,
      480.0,
    );
    final toolOptionDockOrderNames = prefs.readStringList(
      'tool_option_dock_order',
    );
    final rightDockOrderNames = prefs.readStringList('right_dock_order');
    if (toolOptionDockOrderNames != null || rightDockOrderNames != null) {
      // An empty list means all windows were moved out, not "use defaults".
      // Resolve saved positions across both sides before appending any newly
      // introduced dock types, so moved windows never reappear twice.
      final byName = CanvasDockPanel.values.asNameMap();
      final seen = <CanvasDockPanel>{};
      final left = <CanvasDockPanel>[];
      final right = <CanvasDockPanel>[];

      void appendUnique(List<CanvasDockPanel> target, Iterable<String> values) {
        for (final value in values) {
          final panel = byName[value];
          if (panel != null) {
            final canonical = canonicalCanvasDock(panel);
            if (seen.add(canonical)) target.add(canonical);
          }
        }
      }

      // 保存された側を先に読む。片側だけ保存されているときに、もう片側の
      // 既定の並びが先に窓を取ると、保存された側へ移した窓（右へ移した
      // カラーピッカー等）が消えた。
      if (toolOptionDockOrderNames != null) {
        appendUnique(left, toolOptionDockOrderNames);
      }
      if (rightDockOrderNames != null) {
        appendUnique(right, rightDockOrderNames);
      }
      if (toolOptionDockOrderNames == null) {
        appendUnique(left, _defaultToolOptionDockOrder.map((p) => p.name));
      }
      if (rightDockOrderNames == null) {
        appendUnique(right, _defaultRightDockOrder.map((p) => p.name));
      }
      // 役割移行前で左利きカスタマイズ済みのとき、保存リストは物理
      // 左右なので、新しく増えた窓は役割の側（ツール系＝物理右、
      // 共通＝物理左）へ補う。移行の入れ替えで役割側に残る。
      final migratingRoles =
          prefs.readBool('desktop_dock_role_based') != true &&
          _desktopDockLayoutCustomized &&
          _isLeftHanded;
      for (final panel in _defaultToolOptionDockOrder) {
        if (seen.add(panel)) (migratingRoles ? right : left).add(panel);
      }
      for (final panel in _defaultRightDockOrder) {
        if (seen.add(panel)) (migratingRoles ? left : right).add(panel);
      }
      _toolOptionDockOrder = left;
      _rightDockOrder = right;
    }
    // 役割ベースへの移行（2026-12-18）：以前は保存リストが物理左右で、
    // 左利きのカスタマイズ済み配置は物理左が共通・物理右がツール系
    // だった。現在の見た目を変えずに役割へ移すため、その場合だけ
    // 並びと列幅を入れ替えて保存し直す。未カスタマイズは既定が
    // そのまま役割の並びなので何もしない。
    // 移行の記録に型の違う値が入っているときは、起動ではその値を
    // 書き換えない（読めない保存は読めないまま残す決まり）。入れ替えは
    // メモリの中だけで行い、保存リストは物理左右のまま残るので、次回
    // 起動でも同じ役割配置を導ける。記録は利用者がドックを変えたときに
    // 正しい型で書く（_pinDesktopDockLayout）。
    final roleRecord = prefs.get('desktop_dock_role_based');
    _desktopDockRoleRecordUnreadable =
        roleRecord != null && roleRecord is! bool;
    if (prefs.readBool('desktop_dock_role_based') != true) {
      if (_desktopDockLayoutCustomized && _isLeftHanded) {
        final previousTool = _toolOptionDockOrder;
        _toolOptionDockOrder = _rightDockOrder;
        _rightDockOrder = previousTool;
        final previousToolWidth = _desktopToolPanelWidth;
        _desktopToolPanelWidth = _desktopPanelWidth;
        _desktopPanelWidth = previousToolWidth;
        if (!_desktopDockRoleRecordUnreadable) {
          await prefs.setStringList(
            'tool_option_dock_order',
            _toolOptionDockOrder.map((panel) => panel.name).toList(),
          );
          await prefs.setStringList(
            'right_dock_order',
            _rightDockOrder.map((panel) => panel.name).toList(),
          );
          await prefs.setDouble(
            'desktop_tool_panel_width',
            _desktopToolPanelWidth,
          );
          await prefs.setDouble('desktop_panel_width', _desktopPanelWidth);
        }
      }
      if (!_desktopDockRoleRecordUnreadable) {
        await prefs.setBool('desktop_dock_role_based', true);
      }
    }
    final sizePresetStrings = prefs.readStringList('custom_size_presets') ?? [];
    _customSizePresets = [
      for (final preset in readSavedJsonList(
        sizePresetStrings,
        CanvasSizePreset.fromJson,
        listKey: 'custom_size_presets',
      ))
        preset.copyWith(
          width: clampCanvasEdge(preset.width),
          height: clampCanvasEdge(preset.height),
        ),
    ];
    _endCardDefaultHiddenForPremium =
        prefs.readBool('endcard_default_hidden_for_premium') ?? true;
    _toolbarSizeLevel = (prefs.readInt('toolbar_size_level') ?? 3).clamp(1, 5);
    final toolbarOrderNames = prefs.readStringList('toolbar_order');
    if (toolbarOrderNames != null && toolbarOrderNames.isNotEmpty) {
      final map = ToolbarItemId.values.asNameMap();
      // バージョンアップで項目が追加された場合、欠けている項目は末尾へ補完
      // （色・レイヤーを並べ替えられるようにする前に並びを変えた人は、
      // 色・レイヤーがツールの後ろ＝前と同じ所に来る）。
      _toolbarOrder = completeToolbarOrder(
        toolbarOrderNames.map((n) => map[n]).whereType<ToolbarItemId>(),
      );
    }
    final hiddenNames = prefs.readStringList('toolbar_hidden') ?? const [];
    _hiddenToolbarItems = hiddenNames
        .map((n) => ToolbarItemId.values.asNameMap()[n])
        .whereType<ToolbarItemId>()
        .where((id) => !id.alwaysShown)
        .toSet();
    final dockedPanelNames = prefs.readStringList('default_docked_panels');
    if (dockedPanelNames != null) {
      final map = CanvasDockPanel.values.asNameMap();
      _defaultDockedPanels = dockedPanelNames
          .map((n) => map[n])
          .whereType<CanvasDockPanel>()
          .map(canonicalCanvasDock)
          .toSet();
    }
    // 左ドックのツール別配置。壊れたJSONや型の違う項目は無視して、
    // そのツールは既定生成で動かす（起動を止めない）。
    _toolDockLayouts.clear();
    final rawToolDockLayouts = prefs.readString('tool_dock_layouts');
    if (rawToolDockLayouts != null) {
      try {
        final decoded = jsonDecode(rawToolDockLayouts);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            if (entry.key is String && entry.value is Map) {
              _toolDockLayouts[entry.key as String] = ToolDockLayout.fromJson({
                for (final field in (entry.value as Map).entries)
                  if (field.key is String) field.key as String: field.value,
              });
            }
          }
        }
      } on FormatException {
        // Ignore malformed saved tool dock layouts.
      }
    }
    _twoFingerTap = _gestureActionFromName(
      prefs.readString('gesture_two_finger_tap'),
      GestureAction.undo,
    );
    _threeFingerTap = _gestureActionFromName(
      prefs.readString('gesture_three_finger_tap'),
      GestureAction.redo,
    );
    _fourOrMoreFingerTap = _gestureActionFromName(
      prefs.readString('gesture_four_or_more_finger_tap'),
      GestureAction.none,
    );
    _twoFingerSwipe = _gestureActionFromName(
      prefs.readString('gesture_two_finger_swipe'),
      GestureAction.frameMove,
    );
    _longPress = _gestureActionFromName(
      prefs.readString('gesture_long_press'),
      GestureAction.eyedropper,
    );
    _palmRejectionEnabled = prefs.readBool('palm_rejection_enabled') ?? true;
    _penPressureEnabled = prefs.readBool('pen_pressure_enabled') ?? true;
    _strokeStabilization = (prefs.readInt('stroke_stabilization') ?? 0).clamp(
      0,
      100,
    );
    _penPressureCurve =
        PenPressureCurve.values.asNameMap()[prefs.readString(
          'pen_pressure_curve',
        )] ??
        PenPressureCurve.normal;
    final rawPoints = prefs.readStringList('pen_pressure_custom_points');
    if (rawPoints != null && rawPoints.length >= 4 && rawPoints.length.isEven) {
      final values = rawPoints.map((s) => double.tryParse(s)).toList();
      if (values.every((v) => v != null && v.isFinite && v >= 0 && v <= 1)) {
        final points = <(double, double)>[];
        for (int i = 0; i < values.length; i += 2) {
          points.add((values[i]!, values[i + 1]!));
        }
        final ordered = points.asMap().entries.every(
          (entry) =>
              entry.key == 0 || entry.value.$1 > points[entry.key - 1].$1,
        );
        if (ordered && points.first.$1 == 0 && points.last.$1 == 1) {
          _customPressurePoints = points;
        }
      }
    } else {
      // 旧バージョン（単一exponent値）からの引き継ぎ：以前の指数カーブの
      // 形状を、新しい制御点方式の3点（始点・中間点・終点）で近似する。
      final legacyExponent = prefs.readDouble('pen_pressure_custom_exponent');
      if (legacyExponent != null && legacyExponent != 1.0) {
        final midY = math.pow(0.5, legacyExponent).toDouble().clamp(0.0, 1.0);
        _customPressurePoints = [(0.0, 0.0), (0.5, midY), (1.0, 1.0)];
      }
    }
    _penButton1 = _gestureActionFromName(
      prefs.readString('pen_button_1'),
      GestureAction.eraserToggle,
    );
    _penButton2 = _gestureActionFromName(
      prefs.readString('pen_button_2'),
      GestureAction.eyedropper,
    );
    _readHomeListFilters(prefs);
  }

  GestureAction _gestureActionFromName(String? name, GestureAction fallback) {
    if (name == null) return fallback;
    return GestureAction.values.asNameMap()[name] ?? fallback;
  }

  bool _isFirstLaunch = true;
  bool get isFirstLaunch => _isFirstLaunch;

  Future<void> markFirstLaunchDone() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool('first_launch', false)) {
      throw StateError('First-launch acknowledgement was not saved');
    }
    _isFirstLaunch = false;
    notifyListeners();
  }

  Future<void> setDefaultFps(int fps) async {
    // Only the offered choices (a damaged transfer value is not saved).
    if (!defaultFpsChoices.contains(fps)) return;
    _defaultFps = fps;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('default_fps', fps);
    notifyListeners();
  }

  /// UI表示言語（'ja'/'en'）。MaterialAppのlocaleに反映され、
  /// AppLocalizationsで参照される全画面の表示言語が切り替わる。
  Future<void> setLanguage(String languageCode) async {
    if (!languageChoices.contains(languageCode)) return;
    _language = languageCode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', languageCode);
    notifyListeners();
  }

  Future<void> setDefaultDrawingArea({
    required bool enabled,
    required double scale,
  }) async {
    _defaultDrawingAreaEnabled = enabled;
    _defaultDrawingAreaScale = _finiteClamp(scale, 2.0, 1.0, 10.0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(
      'default_drawing_area_enabled',
      _defaultDrawingAreaEnabled,
    );
    await prefs.setDouble(
      'default_drawing_area_scale',
      _defaultDrawingAreaScale,
    );
    notifyListeners();
  }

  Future<void> setUndoLimit(int limit) async {
    // 0以下は受け付けない（設定の引き継ぎの壊れた値を保存しない）。
    if (limit < 1) return;
    _undoLimit = limit.clamp(1, 1000);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('undo_limit', _undoLimit);
    notifyListeners();
  }

  Future<void> setTrashAutoDelete(int days) async {
    // Only the offered choices: an unlisted retention would delete
    // trashed works sooner than any choice the user can see.
    if (!trashAutoDeleteChoices.contains(days)) return;
    const key = 'trash_auto_delete';
    final prefs = await SharedPreferences.getInstance();
    final previous = prefs.readInt(key);
    try {
      if (!await prefs.setInt(key, days)) {
        throw StateError('Trash retention preference write rejected');
      }
    } catch (_) {
      try {
        if (previous == null) {
          await prefs.remove(key);
        } else {
          await prefs.setInt(key, previous);
        }
      } catch (_) {
        // SharedPreferences restores the cached value before writing.
      }
      rethrow;
    }
    _trashAutoDeleteDays = days;
    notifyListeners();
  }

  /// PC/DeXモードを手動で切り替える。[value]がnullなら自動判定
  /// （画面幅ベース）に戻す。
  Future<void> setForcePcMode(bool? value) async {
    _forcePcMode = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('force_pc_mode', value == null ? -1 : (value ? 1 : 0));
    notifyListeners();
  }

  /// 利き手は未カスタマイズ時の初期配置だけに作用する。
  /// カスタム配置がある場合は外側ツールバーのみ左右が切り替わる。
  Future<void> setLeftHanded(bool value) async {
    _isLeftHanded = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_left_handed', value);
    notifyListeners();
  }

  Future<void> setLassoSnapToLines(bool value) async {
    _lassoSnapToLines = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('lasso_snap_to_lines', value);
  }

  Future<void> setLassoGapTolerancePx(int value) async {
    _lassoGapTolerancePx = value.clamp(0, 12);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('lasso_gap_tolerance_px', _lassoGapTolerancePx);
    notifyListeners();
  }

  Future<void> setSelectionReferenceAllVisible(bool value) async {
    _selectionReferenceAllVisible = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('selection_reference_all_visible', value);
  }

  /// ツールバーの表示順を変更する（ドラッグで並び替え）。
  Future<void> setToolbarOrder(List<ToolbarItemId> order) async {
    _toolbarOrder = completeToolbarOrder(order);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'toolbar_order',
      _toolbarOrder.map((e) => e.name).toList(),
    );
    notifyListeners();
  }

  /// ツールバー項目の表示/非表示を切り替える（チェックボックスで選択）。
  Future<void> setToolbarItemVisible(ToolbarItemId id, bool visible) async {
    if (!visible && id.alwaysShown) return;
    if (visible) {
      _hiddenToolbarItems.remove(id);
    } else {
      _hiddenToolbarItems.add(id);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'toolbar_hidden',
      _hiddenToolbarItems.map((e) => e.name).toList(),
    );
    notifyListeners();
  }

  /// PC/DeXモードで既定でドッキング表示するパネルの一覧を丸ごと入れ替える
  /// （ワークスペース設定＞PCモード版で既定で開くパネル）。
  Future<void> setDefaultDockedPanels(Set<CanvasDockPanel> panels) async {
    final canonical = panels.map(canonicalCanvasDock).toSet();
    if (setEquals(_defaultDockedPanels, canonical)) return;
    // Publish the most recent user action in memory before the first await.
    // Rapidly opening two panels must not lose the earlier open/close change.
    _defaultDockedPanels = canonical;
    await _pinDesktopDockLayout();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'default_docked_panels',
      _defaultDockedPanels.map((e) => e.name).toList(),
    );
    notifyListeners();
  }

  /// ツールバー編集を初期状態（全項目表示・デフォルト順）へ戻す。
  Future<void> resetToolbarDefault() async {
    _toolbarOrder = List.of(kDefaultToolbarOrder);
    _hiddenToolbarItems = {};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'toolbar_order',
      _toolbarOrder.map((e) => e.name).toList(),
    );
    await prefs.setStringList('toolbar_hidden', const []);
    notifyListeners();
  }

  /// ワークスペースプリセットの読込用：並び順・非表示項目をまとめて適用する
  /// （「切り替えると表示ツール・早替えツール・パネル配置が一括で変わる」）。
  Future<void> applyToolbarPreset(
    List<ToolbarItemId> order,
    Set<ToolbarItemId> hidden,
  ) async {
    _toolbarOrder = order.isEmpty
        ? List.of(kDefaultToolbarOrder)
        : completeToolbarOrder(order);
    _hiddenToolbarItems = {
      for (final id in hidden)
        if (!id.alwaysShown) id,
    };
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'toolbar_order',
      _toolbarOrder.map((e) => e.name).toList(),
    );
    await prefs.setStringList(
      'toolbar_hidden',
      _hiddenToolbarItems.map((e) => e.name).toList(),
    );
    notifyListeners();
  }

  Future<void> setGesture(GestureType type, GestureAction action) async {
    final prefs = await SharedPreferences.getInstance();
    switch (type) {
      case GestureType.twoFingerTap:
        _twoFingerTap = action;
        await prefs.setString('gesture_two_finger_tap', action.name);
      case GestureType.threeFingerTap:
        _threeFingerTap = action;
        await prefs.setString('gesture_three_finger_tap', action.name);
      case GestureType.fourOrMoreFingerTap:
        _fourOrMoreFingerTap = action;
        await prefs.setString('gesture_four_or_more_finger_tap', action.name);
      case GestureType.twoFingerSwipe:
        _twoFingerSwipe = action;
        await prefs.setString('gesture_two_finger_swipe', action.name);
      case GestureType.longPress:
        _longPress = action;
        await prefs.setString('gesture_long_press', action.name);
    }
    notifyListeners();
  }

  // ─── ホームの一覧の並び順・絞り込み ────────────────────────────────────
  // プロジェクト・作品一覧・共有・ゴミ箱で選んだ並び順・向き・絞り込みを
  // 起動し直しても残す（設定の引き継ぎにも入る）。一覧はタブを離れると
  // 作り直されるので、作るときにここから同期で読む（最初のフレームから
  // 選んだ並びで出る）。選び直したときはホームの一覧のほかに聞き手は
  // いないので知らせない（引き継ぎで読み直したときだけ
  // [homeListFiltersReloaded]で知らせる）。
  final Map<HomeList, HomeListFilters> _homeListFilters = {};

  // 保存できなかった項目（次にその一覧で選び直したときに書き直す）。
  final Map<HomeList, Set<_HomeListField>> _unsavedHomeListFields = {};

  final ValueNotifier<int> _homeListFiltersReloads = ValueNotifier(0);

  /// 設定の引き継ぎを読み込んで[homeListFilters]を読み直したとき。開いて
  /// いる一覧は、これを聞いて読み込んだ並び順・絞り込みにする。
  Listenable get homeListFiltersReloaded => _homeListFiltersReloads;

  /// [list]で選んである並び順・絞り込み（選んでいなければ既定）。
  HomeListFilters homeListFilters(HomeList list) =>
      _homeListFilters[list] ?? const HomeListFilters();

  /// [list]で選び直した並び順・絞り込みを覚えて保存する。渡した項目だけを
  /// 変える（null の項目は今のまま。読めない保存の値は、その項目を選び
  /// 直したときにだけ書き換わる）。前に保存できなかった項目も書き直す。
  Future<void> updateHomeListFilters(
    HomeList list, {
    String? sort,
    bool? favoritesOnly,
    Set<String>? hiddenKinds,
  }) async {
    final before = homeListFilters(list);
    final next = HomeListFilters(
      sort: sort ?? before.sort,
      favoritesOnly: favoritesOnly ?? before.favoritesOnly,
      hiddenKinds: hiddenKinds ?? before.hiddenKinds,
    );
    _homeListFilters[list] = next;
    final fields = {
      ...?_unsavedHomeListFields.remove(list),
      if (next.sort != before.sort) _HomeListField.sort,
      if (next.favoritesOnly != before.favoritesOnly)
        _HomeListField.favoritesOnly,
      if (!setEquals(next.hiddenKinds, before.hiddenKinds))
        _HomeListField.hiddenKinds,
    };
    if (fields.isEmpty) return;
    // 保存できなくても、開いている間は選んだ並び・絞り込みのまま。一覧の
    // 操作は止めず、エラーの記録へ残して、次に選び直したときに書き直す
    // （書けたことにしない）。
    final unsaved = <_HomeListField>{};
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (error, stack) {
      unsaved.addAll(fields);
      AppErrorReporter.record(error, stack);
    }
    if (prefs != null) {
      for (final field in fields) {
        try {
          if (!await _writeHomeListFilter(prefs, list, field, next)) {
            throw StateError(
              'Home list ${list.name} ${field.name} was not saved',
            );
          }
        } catch (error, stack) {
          unsaved.add(field);
          AppErrorReporter.record(error, stack);
        }
      }
    }
    if (unsaved.isNotEmpty) {
      (_unsavedHomeListFields[list] ??= {}).addAll(unsaved);
    }
  }

  /// 設定の引き継ぎで書き換わった保存から、ホームの一覧の並び順・絞り込みを
  /// 読み直し、開いている一覧に知らせる。
  Future<void> reloadHomeListFilters() async {
    final prefs = await SharedPreferences.getInstance();
    _readHomeListFilters(prefs);
    _unsavedHomeListFields.clear();
    _homeListFiltersReloads.value++;
  }

  // [list]の[field]を[filters]の値で保存する（その一覧に無い項目は何も
  // しない）。
  Future<bool> _writeHomeListFilter(
    SharedPreferences prefs,
    HomeList list,
    _HomeListField field,
    HomeListFilters filters,
  ) async {
    final sort = filters.sort;
    switch (field) {
      case _HomeListField.sort:
        if (sort == null) return true;
        return switch (list) {
          HomeList.projects => prefs.setString('home.projectSortMode.v1', sort),
          HomeList.works => prefs.setString('home.worksSortMode.v1', sort),
          HomeList.shared => prefs.setString('home.sharedSortMode.v1', sort),
          HomeList.trash => prefs.setString('home.trashSortMode.v1', sort),
        };
      case _HomeListField.favoritesOnly:
        final value = filters.favoritesOnly;
        return switch (list) {
          HomeList.projects => prefs.setBool(
            'home.projectFavoritesOnly.v1',
            value,
          ),
          HomeList.works => prefs.setBool('home.worksFavoritesOnly.v1', value),
          HomeList.shared => prefs.setBool(
            'home.sharedFavoritesOnly.v1',
            value,
          ),
          HomeList.trash => true,
        };
      case _HomeListField.hiddenKinds:
        if (list != HomeList.trash) return true;
        return prefs.setStringList(
          'home.trashHiddenKinds.v1',
          filters.hiddenKinds.toList()..sort(),
        );
    }
  }

  void _readHomeListFilters(SharedPreferences prefs) {
    _homeListFilters
      ..clear()
      ..[HomeList.projects] = HomeListFilters(
        sort: prefs.readString('home.projectSortMode.v1'),
        favoritesOnly: prefs.readBool('home.projectFavoritesOnly.v1') ?? false,
      )
      ..[HomeList.works] = HomeListFilters(
        sort: prefs.readString('home.worksSortMode.v1'),
        favoritesOnly: prefs.readBool('home.worksFavoritesOnly.v1') ?? false,
      )
      ..[HomeList.shared] = HomeListFilters(
        sort: prefs.readString('home.sharedSortMode.v1'),
        favoritesOnly: prefs.readBool('home.sharedFavoritesOnly.v1') ?? false,
      )
      ..[HomeList.trash] = HomeListFilters(
        sort: prefs.readString('home.trashSortMode.v1'),
        hiddenKinds: {...?prefs.readStringList('home.trashHiddenKinds.v1')},
      );
  }

  @override
  void dispose() {
    _homeListFiltersReloads.dispose();
    super.dispose();
  }
}

/// ホームの一覧で覚える項目（保存のキーは一覧ごと）。
enum _HomeListField { sort, favoritesOnly, hiddenKinds }

enum GestureType {
  twoFingerTap,
  threeFingerTap,
  fourOrMoreFingerTap,
  twoFingerSwipe,
  longPress,
}

enum GestureAction {
  undo,
  redo,
  eyedropper,
  panTool,
  eraserToggle,
  brushToggle,
  frameMove,
  nextTool,
  none,
  // オニオンスキンON/OFF切替（ジェスチャーに割り当て可能）
  onionSkinToggle,
}

/// 筆圧カーブ（アプリ全体に適用）。
enum PenPressureCurve { weak, normal, strong, custom }
