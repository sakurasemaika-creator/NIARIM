import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import 'filter_immersive_policy.dart';
import 'image_placement.dart';

import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../widgets/confirm_delete.dart';
import '../../widgets/layer_locked_notice.dart';
import '../../widgets/project_autosave_notice.dart';
import '../../widgets/last_saved_label.dart';
import '../../services/first_use_tooltip_service.dart';
import '../../services/project_service.dart';
import '../../services/layer_clipboard_service.dart';
import '../../services/brush_service.dart';
import '../../services/font_service.dart';
import '../../services/material_service.dart';
import '../../services/performance_service.dart';
import '../../services/filter_service.dart';
import '../../services/quick_tool_service.dart';
import '../../services/custom_automation_service.dart';
import '../../services/recorded_filter_apply_service.dart';
import '../../services/premium_service.dart';
import '../../services/settings_service.dart';
import '../../services/shortcut_service.dart';
import '../../services/tone_service.dart';
import '../../models/shortcut_binding.dart';
import '../../models/custom_automation.dart';
import '../../widgets/ad_processing_scope.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../widgets/background_color_picker.dart';
import '../../config/signal_colors.dart';
import '../../widgets/grouped_sheet.dart';
import '../../widgets/project_not_found_view.dart';
import '../../widgets/dispose_on_unmount.dart';
import '../../widgets/first_that_fits.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/labeled_slider.dart';
import '../../widgets/layer_state_icons.dart'
    show ClearDrawingIcon, FilterSparkleIcon, SelectionInvertIcon;
import '../../widgets/typing_dialog_inset.dart';
import '../../utils/immersive_mode.dart';
import '../../utils/text_contrast.dart';
import '../../utils/app_error_reporter.dart';
import '../../utils/custom_automation_labels.dart';
import '../../utils/filter_display_name.dart';
import '../../utils/making_strings.dart';
import '../../engine/autofill_engine.dart' show AutofillCheckMode;
import '../../engine/text_render.dart';
import '../../engine/undo_manager.dart';
import '../../engine/custom_automation_executor.dart';
import '../../engine/filter_lens_mask.dart';
import '../../engine/finger_tool_strokes.dart' show FingerToolStrength;
import '../../l10n/app_localizations.dart';
import '../../utils/duplicate_name.dart';
import '../../models/filter_canvas_gizmo.dart';
import '../../models/filter_def.dart';
import '../../models/layer.dart' as model;
import '../../models/onion_skin_settings.dart';
import '../../models/project.dart';
import '../../models/text_object.dart' as model;
import 'widgets/auto_lineart_canvas_editor.dart';
import 'widgets/canvas_area.dart';
import 'widgets/canvas_icon_button.dart';
import 'widgets/toolbar_widget.dart';
import 'widgets/frame_strip_widget.dart';
import 'widgets/selection_transform_sliders.dart';
import 'widgets/focus_mode_menu.dart';
import 'widgets/brush_size_slider.dart';
import 'widgets/layer_panel.dart';
import 'widgets/color_adjust_sheet.dart';
import 'widgets/color_picker_panel.dart';
import 'widgets/brush_panel.dart';
import 'widgets/tone_panel.dart';
import 'widgets/stamp_panel.dart';
import 'widgets/pen_sub_tool_panel.dart';
import 'widgets/onion_skin_panel.dart';
import 'widgets/ruler_panel.dart';
import 'widgets/bucket_panel.dart';
import 'widgets/filter_panel.dart';
import 'widgets/quick_tool_panel.dart';
import 'widgets/mesh_transform_panel.dart';
import 'widgets/reference_window.dart';
import 'widgets/canvas_preview_navigator.dart';
import 'widgets/desktop_dock_content_viewport.dart';
import 'widgets/docked_panel_close_scope.dart';
import '../../utils/desktop_dock_column_fit.dart';
import '../../models/canvas_dock_panel.dart';
import '../../models/ruler.dart';
import '../../widgets/responsive.dart';
import '../../config/font_fallback.dart';
import '../../widgets/tall_sheet.dart';
import '../../widgets/onion_skin_icon.dart';
import '../../widgets/pc_density.dart';
import '../../widgets/pc_workspace.dart';
import '../../widgets/rotation_reset_icon.dart';
import '../../widgets/scrollable_sheet_body.dart';
import '../../widgets/custom_automation_manager_sheet.dart';
import '../../widgets/custom_automation_draft_sheet.dart';
import '../../widgets/premium_lock_widget.dart';
import '../../widgets/project_duration_limit_dialog.dart';
import '../../widgets/typing_aware_shortcuts.dart';
import '../../widgets/docked_panel_scope.dart';
import '../../widgets/list_ink_clip.dart';
import '../../widgets/menu_surface.dart';
import '../../utils/scene_label.dart';
import '../../widgets/text_font_picker.dart';

/// 選択ツールの窓の「選択範囲を反転」。選択範囲が無い間は押せない形で出る
/// （testは押せるかどうかで選択範囲があるかを見る）。
const Key selectionInvertKey = ValueKey('selection-invert');

class CanvasScreen extends StatefulWidget {
  final String projectId;
  final String? initialSceneId;
  final int initialFrame;

  const CanvasScreen({
    super.key,
    required this.projectId,
    this.initialSceneId,
    this.initialFrame = 0,
  });

  @override
  State<CanvasScreen> createState() => _CanvasScreenState();
}

class _CanvasScreenState extends State<CanvasScreen> {
  // 画面全体のショートカット（取り消し・ツール切替等）を受けるフォーカス。
  // パネルの入力欄（レイヤー検索・色のコード等）に入力したままキャンバスへ
  // 描き始めたら、入力を終えてここへ戻す（戻さないとCtrl+Zが入力欄の
  // 文字の取り消しになる、またはどこにも届かない）。
  final FocusNode _screenFocus = FocusNode(debugLabel: 'Canvas');

  // デスクトップの左右ドックのスクロール。Scrollbarと
  // SingleChildScrollViewで同じコントローラーを共有する（渡さないと
  // デスクトップではPrimaryScrollControllerに付かず落ちる）。
  final _desktopLeftDockScrollCtrl = ScrollController();
  final _desktopRightDockScrollCtrl = ScrollController();
  DrawingTool _tool = DrawingTool.pen;

  /// 最後に使った選択ツール（ツールバーの選択のボタンが選ぶもの）。
  DrawingTool _lastSelectTool = DrawingTool.selectLasso;
  DrawingTool get _currentTool => _tool;

  /// 投げ縄塗りの後にほかのツール（ツールバーのペン・ショートカット・
  /// 早替えツール・ジェスチャー）へ移ったら、ペンのサブツールをブラシへ
  /// 戻す。投げ縄塗りのサブツールのままペンへ移ると、太さが投げ縄塗りの
  /// 別の欄に覚えられ、ブラシを選び替えても太さが変わらなかった。
  set _currentTool(DrawingTool tool) {
    _tool = tool;
    if (tool != DrawingTool.pan) _dockToolKey = tool.name;
    if (tool == DrawingTool.selectRect ||
        tool == DrawingTool.selectLasso ||
        tool == DrawingTool.selectMagicWand) {
      _lastSelectTool = tool;
    }
    if (tool != DrawingTool.lasso && _currentSubTool == PenSubTool.lassoFill) {
      _currentSubTool = PenSubTool.brush;
    }
  }

  // ジェスチャー／ペンボタンでの消しゴム切替・ブラシ切替・手のひらツール
  // トグル用に、切替前のツールを一時的に覚えておく。
  DrawingTool? _toolBeforeGestureToggle;
  PenSubTool _currentSubTool = PenSubTool.brush;
  double _brushSize = 5;
  int _brushOpacity = 100;
  final _toolBrushSizes = <(DrawingTool, PenSubTool?), double>{};
  final _toolBrushOpacities = <(DrawingTool, PenSubTool?), int>{};
  final _toolStrengths = <DrawingTool, int>{};

  (DrawingTool, PenSubTool?) get _brushControlTarget =>
      (_currentTool, _currentTool == DrawingTool.pen ? _currentSubTool : null);

  String get _brushThicknessKey {
    final (tool, subTool) = _brushControlTarget;
    return subTool == null ? tool.name : '${tool.name}.${subTool.name}';
  }

  double? get _toolBrushSize =>
      _toolBrushSizes[_brushControlTarget] ??
      context.read<SettingsService>().toolThickness(_brushThicknessKey);
  int? get _toolBrushOpacity =>
      _toolBrushOpacities[_brushControlTarget] ??
      context.read<SettingsService>().toolOpacity(_brushThicknessKey);

  /// 指先（歪み）・ぼかし・モザイクの度合い（1〜100）。ほかのツールはnull。
  /// 太さ・不透明度の行は、このツールでは「範囲」と「度合い」になる。
  int? get _toolStrength => switch (_currentTool) {
    DrawingTool.finger || DrawingTool.blur || DrawingTool.mosaic =>
      _toolStrengths[_currentTool] ??
          context.read<SettingsService>().toolStrength(_currentTool.name) ??
          switch (_currentTool) {
            DrawingTool.blur => FingerToolStrength.blurDefault,
            DrawingTool.mosaic => FingerToolStrength.mosaicDefault,
            _ => FingerToolStrength.warpDefault,
          },
    _ => null,
  };

  void _setToolStrength(int value, {required bool remember}) {
    if (_toolStrength == null) return;
    final strength = value.clamp(
      FingerToolStrength.min,
      FingerToolStrength.max,
    );
    final tool = _currentTool;
    setState(() => _toolStrengths[tool] = strength);
    if (remember) {
      unawaited(
        context.read<SettingsService>().rememberToolStrength(
          tool.name,
          strength,
        ),
      );
    }
  }

  /// 指先・ぼかし・モザイクを初めて選んだときだけ、太さ・度合いの
  /// スライダーを自動で開く。2回目以降は折りたたみのまま。
  bool get _autoExpandStrengthSlider =>
      _toolStrength != null &&
      !context.read<SettingsService>().strengthSliderSeen(_currentTool.name);

  /// スライダーの初回自動展開が起きたら、そのツールを既読にする
  /// （次からは折りたたみのまま。アプリを再起動しても残る）。
  void _markStrengthSliderSeen() {
    unawaited(
      context.read<SettingsService>().rememberStrengthSliderSeen(
        _currentTool.name,
      ),
    );
  }

  Color get _currentColor => context.read<BrushService>().currentColor;
  int _currentFrame = 0;
  String? _historySceneId;
  AutofillCheckMode _autofillCheckMode = AutofillCheckMode.normal;
  bool _showLayerPanel = false;
  // ショートカット（Ctrl+A）からレイヤーパネルの全選択を起動するための
  // トークン。値を増やすたびにLayerPanel側で全選択が実行される。
  int _layerSelectAllToken = 0;
  // 資料ウィンドウ（三面図・参考画像を常に表示）。他のツールオプション系
  // パネルとは独立して開閉する（ツール切り替えやパネル外タップでは
  // 閉じない）ため、_closeAllOverlayPanels/_anyToolPanelOpenの対象には
  // あえて含めていない。
  bool _showReferenceWindow = false;
  final _referenceImage = ReferenceImageController();
  // キャンバスプレビュー（ナビゲーター）：拡大表示中でも全体を縮小表示で
  // 確認できるPC/DeXモード専用のドッキングパネル。スマホ版では扱わない。
  bool _showCanvasPreviewPanel = false;
  bool _showColorPicker = false;
  bool _showBrushPanel = false;
  // トーン・スタンプの全機能管理パネル（フォルダ・自作・検索・
  // 読み込み書き出し）。ペンサブツールタブの「管理」ボタンから開く。
  bool _showTonePanel = false;
  bool _showStampPanel = false;
  bool _showPenSubToolPanel = false;
  bool _showBrushParamsPanel = false;
  bool _showEraserPanel = false;
  bool _showFillPanel = false;
  bool _showSelectionPanel = false;
  bool _showTransformPanel = false;
  bool _showBlurPanel = false;
  bool _showShapePanel = false;
  bool _showTextPanel = false;
  // 左ドック（ツールオプションドック）はツールごとに配置を保存・復元する
  // （所有者の依頼、2026-12-18）。右ドックはユーザー共通の1設定のまま。
  // 手のひらツールは一時ツールなので、直前のツールの配置を保つ。
  String _dockToolKey = DrawingTool.pen.name;
  String? _appliedDockToolKey;
  bool _showOnionSkinPanel = false;
  bool _showRulerPanel = false;
  bool _showFilterPanel = false;
  bool _showQuickToolPanel = false;
  bool _showColorAdjustPanel = false;
  FilterColorEyedropperTarget? _filterColorEyedropperTarget;
  // The filter being adjusted, as the current layer would look with it
  // (shown on the canvas in the layer's place).
  ui.Image? _filterCanvasPreview;
  // Auto line art's control points, published by the filter panel while
  // that filter is adjusted, for the canvas to draw and edit over its
  // preview. The panel owns the graph; this only carries it across.
  final _autoLineartEditor = ValueNotifier<AutoLineartCanvasEditor?>(null);
  // Non-destructive color adjustment preview is drawn on the actual canvas.
  ui.Image? _colorAdjustCanvasPreview;
  int _canvasContentRevision = 0;
  final _canvasAreaKey = GlobalKey<CanvasAreaState>(
    debugLabel: 'Canvas drawing area',
  );
  final _navigatorViewport = ValueNotifier<Rect?>(null);
  final _canvasViewInfo = ValueNotifier<CanvasViewInfo?>(null);
  CanvasViewRequest? _navigatorViewRequest;
  // 表示だけの左右・上下の反転（上部バーの切り替え）。作品の絵・書き出し・
  // 保存は変えない。この画面を開いている間だけ覚え、コマを替えても残る。
  bool _viewFlipHorizontal = false;
  bool _viewFlipVertical = false;
  // The canvas selection (drawing filters apply only inside it) and the
  // glasses filter's lens area, painted on the canvas while it is adjusted.
  Uint8List? _canvasSelectionMask;
  final FilterLensMask _filterLensMask = FilterLensMask();
  // 読み込んだ画像を、適用するまで動かす・大きさを変える・回す間（画像の
  // 配置の窓を出し、ほかの表示は畳む）。選んでいる最中（ファイル選択の間）
  // と、配置を始める前にスマホのレイヤーパネルが開いていたか。
  ImagePlacement? _imagePlacement;
  bool _imagePlacementPicking = false;
  bool _layerPanelBeforePlacement = false;
  _TextColorEyedropperTarget? _textColorEyedropperTarget;
  ValueChanged<Color>? _pendingTextColorEyedropper;
  Completer<int?>? _pendingBrushOutlineEyedropper;
  bool get _brushOutlineEyedropperActive =>
      _pendingBrushOutlineEyedropper != null;

  // ─── レイヤー全体の自由変形・メッシュ変形（新機能） ────────────────────
  // 実際の格子点ドラッグ・ワーププレビューはCanvasArea側で完結させ、
  // ここでは分割数・回転・拡大縮小の現在値と、確定／キャンセルの
  // トークン（増加するたびにCanvasArea側の対応する処理を1回起動する）
  // だけを持つ（RulerPanel等と同様、パネルの主導権はこの画面側）。
  int _meshDensity = 1;

  /// パネルを開いたときの分割数（リセットと、×の変更判定の基準。自由変形
  /// は1、選択メニューのメッシュ変形は3など、開き方で違う）。
  int _meshInitialDensity = 1;
  bool _meshSelectionOnly = false;
  double _meshRotateDeg = 0.0;
  double _meshScaleValue = 1.0;
  int _meshCommitToken = 0;
  int _meshCancelToken = 0;

  // ─── 選択範囲の反転（範囲選択中にのみ使える機能） ────────────────
  // CanvasArea側が選択範囲の有無をonSelectionActiveChangedで通知し、
  // それに応じて上部バーの「選択範囲を反転」ボタンの表示を切り替える。
  // 反転自体はinvertSelectionTokenを増やすことでCanvasArea側へ指示する
  // （meshCommitToken等と同じトークン方式）。
  bool _hasActiveSelection = false;

  // 画面下部のスライダーで指定する変形量。いずれも「いまの状態が0」で、
  // 右へ動かすとプラス・左へ動かすとマイナス。指を離した時点で実画素へ
  // 確定し、ここを0（拡大縮小だけは1.0＝等倍）へ戻す。
  double _selectionMoveX = 0;
  double _selectionMoveY = 0;
  double _selectionScale = 1;
  double _selectionRotateDeg = 0;
  int _selectionTransformCommitToken = 0;
  SelectionTransformValues? _selectionTransformCommitValues;
  int _selectionTransformCancelToken = 0;
  int _invertSelectionToken = 0;
  int _selectAllSelectionToken = 0;
  int _clearSelectionToken = 0;
  // レイヤーの︙の「選択範囲にする」：対象レイヤーとトークンをCanvasAreaへ
  // 渡し、トークンの増加でそのレイヤーの不透明なピクセルから選択範囲を
  // 作らせる（反転・全選択と同じトークン方式）。
  int _selectionFromLayerToken = 0;
  String? _selectionFromLayerId;

  // レイヤーパレットの一番上の「選択レイヤー」を選んでいる間（ペン・消しゴム・
  // バケツは絵ではなく選択範囲を描く。所有者の依頼、2026-12-06）。描く
  // レイヤーを選ぶと戻る。
  bool _editingSelection = false;

  /// 太さ・不透明度（度合い）のスライダーを触っている間だけ、キャンバス
  /// 中央に今の色・今のブラシでプレビューを出す（所有者の依頼、2026-12-18）。
  bool _adjustingBrushParams = false;

  bool get _isSelectionToolActive =>
      _currentTool == DrawingTool.selectRect ||
      _currentTool == DrawingTool.selectLasso ||
      _currentTool == DrawingTool.selectMagicWand;

  // 右側ドッキング領域（カラーピッカー・レイヤーパネル・キャンバス
  // プレビュー）の横幅。ドラッグ中はここへローカルに反映し、指を離した
  // 時点でSettingsServiceへ確定値を保存する。
  final Map<CanvasDockPanel, double> _dockDragHeight = {};
  final Map<CanvasDockPanel, int> _dockLastUsed = {};
  int _dockUseSequence = 0;
  CanvasDockPanel? _activeDockPanel;

  void _rememberDockInteraction(CanvasDockPanel panel) {
    _dockLastUsed[panel] = ++_dockUseSequence;
    _activeDockPanel = panel;
  }

  void _expandDesktopDock(CanvasDockPanel panel, SettingsService settings) {
    _rememberDockInteraction(panel);
    if (settings.isDesktopDockCollapsed(panel)) {
      settings.setDesktopDockCollapsed(panel, false);
    } else {
      // An automatically folded panel is only a temporary layout decision.
      // Opening it promotes it above older windows without saving a fold.
      setState(() {});
    }
  }

  void _collapseDesktopDock(CanvasDockPanel panel, SettingsService settings) {
    if (_activeDockPanel == panel) _activeDockPanel = null;
    settings.setDesktopDockCollapsed(panel, true);
  }

  /// ナビゲーター窓の既定の本文の高さ：ドックの幅いっぱいに絵が収まる
  /// 高さ（絵の縦横比＋上下の余白）。以前は他の窓と同じ
  /// 260pxで、横長の絵では窓の下が大きく空き、その分レイヤーパレットが
  /// 狭かった（所有者の依頼、2026-12-18）。つまみで変えた高さが保存
  /// されていればそちらが優先される。
  double _navigatorDefaultBodyHeight(double columnWidth) {
    final tm = context.read<ProjectService>().tileManagerOf(widget.projectId);
    final aspect = tm.canvasHeight <= 0
        ? 1.0
        : tm.canvasWidth / tm.canvasHeight;
    final pictureWidth = (columnWidth - 8).clamp(80.0, 480.0);
    // 本文の余白4×2。
    return (pictureWidth / aspect + 8).clamp(80.0, 700.0);
  }

  DesktopDockLayout _fitDesktopDock(
    SettingsService settings,
    List<CanvasDockPanel> visible,
    double availableHeight, {
    double? columnWidth,
  }) => DesktopDockColumnFit.layout(
    availableHeight: availableHeight,
    visible: visible,
    isManuallyCollapsed: settings.isDesktopDockCollapsed,
    preferredHeight: (panel) {
      final dragged = _dockDragHeight[panel];
      if (dragged != null) return dragged;
      if (panel == CanvasDockPanel.canvasPreview &&
          columnWidth != null &&
          columnWidth.isFinite &&
          columnWidth > 0 &&
          !settings.hasDesktopDockHeight(panel)) {
        return _navigatorDefaultBodyHeight(columnWidth);
      }
      // 太さ・消しゴムの窓はスライダー2行ぴったりの既定64pxだが、
      // 大きな文字（x2）では行が伸びて収まらない（ko/zh/zh-Hantで
      // 12pxはみ出した）。つまみで決めた高さが無い間は、文字の
      // 大きさに合わせて既定を伸ばす。
      if ((panel == CanvasDockPanel.brushParams ||
              panel == CanvasDockPanel.eraser) &&
          !settings.hasDesktopDockHeight(panel)) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        if (textScale > 1) {
          return (64 + 16 * (textScale - 1)).clamp(64.0, 112.0).toDouble();
        }
      }
      return settings.desktopDockHeight(panel);
    },
    autoCollapseEnabled: settings.desktopDockAutoCollapseEnabled,
    lastUsed: _dockLastUsed,
    activePanel: _activeDockPanel,
    // カラーピッカーは余った高さで伸ばさない（既定の高さのまま）。
    growsWithSurplus: dockPanelGrowsWithSurplus,
  );
  // A fully empty column normally disappears. During panel dragging,
  // its temporary drop zone lets users recreate it without a menu.
  bool _desktopDockDragActive = false;

  // フィルター・色調調整も左ドックの窓として出す（所有者の依頼、
  // 2026-12-18）。集中モードやフローティングにはせず、一覧・
  // パラメーターは左ドック、プレビューは中央のキャンバスで見る。
  bool _visibleInDock(SettingsService settings, CanvasDockPanel panel) =>
      _desktopPanelVisible(panel);

  void _setDesktopDockDragging(bool active) {
    if (!mounted || _desktopDockDragActive == active) return;
    setState(() => _desktopDockDragActive = active);
  }

  // ドックは役割で持つ：ツール連動ドックと共通ドック。物理左右は
  // 利き手で決まり、左利きではツール連動が右・共通が左に来る
  // （所有者の依頼、2026-12-18）。戻り値は「共通ドック側か」。
  bool _physicalDockSideIsRight(bool physicalRight) =>
      physicalRight != context.read<SettingsService>().isLeftHanded;

  List<CanvasDockPanel> _physicalDockOrder(
    SettingsService settings, {
    required bool right,
  }) => _physicalDockSideIsRight(right)
      ? settings.rightDockOrder
      : settings.leftDockLayoutForTool(_dockToolKey).order;

  bool _hasPhysicalDockPanels(
    SettingsService settings, {
    required bool right,
  }) => _physicalDockOrder(
    settings,
    right: right,
  ).any((panel) => _visibleInDock(settings, panel));

  void _resizePhysicalDockColumn({
    required bool right,
    required double deltaX,
  }) {
    final settings = context.read<SettingsService>();
    final storedRight = _physicalDockSideIsRight(right);
    final current = storedRight
        ? (_panelWidthDragOverride ?? settings.desktopPanelWidth)
        : (_toolPanelWidthDragOverride ??
              settings.leftDockLayoutForTool(_dockToolKey).width ??
              settings.desktopToolPanelWidth);
    final next = (current + (right ? -deltaX : deltaX)).clamp(200.0, 480.0);
    setState(() {
      if (storedRight) {
        _panelWidthDragOverride = next;
      } else {
        _toolPanelWidthDragOverride = next;
      }
    });
  }

  void _finishPhysicalDockResize({required bool right}) {
    final settings = context.read<SettingsService>();
    final storedRight = _physicalDockSideIsRight(right);
    if (storedRight) {
      final width = _panelWidthDragOverride;
      if (width != null) settings.setDesktopPanelWidth(width);
      _panelWidthDragOverride = null;
    } else {
      final width = _toolPanelWidthDragOverride;
      if (width != null) {
        final layout = settings.leftDockLayoutForTool(_dockToolKey);
        settings.saveToolDockLayout(
          _dockToolKey,
          layout.copyWith(width: width),
        );
      }
      _toolPanelWidthDragOverride = null;
    }
  }

  double _preferredDockColumnWidth(
    SettingsService settings, {
    required bool right,
    required double availableHeight,
  }) {
    final storedRight = _physicalDockSideIsRight(right);
    final visible = _physicalDockOrder(
      settings,
      right: right,
    ).where((panel) => _visibleInDock(settings, panel)).toList();
    if (visible.isEmpty) {
      return _desktopDockDragActive ? PcDockColumn.foldedWidth : 0.0;
    }
    final fitted = _fitDesktopDock(settings, visible, availableHeight);
    if (visible.every(
      (panel) =>
          fitted.isCollapsed(panel, settings.isDesktopDockCollapsed(panel)),
    )) {
      return PcDockColumn.foldedWidth;
    }
    return storedRight
        ? (_panelWidthDragOverride ?? settings.desktopPanelWidth)
        : (_toolPanelWidthDragOverride ??
              settings.leftDockLayoutForTool(_dockToolKey).width ??
              settings.desktopToolPanelWidth);
  }

  double _desktopDockColumnWidth({
    required bool right,
    required double availableWidth,
    required double availableHeight,
  }) {
    final settings = context.watch<SettingsService>();
    var left = _preferredDockColumnWidth(
      settings,
      right: false,
      availableHeight: availableHeight,
    );
    var rightWidth = _preferredDockColumnWidth(
      settings,
      right: true,
      availableHeight: availableHeight,
    );
    final canvasWidth = DesktopDockColumnFit.minimumCanvasWidth(
      MediaQuery.sizeOf(context).width,
    );
    // 2つの列を200px未満まで縮めないと入らない窓（幅600pxのPCの作業画面）
    // では、使っていない方の列を細い帯にたたむ（両方を約167pxへ縮めると、
    // レイヤーの名前の欄が無くなり、フィルターの名前が語の途中で折れた）。
    int lastUsed(bool side) => _physicalDockOrder(settings, right: side)
        .where((panel) => _visibleInDock(settings, panel))
        .fold(
          0,
          (latest, panel) => math.max(latest, _dockLastUsed[panel] ?? 0),
        );
    _dockColumnFoldedForWidth = DesktopDockColumnFit.columnToFoldForWidth(
      availableWidth: availableWidth,
      canvasWidth: canvasWidth,
      leftDesired: left,
      rightDesired: rightWidth,
      leftLastUsed: lastUsed(false),
      rightLastUsed: lastUsed(true),
      tieFoldsRight: settings.isLeftHanded,
    );
    // 片側ドックの並び（タブレット縦・幅1024未満の作業画面）では、両列が
    // 200pxずつ入る幅でも片側だけ開く。両側を開くと紙が窓の3割ほどに
    // 細くなり、タブレット縦で描く場所が足りなかった。畳む側は最近
    // 使っていない方（同点ではツール側）で、帯の印を押せば入れ替わる。
    if (_dockColumnFoldedForWidth == null &&
        left > PcDockColumn.foldedWidth &&
        rightWidth > PcDockColumn.foldedWidth &&
        isSingleDockWorkspace(context)) {
      final leftAge = lastUsed(false);
      final rightAge = lastUsed(true);
      _dockColumnFoldedForWidth = leftAge == rightAge
          ? settings.isLeftHanded
          : leftAge > rightAge;
    }
    if (_dockColumnFoldedForWidth == true) {
      rightWidth = PcDockColumn.foldedWidth;
    }
    if (_dockColumnFoldedForWidth == false) {
      left = PcDockColumn.foldedWidth;
    }
    final sizes = DesktopDockColumnFit.columnWidths(
      availableWidth: availableWidth,
      canvasWidth: canvasWidth,
      leftDesired: left,
      rightDesired: rightWidth,
      leftVisible: left > 0,
      rightVisible: rightWidth > 0,
    );
    return right ? sizes.right : sizes.left;
  }

  /// 窓の幅が足りないため細い帯にたたんでいる列（true＝右、false＝左、
  /// null＝どちらもたたまない）。[_desktopDockColumnWidth]が決め、列の中身
  /// （[_dockedPanelStack]）がその列の窓をすべてたたんで描く。窓を開くと
  /// その窓が最後に使った窓になり、もう片方の列がたたまれる。
  bool? _dockColumnFoldedForWidth;

  double? _panelWidthDragOverride;
  // 左側ツールオプション系ドッキング領域の横幅（ドラッグ中のローカル反映用）。
  double? _toolPanelWidthDragOverride;
  OverlayEntry? _customAutomationRecordingOverlay;

  /// モバイルレイアウトのオーバーレイパネル（レイヤー・色・ブラシ・トーン・
  /// スタンプ・ペンサブツール・オニオンスキン・定規・フィルター・早替え
  /// ツール設定・自由変形/メッシュ変形）は、右側/左側に重なって同時表示
  /// されると片方が下敷きになり閉じるボタンを押せなくなる不具合があった
  /// （「レイヤーパネルが一度表示すると非表示に戻せない」の原因）。
  /// いずれかを開く前に必ずこれを呼び、常に高々1枚のみが表示された状態を保つ。
  ///
  /// PC/DeXモード（広い画面）は複数パネルを同時ドッキング表示できるため
  /// 対象外にする（レイヤー・カラーピッカー・ブラシ・トーン・スタンプ等の
  /// サブツール系すべて。ドッキング表示のため重なって閉じられなくなる
  /// 心配がない）。自由変形/メッシュ変形パネルのみキャンバス上の格子点
  /// 操作と直接絡むため、画面サイズによらず引き続き排他のままにする。
  void _closeAllOverlayPanels() {
    // イベントハンドラ（onPressed経由）から呼ばれるため、build外での
    // watch()回避のためlisten:falseを渡す。
    if (!isWideScreen(context, listen: false)) _closePhonePanels();
    // 他のパネルを開く操作で自由変形/メッシュ変形パネルが押し出される場合は、
    // 未確定のワーププレビューを残さないようキャンセル扱いにする。
    if (_currentTool == DrawingTool.meshTransform) {
      _meshCancelToken++;
      _currentTool = DrawingTool.pen;
    }
  }

  /// スマホの浮かぶパネル（ツールの設定・色・レイヤー等）をすべて閉じる。
  /// 浮かぶ小窓（資料ウィンドウ・キャンバスプレビュー）は閉じない。
  void _closePhonePanels() {
    _showLayerPanel = false;
    _showColorPicker = false;
    _showBrushPanel = false;
    _showTonePanel = false;
    _showStampPanel = false;
    _showPenSubToolPanel = false;
    _showBrushParamsPanel = false;
    _showEraserPanel = false;
    _showFillPanel = false;
    _showSelectionPanel = false;
    _showTransformPanel = false;
    _showBlurPanel = false;
    _showShapePanel = false;
    _showTextPanel = false;
    _showOnionSkinPanel = false;
    _showRulerPanel = false;
    _showFilterPanel = false;
    _showQuickToolPanel = false;
    // Switching tools cancels the uncommitted colour preview immediately.
    _colorAdjustCanvasPreview?.dispose();
    _colorAdjustCanvasPreview = null;
    _showColorAdjustPanel = false;
  }

  /// 自由変形・メッシュ変形パネルを開く（キャンバス上部バーの「設定/編集」
  /// メニューから、既存の変形ツールと異なり範囲選択なしで
  /// レイヤー全体を対象にする）。開くたびに分割数・回転・拡大縮小の
  /// スライダー値を初期状態へ戻す。
  /// [density]は格子の分割数。1（既定・4隅のみ）が「自由変形」、
  /// 2以上が「メッシュ変形」にあたる（同じ仕組みの分割数違い）。
  /// 設定/編集メニューの「自由変形・メッシュ変形」から開いたか（分割数を
  /// 選べるようにする。選択ツールの「自由変形」「メッシュ変形」は別々）。
  bool _meshDensityChoosable = false;

  /// The tool the free/mesh transform was opened from: キャンセル goes back
  /// to it while the selection is still there.
  DrawingTool? _toolBeforeMesh;

  void _openMeshTransformPanel({
    int density = 1,
    bool selectionOnly = false,
    bool chooseDensity = false,
  }) {
    // 選択レイヤーを選んでいる間は、絵を変形しない（どのレイヤーを変形するか
    // 見えないまま絵を書き換えない）。
    if (_editingSelection) {
      _showSelectionLayerNotice();
      return;
    }
    setState(() {
      _toolBeforeMesh = _currentTool;
      _closeAllOverlayPanels();
      _meshDensityChoosable = chooseDensity;
      _meshDensity = density;
      _meshInitialDensity = density;
      _meshSelectionOnly = selectionOnly;
      _meshRotateDeg = 0.0;
      _meshScaleValue = 1.0;
      _currentTool = DrawingTool.meshTransform;
    });
  }

  /// 自由変形・メッシュ変形の確定（コントロールパネルの「適用」ボタン）。
  /// 選択範囲の中を変形していたときは、選択範囲を変形した形のまま残して
  /// 選択ツールへ戻る（所有者の依頼、2026-12-06「範囲選択したあと変形適用
  /// しても選択範囲は消えずに保持しておいて下さい」。2026-12-02の「適用したら
  /// 選択を解除」を改めた）。
  void _applyMeshTransform() => setState(() {
    _meshCommitToken++;
    final back = _toolBeforeMesh;
    _toolBeforeMesh = null;
    _currentTool =
        _hasActiveSelection &&
            (back == DrawingTool.selectRect ||
                back == DrawingTool.selectLasso ||
                back == DrawingTool.selectMagicWand)
        ? back!
        : DrawingTool.pen;
  });

  /// 自由変形・メッシュ変形のキャンセル（コントロールパネルの「キャンセル」
  /// ボタン・閉じるボタン）。ワーププレビューは破棄され、レイヤーへは
  /// 何も反映されない。選択ツールから開いたときは、選択範囲を残したまま
  /// 選択ツールへ戻る（ペンへ戻すと、選択の窓も解除のボタンも無いまま
  /// 選択範囲が描く所を限っていた）。
  void _cancelMeshTransform() => setState(() {
    _meshCancelToken++;
    final back = _toolBeforeMesh;
    _toolBeforeMesh = null;
    _currentTool =
        _hasActiveSelection &&
            (back == DrawingTool.selectRect ||
                back == DrawingTool.selectLasso ||
                back == DrawingTool.selectMagicWand)
        ? back!
        : DrawingTool.pen;
  });

  /// 自由変形・メッシュ変形で、まだ適用していない変更があるか。スライダー
  /// （分割数・回転・拡大縮小）が開いたときの値から動いていれば変更あり。
  /// 格子点のドラッグは CanvasArea 側の格子点だけが知っているため、格子点
  /// が「四隅からの双線形補間で決まる正規格子」から外れていれば変更ありと
  /// みなす（回転・拡大縮小のスライダーは格子全体へアフィン変換をかける
  /// だけなので正規性は保たれ、分割数の変更は格子を作り直す。2本指での
  /// 回転・拡大縮小も格子点を直接動かすので変更ありになる）。
  /// ただし分割数1では格子点が四隅だけで、双線形補間の期待値が四隅そのもの
  /// になるため、隅だけのドラッグが下のループでは検出できない。元の格子は
  /// 矩形で、回転・拡大縮小のスライダーや2本指操作はアフィン変換のため
  /// 平行四辺形を保つ。そこで分割数1では対角線の和が一致する（平行四辺形
  /// 不変条件）かどうかで変更を判定する。
  bool get _meshHasUncommittedChanges {
    if (_meshDensity != _meshInitialDensity ||
        _meshRotateDeg != 0.0 ||
        _meshScaleValue != 1.0) {
      return true;
    }
    final area = _canvasAreaKey.currentState;
    final points = area?.meshControlPoints;
    final rows = area?.meshRows ?? 0;
    final cols = area?.meshCols ?? 0;
    // 格子がまだ作られていない（非同期の初期化待ち）間は、格子点を
    // ドラッグできていないので変更なし。
    if (points == null || rows < 1 || cols < 1) return false;
    if (points.length != (rows + 1) * (cols + 1)) return true;
    final topLeft = points.first;
    final topRight = points[cols];
    final bottomLeft = points[rows * (cols + 1)];
    final bottomRight = points.last;
    if (rows == 1 && cols == 1) {
      // 四隅だけの格子では下のループは常に一致するため、ここで判定する。
      // 隅を1つ動かすと、その移動量だけ対角線の和の差が出る（回転・拡大縮小
      // のアフィン変換では差は 0 のまま）。しきい値は下のループと同じ 0.5px。
      return ((topLeft + bottomRight) - (topRight + bottomLeft)).distance > 0.5;
    }
    for (var r = 0; r <= rows; r++) {
      for (var c = 0; c <= cols; c++) {
        final u = c / cols;
        final v = r / rows;
        final top = Offset.lerp(topLeft, topRight, u)!;
        final bottom = Offset.lerp(bottomLeft, bottomRight, u)!;
        final expected = Offset.lerp(top, bottom, v)!;
        // 浮動小数点の誤差（回転・拡大縮小の差分適用で生じる）は無視し、
        // 1pxに満たないずれは変更なしとする。
        if ((points[r * (cols + 1) + c] - expected).distance > 0.5) {
          return true;
        }
      }
    }
    return false;
  }

  /// メッシュ変形パネルの×（集中メニューの×とパネル見出しの×）。
  /// パネルは変形モードそのものなので「閉じるだけ」にはできない（閉じた
  /// ままモードが残ると、適用・キャンセルへ戻る手段がなくなる。再度開く
  /// と値が初期化されるため、閉じるだけにしても編集中の変形は失われる）。
  /// そのため×も破棄だが、変更があるときだけ確認を出し、変更がなければ
  /// そのまま破棄して閉じる。「キャンセル」ボタンは明示の破棄操作なので、
  /// こちらは確認なしで破棄する。
  Future<void> _closeMeshTransformPanel() async {
    if (_meshHasUncommittedChanges) {
      final l10n = AppLocalizations.of(context)!;
      final discard = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          insetPadding: dialogInsetPadding(ctx),
          title: messageText(l10n.meshTransformDiscardConfirmTitle),
          content: messageText(l10n.meshTransformDiscardConfirmBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              style: warningFilledButtonStyle(ctx),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.meshTransformDiscardConfirmAction),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    _cancelMeshTransform();
  }

  /// 太さ・不透明度の欄で変えた値を、ブラシの覚えにするか。ブラシで描いて
  /// いるとき（ペンのブラシ）だけ。消しゴム・ぼかし・指先・モザイク・定規・
  /// 投げ縄や、ペンのトーン・スタンプ・投げ縄塗りも同じ欄を使うが、そこで
  /// 変えた太さはそのツールに覚えさせる（消すために太くしても、選択中の
  /// ペンのブラシには影響しない）。
  bool get _remembersBrushValues =>
      _currentTool == DrawingTool.pen && _currentSubTool == PenSubTool.brush;

  void _setBrushSize(double value, {required bool remember}) {
    if (_remembersBrushValues) {
      context.read<BrushService>().updateCurrentBrushSize(
        value,
        remember: remember,
      );
    } else {
      setState(() => _toolBrushSizes[_brushControlTarget] = value);
      if (remember) {
        unawaited(
          context.read<SettingsService>().rememberToolThickness(
            _brushThicknessKey,
            value,
          ),
        );
      }
    }
  }

  void _setBrushOpacity(int value, {required bool remember}) {
    if (_remembersBrushValues) {
      context.read<BrushService>().updateCurrentBrushOpacity(
        value,
        remember: remember,
      );
    } else {
      setState(() => _toolBrushOpacities[_brushControlTarget] = value);
      if (remember) {
        unawaited(
          context.read<SettingsService>().rememberToolOpacity(
            _brushThicknessKey,
            value,
          ),
        );
      }
    }
  }

  /// ブラシサイズ／不透明度が描画結果に影響するツールかどうか。
  /// ペン・消しゴム・投げ縄塗り・指（ワープ）・定規（定規ガイド沿いの
  /// 描画にペンと同じブラシ設定を使う）・図形（線・四角形・円をペンの
  /// ブラシで描く。以前はこの行を隠していて、図形の線の太さを変えるには
  /// ペンへ持ち替える必要があった）が対象。
  /// 専用窓の中に太さ・不透明度（範囲・度合い）の行があるツール。
  /// 窓が表示されている間はドック下部の行を重ねて出さない。
  bool get _toolWindowHasBrushSlider => switch (_currentTool) {
    DrawingTool.eraser => _showEraserPanel,
    DrawingTool.lasso => _showFillPanel,
    DrawingTool.finger ||
    DrawingTool.blur ||
    DrawingTool.mosaic => _showBlurPanel,
    DrawingTool.shape => _showShapePanel,
    _ => false,
  };

  bool _usesBrushSize(DrawingTool tool) => switch (tool) {
    DrawingTool.pen ||
    DrawingTool.eraser ||
    DrawingTool.lasso ||
    DrawingTool.finger ||
    DrawingTool.blur ||
    DrawingTool.mosaic ||
    DrawingTool.ruler ||
    DrawingTool.shape => true,
    _ => false,
  };

  /// 定規ボタン（下部ツールバーからキャンバス上部
  /// バーの常設ボタンへ昇格）。定規パネルの開閉と定規ツールへの切替を
  /// 同時に行う（従来の下部ツールバー版と同じ挙動）。
  void _toggleRuler() {
    _toggleDesktopOrMobileDockPanel(CanvasDockPanel.ruler);
    if (_currentTool != DrawingTool.ruler) {
      setState(() => _currentTool = DrawingTool.ruler);
    }
  }

  /// オニオンスキンパネルの開閉（キャンバス上部
  /// バーの「設定/編集」メニューへ集約）。
  void _toggleOnionSkinPanel() =>
      _toggleDesktopOrMobileDockPanel(CanvasDockPanel.onionSkin);

  /// フィルターパネルの開閉（キャンバス上部バーの
  /// 「設定/編集」メニューへ集約）。
  void _toggleFilterPanel() {
    // 開くときは一覧から（前に選んだフィルターが残っていると、PCでは開いた
    // その場で調整の画面〔下の段にキャンセル・適用〕へ入り、一覧を一度も
    // 見られなかった。DISC149）。パネル自身も開いたときに選択を外すが、
    // それは次のフレームで、そのフレームの間に調整の画面へ切り替わっていた。
    if (!_desktopPanelVisible(canonicalCanvasDock(CanvasDockPanel.filter))) {
      context.read<FilterService>().clearCurrentFilter();
    }
    _toggleDesktopOrMobileDockPanel(CanvasDockPanel.filter);
  }

  void _toggleFilterColorEyedropper(FilterColorEyedropperTarget target) {
    setState(() {
      _filterColorEyedropperTarget = _filterColorEyedropperTarget == target
          ? null
          : target;
    });
  }

  Future<int?> _startBrushOutlineEyedropper() {
    final previous = _pendingBrushOutlineEyedropper;
    if (previous != null && !previous.isCompleted) previous.complete(null);
    final completer = Completer<int?>();
    setState(() {
      _pendingBrushOutlineEyedropper = completer;
      // Keep the unified panel mounted (offstage) while sampling, so its
      // editable brush sheet can return with the unsaved draft intact.
      _showBrushPanel = false;
    });
    return completer.future;
  }

  void _handleCanvasEyedropper(Color color) {
    final pendingBrushOutline = _pendingBrushOutlineEyedropper;
    if (pendingBrushOutline != null) {
      setState(() => _pendingBrushOutlineEyedropper = null);
      if (!pendingBrushOutline.isCompleted) {
        pendingBrushOutline.complete(color.toARGB32());
      }
      return;
    }
    final textTarget = _textColorEyedropperTarget;
    final pendingText = _pendingTextColorEyedropper;
    if (textTarget != null && pendingText != null) {
      setState(() {
        _textColorEyedropperTarget = null;
        _pendingTextColorEyedropper = null;
      });
      pendingText(color);
      return;
    }
    final target = _filterColorEyedropperTarget;
    if (target != null) {
      final filterService = context.read<FilterService>();
      final current = filterService.currentFilter;
      if (current != null) {
        switch (target) {
          case FilterColorEyedropperTarget.inkPool:
            filterService.updateFilterParams(
              current.id,
              inkPoolColor: color.toARGB32(),
            );
          case FilterColorEyedropperTarget.outline:
            filterService.updateFilterParams(
              current.id,
              outlineColor: color.toARGB32(),
            );
        }
      }
      setState(() => _filterColorEyedropperTarget = null);
      return;
    }
    context.read<BrushService>().setCurrentColor(color);
  }

  String _activeColorEyedropperHint(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_textColorEyedropperTarget != null) {
      return l10n.filterCanvasEyedropperTooltip;
    }
    return _filterColorEyedropperTarget == FilterColorEyedropperTarget.inkPool
        ? l10n.filterInkPoolEyedropperHint
        : l10n.filterOutlineEyedropperHint;
  }

  /// 背景切替（白/プロジェクト背景色 ⟷ 透過、
  /// キャンバス上部バーの「設定/編集」メニューへ集約）。
  void _toggleBackground() => setState(() {
    _canvasBackground = _canvasBackground == CanvasBackground.white
        ? CanvasBackground.transparent
        : CanvasBackground.white;
  });

  /// フレーム複数選択モードの切替（キャンバス上部
  /// バーの「設定/編集」メニューへ集約。大量処理実行時のフィルター
  /// 一括適用などに使用）。
  void _toggleFrameMultiSelect() => setState(() {
    _frameMultiSelectMode = !_frameMultiSelectMode;
    _selectedFrameIndices = {};
    _filterBulkFrames = null;
  });

  /// 画面端ダブルタップでのフレーム送り（フレーム一覧の開閉
  /// 状態と無関係に常時使える操作）。範囲外へは移動しない。
  void _goToNextFrame() {
    final projects = context.read<ProjectService>();
    final total = projects.frameCount(widget.projectId, _currentSceneId);
    // The next drawing: the held cells of this one show this same drawing.
    final next =
        _currentFrame +
        projects.frameHold(widget.projectId, _currentSceneId, _currentFrame);
    if (next >= total) return;
    setState(() => _currentFrame = next);
    _recordCanvasAutomation(
      'canvas.selectFrame',
      'Frame ${_currentFrame + 1}',
      args: {'frame': _currentFrame},
      changesFrame: true,
    );
  }

  void _goToPreviousFrame() {
    if (_currentFrame <= 0) return;
    setState(() => _currentFrame -= 1);
    _recordCanvasAutomation(
      'canvas.selectFrame',
      'Frame ${_currentFrame + 1}',
      args: {'frame': _currentFrame},
      changesFrame: true,
    );
  }

  void _showCustomAutomationManager() {
    final premium = context.read<PremiumService>();
    if (!premium.isFeatureAvailable(PremiumFeature.customAutomation)) {
      showPremiumBanner(context, feature: PremiumFeature.customAutomation);
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => CustomAutomationManagerSheet(
        surface: CustomAutomationSurface.canvas,
        onExecute: _executeCustomAutomation,
        onRecordingStarted: _showCustomAutomationRecordingOverlay,
        recordingStartFrame: _currentFrame,
        frameCount: context.read<ProjectService>().frameCount(
          widget.projectId,
          _currentSceneId,
        ),
      ),
    );
  }

  void _showCustomAutomationRecordingOverlay() {
    _customAutomationRecordingOverlay?.remove();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => Stack(
        children: [
          CustomAutomationRecordingStopButton(
            onStop: () {
              context.read<CustomAutomationService>().stopRecording();
              entry.remove();
              if (identical(_customAutomationRecordingOverlay, entry)) {
                _customAutomationRecordingOverlay = null;
              }
              _showCustomAutomationDraftReview();
            },
          ),
        ],
      ),
    );
    _customAutomationRecordingOverlay = entry;
    Overlay.of(context).insert(entry);
  }

  void _showCustomAutomationDraftReview() {
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => CustomAutomationDraftSheet(
        surface: CustomAutomationSurface.canvas,
        onResumeRecording: _showCustomAutomationRecordingOverlay,
      ),
    );
  }

  void _recordCanvasAutomation(
    String command,
    String label, {
    Map<String, Object?> args = const {},
    bool changesFrame = false,
  }) {
    context.read<CustomAutomationService>().recordStep(
      surface: CustomAutomationSurface.canvas,
      command: command,
      label: label,
      args: args,
      changesFrame: changesFrame,
      recordedFrame: _currentFrame,
    );
  }

  bool _customAutomationRunning = false;

  Future<void> _executeCustomAutomation(
    CustomAutomation automation,
    CustomAutomationExecutionScope scope,
    List<int>? targetFrames,
  ) async {
    if (!context.read<PremiumService>().isFeatureAvailable(
      PremiumFeature.customAutomation,
    )) {
      showPremiumBanner(context, feature: PremiumFeature.customAutomation);
      return;
    }
    if (_customAutomationRunning) return;
    _customAutomationRunning = true;
    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context)!;
    final progress = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        // 自動操作を待つ間も、無料会員の画面の上のバナーを隠さない。
        child: AdProcessingScope(
          child: AlertDialog(
            key: const ValueKey('custom-automation-progress'),
            title: Text(customAutomationDisplayName(l10n, automation.name)),
            content: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [CircularProgressIndicator()],
            ),
          ),
        ),
      ),
    );
    navigator.push(progress);
    try {
      await _executeSemanticAutomation(automation, scope, targetFrames);
    } catch (error) {
      final cause = error is CustomAutomationExecutionException
          ? error.cause
          : error;
      if (mounted && cause is LayerLockedException) {
        // A step changes the picture of a locked layer: say why, as the
        // canvas tools and the filter panel do.
        showLayerLockedNotice(context, opacity: cause.opacity);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.customAutomationExecutionFailed)),
        );
      }
    } finally {
      if (progress.isActive) navigator.removeRoute(progress);
      _customAutomationRunning = false;
    }
  }

  Future<void> _executeSemanticAutomation(
    CustomAutomation automation,
    CustomAutomationExecutionScope scope,
    List<int>? targetFrames,
  ) async {
    final activeLayerId = await CustomAutomationExecutor.executeCanvas(
      automation: automation,
      scope: scope,
      targetFrames: targetFrames,
      projectService: context.read<ProjectService>(),
      projectId: widget.projectId,
      sceneId: _currentSceneId,
      currentFrame: _currentFrame,
      currentLayerId: _currentLayerId,
      handleCanvasStateCommand: _executeSemanticCanvasStateCommand,
      layerName: _generatedLayerName,
      selection: _canvasSelectionMask,
    );
    if (activeLayerId != null && mounted) {
      setState(() => _currentLayerId = activeLayerId);
    }
  }

  /// The name of a layer a filter run by an automation adds, in the app's
  /// language (as the filter panel names it).
  String _generatedLayerName(String sourceName, FilterDef filter) =>
      generatedLayerName(AppLocalizations.of(context)!, sourceName, filter);

  Future<void> _executeSemanticCanvasStateCommand(
    String command,
    Map<String, Object?> args,
  ) {
    return _executeCanvasAutomationStep(
      CustomAutomationStep(
        id: 'semantic-runtime-$command',
        surface: CustomAutomationSurface.canvas,
        command: command,
        label: command,
        args: args,
        recordedFrame: _currentFrame,
      ),
      _currentFrame,
    );
  }

  Future<void> _executeCanvasAutomationStep(
    CustomAutomationStep step,
    int targetFrame,
  ) async {
    switch (step.command) {
      case 'canvas.tool':
        final toolName = step.args['tool'] as String?;
        if (toolName == null) throw StateError('Missing tool');
        final tool = DrawingTool.values
            .where((value) => value.name == toolName)
            .firstOrNull;
        if (tool == null) throw StateError('Unknown tool: $toolName');
        setState(() => _currentTool = tool);
      case 'canvas.brushSize':
        final value = (step.args['value'] as num?)?.toDouble();
        if (value == null) throw StateError('Missing brush size');
        // 再生で当てる太さは、そのブラシで覚えている値を書き換えない。
        _setBrushSize(value, remember: false);
      case 'canvas.brushOpacity':
        final value = (step.args['value'] as num?)?.round();
        if (value == null) throw StateError('Missing brush opacity');
        _setBrushOpacity(value.clamp(0, 100), remember: false);
      case 'canvas.toolStrength':
        final value = (step.args['value'] as num?)?.round();
        if (value == null) throw StateError('Missing tool strength');
        _setToolStrength(value, remember: false);
      case 'canvas.color':
        final argb = (step.args['argb'] as num?)?.toInt();
        if (argb == null) throw StateError('Missing color');
        final color = Color(argb);
        context.read<BrushService>().setCurrentColor(color);
      case 'canvas.filter':
      case 'canvas.filterApply':
        final rawSnapshot = step.args['filter'];
        if (rawSnapshot is! Map) throw StateError('Missing filter snapshot');
        final layerId = _currentLayerId;
        if (layerId == null) throw StateError('No active layer');
        final generatedLayerId = await RecordedFilterApplyService.apply(
          projectService: context.read<ProjectService>(),
          projectId: widget.projectId,
          sceneId: _currentSceneId,
          layerId: layerId,
          frameIndex: targetFrame,
          filterSnapshot: Map<String, Object?>.from(rawSnapshot),
          layerName: _generatedLayerName,
          selection: _canvasSelectionMask,
        );
        if (generatedLayerId != null && mounted) {
          setState(() => _currentLayerId = generatedLayerId);
        }
      case 'canvas.brightnessToAlpha':
        final layerId = _currentLayerId;
        if (layerId == null) throw StateError('No active layer');
        final projectService = context.read<ProjectService>();
        final layer = projectService
            .layersOf(widget.projectId, _currentSceneId, targetFrame)
            .where((value) => value.id == layerId)
            .firstOrNull;
        if (layer == null) throw StateError('No active layer');
        await projectService.applyBrightnessToAlpha(
          projectId: widget.projectId,
          sceneId: _currentSceneId,
          frameIndex: targetFrame,
          layerId: layerId,
          grayMode: step.args['grayMode'] == true,
          selection: _canvasSelectionMask,
        );
        if (mounted) setState(() {});
      case 'canvas.selectFrame':
        final frame = (step.args['frame'] as num?)?.round();
        if (frame == null) throw StateError('Missing frame');
        if (frame < 0 ||
            frame >=
                context.read<ProjectService>().frameCount(
                  widget.projectId,
                  _currentSceneId,
                )) {
          throw StateError('Frame is outside the current scene');
        }
        setState(() => _currentFrame = frame);
      default:
        throw StateError(
          'Unsupported Canvas automation command: ${step.command}',
        );
    }
  }

  Future<void> _runAutomationBlockedAction(VoidCallback action) async {
    final service = context.read<CustomAutomationService>();
    if (!service.isRecording) {
      action();
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final stop = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.customAutomationStopConfirmTitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.customAutomationStopConfirmStop),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.customAutomationStopConfirmContinue),
          ),
        ],
      ),
    );
    if (stop != true || !mounted) return;
    service.cancelDraft();
    _customAutomationRecordingOverlay?.remove();
    _customAutomationRecordingOverlay = null;
    action();
  }

  /// キャンバス上部バーの「設定/編集」メニュー（
  /// 背景色・オニオンスキン・フィルター・フレーム範囲選択を集約）。
  void _showEditMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // 項目が多いので、通知の帯の下に出し、つまみで高さを変え、×・一番上から
    // さらに下へ引く操作で閉じられるシートにする（以前は画面いっぱいに伸びて
    // 最初の見出しが通知の帯に重なり、つまみも閉じるボタンも無かった）。
    showTallSheet(
      context: context,
      title: l10n.canvasSettingsMenuTooltip,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 項目は「表示」「編集」「自動化と入力」の3つにまとめ、見出しを
          // 付ける（以前は12項目を1列に並べていて、探す所が分からなかった）。
          // 表示の中はよく使う順（オニオンスキン・資料ウィンドウが先）。
          // 書き出しへはキャンバスからも行ける（以前はタイムライン・作品の
          // 詳細・一覧からだけだった）。
          ListTile(
            key: const ValueKey('canvasEditMenuExport'),
            leading: const Icon(Icons.file_download_outlined),
            title: wordsText(context, l10n.exportScreenTitle),
            subtitle: wordsText(context, l10n.canvasEditMenuExportSubtitle),
            onTap: () {
              Navigator.pop(ctx);
              context.push('/export/${widget.projectId}');
            },
          ),
          _editMenuGroupLabel(ctx, l10n.canvasEditMenuGroupView, first: false),
          ListTile(
            leading: const OnionSkinIcon(),
            title: wordsText(context, l10n.onionSkinTitle),
            subtitle: wordsText(context, l10n.canvasEditMenuOnionSkinSubtitle),
            onTap: () {
              Navigator.pop(ctx);
              _toggleOnionSkinPanel();
            },
          ),
          ListTile(
            leading: Icon(
              _showReferenceWindow
                  ? Icons.dashboard_customize
                  : Icons.dashboard_customize_outlined,
            ),
            title: wordsText(context, l10n.canvasEditMenuReferenceWindow),
            subtitle: isWideScreen(context)
                ? null
                : wordsText(
                    context,
                    l10n.canvasEditMenuReferenceWindowSubtitle,
                  ),
            onTap: () {
              Navigator.pop(ctx);
              _setDesktopPanelVisible(
                CanvasDockPanel.reference,
                !_showReferenceWindow,
              );
            },
          ),
          // キャンバスプレビュー（ナビゲーター）：PC/DeXモードはドックの窓、
          // スマホは動かせる小窓（所有者の判断、2026-11-27）。
          ListTile(
            key: const ValueKey('canvasEditMenuPreviewNavigator'),
            leading: Icon(
              _showCanvasPreviewPanel ? Icons.map : Icons.map_outlined,
            ),
            title: wordsText(context, l10n.canvasEditMenuPreviewNavigator),
            subtitle: wordsText(
              context,
              l10n.canvasEditMenuPreviewNavigatorSubtitle,
            ),
            onTap: () {
              Navigator.pop(ctx);
              _setDesktopPanelVisible(
                CanvasDockPanel.canvasPreview,
                !_showCanvasPreviewPanel,
              );
            },
          ),
          // 表示だけの上下反転（所有者の判断、2026-12-06「キャンバスモード上部の
          // 上下反転は不要かもしれませんね」→設定/編集メニューへ移す）。左右の
          // 反転はよく使うので上部バーに残す。切り替えてもメニューは閉じない
          // （メニューは別のルートなので、この行だけ作り直す）。
          // 名前の語がスイッチの横に入らない幅（仏語の文字2倍・320px）では
          // スイッチを名前の下へ回す（[SheetSwitchRow]。横に並べると
          // 「l’affichag / e」と語の途中で折れた）。
          StatefulBuilder(
            builder: (ctx, setMenuState) => SheetSwitchRow(
              tileKey: const ValueKey('canvasEditMenuViewFlipVertical'),
              secondary: const RotatedBox(
                quarterTurns: 1,
                child: Icon(Icons.flip),
              ),
              title: l10n.canvasViewFlipVertical,
              value: _viewFlipVertical,
              onChanged: (_) {
                _toggleViewFlip(horizontal: false);
                setMenuState(() {});
              },
            ),
          ),
          ListTile(
            leading: Icon(
              _canvasBackground == CanvasBackground.white
                  ? Icons.check_box_outline_blank
                  : Icons.grid_4x4,
            ),
            title: wordsText(context, l10n.canvasEditMenuBackgroundToggle),
            subtitle: wordsText(
              context,
              _canvasBackground == CanvasBackground.white
                  ? l10n.canvasEditMenuBackgroundCurrentColor
                  : l10n.canvasEditMenuBackgroundCurrentTransparent,
            ),
            onTap: () {
              _toggleBackground();
              Navigator.pop(ctx);
            },
          ),
          // 背景色変更（プロジェクト作成時と同じ選択肢）
          ListTile(
            leading: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Color(
                  context
                          .read<ProjectService>()
                          .projects
                          .where((p) => p.id == widget.projectId)
                          .firstOrNull
                          ?.backgroundColor ??
                      0xFFFFFFFF,
                ),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            ),
            title: wordsText(context, l10n.newProjectBackgroundColorLabel),
            // While the canvas shows transparency the colour does not
            // show on it (U24): say so, and that the export uses it.
            subtitle: wordsText(
              context,
              _canvasBackground == CanvasBackground.transparent
                  ? l10n.canvasBackgroundColorHiddenWhileTransparent
                  : l10n.canvasBackgroundColorChoices,
            ),
            onTap: () {
              Navigator.pop(ctx);
              _showBackgroundColorPicker(context);
            },
          ),
          // 選んだ表示がその場で見えるよう、この行だけ作り直す（メニューは
          // キャンバスの画面とは別のルートなので、画面のsetStateでは
          // 作り直されず、選ぶ前の表示のままだった）。
          StatefulBuilder(
            builder: (ctx, setMenuState) {
              final labels = {
                AutofillCheckMode.normal: l10n.canvasAutofillCheckNormal,
                AutofillCheckMode.partSeparation: l10n.canvasAutofillCheckParts,
                AutofillCheckMode.silhouette:
                    l10n.canvasAutofillCheckSilhouette,
              };
              void choose(AutofillCheckMode? mode) {
                if (mode == null) return;
                setState(() => _autofillCheckMode = mode);
                setMenuState(() {});
              }

              final icon = Icon(
                _autofillCheckMode == AutofillCheckMode.normal
                    ? Icons.visibility_outlined
                    : _autofillCheckMode == AutofillCheckMode.partSeparation
                    ? Icons.palette_outlined
                    : Icons.contrast,
              );
              final title = wordsText(context, l10n.canvasAutofillCheckView);
              return LayoutBuilder(
                builder: (ctx, constraints) {
                  // 選択肢は、項目名の右に入るときだけ右のドロップダウンに
                  // する（長い言語・大きな文字で右に置くと、行の幅をすべて
                  // 使って行が描けなかった）。
                  final style = Theme.of(ctx).textTheme.titleMedium;
                  final scaler = MediaQuery.textScalerOf(ctx);
                  var widest = 0.0;
                  for (final label in labels.values) {
                    final painter = TextPainter(
                      text: TextSpan(text: label, style: style),
                      textDirection: Directionality.of(ctx),
                      textScaler: scaler,
                    )..layout();
                    if (painter.width > widest) widest = painter.width;
                    painter.dispose();
                  }
                  // 項目名の、折り返せないいちばん広い語（右に置くと項目名の
                  // 欄が狭くなり、西語で「Vista de com / probación」と語の
                  // 途中で折れた）。韓国語の語は、描く文と同じくつないで測る。
                  final titlePainter = TextPainter(
                    text: KeepTogetherText(
                      l10n.canvasAutofillCheckView,
                      keep: koreanWordParts(l10n.canvasAutofillCheckView),
                    ).joinedSpan(style ?? const TextStyle()),
                    textDirection: Directionality.of(ctx),
                    textScaler: scaler,
                  )..layout();
                  final titleWord = widestUnbreakableWidth(
                    titlePainter,
                    reported: titlePainter.minIntrinsicWidth,
                  );
                  titlePainter.dispose();
                  // 選択肢の幅（▼を含む）＋先頭のアイコン・余白・項目名に
                  // 残したい最小の幅（語が途中で折れない幅）。
                  final fitsBeside =
                      widest +
                          32 +
                          56 +
                          32 +
                          math.max(scaler.scale(96), titleWord) <=
                      constraints.maxWidth;
                  if (fitsBeside) {
                    return ListTile(
                      leading: icon,
                      title: title,
                      trailing: DropdownButton<AutofillCheckMode>(
                        value: _autofillCheckMode,
                        underline: const SizedBox.shrink(),
                        items: [
                          for (final entry in labels.entries)
                            DropdownMenuItem(
                              value: entry.key,
                              child: wordsText(context, entry.value),
                            ),
                        ],
                        onChanged: choose,
                      ),
                    );
                  }
                  // 入らないときは、選択肢を項目名の下に1つずつ並べる
                  // （ドロップダウンを下の行に置くと、選択肢も選んだ値も
                  // 1行の高さに収められ、折り返した文字の2行目が切れた）。
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(leading: icon, title: title),
                      RadioGroup<AutofillCheckMode>(
                        groupValue: _autofillCheckMode,
                        onChanged: choose,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final entry in labels.entries)
                              RadioListTile<AutofillCheckMode>(
                                value: entry.key,
                                title: wordsText(context, entry.value),
                                contentPadding:
                                    const EdgeInsetsDirectional.only(
                                      start: 56,
                                      end: 16,
                                    ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
          _editMenuGroupLabel(ctx, l10n.canvasEditMenuGroupEdit, first: false),
          ListTile(
            key: const ValueKey('canvasEditMenuFilter'),
            leading: const FilterSparkleIcon(),
            title: wordsText(context, l10n.filterPanelTitle),
            subtitle: wordsText(context, l10n.canvasEditMenuFilterSubtitle),
            onTap: () {
              Navigator.pop(ctx);
              _toggleFilterPanel();
            },
          ),
          // 色調調整。彩度・明度・コントラストを
          // ライブプレビューで調整し、そのまま適用するか、描画/演出
          // フィルターへ新規フィルターとして追加できる。
          // ツールバーのブラシの設定（tune）と見分け、PCのドックの
          // 「色調整」の窓と同じ印にする。
          ListTile(
            leading: const Icon(Icons.color_lens_outlined),
            title: wordsText(context, l10n.canvasColorAdjustMenuTitle),
            onTap: () {
              Navigator.pop(ctx);
              _toggleDesktopOrMobileDockPanel(CanvasDockPanel.colorAdjust);
            },
          ),
          // レイヤー全体の自由変形・メッシュ変形。
          // 範囲選択の変形と異なり、選択範囲なしで現在レイヤー全体を
          // 自由に動かせる。
          ListTile(
            leading: const Icon(Icons.crop_free),
            title: wordsText(context, l10n.canvasEditMenuMeshTransform),
            subtitle: wordsText(
              context,
              l10n.canvasEditMenuMeshTransformSubtitle,
            ),
            onTap: () {
              Navigator.pop(ctx);
              _openMeshTransformPanel(chooseDensity: true);
            },
          ),
          ListTile(
            leading: Icon(
              _frameMultiSelectMode ? Icons.checklist_rtl : Icons.checklist,
            ),
            title: wordsText(context, l10n.canvasEditMenuFrameMultiSelect),
            subtitle: wordsText(
              context,
              l10n.canvasEditMenuFrameMultiSelectSubtitle,
            ),
            onTap: () {
              _toggleFrameMultiSelect();
              Navigator.pop(ctx);
            },
          ),
          // このフレームの絵の全消し。PCは上部バーの反転ボタンの隣にも
          // あり、スマホは上部バーを詰めないようここから使う。押すと
          // 確認ダイアログが出る（対象と残るものはその文面で伝える）。
          ListTile(
            key: const ValueKey('canvasEditMenuClearFrame'),
            leading: const ClearDrawingIcon(),
            title: wordsText(context, l10n.canvasClearFrame),
            onTap: () {
              Navigator.pop(ctx);
              _confirmClearFrame();
            },
          ),
          _editMenuGroupLabel(
            ctx,
            l10n.canvasEditMenuGroupAutomation,
            first: false,
          ),
          ListTile(
            leading: const Icon(Icons.auto_fix_high_outlined),
            title: wordsText(context, l10n.canvasEditMenuAutofillPresets),
            subtitle: wordsText(
              context,
              l10n.canvasEditMenuAutofillPresetsSubtitle,
            ),
            onTap: () {
              Navigator.pop(ctx);
              _runAutomationBlockedAction(
                () => context.push('/autofill-presets'),
              );
            },
          ),
          ListTile(
            leading: Icon(
              Icons.playlist_play,
              color:
                  context.read<PremiumService>().isFeatureAvailable(
                    PremiumFeature.customAutomation,
                  )
                  ? null
                  : Theme.of(context).colorScheme.outline,
            ),
            // 鍵の印は、項目名の横に置くと語の途中で折れる幅では項目名の
            // 下へ回す（行の右に置いたままだと、仏語・360px・文字2倍で
            // 「Automatisation / s」と折れた）。
            title:
                context.read<PremiumService>().isFeatureAvailable(
                  PremiumFeature.customAutomation,
                )
                ? wordsText(context, l10n.customAutomationTitle)
                : ActionBesideOrBelow(
                    gap: 16,
                    text: wordsText(context, l10n.customAutomationTitle),
                    action: Icon(
                      Icons.lock_outline,
                      size: 18,
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
                  ),
            onTap: () {
              Navigator.pop(ctx);
              _showCustomAutomationManager();
            },
          ),
          // 筆圧カーブ設定画面（/settings/pen）を、設定画面だけでなくここ
          // からも開けるようにする（設定値自体はアプリ内共通の1箇所の
          // ため、どちらから開いても同じ値を編集することになる）。
          ListTile(
            leading: const Icon(Icons.gesture),
            title: wordsText(context, l10n.canvasEditMenuPressureCurve),
            subtitle: wordsText(
              context,
              l10n.canvasEditMenuPressureCurveSubtitle,
            ),
            onTap: () {
              Navigator.pop(ctx);
              _runAutomationBlockedAction(() => context.push('/settings/pen'));
            },
          ),
          // メイキングの記録の入切（作品詳細と同じ設定）。メニューは
          // キャンバスとは別のルートなので、ここで設定を見て作り直す。
          Builder(
            builder: (ctx) {
              final recording = ctx.select<ProjectService, bool>(
                (projects) =>
                    projects.projects
                        .where((p) => p.id == widget.projectId)
                        .firstOrNull
                        ?.makingEnabled ??
                    false,
              );
              return SwitchListTile(
                key: const Key('canvasEditMenuMakingSwitch'),
                secondary: const Icon(Icons.movie_outlined),
                title: wordsText(context, MakingStrings.recordProject(ctx)),
                value: recording,
                onChanged: (value) => ctx
                    .read<ProjectService>()
                    .setMakingEnabled(widget.projectId, value),
              );
            },
          ),
        ],
      ),
    );
  }

  /// 設定/編集メニューのまとまりの見出し。項目名の始まり（先頭の印の右）に
  /// そろえた小さい見出しで、2つ目からは上に区切りの線を引く。
  Widget _editMenuGroupLabel(
    BuildContext context,
    String label, {
    required bool first,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      header: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!first) const Divider(height: 17, indent: 16, endIndent: 16),
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(56, first ? 16 : 8, 16, 4),
            child: Text(
              label,
              style: localizedHeadingStyle(
                context,
                TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // フレーム複数選択モード（大量処理実行時のフィルター一括適用）
  bool _frameMultiSelectMode = false;
  Set<int> _selectedFrameIndices = {};
  // nullなら現在フレームのみへ適用、非nullなら選択中の全フレームへ一括適用
  Set<int>? _filterBulkFrames;
  Ruler? _activeRuler;

  // キャンバス背景（白 / 透過）
  CanvasBackground _canvasBackground = CanvasBackground.white;

  // 図形ツール：現在選択中の種別（OFF/線/四角形/円）
  ShapeKind _shapeKind = ShapeKind.off;

  // オニオンスキンの入切・枚数は、同じ作品の間はキャンバスの画面が作り直されても
  // （タイムラインへ行って戻る・PCとスマホの表示の切り替え）保つ。アプリを
  // 閉じるまでの覚えで、保存はしない。
  static final Map<String, OnionSkinSettings> _onionSkinMemory = {};
  OnionSkinSettings get _onionSkinSettings =>
      _onionSkinMemory[widget.projectId] ?? const OnionSkinSettings();
  set _onionSkinSettings(OnionSkinSettings value) =>
      _onionSkinMemory[widget.projectId] = value;
  QualityLevel? _lastQualityLevel;
  PerformanceService? _perf;

  /// The layer being drawn on, per work, kept while the app runs: the canvas
  /// screen is made anew after a trip to the timeline (go()), and the chosen
  /// layer used to go back to the top one, so the next stroke went into a
  /// layer the user had not chosen.
  static final Map<String, ({String? id, int position})> _layerMemory = {};

  String? get _currentLayerId => _layerMemory[widget.projectId]?.id;
  set _currentLayerId(String? value) => _layerMemory[widget.projectId] = (
    id: value,
    position: _currentLayerPosition,
  );

  /// Where [_currentLayerId] was in the frame's layer list (from the top):
  /// when a frame does not have that layer, the one at this place is used.
  int get _currentLayerPosition =>
      _layerMemory[widget.projectId]?.position ?? 0;
  set _currentLayerPosition(int value) =>
      _layerMemory[widget.projectId] = (id: _currentLayerId, position: value);
  // dispose()内でcontext.read<T>()を呼ぶと、画面が他のウィジェットツリーの
  // 一括破棄に巻き込まれた際（例：GoRouterのgo()によるスタック置き換えで
  // 前の画面がまとめて破棄されるケース）に「破棄済みウィジェットの祖先を
  // 参照できない」例外になることがある。didChangeDependencies内（要素が
  // まだ確実にアクティブ）で取得して保持しておき、dispose()ではこちらを
  // 使う。
  ProjectService? _projectServiceForDispose;
  // フレーム一覧の折りたたみ状態（描画領域を広げるため
  // 任意のタイミングで開閉できるようにする）。
  bool _showFrameStrip = true;
  // ツールバーの折りたたみ状態（同上。スマホの小さな画面でも描画領域を
  // 最大限確保できるようにする）。
  bool _showToolbar = true;
  // 直前に畳み状態を合わせた向き（true=横向き）。向きが変わるたび、
  // その向きで保存した開閉状態へ合わせる（初回は開く。ただし高さ
  // 500px未満の横向きスマホでは、保存が無ければフレーム一覧を自動で
  // 畳んで描画領域を広げる。矢印で開けばその状態が保存され、次回も
  // 維持される）。
  bool? _barOrientationLandscape;

  void _toggleToolbar() {
    setState(() => _showToolbar = !_showToolbar);
    if (!isWideScreen(context, listen: false)) {
      final size = MediaQuery.sizeOf(context);
      context.read<SettingsService>().setCanvasToolbarOpen(
        landscape: size.width > size.height,
        open: _showToolbar,
      );
    }
  }

  void _toggleFrameStrip() {
    setState(() => _showFrameStrip = !_showFrameStrip);
    if (!isWideScreen(context, listen: false)) {
      final size = MediaQuery.sizeOf(context);
      context.read<SettingsService>().setCanvasFrameStripOpen(
        landscape: size.width > size.height,
        open: _showFrameStrip,
      );
    }
  }

  bool _workTrackingStarted = false;
  int? _workTrackingLease;
  bool _missingMaterialChecked = false;
  // PC/DeXモードでブラシ・カラーピッカーのドッキングパネルを自動で開いた
  // かどうか（1セッション1回のみ。ユーザーが手動で閉じた後に毎回また
  // 開き直されると邪魔になるため）。
  bool _autoOpenedDesktopPanels = false;
  // キャンバスを初めて開いたときの案内（ブラシと色の選び方）を出すかを
  // 確かめたか（この画面の生存中1回のみ。端末への記録は初回の吹き出しと
  // 同じFirstUseTooltipService）。
  bool _firstPanelsHintChecked = false;
  // ウィンドウ高さ 800px 未満の推奨表示をこの画面で出したか
  // （この画面の生存中1回のみ）。
  bool _shortWindowNoticeShown = false;
  // 直前の表示がPC/DeXモードだったか（向きが変わって切り替わったかを見る）。
  bool? _lastLayoutWasWide;
  // スマホ表示へ移るときに閉じたドックのパネル（PC/DeXモードへ戻ったら開く）。
  Set<CanvasDockPanel>? _panelsBeforePhoneLayout;

  Set<CanvasDockPanel> _openDockPanels() => {
    for (final panel in CanvasDockPanel.values)
      if (_desktopPanelVisible(panel)) panel,
  };

  void _setDockPanels(Set<CanvasDockPanel> panels) {
    final canonical = panels.map(canonicalCanvasDock).toSet();
    _showBrushPanel = false;
    _showColorPicker = panels.contains(CanvasDockPanel.colorPicker);
    _showLayerPanel = panels.contains(CanvasDockPanel.layer);
    _showTonePanel = false;
    _showStampPanel = false;
    _showPenSubToolPanel = canonical.contains(CanvasDockPanel.penSubTool);
    _showBrushParamsPanel = panels.contains(CanvasDockPanel.brushParams);
    _showEraserPanel = panels.contains(CanvasDockPanel.eraser);
    _showFillPanel = canonical.contains(CanvasDockPanel.fill);
    _showSelectionPanel = panels.contains(CanvasDockPanel.selection);
    _showTransformPanel = panels.contains(CanvasDockPanel.transform);
    _showBlurPanel = panels.contains(CanvasDockPanel.blur);
    _showShapePanel = panels.contains(CanvasDockPanel.shape);
    _showTextPanel = panels.contains(CanvasDockPanel.text);
    _showOnionSkinPanel = panels.contains(CanvasDockPanel.onionSkin);
    _showRulerPanel = panels.contains(CanvasDockPanel.ruler);
    _showFilterPanel = panels.contains(CanvasDockPanel.filter);
    _showQuickToolPanel = panels.contains(CanvasDockPanel.quickTool);
    _showColorAdjustPanel = panels.contains(CanvasDockPanel.colorAdjust);
    _showCanvasPreviewPanel = panels.contains(CanvasDockPanel.canvasPreview);
    _showReferenceWindow = panels.contains(CanvasDockPanel.reference);
  }

  /// 左ドックを現在のツールの配置へ切り替える。右ドックはユーザー共通の
  /// 1設定（defaultDockedPanelsの右側分）のまま変えない。フィルター・
  /// 色調調整はドックではなくポップアップなので、開閉は触らない。
  void _applyToolDockLayout(SettingsService settings) {
    _appliedDockToolKey = _dockToolKey;
    // ツール切替で左ドックが丸ごと入れ替わる。フィルター・色調の窓が
    // 消える場合は、未確定プレビューを残さない。
    final layout0 = settings.leftDockLayoutForTool(_dockToolKey);
    if (_showFilterPanel && !layout0.visible.contains(CanvasDockPanel.filter)) {
      _filterCanvasPreview?.dispose();
      _filterCanvasPreview = null;
      _filterColorEyedropperTarget = null;
    }
    if (_showColorAdjustPanel &&
        !layout0.visible.contains(CanvasDockPanel.colorAdjust)) {
      _colorAdjustCanvasPreview?.dispose();
      _colorAdjustCanvasPreview = null;
    }
    final layout = settings.leftDockLayoutForTool(_dockToolKey);
    final rightOrder = settings.rightDockOrder.toSet();
    for (final panel in CanvasDockPanel.values) {
      final canonical = canonicalCanvasDock(panel);
      if (rightOrder.contains(canonical)) {
        _setPanelVisibleFlag(
          canonical,
          settings.defaultDockedPanels.contains(canonical),
        );
      } else if (layout.order.contains(canonical)) {
        _setPanelVisibleFlag(canonical, layout.visible.contains(canonical));
      }
    }
  }

  void _setPanelVisibleFlag(CanvasDockPanel p, bool visible) {
    switch (p) {
      case CanvasDockPanel.brush:
        _showBrushPanel = visible;
      case CanvasDockPanel.colorPicker:
        _showColorPicker = visible;
      case CanvasDockPanel.layer:
        _showLayerPanel = visible;
      case CanvasDockPanel.tone:
        _showTonePanel = visible;
      case CanvasDockPanel.stamp:
        _showStampPanel = visible;
      case CanvasDockPanel.penSubTool:
        _showPenSubToolPanel = visible;
      case CanvasDockPanel.brushParams:
        _showBrushParamsPanel = visible;
      case CanvasDockPanel.bucket:
        _showFillPanel = visible;
      case CanvasDockPanel.eraser:
        _showEraserPanel = visible;
      case CanvasDockPanel.fill:
        _showFillPanel = visible;
      case CanvasDockPanel.selection:
        _showSelectionPanel = visible;
      case CanvasDockPanel.transform:
        _showTransformPanel = visible;
      case CanvasDockPanel.blur:
        _showBlurPanel = visible;
      case CanvasDockPanel.shape:
        _showShapePanel = visible;
      case CanvasDockPanel.text:
        _showTextPanel = visible;
      case CanvasDockPanel.onionSkin:
        _showOnionSkinPanel = visible;
      case CanvasDockPanel.ruler:
        _showRulerPanel = visible;
      case CanvasDockPanel.filter:
        _showFilterPanel = visible;
      case CanvasDockPanel.quickTool:
        _showQuickToolPanel = visible;
      case CanvasDockPanel.colorAdjust:
        _showColorAdjustPanel = visible;
      case CanvasDockPanel.canvasPreview:
        _showCanvasPreviewPanel = visible;
      case CanvasDockPanel.reference:
        _showReferenceWindow = visible;
    }
  }

  @override
  void initState() {
    super.initState();
    final projects = context.read<ProjectService>()
      // Before anything reads the work (see readTilesNow).
      ..readTilesNow(widget.projectId);
    final sceneId = _currentSceneId;
    final total = projects.frameCount(widget.projectId, sceneId);
    if (total > 0 &&
        (widget.initialSceneId == null || widget.initialSceneId == sceneId)) {
      _currentFrame = widget.initialFrame.clamp(0, total - 1);
      if (projects.isHeldCell(widget.projectId, sceneId, _currentFrame)) {
        _openedAtHeldCell = (sceneId: sceneId, frame: _currentFrame);
      }
    }
    _autoLineartEditor.addListener(_onAutoLineartEditorChanged);
    // 描画に作業領域を広く使えるよう、既定でAndroid標準の
    // ナビゲーションバーを最小化する。
    ImmersiveMode.enterWorkspace();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 使っているブラシの太さ・不透明度を欄へ写す（初回。その後の変化は
    // buildのselectが受け取って合わせる）。
    final brush = context.read<BrushService>().currentBrush;
    if (brush != null) {
      _brushSize = brush.size;
      _brushOpacity = brush.opacity;
    }
    // PC/DeXモード（広い画面）では、初回表示時にワークスペース設定
    // （設定＞ワークスペース＞PCモード版で既定で開くパネル）で選ばれている
    // パネルをまとめて自動でドッキング表示する。1セッション1回のみで、
    // 閉じた後にまた自動で開き直されると邪魔になるため、手動で閉じた後は
    // 再度自動では開かない。いずれも独立して閉じられる
    // （_closeAllOverlayPanelsもPC/DeXモードではこれらを対象外にしている）。
    final wide = isWideScreen(context);
    // フレーム一覧・ツールバーの畳み状態を向き別の保存値へ合わせる
    // （入場時と回転時。PC表示では触らない）。
    final barSize = MediaQuery.sizeOf(context);
    final barLandscape = barSize.width > barSize.height;
    if (_barOrientationLandscape != barLandscape) {
      _barOrientationLandscape = barLandscape;
      if (!wide) {
        final settings = context.read<SettingsService>();
        _showFrameStrip =
            settings.canvasFrameStripOpen(landscape: barLandscape) ??
            !(barLandscape && barSize.height < 500);
        _showToolbar =
            settings.canvasToolbarOpen(landscape: barLandscape) ?? true;
      }
    }
    if (!_autoOpenedDesktopPanels && wide) {
      _autoOpenedDesktopPanels = true;
      _applyDesktopDockVisibilityPreferences();
    }
    // 初めてキャンバスを開くときは、ブラシと色の選び方の案内を一度だけ
    // 出す。スマホではパネルを何も開かない（開くとキャンバスが隠れ、
    // 新しい作品を作った直後に紙が見えなかった）。PC/DeXではワークスペース
    // 設定の既定でドックが開いている。初回判定はSettingsService.
    // isFirstLaunchではなく初回の吹き出しの記録を使う（isFirstLaunchは
    // ホームのチュートリアルが消費する）。
    if (!_firstPanelsHintChecked) {
      _firstPanelsHintChecked = true;
      _maybeShowFirstCanvasHint(wide);
    }
    // ウィンドウが短い（高さ 800px 未満）ときは、一度だけ高くすることを
    // おすすめする注記を出す。1280×720 でタイムラインバーが下端で切れた
    // という報告の対策。ウィンドウのリサイズでも MediaQuery の変化で
    // ここが呼ばれるので、そのときも一度だけ出す。窓の大きさを変えられる
    // PC/DeXの作業画面だけ（スマホは高さ800px未満が普通で、変えられない）。
    if (wide &&
        !_shortWindowNoticeShown &&
        MediaQuery.sizeOf(context).height < 800) {
      _shortWindowNoticeShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.windowHeightRecommendation,
            ),
            duration: const Duration(seconds: 5),
            // 下端に張り付くとフレームストリップを覆うので、その上へ
            // 浮かせる。
            behavior: SnackBarBehavior.floating,
            margin: EdgeInsets.fromLTRB(
              // 広い画面でも横いっぱいに伸ばさず、中央に560pxまで。
              ((MediaQuery.sizeOf(context).width - 560) / 2).clamp(
                16.0,
                double.infinity,
              ),
              0,
              ((MediaQuery.sizeOf(context).width - 560) / 2).clamp(
                16.0,
                double.infinity,
              ),
              FrameStripWidget.desktopHeight + 16,
            ),
          ),
        );
      });
    }
    // 自動判定で画面の向きが変わり、PC/DeXモードとスマホ表示が入れ替わった
    // とき：スマホ表示へ移るときはドックのパネルを閉じ（スマホは全パネルを
    // 閉じた状態が基本。開いたままだと浮かぶパネルが重なってキャンバスを
    // 覆った）、PC/DeXモードへ戻ったら同じパネルをまた開く。
    final wasWide = _lastLayoutWasWide;
    _lastLayoutWasWide = wide;
    if (wasWide == true && !wide) {
      _panelsBeforePhoneLayout = _openDockPanels();
      _setDockPanels(const {});
      // The view was placed for the canvas between the PC docks; on the
      // phone it starts from the whole picture again (the owner's choice,
      // 2026-11-27).
      _navigatorViewRequest = CanvasViewRequest(
        (_navigatorViewRequest?.serial ?? 0) + 1,
        CanvasViewAction.fit,
      );
    } else if (wasWide == false && wide && _panelsBeforePhoneLayout != null) {
      _setDockPanels(_panelsBeforePhoneLayout!);
      _panelsBeforePhoneLayout = null;
    }
    _projectServiceForDispose = context.read<ProjectService>();
    context.read<UndoManager>().selectProject(widget.projectId);
    // PerformanceServiceをlistenerで監視（依存差し替えに対応）
    final newPerf = context.read<PerformanceService>();
    if (newPerf != _perf) {
      _perf?.removeListener(_onPerfChanged);
      _perf = newPerf;
      _perf!.addListener(_onPerfChanged);
      _syncOnionFromPerf();
    }
    // 制作時間カウント（描画モードのみカウント）
    if (!_workTrackingStarted) {
      _workTrackingStarted = true;
      _workTrackingLease = context.read<ProjectService>().beginWorkTracking(
        widget.projectId,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        settleOpenedWork(
          context,
          widget.projectId,
          saveEntry: 'quickSave',
          onRestored: () => setState(() => _canvasContentRevision++),
        );
      });
    }
    // 不足素材の検出（プロジェクトを開いた際に参照先の素材が
    // 見つからない場合は「不足素材があります」と表示。「再検索」で再確認）
    if (!_missingMaterialChecked) {
      _missingMaterialChecked = true;
      final materialService = context.read<MaterialService>();
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _checkMissingMaterials(materialService),
      );
    }
  }

  /// 初めてキャンバスを開くときの案内の記録。初回の吹き出しと同じ記録に
  /// 入れるので、設定の「機能の説明をもう一度表示」でまた出る。
  static const _canvasPanelsFirstUseKey = 'canvas_first_panels';

  /// 初めてキャンバスを開くときの案内。一度だけ出す（2回目以降は出さない）。
  /// パネルは開かない：スマホはどのパネルも閉じたまま始まり（ブラシと色の
  /// パネルを2つ重ねて開くと、新しい作品のキャンバスがほとんど隠れた）、
  /// 案内はツールバーのどこでブラシと色を選ぶかだけを伝える。PC/DeXの
  /// ドックはワークスペース設定のとおりに開く。
  void _maybeShowFirstCanvasHint(bool wide) {
    final firstUse = context.read<FirstUseTooltipService>();
    if (firstUse.hasSeen(_canvasPanelsFirstUseKey)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // 記録は組み立ての後に付ける。markSeenはすぐ聞き手へ知らせるので、
      // didChangeDependencies（組み立ての途中）から呼ぶと、記録を見ている
      // 部品の作り直しが組み立ての途中に起き、例外になった。
      unawaited(firstUse.markSeen(_canvasPanelsFirstUseKey));
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            wide ? l10n.canvasFirstPanelsHintPc : l10n.canvasFirstPanelsHint,
          ),
          duration: const Duration(seconds: 5),
          persist: false,
          action: SnackBarAction(label: l10n.commonClose, onPressed: () {}),
        ),
      );
    });
  }

  static const _canvasEdgeDoubleTapHintKey = 'canvas_edge_double_tap';

  /// 画面端の初回タップ：端の32pxはダブルタップで前後のコマへ移る専用
  /// ゾーンのため、1回目のタップでは描けない。そのことを一度だけ知らせる。
  void _showEdgeDoubleTapHint() {
    final firstUse = context.read<FirstUseTooltipService>();
    if (firstUse.hasSeen(_canvasEdgeDoubleTapHintKey)) return;
    unawaited(firstUse.markSeen(_canvasEdgeDoubleTapHintKey));
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.canvasEdgeDoubleTapHint),
        duration: const Duration(seconds: 5),
        persist: false,
        action: SnackBarAction(label: l10n.commonClose, onPressed: () {}),
      ),
    );
  }

  /// The filter panel published (or cleared) auto line art's control
  /// points: redraw the canvas with them over its preview. Publishing
  /// happens after a frame, clearing can happen while the panel is
  /// being unmounted during a build — then the redraw waits a frame
  /// (the points are already gated on the panel being open).
  void _onAutoLineartEditorChanged() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _autoLineartEditor.removeListener(_onAutoLineartEditorChanged);
    _autoLineartEditor.dispose();
    _imagePlacement?.dispose();
    _imagePlacement = null;
    _screenFocus.dispose();
    _desktopLeftDockScrollCtrl.dispose();
    _desktopRightDockScrollCtrl.dispose();
    _navigatorViewport.dispose();
    _canvasViewInfo.dispose();
    _referenceImage.dispose();
    _filterCanvasPreview?.dispose();
    _colorAdjustCanvasPreview?.dispose();
    _filterLensMask.dispose();
    _customAutomationRecordingOverlay?.remove();
    _customAutomationRecordingOverlay = null;
    ImmersiveMode.exitWorkspace();
    _perf?.removeListener(_onPerfChanged);
    final projectService = _projectServiceForDispose;
    if (_workTrackingStarted) {
      projectService?.endWorkTracking(lease: _workTrackingLease);
    }
    // プロジェクトカードのサムネイルを編集終了時に更新する。
    // 非同期処理だがdispose()自体は同期のままfire-and-forgetで発火する
    // （ProjectService内部状態のみを参照するため、Widget破棄後も安全）。
    if (projectService != null) {
      // 見ていたシーンのコマ（以前はいつも最初のシーンの同じ番号のコマで、
      // 2つ目のシーンで閉じると、最初のシーンの別のコマがカードに出た）。
      final viewed = _historySceneId ?? widget.initialSceneId;
      final sceneAtExit =
          viewed != null &&
              projectService.sceneOf(widget.projectId, viewed) != null
          ? viewed
          : projectService.scenesOf(widget.projectId).firstOrNull?.id;
      unawaited(
        projectService
            .generateAndSaveThumbnail(
              widget.projectId,
              sceneId: sceneAtExit,
              frameIndex: _currentFrame,
            )
            .catchError(AppErrorReporter.record),
      );
    }
    super.dispose();
  }

  /// 作品ファイルより新しく、内容の違う自動保存が残っていれば（強制終了など
  /// で作品ファイルへ書く前に閉じた）、その内容で開くかを確かめる。以前は
  /// 作品ファイルの古い内容で黙って開き、自動保存にだけある描いた分は、開閉の
  /// たびにできる新しい自動保存で3つの枠が回って消えた。
  /// 不足素材の検出。プロジェクトを開いた際に参照先の素材ファイルが
  /// 見つからない場合、「不足素材があります」と「再検索」ボタンを表示する。
  Future<void> _checkMissingMaterials(MaterialService materialService) async {
    final missing = await materialService.detectMissing(widget.projectId);
    if (!mounted || missing.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.canvasMissingMaterialsSnackbar),
        action: SnackBarAction(
          label: l10n.canvasResearchButton,
          onPressed: () => _checkMissingMaterials(materialService),
        ),
        // 操作ボタン付きのSnackBarは既定では時間で消えず、ホーム等の次の
        // 画面まで付いてきて、後から出す通知もその後ろで待ち続ける。
        persist: false,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  /// ロックしたレイヤーへ描こうとしたとき（押すたびに出し直す）。
  void _showLockedLayerNotice() {
    if (!mounted) return;
    showLayerLockedNotice(context);
  }

  /// 選択レイヤーを選んでいる間に、選択範囲を描けないツール・操作を使った
  /// とき。
  void _showSelectionLayerNotice() {
    if (!mounted) return;
    showLayerLockedNotice(context, selectionLayer: true);
  }

  void _showMaterialLayerNotice() {
    if (!mounted) return;
    showLayerLockedNotice(context, material: true);
  }

  void _showTextLayerNotice() {
    if (!mounted) return;
    showLayerLockedNotice(context, text: true);
  }

  void _onPerfChanged() => _syncOnionFromPerf();

  void _syncOnionFromPerf() {
    if (!mounted) return;
    final perf = _perf;
    if (perf == null) return;
    final level = perf.qualityLevel;
    final newPrev = perf.prevOnionSkinFrames;
    final newNext = perf.nextOnionSkinFrames;
    final newShowPrev = level != QualityLevel.custom
        ? true
        : perf.showPrevOnion;
    final newShowNext = level != QualityLevel.custom
        ? true
        : perf.showNextOnion;
    // qualityLevel・枚数・showPrev/showNextのいずれかが変化した場合のみ同期
    if (_lastQualityLevel == level &&
        _onionSkinSettings.prevFrames == newPrev &&
        _onionSkinSettings.nextFrames == newNext &&
        _onionSkinSettings.showPrev == newShowPrev &&
        _onionSkinSettings.showNext == newShowNext) {
      return;
    }
    _lastQualityLevel = level;
    setState(() {
      _onionSkinSettings = _onionSkinSettings.copyWith(
        showPrev: newShowPrev,
        showNext: newShowNext,
        prevFrames: newPrev,
        nextFrames: newNext,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    context.select<BrushService, Color>((brushes) => brushes.currentColor);
    final projects = context.watch<ProjectService>();
    final project = projects.projects
        .where((p) => p.id == widget.projectId)
        .firstOrNull;
    // 存在しないID・ゴミ箱へ移した作品：空のキャンバスを出さず、一覧へ戻す。
    if (project == null) {
      return const ProjectNotFoundView(
        homeButtonKey: Key('canvasNotFoundHome'),
      );
    }
    final maxFrame = projects.frameCount(project.id, _currentSceneId) - 1;
    _currentFrame = _currentFrame.clamp(0, maxFrame < 0 ? 0 : maxFrame);
    // A held cell only shows the drawing before it: the canvas edits that
    // drawing (a frame opened at a held cell, a frame chosen by number).
    _currentFrame = projects.drawnFrameIndex(
      project.id,
      _currentSceneId,
      _currentFrame,
    );
    _selectedFrameIndices.removeWhere(
      (frame) =>
          frame > maxFrame ||
          projects.isHeldCell(project.id, _currentSceneId, frame),
    );
    // A layer can disappear from this frame after moving the playhead, a
    // range edit, removal, or Undo. Keep drawing and the panel on the same ID.
    final layers = projects.layersOf(
      project.id,
      _currentSceneId,
      _currentFrame,
    );
    final drawingLayers = layers.where(
      (layer) => layer.type != model.LayerType.folder,
    );
    final position = layers.indexWhere((l) => l.id == _currentLayerId);
    if (position >= 0 && drawingLayers.any((l) => l.id == _currentLayerId)) {
      _currentLayerPosition = position;
    } else {
      // The layer at the same place from the top as before (the owner's
      // choice, 2026-11-27): the first layer was picked, and drawing went
      // under the opaque layer above it. A timeline material (text, image,
      // video) is edited in the timeline, and a text placed with the text
      // tool with the text tool, so a layer to draw on is taken when there
      // is one.
      final drawable = [
        for (var i = 0; i < layers.length; i++)
          if (layers[i].type != model.LayerType.folder &&
              layers[i].type != model.LayerType.text &&
              !model.isTimelineMaterialLayerType(layers[i].type))
            i,
      ];
      if (drawable.isEmpty) {
        _currentLayerId = drawingLayers.firstOrNull?.id;
      } else {
        var nearest = drawable.first;
        for (final i in drawable) {
          if ((i - _currentLayerPosition).abs() <
              (nearest - _currentLayerPosition).abs()) {
            nearest = i;
          }
        }
        _currentLayerId = layers[nearest].id;
        _currentLayerPosition = nearest;
      }
    }
    // 使うブラシ・その太さ・不透明度が変わったら（一覧で選ぶ・早替えツール）
    // この画面を作り直し、太さ・不透明度の欄をそのブラシの値へ合わせる
    // （これが無いと、別のブラシを選んでも欄は前のブラシの値のままだった）。
    // 値はここで受け取って合わせる。didChangeDependenciesには頼らない：
    // selectだけで見ている画面が同じフレームでsetState済み（一覧を閉じる・
    // 早替えツール）だと、providerはdidChangeDependenciesを呼ばない。
    final (_, currentBrushSize, currentBrushOpacity) = context
        .select<BrushService, (String?, double?, int?)>((service) {
          final brush = service.currentBrush;
          return (brush?.id, brush?.size, brush?.opacity);
        });
    if (currentBrushSize != null) _brushSize = currentBrushSize;
    if (currentBrushOpacity != null) _brushOpacity = currentBrushOpacity;
    // PC/DeXモード（広い画面）：レイヤーパネルをフローティング表示ではなく、
    // 常時表示のドッキングパネルとして右側に固定する（プロ向けレイアウト）。
    // サブツール系パネル（ブラシ・トーン・スタンプ等）もPCモード版では互いに
    // 排他にせず、開いているものをすべて縦に積んで同時表示する。
    final isDesktop = isWideScreen(context);
    if (!isDesktop) _measurePhoneTopBar();
    final filterAdjusting = shouldUseImmersiveFilterUi(
      panelOpen: _showFilterPanel,
      desktop: isDesktop,
      selectedFilter: context.watch<FilterService>().currentFilter,
    );
    // PCでは色調調整も左ドックの窓。集中表示はスマホだけ。
    final colorAdjusting = _showColorAdjustPanel && !isDesktop;
    final placingImage = _imagePlacement != null;
    // Keep only the actual canvas and the fixed bottom adjustment controls
    // visible while editing, on desktop as well as on phones. Do not change
    // the saved dock/toolbar configuration; it returns when editing ends.
    final immersiveAdjusting =
        filterAdjusting || colorAdjusting || placingImage;
    // PCでは選択・変形もツール連動ドックの窓で操作する。集中表示の
    // 浮遊窓はスマホだけ（所有者の依頼、2026-12-18）。
    final focusControlsActive =
        !isDesktop &&
        (_isSelectionToolActive || _currentTool == DrawingTool.meshTransform);
    final selectionEditingHidden =
        _selectionEditingGivesWay(isDesktop) || colorAdjusting || placingImage;
    final settings = context.watch<SettingsService>();
    if (isDesktop && _appliedDockToolKey != _dockToolKey) {
      _applyToolDockLayout(settings);
    }
    final leftDockHasPanels =
        isDesktop &&
        !immersiveAdjusting &&
        _hasPhysicalDockPanels(settings, right: false);
    final rightDockHasPanels =
        isDesktop &&
        !immersiveAdjusting &&
        _hasPhysicalDockPanels(settings, right: true);
    // 左利きモード：フローティング／ドッキングパネルを左右反転し、
    // 描画する手の側にパネルが重ならないようにする。
    final leftHanded = settings.isLeftHanded;
    // スマホ横画面：下の横ツールバーをやめ、左（左利きは右）に縦ツール
    // レール、反対側にユーティリティレールを置いて描画高さを稼ぐ。
    final screenSize = MediaQuery.sizeOf(context);
    final phoneLandscape =
        !isDesktop &&
        screenSize.width > screenSize.height &&
        screenSize.width >= 600;

    // キャンバス本体。スマホでは画面いっぱい（上部バー・広告の下〜画面の下端）に
    // 縦横比を保って収め、上部バー・太さの段・ツールバー・フレーム一覧はその上に
    // 浮かべる（所有者の指定、2026-11-27「キャンバスはデフォルトでは画面いっぱいに
    // 表示（画面からははみ出さない）」）。バーの段が出入りしても紙は動かない。
    // 広告のバナーはこの画面の外（上）に置かれるので、紙はバナーに重ならない。
    final canvasView = Listener(
      // 入力欄はマウス・ペンで外を押されると自分で
      // フォーカスを手放す（同じ押下の処理の中で、
      // ここより後に動く）。その後で戻す。
      onPointerDown: (_) => scheduleMicrotask(() {
        if (mounted && !_screenFocus.hasPrimaryFocus) {
          _screenFocus.requestFocus();
        }
      }),
      child: CanvasArea(
        key: _canvasAreaKey,
        paperLift: isDesktop ? 0 : _phonePaperLift,
        viewRequest: _navigatorViewRequest,
        viewFlipHorizontal: _viewFlipHorizontal,
        viewFlipVertical: _viewFlipVertical,
        navigatorViewport: _navigatorViewport,
        viewInfo: _canvasViewInfo,
        onTapForText: _currentTool == DrawingTool.text
            ? onCanvasTapForText
            : null,
        textBoundsAt: _currentTool == DrawingTool.text ? _textBoundsAt : null,
        onMoveText: _currentTool == DrawingTool.text ? _moveTextAt : null,
        onEyedropper: _handleCanvasEyedropper,
        autofillCheckMode: _autofillCheckMode,
        filterEyedropperActive:
            _filterColorEyedropperTarget != null ||
            _textColorEyedropperTarget != null ||
            _brushOutlineEyedropperActive,
        filterGizmo: _filterCanvasGizmo(project),
        autoLineartEditor: _showFilterPanel ? _autoLineartEditor.value : null,
        currentLayerPreview: _showColorAdjustPanel
            ? _colorAdjustCanvasPreview
            : _filterCanvasPreviewShown(),
        currentLayerPreviewBlendMode: _filterCanvasPreviewBlendMode(),
        contentRevision: _canvasContentRevision,
        lockToolInput: selectionEditingHidden || colorAdjusting,
        imagePlacement: _imagePlacement,
        placementKeepClear: _placementWindowRect,
        onFilterGizmoChanged: (gizmo) => _moveFilterGizmo(project, gizmo),
        onFilterGizmoDragStart: () =>
            context.read<FilterService>().beginFilterEditGroup(),
        onFilterGizmoDragEnd: () =>
            context.read<FilterService>().endFilterEditGroup(),
        project: project,
        background: _canvasBackground,
        currentLayerId: _currentLayerId,
        isEraser: _currentTool == DrawingTool.eraser,
        currentTool: _currentTool,
        currentSubTool: _currentSubTool,
        toolBrushSize: _toolBrushSize,
        toolBrushOpacity: _toolBrushOpacity,
        toolStrength: _toolStrength,
        lassoFillEnclosedMode: context.select<ToneService, bool>(
          (tones) => tones.lassoEnclosed,
        ),
        onionSkinSettings: _onionSkinSettings,
        currentFrame: _currentFrame,
        sceneId: _currentSceneId,
        activeRuler: _activeRuler,
        onRulerChanged: _setActiveRulerLive,
        shapeKind: _shapeKind,
        onGestureToolChange: (tool) => setState(() => _currentTool = tool),
        onGestureToggleTool: _handleGestureToggleTool,
        onNextQuickTool: _applyNextQuickTool,
        onToggleOnionSkin: () => setState(
          () => _onionSkinSettings = _onionSkinSettings.copyWith(
            enabled: !_onionSkinSettings.enabled,
          ),
        ),
        meshDensity: _meshDensity,
        meshSelectionOnly: _meshSelectionOnly,
        meshRotateDeg: _meshRotateDeg,
        meshScaleValue: _meshScaleValue,
        meshCommitToken: _meshCommitToken,
        meshCancelToken: _meshCancelToken,
        onNextFrame: _goToNextFrame,
        onPreviousFrame: _goToPreviousFrame,
        invertSelectionToken: _invertSelectionToken,
        selectAllSelectionToken: _selectAllSelectionToken,
        clearSelectionToken: _clearSelectionToken,
        selectionFromLayerToken: _selectionFromLayerToken,
        selectionFromLayerId: _selectionFromLayerId,
        selectionReferenceAllVisible: context
            .watch<SettingsService>()
            .selectionReferenceAllVisible,
        lassoSnapToLines: context.watch<SettingsService>().lassoSnapToLines,
        lassoGapTolerancePx: context
            .watch<SettingsService>()
            .lassoGapTolerancePx,
        onSelectionActiveChanged: (v) {
          if (_hasActiveSelection == v) return;
          setState(() {
            _hasActiveSelection = v;
            // 選択範囲を作り直した／解除したら、
            // 「変更キャンセル」で戻せる範囲も
            // そこで区切る。
            _resetSelectionSliders();
          });
        },
        onSelectionMaskChanged: (mask) {
          if (identical(_canvasSelectionMask, mask)) {
            return;
          }
          setState(() => _canvasSelectionMask = mask);
        },
        filterLensMask: _filterLensMaskShown(),
        onUndoGesture: _undo,
        onRedoGesture: _redo,
        onFilterLensMaskEdited: _editFilterLensMask,
        selectionMoveX: _selectionMoveX,
        selectionMoveY: _selectionMoveY,
        selectionScale: _selectionScale,
        selectionRotateDeg: _selectionRotateDeg,
        selectionTransformCommitToken: _selectionTransformCommitToken,
        selectionTransformCommitValues: _selectionTransformCommitValues,
        selectionTransformCancelToken: _selectionTransformCancelToken,
        editsSelection: _editingSelection,
        onSelectionLayerEdit: _showSelectionLayerNotice,
        onLockedLayerEdit: _showLockedLayerNotice,
        onMaterialLayerEdit: _showMaterialLayerNotice,
        onTextLayerEdit: _showTextLayerNotice,
        onEdgeZoneFirstTap: _showEdgeDoubleTapHint,
      ),
    );

    // DeXモード・マウス/キーボード入力・左手デバイス：設定画面
    // 「ショートカット設定」で割り当てたキーで、ツール切替やUndo/Redo
    // などの主要操作を行えるようにする。
    final screen = TypingAwareShortcuts(
      bindings: _buildShortcutBindings(context),
      screenFocus: _screenFocus,
      child: Focus(
        focusNode: _screenFocus,
        autofocus: true,
        child: Scaffold(
          // キャンバスモードのバー類（上部バー・太さ/不透明度スライダー・
          // ツールバー・折りたたみハンドル）は、いずれも自前の背景を持たず
          // 「アイコンだけが浮かんでいる」意匠（canvas_icon_button.dart参照）。
          // ところがこれらはキャンバスのStackの外側＝Columnの別の行に置かれて
          // いるため、透過した先に見えるのはキャンバス外周ではなくScaffold
          // 本来の背景色だった。結果、バーの帯だけが明るい別パネルのように
          // 見えてしまう（Task#163で一度ツールバー側へ外周色を塗って
          // 誤魔化したが、その後の変更で透明に戻り再発した）。
          // Scaffoldの背景自体をキャンバス外周色に揃えることで、レイアウトも
          // ジェスチャー処理も変えずに「バーは透過、背後は一続きの
          // キャンバス外周」という本来の見た目にする。
          backgroundColor: kCanvasOutsideColor,
          body: SafeArea(
            // ツールオプション系のフローティングパネル（ブラシ・トーン・
            // スタンプ・ペンサブツール・オニオンスキン・定規・フィルター・
            // 早替え設定）は、画面全体を覆うこの一番外側のStackへ配置する
            // ことで、太さ／不透明度スライダーやツールバーなど他のUI要素の
            // 手前に必ず表示されるようにしている。パネルの外側をタップすると
            // 閉じられる。
            child: Stack(
              children: [
                // スマホ：キャンバスは画面いっぱいの一番下の層。上のColumnの
                // バーはその上に浮かび、バーの何も無い所の押下はキャンバスへ届く。
                if (!isDesktop) ...[
                  Positioned.fill(
                    child: ColoredBox(color: kCanvasOutsideColor),
                  ),
                  // キャンバスは画面いっぱい（バーの何も無い所の押下も届く）。
                  // 紙だけを上部バーと下の段の間の真ん中へ動かす
                  // （[_phonePaperLift]）。
                  Positioned.fill(child: canvasView),
                ],
                Column(
                  children: [
                    // フィルターの調整中（スマホ）は、上部バー・ツールバー・
                    // フレーム一覧を畳み、調整パネルを画面下部へ横幅いっぱいに
                    // 出す（プレビューはキャンバスそのものに出る）。Undo/Redoも
                    // 調整パネル側だけにして、同じ役割のボタンを重ねて出さない。
                    if (!immersiveAdjusting)
                      KeyedSubtree(key: _phoneTopBarKey, child: _buildTopBar()),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, dockRowConstraints) => Row(
                          // Stretch both dock columns to the canvas row's full
                          // usable height. With the default center alignment a
                          // short dock floats vertically in the middle instead
                          // of starting directly below the top menu.
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // デスクトップでは常設ツールバーを画面下部の横並びバーではなく、
                            // 左側（左利きモード時は右側）の縦レールとして常時表示する。
                            if ((isDesktop || phoneLandscape) &&
                                !immersiveAdjusting &&
                                !leftHanded)
                              _buildToolbarWidget(vertical: true),
                            if (phoneLandscape &&
                                !immersiveAdjusting &&
                                leftHanded)
                              _buildPhoneLandscapeRail(),
                            // Physical left dock: show the saved right group
                            // in left-handed mode, and the left group otherwise.
                            if (leftDockHasPanels) ...[
                              SizedBox(
                                width: _desktopDockColumnWidth(
                                  right: false,
                                  availableWidth: dockRowConstraints.maxWidth,
                                  availableHeight: dockRowConstraints.maxHeight,
                                ),
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: _dockedPanelStack(right: false),
                                    ),
                                  ],
                                ),
                              ),
                              if (_desktopDockColumnWidth(
                                    right: false,
                                    availableWidth: dockRowConstraints.maxWidth,
                                    availableHeight:
                                        dockRowConstraints.maxHeight,
                                  ) >
                                  PcDockColumn.foldedWidth)
                                _ResizeHandle(
                                  key: const ValueKey('dockColumnResize-left'),
                                  onDeltaX: (dx) => _resizePhysicalDockColumn(
                                    right: false,
                                    deltaX: dx,
                                  ),
                                  onDragEnd: () =>
                                      _finishPhysicalDockResize(right: false),
                                ),
                            ] else if (isDesktop &&
                                !immersiveAdjusting &&
                                _desktopDockDragActive)
                              _desktopEmptyDockDropTarget(right: false),
                            Expanded(
                              child: Stack(
                                children: [
                                  // 【重大バグ修正】背景は1枚だけ：CanvasArea自体は
                                  // 「枠外」を塗らず、実際の描画内容（drawingRect）
                                  // だけを描く透明なレイヤーになっており、この
                                  // Containerがキャンバス全域の唯一の背景として
                                  // 常に固定サイズ・固定色で存在する（=キャンバスは
                                  // この背景の中央に乗っているだけ、という単純な
                                  // 構成）。CanvasArea内部はTransformでピンチズーム・
                                  // パンを描画時に適用しているため、ズームアウトで
                                  // 描画内容だけが縮小されても、この背景自体は
                                  // 動かずに全域を覆い続ける（以前はCanvasArea側にも
                                  // 同じ色の「枠外」塗りを重ねて二重に背景を持たせて
                                  // いたため、縮小時に背景まで一緒に縮んで見た目が
                                  // ちぐはぐになる不具合があった）。
                                  // スマホでは、キャンバスを画面いっぱいの一番下の層に置く
                                  // （一番外側のStack）。ここはPC/DeXの作業画面だけ。
                                  if (isDesktop) ...[
                                    Container(color: kCanvasOutsideColor),
                                    canvasView,
                                  ],
                                  if (_filterColorEyedropperTarget != null ||
                                      _textColorEyedropperTarget != null ||
                                      _brushOutlineEyedropperActive)
                                    Positioned(
                                      top: 12,
                                      left: 12,
                                      right: 12,
                                      child: IgnorePointer(
                                        child: Center(
                                          child: Material(
                                            elevation: 4,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.inverseSurface,
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 14,
                                                    vertical: 9,
                                                  ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.colorize,
                                                    size: 18,
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .onInverseSurface,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Flexible(
                                                    child: Text(
                                                      _activeColorEyedropperHint(
                                                        context,
                                                      ),
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .onInverseSurface,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (!isDesktop &&
                                      (_isSelectionToolActive ||
                                          _currentTool ==
                                              DrawingTool.meshTransform))
                                    Positioned.fill(
                                      child: Visibility(
                                        visible: !selectionEditingHidden,
                                        // Keep the menu's drag position and
                                        // minimized state while a filter is
                                        // temporarily taking focus.
                                        maintainState: true,
                                        maintainAnimation: true,
                                        child: FocusModeMenu(
                                          key: const ValueKey(
                                            'selection-focus-menu',
                                          ),
                                          maxWidth: 336,
                                          scrollBodyOnResize: true,
                                          // 選んだ範囲が窓に隠れないよう、窓は
                                          // キャンバスの高さの4割ほどで始まる。
                                          // 下の操作のボタンが先に見え（窓を
                                          // 低くしても見える）、数値の
                                          // スライダーは上へスクロールする。
                                          initialHeightFraction: 0.42,
                                          showBodyEndFirst: true,
                                          // 窓が出ている間ツールバーは畳まれ
                                          // るので、選択の種類（矩形・投げ縄・
                                          // 自動選択）は窓の見出しで見せて
                                          // 切り替える。
                                          headerAction:
                                              _currentTool ==
                                                  DrawingTool.meshTransform
                                              ? null
                                              : _selectionShapeMenu(context),
                                          title:
                                              _currentTool ==
                                                  DrawingTool.meshTransform
                                              ? AppLocalizations.of(
                                                  context,
                                                )!.meshTransformPanelTitle
                                              : AppLocalizations.of(
                                                  context,
                                                )!.helpSelectToolTitle,
                                          onClose:
                                              _currentTool ==
                                                  DrawingTool.meshTransform
                                              ? _closeMeshTransformPanel
                                              : _exitSelectionTool,
                                          closeTooltip: AppLocalizations.of(
                                            context,
                                          )!.commonClose,
                                          collapseTooltip: AppLocalizations.of(
                                            context,
                                          )!.filterPanelCollapse,
                                          expandTooltip: AppLocalizations.of(
                                            context,
                                          )!.filterPanelExpand,
                                          child:
                                              _currentTool ==
                                                  DrawingTool.meshTransform
                                              ? isDesktop
                                                    ? _meshTransformPanel(
                                                        embedded: true,
                                                      )
                                                    : Column(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          _meshCancelBar(
                                                            context,
                                                          ),
                                                          // 分割数は、メッシュ変形と、
                                                          // 設定/編集メニューの「自由変形・
                                                          // メッシュ変形」から開いたとき
                                                          // （1×1が自由変形、2以上が
                                                          // メッシュ。以前は2以上でしか
                                                          // 出さず、メニューから開くと
                                                          // メッシュにできなかった）。
                                                          if (_meshDensity >
                                                                  1 ||
                                                              _meshDensityChoosable)
                                                            _meshDensitySlider(
                                                              context,
                                                            ),
                                                        ],
                                                      )
                                              : _buildSelectionControls(
                                                  context,
                                                ),
                                        ),
                                      ),
                                    ),
                                  if (filterAdjusting && !colorAdjusting)
                                    Positioned.fill(
                                      child: FocusModeMenu(
                                        key: const ValueKey(
                                          'filter-focus-menu',
                                        ),
                                        maxWidth: 360,
                                        fillWidth: true,
                                        scrollBodyOnResize: true,
                                        title: AppLocalizations.of(
                                          context,
                                        )!.filterPanelTitle,
                                        onClose: _closeFilterFocusMenu,
                                        closeTooltip: AppLocalizations.of(
                                          context,
                                        )!.commonClose,
                                        collapseTooltip: AppLocalizations.of(
                                          context,
                                        )!.filterPanelCollapse,
                                        expandTooltip: AppLocalizations.of(
                                          context,
                                        )!.filterPanelExpand,
                                        child: _filterPanel(bottomBar: true),
                                      ),
                                    ),
                                  if (colorAdjusting)
                                    Positioned.fill(
                                      child: FocusModeMenu(
                                        key: const ValueKey(
                                          'color-adjust-focus-menu',
                                        ),
                                        maxWidth: 360,
                                        fillWidth: true,
                                        scrollBodyOnResize: false,
                                        title: AppLocalizations.of(
                                          context,
                                        )!.canvasColorAdjustTitle,
                                        onClose: _closeColorAdjustPanel,
                                        closeTooltip: AppLocalizations.of(
                                          context,
                                        )!.commonClose,
                                        collapseTooltip: AppLocalizations.of(
                                          context,
                                        )!.filterPanelCollapse,
                                        expandTooltip: AppLocalizations.of(
                                          context,
                                        )!.filterPanelExpand,
                                        child: _colorAdjustPanel(
                                          bottomBar: true,
                                        ),
                                      ),
                                    ),
                                  if (_imagePlacement case final placement?)
                                    Positioned.fill(
                                      child: FocusModeMenu(
                                        key: const ValueKey(
                                          'image-placement-focus-menu',
                                        ),
                                        maxWidth: 336,
                                        scrollBodyOnResize: false,
                                        surfaceKey: _placementWindowKey,
                                        title: AppLocalizations.of(
                                          context,
                                        )!.canvasImagePlacementTitle,
                                        onClose: _finishImagePlacement,
                                        closeTooltip: AppLocalizations.of(
                                          context,
                                        )!.commonClose,
                                        collapseTooltip: AppLocalizations.of(
                                          context,
                                        )!.filterPanelCollapse,
                                        expandTooltip: AppLocalizations.of(
                                          context,
                                        )!.filterPanelExpand,
                                        child: ImagePlacementControls(
                                          placement: placement,
                                          maxMove: _selectionSliderMaxMove(
                                            context,
                                          ),
                                          onCancel: _cancelImagePlacement,
                                          onApply: _applyImagePlacement,
                                        ),
                                      ),
                                    ),
                                  // ツールオプション系フローティングパネル（ブラシ・トーン・
                                  // スタンプ・ペンサブツール・オニオンスキン・定規・
                                  // フィルター・早替え設定・レイヤー）は画面全体を覆う
                                  // 一番外側のStackへ移した（build()末尾を参照）。
                                ],
                              ),
                            ),
                            // Physical right dock shows the opposite saved
                            // group when left-handed mode is enabled.
                            if (rightDockHasPanels &&
                                _desktopDockColumnWidth(
                                      right: true,
                                      availableWidth:
                                          dockRowConstraints.maxWidth,
                                      availableHeight:
                                          dockRowConstraints.maxHeight,
                                    ) >
                                    PcDockColumn.foldedWidth)
                              _ResizeHandle(
                                key: const ValueKey('dockColumnResize-right'),
                                onDeltaX: (dx) => _resizePhysicalDockColumn(
                                  right: true,
                                  deltaX: dx,
                                ),
                                onDragEnd: () =>
                                    _finishPhysicalDockResize(right: true),
                              ),
                            if (rightDockHasPanels)
                              SizedBox(
                                width: _desktopDockColumnWidth(
                                  right: true,
                                  availableWidth: dockRowConstraints.maxWidth,
                                  availableHeight: dockRowConstraints.maxHeight,
                                ),
                                child: Column(
                                  children: [
                                    Expanded(child: _buildRightDockColumn()),
                                  ],
                                ),
                              )
                            else if (isDesktop &&
                                !immersiveAdjusting &&
                                _desktopDockDragActive)
                              _desktopEmptyDockDropTarget(right: true),
                            // The outer toolbar moves to the dominant hand;
                            // the saved dock groups are visually mirrored.
                            if ((isDesktop || phoneLandscape) &&
                                !immersiveAdjusting &&
                                leftHanded)
                              _buildToolbarWidget(vertical: true),
                            if (phoneLandscape &&
                                !immersiveAdjusting &&
                                !leftHanded)
                              _buildPhoneLandscapeRail(),
                          ],
                        ),
                      ),
                    ),
                    // Keep the drawing viewport stable when a tool hides the
                    // brush row or temporarily folds the lower rails.
                    // PCでツール用ドック列が開いている間は下段の太さ行を
                    // 入れない（太さはドック窓側で調整する）。以前は
                    // 消しゴム／ぼかし等で不可視の行が高さだけ確保され、
                    // ツール切替でキャンバスの絵が上下に跳ねた
                    // （2026-12-21監査）。
                    if (!immersiveAdjusting &&
                        (!isDesktop ||
                            !(leftHanded
                                ? rightDockHasPanels
                                : leftDockHasPanels) ||
                            // The docked slider is hidden when the tool
                            // dock folds to a narrow strip (tablet
                            // portrait); keep the bottom row then, or
                            // brush size has no control at all.
                            _desktopDockColumnWidth(
                                  right: leftHanded,
                                  availableWidth: screenSize.width,
                                  availableHeight: screenSize.height,
                                ) <=
                                PcDockColumn.foldedWidth))
                      Visibility(
                        visible:
                            _usesBrushSize(_currentTool) &&
                            !_toolWindowHasBrushSlider,
                        maintainSize: !focusControlsActive,
                        maintainAnimation: true,
                        maintainState: true,
                        child: _brushSizeSlider(docked: false),
                      ),
                    // ツールバーの段。開閉の矢印は段の右端に置く（太さ・
                    // 不透明度の行の「詳細」の矢印と同じ列。所有者の依頼、
                    // 2026-12-06「ペンの太さと同じくツールバーとフレーム一覧も
                    // 開閉ボタンを上の列ではなく同じ列に」）。以前は段の上に
                    // 画面の幅いっぱいの24pxの開閉の段があり、2つで48px、
                    // 下の段を高くしていた。畳むと矢印だけが残る。
                    // デスクトップでは左側（左利きモードでは右側）の常設縦
                    // レールなので、下の横並びの段はモバイルだけ。
                    //
                    // 選択ツール使用中は、キャンバス左下の操作バーへ集中できるよう
                    // ツールバー・フレーム一覧ごと畳む（開閉の矢印も隠す）。
                    if (!isDesktop && !phoneLandscape && !immersiveAdjusting)
                      Visibility(
                        visible: !focusControlsActive,
                        maintainSize: false,
                        maintainAnimation: true,
                        maintainState: true,
                        child: _barWithToggle(
                          context,
                          toggleKey: const ValueKey('canvasToolbarToggle'),
                          tooltip: AppLocalizations.of(
                            context,
                          )!.canvasToolbarToggleTooltip,
                          open: _showToolbar,
                          height: ToolbarWidget.horizontalItemExtent,
                          onToggle: _toggleToolbar,
                          buildBar: () => _buildToolbarWidget(vertical: false),
                        ),
                      ),
                    if (_frameMultiSelectMode &&
                        !immersiveAdjusting &&
                        !focusControlsActive)
                      // PCではキャンバス下部への浮かぶバーにして、開閉で
                      // キャンバスの高さ・絵の位置を変えない。
                      if (isDesktop)
                        SizedBox(
                          height: 0,
                          child: OverflowBox(
                            alignment: Alignment.bottomCenter,
                            minHeight: 0,
                            maxHeight: 64,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                              child: Material(
                                elevation: 4,
                                borderRadius: BorderRadius.circular(8),
                                clipBehavior: Clip.antiAlias,
                                child: _buildFrameMultiSelectBar(),
                              ),
                            ),
                          ),
                        )
                      else
                        _buildFrameMultiSelectBar(),
                    // フレーム一覧の段。開閉の矢印はツールバーと同じく段の
                    // 右端。
                    if (!immersiveAdjusting)
                      Visibility(
                        visible: !focusControlsActive,
                        maintainSize: false,
                        maintainAnimation: true,
                        maintainState: true,
                        child: _barWithToggle(
                          context,
                          toggleKey: const ValueKey('canvasFrameStripToggle'),
                          tooltip: AppLocalizations.of(
                            context,
                          )!.canvasFrameStripToggleTooltip,
                          open: _showFrameStrip,
                          height: isDesktop
                              ? FrameStripWidget.desktopHeight
                              : FrameStripWidget.height,
                          onToggle: _toggleFrameStrip,
                          buildBar: () => FrameStripWidget(
                            currentFrame: _currentFrame,
                            projectId: widget.projectId,
                            sceneId: _currentSceneId,
                            showTransparency:
                                _canvasBackground ==
                                CanvasBackground.transparent,
                            desktopMode: isDesktop,
                            onFrameSelected: (idx) {
                              setState(() => _currentFrame = idx);
                              _recordCanvasAutomation(
                                'canvas.selectFrame',
                                'Frame ${idx + 1}',
                                args: {'frame': idx},
                                changesFrame: true,
                              );
                            },
                            multiSelectMode: _frameMultiSelectMode,
                            selectedFrames: _selectedFrameIndices,
                            onFrameToggle: (idx) => setState(() {
                              if (_selectedFrameIndices.contains(idx)) {
                                _selectedFrameIndices.remove(idx);
                              } else {
                                _selectedFrameIndices.add(idx);
                              }
                            }),
                          ),
                        ),
                      ),
                  ],
                ),
                // 太さ・不透明度を触っている間だけのプレビュー（離せば消える）。
                if (_adjustingBrushParams)
                  Positioned.fill(
                    child: IgnorePointer(child: _brushParamPreview()),
                  ),
                // パネル表示中は、パネル外をタップすると閉じられるようにする
                // 透明バリア（パネル本体より下、Columnより上に敷く）。
                // フィルターパネルがキャンバスを使っている間（球体陰影の光・
                // 魚眼の中心のドラッグ、キャンバスからの色取り）は、タッチを
                // キャンバスへ通す。バリア自体は外さずIgnorePointerで素通し
                // にすること（外すとStackの並びがずれ、パネルが作り直されて
                // 編集中のフィルターが一覧へ戻ってしまう）。
                if (_anyToolPanelOpen &&
                    !isDesktop &&
                    !colorAdjusting &&
                    !placingImage)
                  Positioned.fill(
                    child: IgnorePointer(
                      ignoring: _filterPanelUsesCanvas(),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(_closeAllOverlayPanels),
                      ),
                    ),
                  ),
                if (_showLayerPanel && !isDesktop)
                  Positioned(
                    left: leftHanded ? 0 : null,
                    right: leftHanded ? null : 0,
                    top: 0,
                    bottom: 0,
                    // 280（ペン・トーン・スタンプのパネルと同じ幅）。250では
                    // 見出しの題・操作・×を1行に置くと題が「レイ…」と切れ、
                    // レイヤー名の欄も狭かった。タブレット・大きな文字では
                    // ほかの浮かぶパネルと同じく広げる（名前が「…」で切れた）。
                    width: floatingPanelWidth(context, 280),
                    child: LayerPanel(
                      onClose: () => setState(() => _showLayerPanel = false),
                      projectId: widget.projectId,
                      sceneId: _currentSceneId,
                      frameIndex: _currentFrame,
                      onEditTextLayer: _onEditTextLayerTapped,
                      currentLayerId: _currentLayerId,
                      onLayerSelected: _selectDrawingLayer,
                      selectAllToken: _layerSelectAllToken,
                      selectionMask: _canvasSelectionMask,
                      selectionLayerActive: _editingSelection,
                      onSelectSelectionLayer: _selectSelectionLayer,
                      onResetSelection: _resetSelectionFromLayer,
                      onInvertSelection: _invertSelectionFromLayer,
                      onSelectionFromLayer: _selectionFromLayer,
                      onImportImage: _pickImageToPlace,
                    ),
                  ),
                if (_showColorPicker && !isDesktop)
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 0,
                    bottom: 16,
                    child: Align(
                      alignment: leftHanded
                          ? Alignment.bottomRight
                          : Alignment.bottomLeft,
                      child: _colorPickerPanel(),
                    ),
                  ),
                if (_showBrushPanel && !isDesktop)
                  _sidedPanel(
                    anchorLeft: true,
                    leftHanded: leftHanded,
                    top: 56,
                    bottom: null,
                    child: _brushPanel(),
                  ),
                // トーン・スタンプの全機能管理パネル
                if (_showTonePanel && !isDesktop)
                  _sidedPanel(
                    anchorLeft: true,
                    leftHanded: leftHanded,
                    top: 56,
                    bottom: null,
                    child: _tonePanel(),
                  ),
                if (_showStampPanel && !isDesktop)
                  _sidedPanel(
                    anchorLeft: true,
                    leftHanded: leftHanded,
                    top: 56,
                    bottom: null,
                    child: _stampPanel(),
                  ),
                // ペンサブツールパネル（ブラシ/トーン/スタンプ）
                if (_showPenSubToolPanel && !isDesktop)
                  _sidedPanel(
                    anchorLeft: true,
                    leftHanded: leftHanded,
                    top: 56,
                    bottom: null,
                    child: Offstage(
                      offstage: _pendingBrushOutlineEyedropper != null,
                      child: _penSubToolPanel(),
                    ),
                  ),
                // オニオンスキンパネル
                if (_showOnionSkinPanel && !isDesktop)
                  _sidedPanel(
                    anchorLeft: false,
                    leftHanded: leftHanded,
                    top: 56,
                    bottom: null,
                    child: _onionSkinPanel(),
                  ),
                // 定規パネル
                if (_showRulerPanel && !isDesktop)
                  _sidedPanel(
                    anchorLeft: true,
                    leftHanded: leftHanded,
                    top: 56,
                    bottom: null,
                    child: _rulerPanel(),
                  ),
                // 早替えツール設定パネル
                if (_showQuickToolPanel && !isDesktop)
                  _sidedPanel(
                    anchorLeft: false,
                    leftHanded: leftHanded,
                    top: null,
                    bottom: 16,
                    child: _quickToolPanel(),
                  ),
                // レイヤー全体の自由変形・メッシュ変形パネル。
                // 他パネルと異なり、格子点のドラッグ操作自体はこのパネルの外＝
                // キャンバス側で行うため、あえて_anyToolPanelOpen（パネル外タップ
                // で閉じる透明バリア）の対象には含めない（含めると、格子点を
                // ドラッグしようとした最初のタップでバリアがパネルをキャンセル
                // してしまい操作不能になる）。
                //
                // スマホ幅では専用パネルを出さない。自由変形・メッシュ変形中は
                // 「キャンバス左下のキャンセル／適用」と「メッシュ変形のときだけ
                // 画面下部の分割数スライダー」だけにして、格子点のドラッグに
                // 画面を明け渡す（パネルがキャンバスを覆って掴めなくなるため）。
                // デスクトップは横に並ぶので従来どおりパネルを出す。
                if (!isDesktop && _showReferenceWindow && !immersiveAdjusting)
                  _referenceWindow(),
                if (!isDesktop &&
                    _showCanvasPreviewPanel &&
                    !immersiveAdjusting)
                  Positioned.fill(
                    child: FloatingCanvasPreview(
                      projectId: widget.projectId,
                      sceneId: _currentSceneId,
                      frameIndex: _currentFrame,
                      viewport: _navigatorViewport,
                      onNavigate: _navigateTo,
                      onClose: () => _setDesktopPanelVisible(
                        CanvasDockPanel.canvasPreview,
                        false,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return _withSystemBack(
      context,
      isDesktop ? PcDensityScope(child: screen) : screen,
    );
  }

  /// いずれかのツールオプション系フローティングパネルが開いているか
  /// （パネル外タップでの一括クローズに使う）。
  bool get _anyToolPanelOpen =>
      _showLayerPanel ||
      _showColorPicker ||
      _showBrushPanel ||
      _showTonePanel ||
      _showStampPanel ||
      (_showPenSubToolPanel && _pendingBrushOutlineEyedropper == null) ||
      _showOnionSkinPanel ||
      _showRulerPanel ||
      _showFilterPanel ||
      _showQuickToolPanel ||
      _showColorAdjustPanel ||
      _showEraserPanel ||
      _showFillPanel ||
      _showSelectionPanel ||
      _showTransformPanel ||
      _showBlurPanel ||
      _showShapePanel ||
      _showTextPanel;

  bool _desktopPanelVisible(CanvasDockPanel p) => switch (p) {
    CanvasDockPanel.brush => false,
    CanvasDockPanel.colorPicker => _showColorPicker,
    CanvasDockPanel.layer => _showLayerPanel,
    CanvasDockPanel.tone => false,
    CanvasDockPanel.stamp => false,
    CanvasDockPanel.penSubTool => _showPenSubToolPanel,
    CanvasDockPanel.brushParams => _showBrushParamsPanel,
    CanvasDockPanel.bucket => _showFillPanel,
    CanvasDockPanel.eraser => _showEraserPanel,
    CanvasDockPanel.fill => _showFillPanel,
    CanvasDockPanel.selection => _showSelectionPanel,
    CanvasDockPanel.transform => _showTransformPanel,
    CanvasDockPanel.blur => _showBlurPanel,
    CanvasDockPanel.shape => _showShapePanel,
    CanvasDockPanel.text => _showTextPanel,
    CanvasDockPanel.onionSkin => _showOnionSkinPanel,
    CanvasDockPanel.ruler => _showRulerPanel,
    CanvasDockPanel.filter => _showFilterPanel,
    CanvasDockPanel.quickTool => _showQuickToolPanel,
    CanvasDockPanel.colorAdjust => _showColorAdjustPanel,
    CanvasDockPanel.canvasPreview => _showCanvasPreviewPanel,
    CanvasDockPanel.reference => _showReferenceWindow,
  };
  void _setDesktopPanelVisible(CanvasDockPanel p, bool visible) {
    if (isLegacyMaterialDock(p)) {
      _currentSubTool = switch (p) {
        CanvasDockPanel.tone => PenSubTool.tone,
        CanvasDockPanel.stamp => PenSubTool.stamp,
        _ => PenSubTool.brush,
      };
    }
    p = canonicalCanvasDock(p);
    // 選択レイヤーを選んでいる間は、絵を書き換えるパネルを開かない（どの
    // レイヤーを書き換えるか見えないまま絵を変えない）。
    if (visible &&
        _editingSelection &&
        (p == CanvasDockPanel.filter || p == CanvasDockPanel.colorAdjust)) {
      _showSelectionLayerNotice();
      return;
    }
    final phone = !isWideScreen(context, listen: false);
    if (!phone &&
        (p == CanvasDockPanel.filter || p == CanvasDockPanel.colorAdjust)) {
      // フィルター・色調は左ドック全体をその作業用の配置へ入れ替える。
      _dockToolKey = visible ? p.name : _currentTool.name;
      if (!visible && p == CanvasDockPanel.filter) {
        _autoLineartEditor.value = null;
        _filterCanvasPreview?.dispose();
        _filterCanvasPreview = null;
        _filterColorEyedropperTarget = null;
      }
      if (!visible && p == CanvasDockPanel.colorAdjust) {
        _colorAdjustCanvasPreview?.dispose();
        _colorAdjustCanvasPreview = null;
      }
    }
    setState(() {
      // スマホの浮かぶパネルは1枚ずつ（2枚目を開くと前の1枚が下敷きになり、
      // ×が2つ重なってキャンバスも隠れた）。ツールバーから開く道
      // （_toggleDesktopOrMobileDockPanel）だけでなく、ショートカットなど
      // ここを直に呼ぶ道でも、開く前にほかのパネルを閉じる。
      if (phone &&
          visible &&
          p != CanvasDockPanel.canvasPreview &&
          p != CanvasDockPanel.reference) {
        _closePhonePanels();
      }
      switch (p) {
        case CanvasDockPanel.brush:
          _showBrushPanel = visible;
        case CanvasDockPanel.colorPicker:
          _showColorPicker = visible;
        case CanvasDockPanel.layer:
          _showLayerPanel = visible;
        case CanvasDockPanel.tone:
          _showTonePanel = visible;
        case CanvasDockPanel.stamp:
          _showStampPanel = visible;
        case CanvasDockPanel.penSubTool:
          _showPenSubToolPanel = visible;
        case CanvasDockPanel.brushParams:
          _showBrushParamsPanel = visible;
        case CanvasDockPanel.bucket:
          _showFillPanel = visible;
        case CanvasDockPanel.eraser:
          _showEraserPanel = visible;
        case CanvasDockPanel.fill:
          _showFillPanel = visible;
        case CanvasDockPanel.selection:
          _showSelectionPanel = visible;
        case CanvasDockPanel.transform:
          _showTransformPanel = visible;
        case CanvasDockPanel.blur:
          _showBlurPanel = visible;
        case CanvasDockPanel.shape:
          _showShapePanel = visible;
        case CanvasDockPanel.text:
          _showTextPanel = visible;
        case CanvasDockPanel.onionSkin:
          _showOnionSkinPanel = visible;
        case CanvasDockPanel.ruler:
          _showRulerPanel = visible;
        case CanvasDockPanel.filter:
          _showFilterPanel = visible;
        case CanvasDockPanel.quickTool:
          _showQuickToolPanel = visible;
        case CanvasDockPanel.colorAdjust:
          _showColorAdjustPanel = visible;
        case CanvasDockPanel.canvasPreview:
          _showCanvasPreviewPanel = visible;
        case CanvasDockPanel.reference:
          _showReferenceWindow = visible;
      }
      // 開いた窓は最近使った窓にする。片側ドック（タブレット縦・狭い窓）では
      // 最近使っていない側の列が細い帯に畳まれるので、記録しないと
      // 定規・フィルター等を開いても畳まれた列の中で見えなかった。
      if (visible) _rememberDockInteraction(p);
    });
    final settings = context.read<SettingsService>();
    if (phone) return;
    if (settings.rightDockOrder.contains(p)) {
      // 右ドックはユーザー共通の1設定として保存する。
      final next = Set<CanvasDockPanel>.of(settings.defaultDockedPanels);
      if (visible) {
        next.add(p);
      } else {
        next.remove(p);
      }
      settings.setDefaultDockedPanels(next);
    } else {
      // 左ドックの開閉は現在のツールの配置として保存する。
      final layout = settings.leftDockLayoutForTool(_dockToolKey);
      final order = List<CanvasDockPanel>.of(layout.order);
      if (!order.contains(p)) order.add(p);
      final visibleSet = Set<CanvasDockPanel>.of(layout.visible);
      if (visible) {
        visibleSet.add(p);
      } else {
        visibleSet.remove(p);
      }
      settings.saveToolDockLayout(
        _dockToolKey,
        layout.copyWith(order: order, visible: visibleSet),
      );
    }
  }

  /// Only explicit PC dock actions update the cross-project visible set.
  /// Mobile overlay toggles cannot overwrite the desktop workspace.
  void _persistDesktopDockVisibility() {
    if (!mounted || !isWideScreen(context, listen: false)) return;
    // 右ドック（ユーザー共通）だけを全体設定へ書き戻す。左ドックの開閉は
    // ツール別配置が持つので、ここでは触らない。
    final settings = context.read<SettingsService>();
    final next = Set<CanvasDockPanel>.of(settings.defaultDockedPanels);
    for (final panel in settings.rightDockOrder) {
      if (_desktopPanelVisible(panel)) {
        next.add(panel);
      } else {
        next.remove(panel);
      }
    }
    settings.setDefaultDockedPanels(next);
  }

  void _toggleDesktopOrMobileDockPanel(CanvasDockPanel panel) {
    final next = !_desktopPanelVisible(canonicalCanvasDock(panel));
    setState(_closeAllOverlayPanels);
    _setDesktopPanelVisible(panel, next);
  }

  String _dockTitle(CanvasDockPanel p) {
    final l = AppLocalizations.of(context)!;
    return switch (p) {
      CanvasDockPanel.brush => l.workspaceDockPanelBrush,
      CanvasDockPanel.colorPicker => l.workspaceDockPanelColorPicker,
      CanvasDockPanel.layer => l.workspaceDockPanelLayer,
      CanvasDockPanel.tone => l.workspaceDockPanelTone,
      CanvasDockPanel.stamp => l.workspaceDockPanelStamp,
      CanvasDockPanel.penSubTool => l.workspaceDockPanelPenSubTool,
      CanvasDockPanel.brushParams => l.workspaceDockPanelBrushParams,
      CanvasDockPanel.bucket => l.workspaceDockPanelFill,
      CanvasDockPanel.eraser => l.workspaceDockPanelEraser,
      CanvasDockPanel.fill => l.workspaceDockPanelFill,
      CanvasDockPanel.selection => l.workspaceDockPanelSelection,
      CanvasDockPanel.transform => l.workspaceDockPanelTransform,
      CanvasDockPanel.blur => l.workspaceDockPanelBlur,
      CanvasDockPanel.shape => l.workspaceDockPanelShape,
      CanvasDockPanel.text => l.workspaceDockPanelText,
      CanvasDockPanel.onionSkin => l.workspaceDockPanelOnionSkin,
      CanvasDockPanel.ruler => l.workspaceDockPanelRuler,
      CanvasDockPanel.filter => l.workspaceDockPanelFilter,
      CanvasDockPanel.quickTool => l.workspaceDockPanelQuickTool,
      CanvasDockPanel.colorAdjust => l.workspaceDockPanelColorAdjust,
      CanvasDockPanel.canvasPreview => l.workspaceDockPanelCanvasPreview,
      CanvasDockPanel.reference => l.referenceWindowTitle,
    };
  }

  /// ドックの窓[panel]の見出しの、題の所（幅[width]）に置くもの。題が1行で
  /// 入れば題、入らなければ窓のアイコン（題は吹き出しと読み上げ。所有者の
  /// 判断3）。アイコンも入らない幅では何も置かない（null）。色の窓は、今の
  /// 色の見本に24pxを残す。
  Widget? _dockTitleSlot(
    BuildContext context,
    CanvasDockPanel panel,
    String title,
    double width,
  ) {
    final colorPicker = panel == CanvasDockPanel.colorPicker;
    if (_dockTitleFits(context, title, width - (colorPicker ? 8 + 24 : 0))) {
      return Text(
        title,
        maxLines: 1,
        softWrap: false,
        style: _dockTitleStyle(context),
      );
    }
    const iconSize = 18.0;
    if (width < iconSize + (colorPicker ? 8 : 0)) return null;
    return Tooltip(
      message: title,
      excludeFromSemantics: true,
      child: Semantics(
        label: title,
        child: _dockPanelIcon(
          panel,
          size: iconSize,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  /// ドックの窓の題の書式：見出しの書体の13px（題は見出しの書体の決まり。
  /// 以前は本文の書体で、タイムラインのPCの窓の題と書体が違った）。
  TextStyle _dockTitleStyle(BuildContext context) => localizedHeadingStyle(
    context,
    DefaultTextStyle.of(context).style.merge(const TextStyle(fontSize: 13)),
  );

  /// ドックの窓の題[title]が、幅[width]に1行で入るか（題の書式・
  /// 文字の大きさで測る）。
  bool _dockTitleFits(BuildContext context, String title, double width) {
    final painter = TextPainter(
      text: TextSpan(text: title, style: _dockTitleStyle(context)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout();
    final fits = painter.width <= width;
    painter.dispose();
    return fits;
  }

  IconData _dockCollapsedIcon(CanvasDockPanel panel) => switch (panel) {
    CanvasDockPanel.brush => Icons.brush_outlined,
    CanvasDockPanel.colorPicker => Icons.palette_outlined,
    CanvasDockPanel.layer => Icons.layers_outlined,
    CanvasDockPanel.tone => Icons.gradient_outlined,
    CanvasDockPanel.stamp => Icons.approval_outlined,
    CanvasDockPanel.penSubTool => Icons.draw_outlined,
    CanvasDockPanel.brushParams => Icons.opacity,
    CanvasDockPanel.bucket => Icons.format_color_fill_outlined,
    CanvasDockPanel.eraser => Icons.auto_fix_normal_outlined,
    CanvasDockPanel.fill => Icons.format_color_fill_outlined,
    CanvasDockPanel.selection => Icons.select_all_outlined,
    CanvasDockPanel.transform => Icons.transform_outlined,
    CanvasDockPanel.blur => Icons.blur_on_outlined,
    CanvasDockPanel.shape => Icons.category_outlined,
    CanvasDockPanel.text => Icons.text_fields_outlined,
    // オニオンスキンは[_dockPanelIcon]が描いた印を出す（ここは使わない）。
    CanvasDockPanel.onionSkin => Icons.filter_none_outlined,
    CanvasDockPanel.ruler => Icons.straighten_outlined,
    CanvasDockPanel.filter => Icons.tune_outlined,
    CanvasDockPanel.quickTool => Icons.flash_on_outlined,
    CanvasDockPanel.colorAdjust => Icons.color_lens_outlined,
    CanvasDockPanel.canvasPreview => Icons.map_outlined,
    CanvasDockPanel.reference => Icons.dashboard_customize_outlined,
  };

  /// ドックの窓の印。オニオンスキンだけはMaterial Iconsにふさわしい
  /// グリフが無いので描いた印（[OnionSkinIcon]）を使う。
  Widget _dockPanelIcon(
    CanvasDockPanel panel, {
    required double size,
    Color? color,
  }) => switch (panel) {
    CanvasDockPanel.onionSkin => OnionSkinIcon(size: size, color: color),
    // フィルターの窓の印は、ツールバーのフィルターボタンと同じ
    // 閃光の印（所有者の決定、2026-12-18）。
    CanvasDockPanel.filter => FilterSparkleIcon(size: size, color: color),
    _ => Icon(_dockCollapsedIcon(panel), size: size, color: color),
  };

  /// Full-scene tools keep their entire primary visual in view. Collection
  /// panels scale their contents by width, but retain vertical scrolling.
  Widget _responsiveDockBody(CanvasDockPanel panel) {
    if (panel == CanvasDockPanel.reference) return _dockBody(panel);
    // ナビゲーターは実寸で描く。本文の高さはドック幅と絵の縦横比に
    // 合わせてあるので、絵が幅いっぱいに収まる（fit縮小だと高さが
    // 220px未満のとき絵まで横に縮んでいた）。
    if (panel == CanvasDockPanel.canvasPreview) return _dockBody(panel);
    if (panel == CanvasDockPanel.penSubTool) {
      // Preserve enough height for the tabs and list controls when another
      // panel shares this column. The dock still uses its actual width.
      return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          key: const ValueKey('dockViewport-penSubTool'),
          primary: false,
          child: SizedBox(
            height: math.max(280, constraints.maxHeight),
            child: DockedPanelCloseScope(child: _dockBody(panel)),
          ),
        ),
      );
    }
    // カラーピッカーは実寸で描き、足りない高さはスクロールする。
    // 以前は全体を収める縮小（fit）で、既定の高さ216では内容が
    // 横に縮んで「正方形の窓の中の縦長の窓」に見えた（2026-12-16）。
    final isCompleteVisual = panel == CanvasDockPanel.canvasPreview;
    return DesktopDockContentViewport(
      key: ValueKey('dockViewport-${panel.name}'),
      mode: isCompleteVisual
          ? DesktopDockContentMode.fit
          : DesktopDockContentMode.scroll,
      designWidth: panel == CanvasDockPanel.brush ? 280 : 288,
      minimumContentHeight: switch (panel) {
        CanvasDockPanel.canvasPreview => 220,
        CanvasDockPanel.brush => 460,
        _ => 260,
      },
      child: DockedPanelCloseScope(child: _dockBody(panel)),
    );
  }

  Widget _dockBody(CanvasDockPanel p) => switch (p) {
    CanvasDockPanel.brush => _penSubToolPanel(),
    CanvasDockPanel.colorPicker => _colorPickerPanel(),
    CanvasDockPanel.layer => LayerPanel(
      projectId: widget.projectId,
      sceneId: _currentSceneId,
      frameIndex: _currentFrame,
      dockedMode: true,
      currentLayerId: _currentLayerId,
      selectAllToken: _layerSelectAllToken,
      selectionMask: _canvasSelectionMask,
      onClose: () => _setDesktopPanelVisible(CanvasDockPanel.layer, false),
      onEditTextLayer: _onEditTextLayerTapped,
      onLayerSelected: _selectDrawingLayer,
      selectionLayerActive: _editingSelection,
      onSelectSelectionLayer: _selectSelectionLayer,
      onResetSelection: _resetSelectionFromLayer,
      onInvertSelection: _invertSelectionFromLayer,
      onSelectionFromLayer: _selectionFromLayer,
      onImportImage: _pickImageToPlace,
    ),
    CanvasDockPanel.tone => _penSubToolPanel(),
    CanvasDockPanel.stamp => _penSubToolPanel(),
    // 太さ・不透明度の2行は大きな文字で既定の高さを超える。窓を
    // 縮めたときもはみ出さずスクロールで届くようにする。
    CanvasDockPanel.brushParams => SingleChildScrollView(
      child: _brushSizeSlider(docked: true),
    ).clipListInk(),
    CanvasDockPanel.penSubTool => Offstage(
      offstage: _pendingBrushOutlineEyedropper != null,
      child: _penSubToolPanel(),
    ),
    // clipListInk: 窓の面（DecoratedBox）の下にListTileの色・波紋が
    // 隠れないよう、スクロール範囲と同じ大きさの透明なMaterialを置く
    // （文字の窓の縁取りスイッチ等。PanelSurfaceを持つパネルは自前で
    // 持つが、ここで包んでも二重にはならない）。
    CanvasDockPanel.bucket => SingleChildScrollView(
      child: _fillPanel(),
    ).clipListInk(),
    CanvasDockPanel.eraser => SingleChildScrollView(
      child: _eraserPanel(),
    ).clipListInk(),
    CanvasDockPanel.fill => SingleChildScrollView(
      child: _fillPanel(),
    ).clipListInk(),
    CanvasDockPanel.selection => SingleChildScrollView(
      child: _selectionPanel(),
    ).clipListInk(),
    CanvasDockPanel.transform => SingleChildScrollView(
      child: _transformPanel(),
    ).clipListInk(),
    CanvasDockPanel.blur => _blurPanel(),
    CanvasDockPanel.shape => _shapePanel(),
    CanvasDockPanel.text => SingleChildScrollView(
      child: _textPanel(),
    ).clipListInk(),
    CanvasDockPanel.onionSkin => _onionSkinPanel(),
    CanvasDockPanel.ruler => _rulerPanel(),
    CanvasDockPanel.filter => _filterPanel(),
    CanvasDockPanel.quickTool => _quickToolPanel(),
    CanvasDockPanel.colorAdjust => _colorAdjustPanel(),
    CanvasDockPanel.canvasPreview => CanvasPreviewNavigator(
      projectId: widget.projectId,
      sceneId: _currentSceneId,
      frameIndex: _currentFrame,
      viewport: _navigatorViewport,
      onNavigate: _navigateTo,
      onClose: () =>
          _setDesktopPanelVisible(CanvasDockPanel.canvasPreview, false),
      showCloseButton: false,
    ),
    CanvasDockPanel.reference => _referenceWindow(),
  };

  /// Centres the canvas view on [target] (0–1 across the picture), from the
  /// canvas preview.
  void _navigateTo(Offset target) => setState(() {
    _navigatorViewRequest = CanvasViewRequest(
      (_navigatorViewRequest?.serial ?? 0) + 1,
      CanvasViewAction.centerOn,
      normalizedCenter: target,
    );
  });

  Widget _referenceWindow() => ReferenceWindow(
    controller: _referenceImage,
    onClose: () => _setDesktopPanelVisible(CanvasDockPanel.reference, false),
  );

  /// An empty dock takes zero width at rest, but becomes a temporary
  /// Folded-width drop target while a window is being dragged.
  Widget _desktopEmptyDockDropTarget({required bool right}) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: PcDockColumn.foldedWidth,
      child: DragTarget<CanvasDockPanel>(
        key: ValueKey(
          right ? 'desktopEmptyRightDockDrop' : 'desktopEmptyLeftDockDrop',
        ),
        onWillAcceptWithDetails: (_) => true,
        onAcceptWithDetails: (details) =>
            context.read<SettingsService>().moveDesktopDockPanelForTool(
              _dockToolKey,
              details.data,
              toRight: _physicalDockSideIsRight(right),
            ),
        builder: (context, candidates, _) => DecoratedBox(
          decoration: BoxDecoration(
            color: candidates.isEmpty
                ? scheme.surfaceContainerLow
                : scheme.primaryContainer,
            border: Border.all(
              color: candidates.isEmpty
                  ? scheme.outlineVariant
                  : scheme.primary,
            ),
          ),
          child: Center(child: Icon(Icons.add, color: scheme.onSurfaceVariant)),
        ),
      ),
    );
  }

  Widget _desktopDockWindow(
    CanvasDockPanel p, {
    required bool right,
    double? fittedBodyHeight,
    bool automaticallyCollapsed = false,
  }) {
    final settings = context.watch<SettingsService>();
    final scheme = Theme.of(context).colorScheme;
    final title = _dockTitle(p);
    final height =
        fittedBodyHeight ?? _dockDragHeight[p] ?? settings.desktopDockHeight(p);
    final l = AppLocalizations.of(context)!;
    final collapsed =
        settings.isDesktopDockCollapsed(p) || automaticallyCollapsed;
    final foldsLeft = !right;
    return Listener(
      onPointerDown: (_) => _rememberDockInteraction(p),
      child: Align(
        // Without heightFactor, a single window can occupy the full dock column
        // and end up vertically centered. Each dock window must instead take
        // only its own height and stack from the top of the canvas viewport.
        alignment: foldsLeft ? Alignment.topLeft : Alignment.topRight,
        heightFactor: 1,
        child: SizedBox(
          // All expanded windows have exactly the width of their dock column.
          width: collapsed ? PcDockColumn.foldedWidth : double.infinity,
          child: DragTarget<CanvasDockPanel>(
            key: ValueKey('dockTarget-${p.name}'),
            onWillAcceptWithDetails: (d) => d.data != p,
            onAcceptWithDetails: (d) => settings.moveDesktopDockPanelForTool(
              _dockToolKey,
              d.data,
              toRight: _physicalDockSideIsRight(right),
              before: p,
            ),
            builder: (context, candidates, _) => Container(
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border.all(
                  color: candidates.isEmpty
                      ? scheme.outlineVariant
                      : scheme.primary,
                ),
              ),
              child: collapsed
                  ? SizedBox(
                      height: 40,
                      child: Draggable<CanvasDockPanel>(
                        key: ValueKey('dockCollapsedDrag-${p.name}'),
                        data: p,
                        onDragStarted: () => _setDesktopDockDragging(true),
                        onDragEnd: (_) => _setDesktopDockDragging(false),
                        feedback: Material(
                          color: scheme.surfaceContainerHighest,
                          elevation: 4,
                          child: SizedBox(
                            width: PcDockColumn.foldedWidth,
                            height: 40,
                            child: _dockPanelIcon(p, size: 24),
                          ),
                        ),
                        childWhenDragging: const SizedBox(
                          width: PcDockColumn.foldedWidth,
                          height: 40,
                        ),
                        child: MouseRegion(
                          cursor: SystemMouseCursors.grab,
                          child: IconButton(
                            key: ValueKey('dockExpand-${p.name}'),
                            tooltip: '$title · ${l.filterPanelExpand}',
                            onPressed: () => _expandDesktopDock(p, settings),
                            icon: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _dockPanelIcon(p, size: 18),
                                Icon(
                                  foldsLeft
                                      ? Icons.chevron_right
                                      : Icons.chevron_left,
                                  size: 13,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: PcDensity.paneHeaderHeight,
                          child: Row(
                            children: [
                              Draggable<CanvasDockPanel>(
                                data: p,
                                onDragStarted: () =>
                                    _setDesktopDockDragging(true),
                                onDragEnd: (_) =>
                                    _setDesktopDockDragging(false),
                                feedback: Material(
                                  color: scheme.surfaceContainerHighest,
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Text(title),
                                  ),
                                ),
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.grab,
                                  child: SizedBox(
                                    key: ValueKey('dockDrag-${p.name}'),
                                    width: 24,
                                    child: Icon(
                                      Icons.drag_indicator,
                                      size: 16,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                // 窓の題は「…」で切らない：入らない幅では窓の
                                // アイコンを出し、題は吹き出しと読み上げで伝える
                                // （所有者の判断3。簡体字のドック200pxで色の窓の
                                // 題が「取…」と切れた）。色の窓は、今の色の
                                // 見本に24pxを残す。
                                child: LayoutBuilder(
                                  builder: (context, box) {
                                    final slot = _dockTitleSlot(
                                      context,
                                      p,
                                      title,
                                      box.maxWidth,
                                    );
                                    return Row(
                                      children: [
                                        ?slot,
                                        if (p ==
                                            CanvasDockPanel.colorPicker) ...[
                                          if (slot != null)
                                            const SizedBox(width: 8),
                                          Expanded(
                                            child: IgnorePointer(
                                              child: Semantics(
                                                label: l
                                                    .colorPickerCurrentColorLabel,
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(3),
                                                  child: SizedBox(
                                                    key: const ValueKey(
                                                      'pc-color-picker-current-chip',
                                                    ),
                                                    height: 16,
                                                    child: Stack(
                                                      fit: StackFit.expand,
                                                      children: [
                                                        ColoredBox(
                                                          color: scheme
                                                              .surfaceContainerHighest,
                                                        ),
                                                        ColoredBox(
                                                          color: _currentColor,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    );
                                  },
                                ),
                              ),
                              IconButton(
                                key: ValueKey('dockCollapse-${p.name}'),
                                tooltip: l.filterPanelCollapse,
                                constraints: const BoxConstraints.tightFor(
                                  width: 24,
                                  height: 22,
                                ),
                                padding: EdgeInsets.zero,
                                onPressed: () =>
                                    _collapseDesktopDock(p, settings),
                                icon: Icon(
                                  foldsLeft
                                      ? Icons.chevron_left
                                      : Icons.chevron_right,
                                  size: 18,
                                ),
                              ),
                              PopupMenuButton<String>(
                                key: ValueKey('dockMenu-${p.name}'),
                                icon: Icon(
                                  Icons.more_vert,
                                  size: 16,
                                  color: paperMenuButtonInk(context),
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                  width: 24,
                                  height: 22,
                                ),
                                // 窓の見出しは用紙の上。
                                iconColor: paperMenuButtonInk(context),
                                onSelected: (action) {
                                  if (action == 'hide') {
                                    _setDesktopPanelVisible(p, false);
                                  } else {
                                    settings.moveDesktopDockPanelForTool(
                                      _dockToolKey,
                                      p,
                                      toRight: _physicalDockSideIsRight(
                                        action == 'right',
                                      ),
                                    );
                                  }
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'left',
                                    child: Text(
                                      settings.isLeftHanded
                                          ? l.pcWorkspaceLayoutRightOrderSection
                                          : l.pcWorkspaceLayoutToolOrderSection,
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'right',
                                    child: Text(
                                      settings.isLeftHanded
                                          ? l.pcWorkspaceLayoutToolOrderSection
                                          : l.pcWorkspaceLayoutRightOrderSection,
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'hide',
                                    child: Text(l.commonClose),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          height: height,
                          child: DockedPanelScope(
                            child: _responsiveDockBody(p),
                          ),
                        ),
                        MouseRegion(
                          cursor: SystemMouseCursors.resizeUpDown,
                          child: GestureDetector(
                            key: ValueKey('dockResize-${p.name}'),
                            behavior: HitTestBehavior.opaque,
                            onVerticalDragUpdate: (d) => setState(() {
                              // 今表示されている高さから動かす（既定の
                              // 高さが幅・比率で決まる窓でも跳ねない）。
                              _dockDragHeight[p] = (height + d.delta.dy).clamp(
                                80.0,
                                700.0,
                              );
                            }),
                            onVerticalDragEnd: (_) {
                              final value = _dockDragHeight.remove(p);
                              if (value != null) {
                                settings.setDesktopDockHeight(p, value);
                              }
                            },
                            child: SizedBox(
                              height: 10,
                              child: Center(
                                child: Container(
                                  width: 36,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: scheme.outlineVariant,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  /// The toolbar last built for each orientation: kept while its settings
  /// stay the same, so that a rebuild of this screen for anything else (a
  /// frame change while the frame strip is scrubbed) does not rebuild every
  /// toolbar button. Its callbacks read this state when they are called.
  final Map<bool, ToolbarWidget> _toolbars = {};

  /// 常設ツールバー本体。[vertical]がtrueの場合は左側（左利きモードでは
  /// 右側）の縦レールとして、falseの場合は画面下部の横並びバーとして
  /// 表示する。
  Widget _buildToolbarWidget({required bool vertical}) {
    final built = _newToolbarWidget(vertical: vertical);
    final kept = _toolbars[vertical];
    if (kept != null && kept.sameSettingsAs(built)) return kept;
    return _toolbars[vertical] = built;
  }

  /// ツールバー（と選択ツールの窓の種類の切り替え）からツールを選ぶ。
  void _chooseTool(DrawingTool tool) {
    setState(() {
      _currentTool = tool;
      // 描画ツールを選んだらフレーム複数選択モードは終える（残ったまま
      // だとバーがキャンバスを押し上げ、ペン一覧もドックから消えた。
      // 2026-12-21監査）。
      _frameMultiSelectMode = false;
      _selectedFrameIndices = {};
      _filterBulkFrames = null;
    });
    _recordCanvasAutomation(
      'canvas.tool',
      tool.name,
      args: {'tool': tool.name},
    );
  }

  ToolbarWidget _newToolbarWidget({required bool vertical}) => ToolbarWidget(
    vertical: vertical,
    // PCの左ツールバーには描画・編集の道具を集める（フィルター・色調・
    // 変形・フレーム複数選択・フレーム全消し）。設定・表示・ファイルは
    // 上部ヘッダー（所有者の依頼、2026-12-18）。スマホは従来どおり。
    pcRail: vertical && isWideScreen(context),
    onFilterTap: _toggleFilterPanel,
    onColorAdjustTap: () =>
        _toggleDesktopOrMobileDockPanel(CanvasDockPanel.colorAdjust),
    onTransformTap: () => _openMeshTransformPanel(chooseDensity: true),
    onFrameMultiSelectTap: _toggleFrameMultiSelect,
    onClearFrameTap: _confirmClearFrame,
    filterSelected: _showFilterPanel,
    colorAdjustSelected: _showColorAdjustPanel,
    transformSelected: _currentTool == DrawingTool.meshTransform,
    frameMultiSelectSelected: _frameMultiSelectMode,
    selectionLayerActive: _editingSelection,
    currentTool: _currentTool,
    currentColor: _currentColor,
    isStampSelected: _currentSubTool == PenSubTool.stamp,
    lastSelectTool: _lastSelectTool,
    isLassoFillActive:
        _currentTool == DrawingTool.lasso &&
        _currentSubTool == PenSubTool.lassoFill,
    shapeKind: _shapeKind,
    onToolSelected: _chooseTool,
    onColorTap: () =>
        _toggleDesktopOrMobileDockPanel(CanvasDockPanel.colorPicker),
    onLayerTap: () => _toggleDesktopOrMobileDockPanel(CanvasDockPanel.layer),
    onPenLongPress: () =>
        _toggleDesktopOrMobileDockPanel(CanvasDockPanel.penSubTool),
    onFingerLongPress: () => _showFingerSubMenu(context),
    onFingerMenuAt: (pos) => _showFingerSubMenu(context, pos),
    onTextTap: () => setState(() => _currentTool = DrawingTool.text),
    // PCでは通常クリックで図形ツールへ持ち替え、左ドックの図形窓＋
    // カラーピッカーを出す（スマホ式ボトムシートにしない）。
    // 右クリック／長押しでは種類を選ぶ小さなメニューを出す。
    onShapeTap: () {
      if (isWideScreen(context, listen: false)) {
        setState(() {
          if (_shapeKind == ShapeKind.off) _shapeKind = ShapeKind.line;
          _currentTool = DrawingTool.shape;
          _frameMultiSelectMode = false;
          _selectedFrameIndices = {};
        });
      } else {
        _showShapeMenu(context);
      }
    },
    onShapeMenuAt: (pos) => _showShapeMenu(context, pos),
    onQuickToolTap: _applyNextQuickTool,
    onQuickToolLongPress: () =>
        _toggleDesktopOrMobileDockPanel(CanvasDockPanel.quickTool),
    // 手動保存（セーブツリー）：「キャンバス → 保存 → キャンバスへ戻る」
    onSaveTap: () => _runAutomationBlockedAction(
      () => context.push('/save-tree/${widget.projectId}'),
    ),
    // 投げ縄塗り：ペンのサブツールではなくバケツ長押しメニューから
    // 選べるようにする（投げ縄で囲った範囲を塗る点でバケツ塗りに
    // 近いため）。
    onLassoFillSelected: () => setState(() {
      _currentSubTool = PenSubTool.lassoFill;
      _currentTool = DrawingTool.lasso;
    }),
    // 定規ボタン（キャンバス上部バーからツールバー内へ移設）。
    onRulerTap: _toggleRuler,
  );

  Widget _brushSizeSlider({required bool docked}) => BrushSizeSlider(
    brushSize: _toolBrushSize ?? _brushSize,
    opacity: _toolBrushOpacity ?? _brushOpacity,
    initiallyExpanded: docked,
    // PCドック下部ではほかのツール窓と同じ背景のある窓にする。
    windowed: docked,
    onChangeEnd: () => context.read<BrushService>().commitRememberedValues(),
    onAdjustingChanged: (adjusting) {
      if (_adjustingBrushParams != adjusting) {
        setState(() => _adjustingBrushParams = adjusting);
      }
    },
    onSizeChanged: (v) {
      _setBrushSize(v, remember: true);
      _recordCanvasAutomation(
        'canvas.brushSize',
        'Brush size',
        args: {'value': v},
      );
    },
    onOpacityChanged: (v) {
      _setBrushOpacity(v, remember: true);
      _recordCanvasAutomation(
        'canvas.brushOpacity',
        'Brush opacity',
        args: {'value': v},
      );
    },
    strength: _toolStrength,
    autoExpand: _autoExpandStrengthSlider,
    autoExpandKey: _currentTool.name,
    onAutoExpanded: _markStrengthSliderSeen,
    onStrengthChanged: (v) {
      _setToolStrength(v, remember: true);
      _recordCanvasAutomation(
        'canvas.toolStrength',
        'Tool strength',
        args: {'value': v},
      );
    },
  );

  /// 太さ・不透明度（指・ぼかし・モザイクでは範囲・度合い）のプレビュー。
  /// スライダーを触っている間だけキャンバス中央に出し、離せば消える。
  /// 円の直径は今の太さ（画面に収まるよう最大320pxまで）、色は今の色に
  /// 今の不透明度を掛けたもの。消しゴムは色が無いので市松模様の円で
  /// 消える範囲を示す。
  Widget _brushParamPreview() {
    final size = _toolBrushSize ?? _brushSize;
    final opacity = _toolBrushOpacity ?? _brushOpacity;
    final strength = _toolStrength;
    final diameter = size.clamp(6.0, 320.0);
    final scheme = Theme.of(context).colorScheme;
    final erasing = _currentTool == DrawingTool.eraser;
    final label = strength != null
        ? '${size.round()}px · $strength'
        : '${size.round()}px · $opacity%';
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: const ValueKey('brushParamPreview'),
            width: diameter,
            height: diameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: erasing || strength != null
                  ? null
                  : _currentColor.withValues(alpha: opacity / 100),
              border: Border.all(color: scheme.outline, width: 1),
            ),
            child: erasing || strength != null
                ? CustomPaint(painter: _CheckerCirclePainter(scheme))
                : null,
          ),
          const SizedBox(height: 8),
          Material(
            color: scheme.inverseSurface,
            borderRadius: BorderRadius.circular(999),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              child: Text(
                label,
                style: TextStyle(fontSize: 13, color: scheme.onInverseSurface),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRightDockColumn() => _dockedPanelStack(right: true);

  /// Every column is confined to the canvas row above the frame strip.
  /// Preferred per-window heights shrink to fit when possible; otherwise
  /// the dock column scrolls without overlapping the frame timeline.
  Widget _dockedPanelStack({required bool right}) => LayoutBuilder(
    builder: (context, constraints) {
      final settings = context.watch<SettingsService>();
      final visible = _physicalDockOrder(
        settings,
        right: right,
      ).where((panel) => _visibleInDock(settings, panel)).toList();
      final fitted = _dockColumnFoldedForWidth == right
          ? DesktopDockLayout(
              automaticallyCollapsed: visible.toSet(),
              bodyHeights: const {},
            )
          : _fitDesktopDock(
              settings,
              visible,
              constraints.maxHeight,
              columnWidth: constraints.maxWidth,
            );
      final heights = fitted.bodyHeights;
      return ClipRect(
        child: Scrollbar(
          controller: right
              ? _desktopRightDockScrollCtrl
              : _desktopLeftDockScrollCtrl,
          child: SingleChildScrollView(
            key: ValueKey(
              right ? 'desktopRightDockScroll' : 'desktopLeftDockScroll',
            ),
            controller: right
                ? _desktopRightDockScrollCtrl
                : _desktopLeftDockScrollCtrl,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const SizedBox(height: DesktopDockColumnFit.gap),
                  _desktopDockWindow(
                    visible[i],
                    right: right,
                    fittedBodyHeight: heights[visible[i]],
                    automaticallyCollapsed: fitted.automaticallyCollapsed
                        .contains(visible[i]),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _colorPickerPanel() => ColorPickerPanel(
    showCloseBar: !isWideScreen(context),
    currentColor: _currentColor,
    onColorChanged: (color) {
      context.read<BrushService>().setCurrentColor(color);
      _recordCanvasAutomation(
        'canvas.color',
        'Color',
        args: {'argb': color.toARGB32()},
      );
    },
    onClose: () => _setDesktopPanelVisible(CanvasDockPanel.colorPicker, false),
    // カラーピッカー内のスポイトボタン：スポイトツールへ切り替えて
    // キャンバス上の色を取得できるようにする
    onEyedropperTap: () {
      // 先に閉じてからツールを替える（替えた後だとスポイト用の左ドック
      // 配置に「カラーピッカー非表示」が保存されてしまう）。
      _setDesktopPanelVisible(CanvasDockPanel.colorPicker, false);
      setState(() => _currentTool = DrawingTool.eyedropper);
    },
  );

  Widget _brushPanel() => BrushPanel(
    dockedMode: isWideScreen(context),
    onClose: () => _setDesktopPanelVisible(CanvasDockPanel.brush, false),
    onEyedropOutlineColor: _startBrushOutlineEyedropper,
  );

  Widget _tonePanel() => TonePanel(
    onClose: () => _setDesktopPanelVisible(CanvasDockPanel.tone, false),
  );

  Widget _stampPanel() => StampPanel(
    onClose: () => _setDesktopPanelVisible(CanvasDockPanel.stamp, false),
  );

  Widget _penSubToolPanel() => PenSubToolPanel(
    currentTool: _currentTool,
    currentSubTool: _currentSubTool,
    onSubToolSelected: (subTool) {
      setState(() {
        _currentSubTool = subTool;
        _currentTool = subTool == PenSubTool.lassoFill
            ? DrawingTool.lasso
            : DrawingTool.pen;
      });
    },
    onClose: () => _setDesktopPanelVisible(CanvasDockPanel.penSubTool, false),
    // The full Brush/Tone/Stamp managers now live inside the tabbed panel.
    // Preserve outline-color eyedropper while editing a copied brush.
    onEyedropOutlineColor: _startBrushOutlineEyedropper,
  );

  Widget _onionSkinPanel() => OnionSkinPanel(
    settings: _onionSkinSettings,
    onChanged: (s) => setState(() => _onionSkinSettings = s),
    onClose: () => _setDesktopPanelVisible(CanvasDockPanel.onionSkin, false),
  );

  Widget _rulerPanel() {
    final tileManager = context.read<ProjectService>().tileManagerOf(
      widget.projectId,
    );
    return RulerPanel(
      activeRuler: _activeRuler,
      onRulerChanged: _setActiveRulerLive,
      onClose: () => _setDesktopPanelVisible(CanvasDockPanel.ruler, false),
      canvasWidth: tileManager.canvasWidth,
      canvasHeight: tileManager.canvasHeight,
    );
  }

  /// 定規は作業中のガイド。定規に沿って描いたストロークは描画履歴に残る。
  void _setActiveRulerLive(Ruler? r) {
    setState(() => _activeRuler = r);
  }

  /// Whether the filter panel is working on the canvas — always, while it is
  /// open: the canvas shows the filter's preview, and a touch there moves
  /// the filter's handles (sphere shading's light, the fisheye's centre) or
  /// picks a colour. Touches must reach the canvas, so the outside-tap
  /// barrier is left transparent to input while the floating focus menu
  /// handles its own controls.
  bool _filterPanelUsesCanvas() => _showFilterPanel;

  /// Undo from the keyboard or a two-finger tap: while a filter is being
  /// adjusted it takes back the filter's last edit (the canvas's own history
  /// is left alone until the filter is applied or closed).
  void _undo() {
    // 画像を置いている間は、適用・キャンセルするまで取り消さない。
    if (_imagePlacement != null) return;
    final filters = context.read<FilterService>();
    if (_showFilterPanel && filters.currentFilter != null) {
      filters.undoFilterEdit();
    } else {
      _applyArtworkHistory(redo: false);
    }
  }

  void _redo() {
    if (_imagePlacement != null) return;
    final filters = context.read<FilterService>();
    if (_showFilterPanel && filters.currentFilter != null) {
      filters.redoFilterEdit();
    } else {
      _applyArtworkHistory(redo: true);
    }
  }

  void _applyArtworkHistory({required bool redo}) {
    if (_currentTool == DrawingTool.meshTransform) {
      // 自由変形・メッシュ変形の間の取り消しは、まだ適用していない変形を
      // 取り消す。隠れたレイヤーを取り消すと、見本は前の絵のままで、
      // 「適用」が取り消した絵を書き戻していた。
      if (!redo) _cancelMeshTransform();
      return;
    }
    final tiles = context.read<ProjectService>().tileManagerOf(
      widget.projectId,
    );
    if (tiles.isRecordingUndo ||
        _canvasAreaKey.currentState?.isShapePreviewActive == true) {
      return;
    }
    final projects = context.read<ProjectService>();
    final history = context.read<UndoManager>();
    final id = widget.projectId;
    if (redo ? !history.canRedoFor(id) : !history.canUndoFor(id)) return;
    final sceneBefore = _currentSceneId;
    final target = redo
        ? history.redo(projectId: id)
        : history.undo(projectId: id);
    final movedScene = target == null || target.sceneId == sceneBefore
        ? null
        : projects.sceneOf(id, target.sceneId);
    if (movedScene != null && movedScene.frames.isNotEmpty) {
      // 別のシーンのコマへ移った：キャンバスにはシーンの名前が出ないので、
      // どこへ移ったかを知らせる（知らせないと、絵が消えたように見えた）。
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.canvasHistoryMovedToScene(
              sceneLabel(l10n, movedScene),
              target!.frameIndex.clamp(0, movedScene.frames.length - 1) + 1,
            ),
          ),
        ),
      );
    }
    setState(() {
      if (target != null) {
        final scene = projects.sceneOf(id, target.sceneId);
        if (scene != null && scene.frames.isNotEmpty) {
          if (target.sceneId != _currentSceneId) {
            _selectedFrameIndices.clear();
            _filterBulkFrames = null;
          }
          _historySceneId = target.sceneId;
          _currentFrame = target.frameIndex.clamp(0, scene.frames.length - 1);
        }
      }
      _canvasContentRevision++;
    });
  }

  /// Whether the filter's UI has the screen, so the selection's own editing
  /// UI (its tool bar, transform sliders, handles on the canvas and the
  /// invert button) steps aside: on a phone while the filter panel is open
  /// (it runs along the bottom), on a wide screen while a filter is being
  /// adjusted in the docked panel. Both are never shown together; applying,
  /// cancelling or closing the filter brings the selection's UI back, with
  /// the selection as it was. Touches on the canvas then only reach the
  /// filter's handles.
  bool _selectionEditingGivesWay(bool isDesktop) =>
      _showFilterPanel &&
      (!isDesktop || context.watch<FilterService>().currentFilter != null);

  /// The filter's preview to show on the canvas in place of the current
  /// layer, while a filter is being adjusted.
  ui.Image? _filterCanvasPreviewShown() {
    final filter = context.watch<FilterService>().currentFilter;
    if (!_showFilterPanel || filter == null) return null;
    return _filterCanvasPreview;
  }

  /// Prism's result goes on in Linear Dodge (the layer is switched to it
  /// when applied), so its preview is drawn that way too.
  model.LayerBlendMode? _filterCanvasPreviewBlendMode() =>
      context.watch<FilterService>().currentFilter?.kind == FilterKind.prism &&
          _canvasSelectionMask == null
      ? model.LayerBlendMode.linearDodge
      : null;

  void _setFilterCanvasPreview(ui.Image? image) {
    if (!mounted) {
      image?.dispose();
      return;
    }
    setState(() {
      _filterCanvasPreview?.dispose();
      _filterCanvasPreview = image;
    });
  }

  /// What the filter being edited shows on the canvas to drag (sphere
  /// shading's light, the fisheye's centre), while the filter panel is open.
  FilterCanvasGizmo? _filterCanvasGizmo(Project? project) {
    final filter = context.watch<FilterService>().currentFilter;
    if (!_showFilterPanel || filter == null || project == null) return null;
    return filterCanvasGizmoFor(
      filter,
      project.drawingWidth,
      project.drawingHeight,
    );
  }

  /// The glasses filter's lens area, while that filter is adjusted.
  FilterLensMask? _filterLensMaskShown() {
    final filter = context.watch<FilterService>().currentFilter;
    if (!_showFilterPanel || filter?.kind != FilterKind.lensDistortion) {
      return null;
    }
    return _filterLensMask;
  }

  /// A stroke or fill on the canvas finished: the new lens area, one step
  /// of the filter's Undo.
  void _editFilterLensMask(Uint8List coverage) {
    final tm = context.read<ProjectService>().tileManagerOf(widget.projectId);
    _filterLensMask.edit(
      coverage,
      tm.canvasWidth,
      tm.canvasHeight,
      context.read<FilterService>().recordFilterEdit,
    );
  }

  void _moveFilterGizmo(Project? project, FilterCanvasGizmo gizmo) {
    final service = context.read<FilterService>();
    final filter = service.currentFilter;
    if (filter == null || project == null) return;
    service.moveCanvasGizmo(
      filter.id,
      gizmo,
      project.drawingWidth,
      project.drawingHeight,
    );
  }

  /// The selection layer of the current frame, if there is one: the
  /// selection itself as a layer, which drawing filters can target (only
  /// the kinds in [filterAppliesToSelection]).
  String? _selectionLayerId() => context
      .read<ProjectService>()
      .layersOf(widget.projectId, _currentSceneId, _currentFrame)
      .where((l) => l.type == model.LayerType.selection)
      .firstOrNull
      ?.id;

  Widget _filterPanel({bool bottomBar = false}) {
    // 選択レイヤーを選んでいる間は、選択範囲そのものが対象になる：形を変える
    // フィルターだけが使える（[filterAppliesToSelection]）。選択レイヤーが
    // 無いコマでは、従来どおりフィルターは適用できない。
    final selectionLayerId = _editingSelection ? _selectionLayerId() : null;
    return FilterPanel(
      projectId: widget.projectId,
      sceneId: _currentSceneId,
      layerId: selectionLayerId ?? (_editingSelection ? null : _currentLayerId),
      targetIsSelection: selectionLayerId != null,
      frameIndex: _currentFrame,
      bulkFrameIndices: _filterBulkFrames,
      activeCanvasEyedropperTarget: _filterColorEyedropperTarget,
      onStartCanvasEyedropper: _toggleFilterColorEyedropper,
      bottomBar: bottomBar,
      // The immersive menu is reparented from the dock/bottom row into the
      // canvas overlay. Preserve the active filter across that widget move on
      // both phone and desktop layouts.
      preserveCurrentFilterOnMount: bottomBar,
      onCanvasPreviewChanged: _setFilterCanvasPreview,
      autoLineartEditor: _autoLineartEditor,
      selectionMask: _canvasSelectionMask,
      onInvertSelection: () => setState(() => _invertSelectionToken++),
      lensMask: _filterLensMask,
      onClose: _closeFilterFocusMenu,
    );
  }

  void _closeFilterFocusMenu() {
    _autoLineartEditor.value = null;
    setState(() {
      _filterLensMask.reset();
      _filterCanvasPreview?.dispose();
      _filterCanvasPreview = null;
      _showFilterPanel = false;
      if (_dockToolKey == CanvasDockPanel.filter.name) {
        _dockToolKey = _currentTool.name;
      }
      _filterBulkFrames = null;
      if (_frameMultiSelectMode) {
        _frameMultiSelectMode = false;
        _selectedFrameIndices = {};
      }
    });
    _persistDesktopDockVisibility();
  }

  /// 手法の選択行（「やること」単位の窓の中で手法を選ぶ）。
  Widget _methodChoiceRow(List<(String, bool, VoidCallback)> choices) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (label, selected, onTap) in choices)
            ChoiceChip(
              label: Text(label, style: const TextStyle(fontSize: 12)),
              selected: selected,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => onTap(),
            ),
        ],
      ),
    );
  }

  Widget _eraserPanel() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [_brushSizeSlider(docked: true)],
  );

  Widget _fillPanel() {
    final l10n = AppLocalizations.of(context)!;
    final lasso = _currentTool == DrawingTool.lasso;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _methodChoiceRow([
          (
            l10n.settingsBucketTitle,
            !lasso,
            () => setState(() => _currentTool = DrawingTool.bucket),
          ),
          (
            l10n.penSubToolTabLassoFill,
            lasso,
            () => setState(() {
              _currentSubTool = PenSubTool.lassoFill;
              _currentTool = DrawingTool.lasso;
            }),
          ),
        ]),
        if (lasso) ...[
          _brushSizeSlider(docked: true),
          SizedBox(height: 320, child: LassoFillToneSheet(onClose: () {})),
        ] else
          const BucketPanel(),
      ],
    );
  }

  Widget _selectionPanel() {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _methodChoiceRow([
          (
            l10n.toolbarSelectRect,
            _currentTool == DrawingTool.selectRect,
            () => _chooseTool(DrawingTool.selectRect),
          ),
          (
            l10n.toolbarSelectLasso,
            _currentTool == DrawingTool.selectLasso,
            () => _chooseTool(DrawingTool.selectLasso),
          ),
          (
            l10n.toolbarSelectMagicWand,
            _currentTool == DrawingTool.selectMagicWand,
            () => _chooseTool(DrawingTool.selectMagicWand),
          ),
        ]),
        _selectionToolBar(context),
      ],
    );
  }

  Widget _transformPanel() {
    final l10n = AppLocalizations.of(context)!;
    if (_currentTool == DrawingTool.meshTransform) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _methodChoiceRow([
            (l10n.canvasSelectionUnifiedTransform, false, _cancelMeshTransform),
            (
              l10n.canvasSelectionFreeTransform,
              _meshDensity <= 1,
              () => setState(() => _meshDensity = 1),
            ),
            (
              l10n.canvasSelectionMeshTransform,
              _meshDensity > 1,
              () => setState(() => _meshDensity = 3),
            ),
          ]),
          _meshTransformPanel(embedded: true),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _methodChoiceRow([
          (l10n.canvasSelectionUnifiedTransform, true, () {}),
          (
            l10n.canvasSelectionFreeTransform,
            false,
            () => _openMeshTransformPanel(selectionOnly: _hasActiveSelection),
          ),
          (
            l10n.canvasSelectionMeshTransform,
            false,
            () => _openMeshTransformPanel(
              density: 3,
              selectionOnly: _hasActiveSelection,
            ),
          ),
        ]),
        if (_hasActiveSelection)
          SelectionTransformSliders(
            moveX: _selectionMoveX,
            moveY: _selectionMoveY,
            scale: _selectionScale,
            rotateDeg: _selectionRotateDeg,
            maxMove: _selectionSliderMaxMove(context),
            onChanged: ({moveX, moveY, scale, rotateDeg}) => setState(() {
              _selectionMoveX = moveX ?? _selectionMoveX;
              _selectionMoveY = moveY ?? _selectionMoveY;
              _selectionScale = scale ?? _selectionScale;
              _selectionRotateDeg = rotateDeg ?? _selectionRotateDeg;
            }),
            onCommit: () => setState(() {
              _selectionTransformCommitValues = (
                moveX: _selectionMoveX,
                moveY: _selectionMoveY,
                scale: _selectionScale,
                rotateDeg: _selectionRotateDeg,
              );
              _selectionTransformCommitToken++;
              _resetSelectionSliders();
            }),
          ),
      ],
    );
  }

  Widget _blurPanel() {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _methodChoiceRow([
          (
            l10n.toolbarFingerSubtoolWarp,
            _currentTool == DrawingTool.finger,
            () => _chooseTool(DrawingTool.finger),
          ),
          (
            l10n.toolbarItemBlur,
            _currentTool == DrawingTool.blur,
            () => _chooseTool(DrawingTool.blur),
          ),
          (
            l10n.toolbarItemMosaic,
            _currentTool == DrawingTool.mosaic,
            () => _chooseTool(DrawingTool.mosaic),
          ),
        ]),
        _brushSizeSlider(docked: true),
      ],
    );
  }

  Widget _shapePanel() {
    final l10n = AppLocalizations.of(context)!;
    void choose(ShapeKind kind) => setState(() {
      _shapeKind = kind;
      _currentTool = kind == ShapeKind.off
          ? DrawingTool.pen
          : DrawingTool.shape;
    });
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _methodChoiceRow([
          (
            l10n.canvasShapeLine,
            _shapeKind == ShapeKind.line,
            () => choose(ShapeKind.line),
          ),
          (
            l10n.canvasShapeRect,
            _shapeKind == ShapeKind.rect,
            () => choose(ShapeKind.rect),
          ),
          (
            l10n.canvasShapeCircle,
            _shapeKind == ShapeKind.circle,
            () => choose(ShapeKind.circle),
          ),
        ]),
        _brushSizeSlider(docked: true),
      ],
    );
  }

  /// 次に置く文字の書式の既定値。編集は最後に確定した書式
  /// （[_lastTextFormat]）へ即座に書き戻し、キャンバスをタップして
  /// 開く入力ダイアログがその書式で始まる。
  Widget _textPanel() {
    final l10n = AppLocalizations.of(context)!;
    final format =
        _lastTextFormat ??
        model.TextObject(
          id: '__text_format_default__',
          text: '',
          fontSize: defaultCanvasTextSize(
            context
                .read<ProjectService>()
                .tileManagerOf(widget.projectId)
                .canvasWidth,
            context
                .read<ProjectService>()
                .tileManagerOf(widget.projectId)
                .canvasHeight,
          ),
        );
    void update(model.TextObject next) =>
        setState(() => _lastTextFormat = next);
    final outline = format.outline ?? const model.TextOutline();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFontField(
            family: format.fontFamily,
            onChanged: (v) => update(format.copyWith(fontFamily: v)),
          ),
          const SizedBox(height: 8),
          LabeledSlider(
            label: l10n.brushSettingsSizeLabel,
            value: format.fontSize,
            min: 8,
            max: 200,
            sliderLabel: format.fontSize.round().toString(),
            valueText: '${format.fontSize.round()}',
            onChanged: (v) => update(format.copyWith(fontSize: v)),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilterChip(
                label: Text(l10n.canvasTextBold),
                selected: format.isBold,
                onSelected: (v) => update(format.copyWith(isBold: v)),
              ),
              FilterChip(
                label: Text(l10n.canvasTextItalic),
                selected: format.isItalic,
                onSelected: (v) => update(format.copyWith(isItalic: v)),
              ),
              FilterChip(
                label: Text(l10n.canvasTextVertical),
                selected:
                    format.direction == model.TextWritingDirection.vertical,
                onSelected: (v) => update(
                  format.copyWith(
                    direction: v
                        ? model.TextWritingDirection.vertical
                        : model.TextWritingDirection.horizontal,
                  ),
                ),
              ),
              _TextColorRow(
                current: format.color.toARGB32(),
                onPickColor: () => _pickDockTextColor(
                  format.color.toARGB32(),
                  (picked) => update(format.copyWith(color: Color(picked))),
                ),
                onEyedropper: () => setState(() {
                  _textColorEyedropperTarget = _TextColorEyedropperTarget.body;
                  _pendingTextColorEyedropper = (picked) =>
                      update(format.copyWith(color: picked));
                }),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SegmentedButton<TextAlign>(
            segments: const [
              ButtonSegment(
                value: TextAlign.left,
                icon: Icon(Icons.format_align_left, size: 18),
              ),
              ButtonSegment(
                value: TextAlign.center,
                icon: Icon(Icons.format_align_center, size: 18),
              ),
              ButtonSegment(
                value: TextAlign.right,
                icon: Icon(Icons.format_align_right, size: 18),
              ),
            ],
            selected: {format.align},
            showSelectedIcon: false,
            onSelectionChanged: (v) => update(format.copyWith(align: v.first)),
          ),
          LabeledSlider(
            label: l10n.canvasTextLineHeight,
            value: format.lineHeight,
            min: 0.8,
            max: 3.0,
            valueText: format.lineHeight.toStringAsFixed(2),
            onChanged: (v) => update(format.copyWith(lineHeight: v)),
          ),
          LabeledSlider(
            label: l10n.canvasTextLetterSpacing,
            value: format.letterSpacing,
            min: -2,
            max: 20,
            valueText: format.letterSpacing.toStringAsFixed(1),
            onChanged: (v) => update(format.copyWith(letterSpacing: v)),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              l10n.canvasTextOutline,
              style: const TextStyle(fontSize: 13),
            ),
            value: outline.enabled,
            onChanged: (v) => update(
              format.copyWith(
                outline: model.TextOutline(
                  enabled: v,
                  color: outline.color,
                  width: outline.width,
                ),
              ),
            ),
          ),
          if (outline.enabled) ...[
            _TextColorRow(
              current: outline.color.toARGB32(),
              onPickColor: () => _pickDockTextColor(
                outline.color.toARGB32(),
                (picked) => update(
                  format.copyWith(
                    outline: model.TextOutline(
                      enabled: true,
                      color: Color(picked),
                      width: outline.width,
                    ),
                  ),
                ),
              ),
              onEyedropper: () => setState(() {
                _textColorEyedropperTarget = _TextColorEyedropperTarget.outline;
                _pendingTextColorEyedropper = (picked) => update(
                  format.copyWith(
                    outline: model.TextOutline(
                      enabled: true,
                      color: picked,
                      width: outline.width,
                    ),
                  ),
                );
              }),
            ),
            LabeledSlider(
              label: l10n.canvasOutlineWidthLabel,
              value: outline.width,
              min: 0,
              max: 20,
              valueText: outline.width.toStringAsFixed(1),
              onChanged: (v) => update(
                format.copyWith(
                  outline: model.TextOutline(
                    enabled: true,
                    color: outline.color,
                    width: v,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _pickDockTextColor(
    int current,
    ValueChanged<int> onChanged,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (pickerContext) => Dialog(
        insetPadding: typingDialogInsetPadding(pickerContext),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 720),
          child: ColorPickerPanel(
            currentColor: Color(current),
            onColorChanged: (picked) => onChanged(picked.toARGB32()),
            onClose: () => Navigator.of(pickerContext).pop(),
          ),
        ),
      ),
    );
  }

  Widget _quickToolPanel() => QuickToolPanel(
    onClose: () => _setDesktopPanelVisible(CanvasDockPanel.quickTool, false),
    currentTool: _currentTool,
    currentBrushId: context.read<BrushService>().currentBrush?.id,
    currentBrushName: context.read<BrushService>().currentBrush?.name,
    currentSize: _toolBrushSize ?? _brushSize,
  );

  /// レイヤー全体の自由変形・メッシュ変形パネル。
  Widget _meshTransformPanel({bool embedded = false}) => MeshTransformPanel(
    embedded: embedded,
    density: _meshDensity,
    initialDensity: _meshInitialDensity,
    rotateDeg: _meshRotateDeg,
    scaleValue: _meshScaleValue,
    onDensityChanged: (v) => setState(() => _meshDensity = v),
    onRotateChanged: (v) => setState(() => _meshRotateDeg = v),
    onScaleChanged: (v) => setState(() => _meshScaleValue = v),
    onApply: _applyMeshTransform,
    onCancel: _cancelMeshTransform,
    onClose: _closeMeshTransformPanel,
  );

  void _setColorAdjustCanvasPreview(ui.Image? image) {
    if (!mounted) {
      image?.dispose();
      return;
    }
    setState(() {
      _colorAdjustCanvasPreview?.dispose();
      _colorAdjustCanvasPreview = image;
    });
  }

  void _closeColorAdjustPanel() {
    if (!mounted) return;
    setState(() {
      _colorAdjustCanvasPreview?.dispose();
      _colorAdjustCanvasPreview = null;
      _showColorAdjustPanel = false;
      if (_dockToolKey == CanvasDockPanel.colorAdjust.name) {
        _dockToolKey = _currentTool.name;
      }
    });
    _persistDesktopDockVisibility();
  }

  /// Color adjustment lives in a fixed bottom control bar and previews on
  /// the full canvas, independent of smartphone/PC dock widths.
  Widget _colorAdjustPanel({bool bottomBar = false}) => ColorAdjustSheet(
    key: const ValueKey('color-adjust-live-panel'),
    bottomBar: bottomBar,
    selectionMask: _canvasSelectionMask,
    onCanvasPreviewChanged: _setColorAdjustCanvasPreview,
    onApplied: () => setState(() => _canvasContentRevision++),
    projectId: widget.projectId,
    sceneId: _currentSceneId,
    layerId: _editingSelection ? null : _currentLayerId,
    frameIndex: _currentFrame,
    totalFrames: context.read<ProjectService>().frameCount(
      widget.projectId,
      _currentSceneId,
    ),
    onClose: _closeColorAdjustPanel,
  );

  /// フローティングパネルの左右配置ヘルパー。[anchorLeft]は通常（右利き）モードでの
  /// 配置側。左利きモード時は[leftHanded]により全パネルをまとめて左右反転する
  /// （描画する手の側にパネルが重ならないようにする）。
  Widget _sidedPanel({
    required bool anchorLeft,
    required bool leftHanded,
    required double? top,
    required double? bottom,
    required Widget child,
  }) {
    final onLeft = anchorLeft != leftHanded;
    return Positioned(
      left: onLeft ? 16 : null,
      right: onLeft ? null : 16,
      top: top,
      bottom: bottom,
      child: child,
    );
  }

  /// プロジェクトの背景色（Project.backgroundColor。キャンバス表示だけで
  /// なく書き出し結果にも反映される）を、新規プロジェクト作成画面と
  /// まったく同じ選択肢から変更する。選択肢とスウォッチの見た目は
  /// [BackgroundColorSwatchPicker]（新規プロジェクト作成画面と共用）に
  /// 集約しており、片方だけ選択肢が増減する事故を防いでいる。
  ///
  /// なお「背景切替」（_toggleBackground）は表示専用の白⟷透過チェッカー
  /// 切替であり、こちらとは別物。
  void _showBackgroundColorPicker(BuildContext context) {
    final ps = context.read<ProjectService>();
    final project = ps.projects
        .where((p) => p.id == widget.projectId)
        .firstOrNull;
    if (project == null) return;
    showModalBottomSheet(
      context: context,
      // シートを画面の幅いっぱいに出す（中身の幅に縮んで、画面の下の真ん中に
      // 小さなカードのように浮いていた。他のシートと同じ形）。
      builder: (ctx) => ScrollableSheetBody(
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context)!.newProjectBackgroundColorLabel,
                  style: localizedHeadingStyle(
                    context,
                    const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 12),
                BackgroundColorSwatchPicker(
                  selectedColor: Color(project.backgroundColor),
                  onChanged: (color) {
                    ps.updateProjectBackgroundColor(
                      widget.projectId,
                      color.toARGB32(),
                    );
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// ツール早替えボタンタップ時：登録順に次のツールへ切り替える。
  void _applyNextQuickTool() {
    final entry = context.read<QuickToolService>().next();
    if (entry == null) return;
    _activateToolSelection(
      toolKey: entry.toolKey,
      brushId: entry.brushId,
      sizeOverride: entry.sizeOverride,
    );
  }

  /// ツール＋ブラシ＋太さを一括で切り替える。早替えツール・ショートカット
  /// （キーボード・左手デバイス）のどちらから起動しても同じ挙動になるよう
  /// 共通化している。
  void _activateToolSelection({
    required String toolKey,
    String? brushId,
    double? sizeOverride,
  }) {
    final tool = DrawingTool.values.byName(toolKey);
    final brushes = context.read<BrushService>();
    if (brushId != null) {
      if (!brushes.brushes.any((brush) => brush.id == brushId)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              AppLocalizations.of(context)!.quickToolBrushUnavailable,
            ),
          ),
        );
        return;
      }
      brushes.selectBrush(brushId);
    }
    setState(() => _currentTool = tool);
    if (sizeOverride != null) {
      // 早替えツールの太さはそのツールの設定。ブラシが覚えている太さは
      // 書き換えない（同じブラシを太さ違いで登録して切り替えられる）。
      _setBrushSize(sizeOverride, remember: false);
    }
  }

  /// レイヤーパネルを開いた上でレイヤー全選択を起動する（Ctrl+A）。
  /// パネルが既に開いている場合はその場で全選択される。閉じていた場合は
  /// このタップで開くのみで、全選択はもう一度Ctrl+Aを押した時点で働く
  /// （LayerPanel初回表示時点ではdidUpdateWidgetが発火しないため）。
  void _selectAllLayers() {
    setState(() => _layerSelectAllToken++);
    _setDesktopPanelVisible(CanvasDockPanel.layer, true);
  }

  /// 現在アクティブなレイヤーをコピー（Ctrl+C）。2本指上スワイプと
  /// 同じスナップショット式クリップボードを使うため、フレーム移動後も貼れる。
  void _copyActiveLayer() {
    final layerId = _currentLayerId;
    if (layerId == null) return;
    LayerClipboardService.instance.copy(
      projectService: context.read<ProjectService>(),
      projectId: widget.projectId,
      sceneId: _currentSceneId,
      frameIndex: _currentFrame,
      layerId: layerId,
    );
  }

  /// Ctrl+Vは現在アクティブなレイヤーの直前へ割り込み挿入する。
  /// 2本指下スワイプと同じく既存レイヤーを上書きしない。
  void _pasteCopiedLayer() {
    final targetId = _currentLayerId;
    if (targetId == null) return;
    final copy = LayerClipboardService.instance.pasteBefore(
      projectService: context.read<ProjectService>(),
      projectId: widget.projectId,
      targetSceneId: _currentSceneId,
      targetFrameIndex: _currentFrame,
      beforeLayerId: targetId,
      copyName: (name, taken) =>
          numberedCopyName(AppLocalizations.of(context)!, name, taken),
    );
    if (copy == null) return;
    setState(() => _currentLayerId = copy.id);
  }

  void _requestCanvasView(CanvasViewAction action) => setState(() {
    _navigatorViewRequest = CanvasViewRequest(
      (_navigatorViewRequest?.serial ?? 0) + 1,
      action,
    );
  });

  /// 表示だけを左右（[horizontal]）・上下に反転する／戻す（作品は変えない）。
  void _toggleViewFlip({required bool horizontal}) => setState(() {
    if (horizontal) {
      _viewFlipHorizontal = !_viewFlipHorizontal;
    } else {
      _viewFlipVertical = !_viewFlipVertical;
    }
  });

  /// このフレームの絵の全消し（PCは上部バーの反転ボタンの隣、スマホは
  /// 上部バーの密度を変えないよう設定/編集メニューの「編集」から）。
  /// 破壊的操作なので確認を挟む。対象・残るものの内訳は
  /// [ProjectService.clearFramePixels]。消せる絵が無ければ、その旨を
  /// 知らせて確認は出さない。
  Future<void> _confirmClearFrame() async {
    final l10n = AppLocalizations.of(context)!;
    final projects = context.read<ProjectService>();
    final summary = projects.frameClearSummary(
      projectId: widget.projectId,
      sceneId: _currentSceneId,
      frameIndex: _currentFrame,
    );
    if (summary.clearableLayers == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: messageText(l10n.canvasClearFrameNothing),
          duration: const Duration(seconds: 5),
          persist: false,
        ),
      );
      return;
    }
    final confirmed = await confirmDelete(
      context,
      title: l10n.canvasClearFrameConfirmTitle,
      message: l10n.canvasClearFrameConfirmBody,
      confirmLabel: l10n.canvasClearFrameAction,
      confirmKey: const ValueKey('canvasClearFrameConfirm'),
    );
    if (!confirmed || !mounted) return;
    projects.clearFramePixels(
      projectId: widget.projectId,
      sceneId: _currentSceneId,
      frameIndex: _currentFrame,
    );
  }

  void _toggleLayerPanel() =>
      _toggleDesktopOrMobileDockPanel(CanvasDockPanel.layer);

  /// 設定画面「ショートカット設定」の割り当て一覧から、キャンバスモードで
  /// 有効なキー割り当てのマップを組み立てる。ツール選択の割り当ては
  /// [_activateToolSelection]、主要操作は対応する処理へ振り分ける
  /// （タイムライン専用の操作はキャンバスモードでは無視する）。
  Map<ShortcutActivator, VoidCallback> _buildShortcutBindings(
    BuildContext context,
  ) {
    final bindings = context.watch<ShortcutService>().bindings;
    // 画像を置いている間は、Escで置くのをやめるだけ（ツールの切り替え・
    // 取り消し・コマ送りはしない）。
    if (_imagePlacement != null) {
      return {
        const SingleActivator(LogicalKeyboardKey.escape): _finishImagePlacement,
      };
    }
    final result = <ShortcutActivator, VoidCallback>{};
    for (final b in bindings) {
      if (b.isToolAction) {
        result[b.activator] = () => _activateToolSelection(
          toolKey: b.toolKey!,
          brushId: b.brushId,
          sizeOverride: b.sizeOverride,
        );
        continue;
      }
      switch (b.command) {
        case ShortcutCommand.undo:
          result[b.activator] = _undo;
        case ShortcutCommand.redo:
          result[b.activator] = _redo;
        case ShortcutCommand.toggleLayerPanel:
          result[b.activator] = _toggleLayerPanel;
        case ShortcutCommand.selectAll:
          result[b.activator] = _selectAllLayers;
        case ShortcutCommand.copy:
          result[b.activator] = _copyActiveLayer;
        case ShortcutCommand.paste:
          result[b.activator] = _pasteCopiedLayer;
        case ShortcutCommand.canvasFit:
          result[b.activator] = () => _requestCanvasView(CanvasViewAction.fit);
        case ShortcutCommand.canvasActualPixels:
          result[b.activator] = () =>
              _requestCanvasView(CanvasViewAction.actualPixels);
        case ShortcutCommand.canvasZoomIn:
          result[b.activator] = () =>
              _requestCanvasView(CanvasViewAction.zoomIn);
        case ShortcutCommand.canvasZoomOut:
          result[b.activator] = () =>
              _requestCanvasView(CanvasViewAction.zoomOut);
        case ShortcutCommand.canvasRotateLeft:
          result[b.activator] = () =>
              _requestCanvasView(CanvasViewAction.rotateLeft);
        case ShortcutCommand.canvasRotateRight:
          result[b.activator] = () =>
              _requestCanvasView(CanvasViewAction.rotateRight);
        case ShortcutCommand.canvasResetRotation:
          result[b.activator] = () =>
              _requestCanvasView(CanvasViewAction.resetRotation);
        case ShortcutCommand.canvasFlipHorizontal:
          result[b.activator] = () => _toggleViewFlip(horizontal: true);
        case ShortcutCommand.canvasFlipVertical:
          result[b.activator] = () => _toggleViewFlip(horizontal: false);
        case ShortcutCommand.cut:
        case ShortcutCommand.playPause:
        case ShortcutCommand.previousFrame:
        case ShortcutCommand.nextFrame:
        case null:
          // 切り取りは対応する貼り付け先（別フレーム等）の設計が
          // 未確定のため、キャンバスモードでは未割り当てのままにする。
          // タイムライン専用の操作、または未割り当ても同様。
          break;
      }
    }
    return result;
  }

  /// ジェスチャー／ペンボタンからのトグル切替（消しゴム切替・ブラシ切替・
  /// 手のひらツール）。既にそのツールならトグル前のツールへ戻す。
  void _handleGestureToggleTool(DrawingTool tool) {
    setState(() {
      if (_currentTool == tool) {
        _currentTool = _toolBeforeGestureToggle ?? DrawingTool.pen;
        _toolBeforeGestureToggle = null;
      } else {
        _toolBeforeGestureToggle = _currentTool;
        _currentTool = tool;
      }
    });
  }

  /// 上部バー常設ボタン共通のスタイル（toolbar_widget.dartの
  /// _borderedIconButtonと同じ考え方）：背景なし・アイコンだけが浮かび、
  /// アイコンの形にぴったり沿う半透明の黒い縁取りを持つ（実装は
  /// CanvasIconButtonへ集約）。
  /// The top bar's buttons: a 22px icon in a [target]-wide target as tall as
  /// the bar (40×44), packed side by side (owner's request, 2026-12-06:
  /// smaller icons, packed tighter).
  static Widget _topBarIconButton(
    BuildContext context,
    IconData icon, {
    Key? key,
    required VoidCallback? onPressed,
    required String tooltip,
    bool selected = false,
    double iconSize = _topBarIconSize,
    double target = _topBarTarget,
    bool longPressTooltip = true,
  }) {
    return CanvasIconButton(
      key: key,
      icon: icon,
      onPressed: onPressed,
      tooltip: tooltip,
      selected: selected,
      iconSize: iconSize,
      padding: (target - iconSize) / 2,
      // 横は[target]、縦は上部バーの高さ（押せる所は40×44）。
      verticalPadding: (_phoneTopBarHeight - iconSize) / 2,
      longPressTooltip: longPressTooltip,
    );
  }

  /// スマホの上部バーの高さ（ボタンの縦の押せる所）。上下に余白を足さない
  /// （以前はボタン48px＋上下2pxの52pxで、紙の上の帯が高かった）。
  static const double _phoneTopBarHeight = 44;

  /// The open/close chevron at the right end of the toolbar and the frame
  /// strip: as wide as the size row's「詳細」chevron button and in the same
  /// column (the size row's side padding is [_barToggleInset]).
  static const double _barToggleWidth = BrushSizeSlider.summaryHeight;
  static const double _barToggleInset = 13;

  /// A folded toolbar or frame strip keeps only its chevron, this tall (the
  /// size row's height, so the chevrons stack like its「詳細」button).
  static const double _foldedBarHeight = BrushSizeSlider.summaryHeight;

  /// スマホの下の段（太さ・不透明度の行・ツールバー・フレーム一覧）を全部
  /// 出したときの高さ。段の出し入れ・ツールの切り替えでは紙を動かさないので、
  /// いつもこの高さで紙の置き場を決める。開閉の矢印は各段の右端にあり、
  /// 高さを足さない。
  static const double _phoneBottomBarsHeight =
      BrushSizeSlider.summaryHeight +
      ToolbarWidget.horizontalItemExtent +
      FrameStripWidget.height;

  /// A bottom bar (the toolbar or the frame strip) with its open/close
  /// chevron at the row's right end. Open, the bar fills the rest of the row
  /// at [height]; folded, only the chevron is left, [_foldedBarHeight] tall.
  /// Nothing but the bar and the chevron takes a touch: the row is not
  /// painted, so its empty spots (a folded row, the inset right of the
  /// chevron) reach the canvas underneath.
  Widget _barWithToggle(
    BuildContext context, {
    required Key toggleKey,
    required String tooltip,
    required bool open,
    required double height,
    required VoidCallback onToggle,
    required Widget Function() buildBar,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final rowHeight = open ? height : _foldedBarHeight;
    return SizedBox(
      height: rowHeight,
      child: Row(
        children: [
          Expanded(child: open ? buildBar() : const SizedBox.shrink()),
          Padding(
            padding: const EdgeInsets.only(right: _barToggleInset),
            // 矢印は開く・閉じる向き。段は画面の下にあり、開くと上へ伸びる
            // ので、閉じている間は上向き（開く）、開いている間は下向き
            // （閉じる）。「詳細」の矢印と同じ決まり。
            child: IconButton(
              key: toggleKey,
              iconSize: 18,
              padding: EdgeInsets.zero,
              constraints: BoxConstraints.tightFor(
                width: _barToggleWidth,
                height: rowHeight,
              ),
              style: const ButtonStyle(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              tooltip: tooltip,
              onPressed: onToggle,
              icon: Icon(
                open ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up,
                size: 18,
                // テーマの文字色と連動させる（CanvasIconButton・ToolbarWidget・
                // 「詳細」の矢印と同じ方針）。
                color: scheme.onSurface,
                shadows: CanvasIconButton.foregroundShadows(
                  scheme.onSurface,
                  scheme,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// スマホの上部バー。紙の置き場を決めるため、組み立てた後に高さを測る
  /// （狭い幅では2段に折り返すことがある）。
  final GlobalKey _phoneTopBarKey = GlobalKey();
  double _phoneTopBarExtent = _phoneTopBarHeight;
  bool _phoneTopBarMeasureQueued = false;

  void _measurePhoneTopBar() {
    if (_phoneTopBarMeasureQueued) return;
    _phoneTopBarMeasureQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _phoneTopBarMeasureQueued = false;
      if (!mounted) return;
      final height = _phoneTopBarKey.currentContext?.size?.height;
      if (height == null || (height - _phoneTopBarExtent).abs() < 0.5) return;
      setState(() => _phoneTopBarExtent = height);
    });
  }

  /// スマホの紙をキャンバス（画面いっぱい）の真ん中から上へ動かす量。紙
  /// （画面いっぱいに収めた大きさ）の真ん中が、上部バーと下の段の間の真ん中に
  /// 来るようにする（画面の真ん中に置くと、紙の上に広い空きが残り、下の端が
  /// 下の段に隠れた）。紙の上の空きより多くは動かさない（[canvasDrawingRectFor]）。
  double get _phonePaperLift =>
      math.max(0.0, (_phoneBottomBarsHeight - _phoneTopBarExtent) / 2);

  /// The top bar's buttons: 40px wide targets with a 22px icon, side by side
  /// (owner's request, 2026-12-06「アイコンをもっと小さくして詰めて」; they were
  /// 26px icons in up to 48px targets spread across the bar).
  static const double _topBarTarget = 40;
  static const double _topBarIconSize = 22;

  /// The timeline button is this much wider than the others (its arrow).
  static const double _topBarTimelineExtra = 14;

  Widget _buildSelectionControls(BuildContext context) {
    // 窓に入らない高さ（低い画面・大きな文字）では窓の中でスクロールする
    // （以前は下の段がはみ出し、「変形適用」を押せなかった）。
    return SingleChildScrollView(
      primary: false,
      child: _selectionControlsColumn(context),
    );
  }

  Widget _selectionControlsColumn(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_hasActiveSelection)
          Material(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: SelectionTransformSliders(
                moveX: _selectionMoveX,
                moveY: _selectionMoveY,
                scale: _selectionScale,
                rotateDeg: _selectionRotateDeg,
                maxMove: _selectionSliderMaxMove(context),
                onChanged: ({moveX, moveY, scale, rotateDeg}) => setState(() {
                  _selectionMoveX = moveX ?? _selectionMoveX;
                  _selectionMoveY = moveY ?? _selectionMoveY;
                  _selectionScale = scale ?? _selectionScale;
                  _selectionRotateDeg = rotateDeg ?? _selectionRotateDeg;
                }),
                onCommit: () => setState(() {
                  _selectionTransformCommitValues = (
                    moveX: _selectionMoveX,
                    moveY: _selectionMoveY,
                    scale: _selectionScale,
                    rotateDeg: _selectionRotateDeg,
                  );
                  _selectionTransformCommitToken++;
                  _resetSelectionSliders();
                }),
              ),
            ),
          ),
        if (_hasActiveSelection) const SizedBox(height: 8),
        _selectionToolBar(context),
      ],
    );
  }

  /// 選択ツールの窓の見出しに置く、選択の種類のボタン。印が今の種類
  /// （ツールバーの選択のボタンと同じ印）を示し、押すと矩形・投げ縄・
  /// 自動選択を選び替えられる。窓の間はツールバーが畳まれていて、以前は
  /// どの種類で囲むのか分からず、替えるには窓を閉じて（選択範囲も終わる）
  /// ツールバーのボタンを長押しするしかなかった。
  Widget _selectionShapeMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final shapes = <(DrawingTool, IconData, String)>[
      (DrawingTool.selectRect, Icons.highlight_alt, l10n.toolbarSelectRect),
      (DrawingTool.selectLasso, Icons.gesture, l10n.toolbarSelectLasso),
      (
        DrawingTool.selectMagicWand,
        Icons.auto_awesome,
        l10n.toolbarSelectMagicWand,
      ),
    ];
    final current = shapes.firstWhere(
      (shape) => shape.$1 == _currentTool,
      orElse: () => shapes[1],
    );
    return PopupMenuButton<DrawingTool>(
      key: const ValueKey('selection-shape-menu'),
      tooltip: l10n.canvasSelectionShapeTooltip(current.$3),
      padding: EdgeInsets.zero,
      icon: Icon(
        current.$2,
        key: ValueKey('selection-shape-menu-${current.$1.name}'),
        size: 20,
      ),
      initialValue: current.$1,
      onSelected: (tool) {
        if (tool != _currentTool) _chooseTool(tool);
      },
      itemBuilder: (menuContext) {
        final ink = PopupMenuTheme.of(menuContext).iconColor;
        return [
          for (final (tool, icon, name) in shapes)
            PopupMenuItem(
              key: ValueKey('selection-shape-${tool.name}'),
              value: tool,
              child: Row(
                children: [
                  Icon(icon, size: 20, color: ink),
                  const SizedBox(width: 12),
                  Expanded(child: wordsText(context, name)),
                  if (tool == _currentTool)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 8),
                      child: Icon(Icons.check, size: 20, color: ink),
                    ),
                ],
              ),
            ),
        ];
      },
    );
  }

  /// 選択ツール使用中にキャンバス左下へ固定で出す操作バー。
  ///
  /// 1段目：自由変形／メッシュ変形／変更キャンセル
  /// 2段目：全選択／全解除
  ///
  /// 移動・拡大縮小・回転はここには**入れない**。選択範囲そのものに出る
  /// ハンドル（四隅＝拡大縮小、中央＝移動の十字矢印、右上＝回転のカーブ矢印）と、
  /// 画面下部のスライダーで行う。ボタンでモードを選ばせる方式をやめたのは、
  /// 「いま何のモードか」を覚えておく必要があり、掴む場所と一致しないため。
  ///
  /// このバーが出ている間はツールバーとフレーム一覧を畳むので、選択ツールから
  /// 抜ける導線としてバー自身に終了ボタン（×）を持たせている
  /// （これが無いとツールを切り替えられなくなる）。
  Widget _selectionToolBar(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsService>();
    final scheme = Theme.of(context).colorScheme;

    // 1段目・2段目とも同じ形・同じ大きさのボタンを3つずつ並べる。
    // 役割の違いは色で示す（既定＝地色、強調＝差し色、無効＝薄く）。
    //
    // ボタンは窓の幅を3列に分けた格子に置き、どの段も同じ列にそろえる
    // （以前は72pxの固定幅で、窓の右3分の1が空き、段ごとに端がずれた）。
    // 1段目の4列目は「選択範囲を反転」の場所で、選択範囲が無い間も空けて
    // おく（出たときに他のボタンが縮んで名前が折れ、下の段が動かないよう）。
    // 2段目の「変形適用」はその列まで広げ、主な操作を大きくする。
    // 名前は12px（以前は10pxで読みにくかった）。文字の大きさの設定で3列に
    // 入らないときは2列で折り返す。
    final scaler = MediaQuery.textScalerOf(context);
    const gap = 4.0;
    // PCドックでは他の窓と同じPC密度（スマホ寸法48pxのままだった）。
    final docked = DockedPanelScope.of(context);
    final invertWidth = docked ? 36.0 : 48.0;
    Widget chip({
      IconData? icon,
      Widget Function(Color color)? iconWidget,
      String? label,
      required VoidCallback? onTap,
      String? tooltip,
      bool emphasized = false,
      Key? key,
    }) {
      final enabled = onTap != null;
      final fg = emphasized
          ? scheme.onPrimary
          : scheme.onSurface.withValues(alpha: enabled ? 1.0 : 0.55);
      return Tooltip(
        key: key,
        message: tooltip ?? label ?? '',
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          // Inkで地を描く（Containerの色の下に隠れていた押した波紋を出す）。
          child: Ink(
            decoration: BoxDecoration(
              color: emphasized
                  ? scheme.primary
                  : scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
              border: emphasized
                  ? null
                  : Border.all(color: scheme.outlineVariant),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: docked ? 36 : 48),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: docked ? 3 : 5,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    iconWidget?.call(fg) ??
                        Icon(icon, size: docked ? 16 : 18, color: fg),
                    if (label != null) ...[
                      const SizedBox(height: 2),
                      // 語の途中・小さいかなで折らない（「メッシ / ュ変形」）。
                      DefaultTextStyle.merge(
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        child: wordsText(
                          context,
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.2,
                            color: fg,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final transformRow = [
      // 自由変形とメッシュ変形は同じ仕組みの分割数違い
      // （4隅だけか、格子状に細かく分けるか）。選択範囲があれば
      // その中、無ければレイヤー全体（メニューの項目と同じ）を
      // 変形する（以前は選択範囲が無いと何も出なかった）。
      chip(
        icon: Icons.crop_free,
        label: l10n.canvasSelectionFreeTransform,
        onTap: () =>
            _openMeshTransformPanel(selectionOnly: _hasActiveSelection),
      ),
      chip(
        icon: Icons.grid_on,
        label: l10n.canvasSelectionMeshTransform,
        onTap: () => _openMeshTransformPanel(
          density: 3,
          selectionOnly: _hasActiveSelection,
        ),
      ),
      // 変形を取り消して選択ツールごと抜ける。アイコンは、
      // 隣の「適用」がチェックなのと対になるよう×にしている。
      chip(
        icon: Icons.close,
        label: l10n.canvasSelectionRevertButton,
        tooltip: l10n.canvasSelectionRevertTooltip,
        onTap: _cancelSelectionTransformAndExit,
      ),
    ];
    // 選択範囲が無い間も押せない形で出しておく（空いた場所にしない。
    // 全解除と同じく、何ができるかが先に分かる）。選択範囲があるかどうかは
    // 押せるかどうか（`selectionInvertKey`の`InkWell.onTap`）で分かる。
    final invert = chip(
      key: selectionInvertKey,
      // しずく（色の反転）ではなく、点線の外側が塗られた形。
      iconWidget: (color) =>
          SelectionInvertIcon(size: docked ? 16 : 18, color: color),
      tooltip: l10n.canvasInvertSelectionTooltip,
      onTap: _hasActiveSelection
          ? () => setState(() => _invertSelectionToken++)
          : null,
    );
    final selectRow = [
      chip(
        icon: Icons.select_all,
        label: l10n.canvasSelectAllButton,
        onTap: () => setState(() => _selectAllSelectionToken++),
      ),
      chip(
        icon: Icons.deselect,
        label: l10n.canvasDeselectAllButton,
        onTap: _hasActiveSelection
            ? () => setState(() => _clearSelectionToken++)
            : null,
      ),
    ];
    // 変形を確定して選択ツールを抜ける。選択範囲は動かした形のまま残す
    // （所有者の依頼、2026-12-06。以前は解除していた）。残した選択範囲の
    // 中に描け、選択範囲を終えるのはレイヤーパレットの選択レイヤーの
    // 「選択範囲をリセット」か、選択ツールの「全解除」。
    final apply = chip(
      icon: Icons.check,
      label: l10n.canvasSelectionApplyButton,
      tooltip: l10n.canvasSelectionApplyTooltip,
      emphasized: true,
      onTap: _applySelectionTransform,
    );

    List<ButtonSegment<bool>> referenceSegments({required bool labelled}) => [
      for (final allVisible in [false, true])
        ButtonSegment<bool>(
          value: allVisible,
          // 名前を出すときは名前だけ（印を足すとSegmentedButtonが左右に
          // 28pxの余白を取り、320pxの窓で名前が折れた）。
          icon: labelled
              ? null
              : Icon(
                  allVisible ? Icons.layers : Icons.layers_outlined,
                  size: 20,
                ),
          tooltip: labelled
              ? null
              : allVisible
              ? l10n.canvasSelectionReferenceVisibleLayers
              : l10n.canvasSelectionReferenceWorkingLayer,
          label: labelled
              ? Text(
                  allVisible
                      ? l10n.canvasSelectionReferenceVisibleLayers
                      : l10n.canvasSelectionReferenceWorkingLayer,
                  style: const TextStyle(fontSize: 12),
                )
              : null,
        ),
    ];
    // 横に並べたときの幅（区画は同じ幅に分けるので、長い方の名前の1行の幅
    // ＋左右の余白8pxずつ・枠の2つ分）。
    double referenceSourceWidth() {
      final style =
          (Theme.of(
                    context,
                  ).segmentedButtonTheme.style?.textStyle?.resolve(const {}) ??
                  const TextStyle())
              .merge(const TextStyle(fontSize: 12));
      var widest = 0.0;
      for (final name in [
        l10n.canvasSelectionReferenceWorkingLayer,
        l10n.canvasSelectionReferenceVisibleLayers,
      ]) {
        final painter = TextPainter(
          text: TextSpan(text: name, style: style),
          textDirection: Directionality.of(context),
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        widest = math.max(widest, painter.width + 20);
        painter.dispose();
      }
      return 2 + widest * 2;
    }

    // ボタンの名前（12px）のうち、いちばん広い語の幅。
    double selectionLabelWidestWord() {
      final style =
          (Theme.of(context).textTheme.bodyMedium ?? const TextStyle()).merge(
            const TextStyle(fontSize: 12, height: 1.2),
          );
      var widest = 0.0;
      for (final label in [
        l10n.canvasSelectionFreeTransform,
        l10n.canvasSelectionMeshTransform,
        l10n.canvasSelectionRevertButton,
        l10n.canvasSelectAllButton,
        l10n.canvasDeselectAllButton,
        l10n.canvasSelectionApplyButton,
      ]) {
        final painter = TextPainter(
          text: TextSpan(text: label, style: style),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout();
        widest = math.max(
          widest,
          widestUnbreakableWidth(painter, reported: painter.minIntrinsicWidth),
        );
        painter.dispose();
      }
      return widest;
    }

    Widget referenceSource({required bool labelled}) => SegmentedButton<bool>(
      key: const ValueKey('selection-reference-source'),
      segments: referenceSegments(labelled: labelled),
      selected: {settings.selectionReferenceAllVisible},
      onSelectionChanged: (value) =>
          settings.setSelectionReferenceAllVisible(value.first),
      showSelectedIcon: false,
      // 窓の幅いっぱいに広げ、上下のボタンの格子と左右の端をそろえる
      // （名前の幅のままだと、右の端がボタンの列と関係ない所で止まった）。
      expandedInsets: EdgeInsets.zero,
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8)),
      ),
    );

    // Selection controls have no outer panel decoration. Only the individual
    // theme-colored buttons are visible over the canvas.
    return Material(
      key: const ValueKey('selection-tool-action-bar'),
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 328.0;
            final column = (width - invertWidth - gap * 3) / 3;
            // 名前のいちばん広い語がボタンの中（左右の余白4pxずつと枠）に
            // 入る列の数だけを使う（決まった幅だけで決めると、仏語の
            // 「désélectionner」が2列の区画に入らず「Tout désélection…」と
            // 切れた）。
            final widestWord = selectionLabelWidestWord();
            bool fitsLabels(double cellWidth) => cellWidth - 10 >= widestWord;
            final grid = column >= scaler.scale(76) && fitsLabels(column);
            Widget cell(Widget child, double cellWidth) =>
                SizedBox(width: cellWidth, child: child);
            Widget gridRow(List<Widget> cells) => IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < cells.length; i++) ...[
                    if (i > 0) const SizedBox(width: gap),
                    cells[i],
                  ],
                ],
              ),
            );
            // 大きな文字では2列で折り返す（名前は2行まで語の切れ目で折る）。
            // 2列でも名前が入らない狭い所（PCの作業画面の幅600pxの窓の
            // キャンバス、文字2倍）では1列にする（「変形キャン…」と切れた）。
            final half = (width - gap) / 2;
            final wrapWidth = half >= scaler.scale(56) && fitsLabels(half)
                ? half
                : width;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (grid)
                  gridRow([
                    for (final c in transformRow) cell(c, column),
                    cell(invert, invertWidth),
                  ])
                else
                  Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final c in transformRow) cell(c, wrapWidth),
                      cell(invert, invertWidth),
                    ],
                  ),
                const SizedBox(height: gap),
                // 2つの名前が1行ずつで並ばない幅（長い言語・大きな文字）では、
                // 印だけにして名前は長押し・ホバーの吹き出しと読み上げに回す
                // （文字は縮めない。狭い区画に名前を入れると、仏語の
                // 「uniquement」が語の途中で折れた）。
                referenceSource(labelled: referenceSourceWidth() <= width),
                if (_currentTool == DrawingTool.selectLasso)
                  _lassoSnapControls(context, l10n, settings),
                const SizedBox(height: gap),
                if (grid)
                  gridRow([
                    for (final c in selectRow) cell(c, column),
                    cell(apply, column + gap + invertWidth),
                  ])
                else
                  Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final c in [...selectRow, apply]) cell(c, wrapWidth),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 投げ縄選択の「線に吸着」と線画の隙間許容。
  Widget _lassoSnapControls(
    BuildContext context,
    AppLocalizations l10n,
    SettingsService settings,
  ) {
    const labelStyle = TextStyle(fontSize: 12);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          key: const ValueKey('lasso-snap-to-lines'),
          onTap: () => settings.setLassoSnapToLines(!settings.lassoSnapToLines),
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(
                  value: settings.lassoSnapToLines,
                  onChanged: (value) =>
                      settings.setLassoSnapToLines(value ?? false),
                  visualDensity: VisualDensity.compact,
                ),
                Flexible(
                  child: Text(l10n.canvasLassoSnapToLines, style: labelStyle),
                ),
              ],
            ),
          ),
        ),
        // アプリのほかのスライダーと同じ形（1行目に項目名と値、2行目に
        // ［－］スライダー［＋］を横幅いっぱい）。
        if (settings.lassoSnapToLines)
          LabeledSlider(
            key: const ValueKey('lasso-gap-tolerance'),
            padding: const EdgeInsets.symmetric(vertical: 2),
            label: l10n.canvasLassoGapTolerance,
            valueText: '${settings.lassoGapTolerancePx}px',
            unit: 'px',
            value: settings.lassoGapTolerancePx.toDouble(),
            min: 0,
            max: 12,
            divisions: 12,
            onChanged: (value) =>
                settings.setLassoGapTolerancePx(value.round()),
          ),
      ],
    );
  }

  /// 自由変形・メッシュ変形中に集中メニューへ表示する確定・キャンセル操作。
  /// スマホでは分割数スライダーも同じメニュー内にまとめ、最小化時に一緒に隠す。
  Widget _meshCancelBar(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // A raised Material cast a dark, border-like halo around both buttons.
    // Keep the buttons' own theme surfaces without an enclosing black frame.
    return Material(
      key: const ValueKey('mesh-transform-action-bar'),
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.all(4),
        // At large text sizes the two labelled buttons no longer fit
        // side by side in the narrow window (the apply button ran off
        // the right edge); wrap the second one below instead.
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            FilledButton.tonalIcon(
              onPressed: _cancelMeshTransform,
              icon: const Icon(Icons.close),
              label: Text(l10n.commonCancel),
            ),
            // 適用の導線。この2モード中はツールバーを畳んでいるため、
            // 確定して抜ける手段をここに置かないと戻れなくなる。
            FilledButton.icon(
              onPressed: _applyMeshTransform,
              icon: const Icon(Icons.check),
              label: Text(l10n.meshTransformApplyButton),
            ),
          ],
        ),
      ),
    );
  }

  /// 「変形キャンセル（終了）」：いまの選択範囲へ加えた変形をまとめて
  /// 元へ戻したうえで、選択ツールごと抜ける。
  void _cancelSelectionTransformAndExit() => setState(() {
    _selectionTransformCancelToken++;
    _resetSelectionSliders();
    _clearSelectionToken++;
    _currentTool = DrawingTool.pen;
  });

  /// 移動量スライダーの端の値。キャンバスの短辺の半分まで動かせるようにする。
  double _selectionSliderMaxMove(BuildContext context) {
    final project = context
        .read<ProjectService>()
        .projects
        .where((p) => p.id == widget.projectId)
        .firstOrNull;
    final w = (project?.exportWidth ?? 1920).toDouble();
    final h = (project?.exportHeight ?? 1080).toDouble();
    return (w < h ? w : h) / 2;
  }

  /// スマホのメッシュ変形集中メニュー内に置く分割数スライダー。
  Widget _meshDensitySlider(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return LabeledSlider(
      label: l10n.meshTransformDensityLabel,
      value: _meshDensity.toDouble(),
      min: 1,
      max: 10,
      divisions: 9,
      valueText: '$_meshDensity×$_meshDensity',
      labelStyle: TextStyle(fontSize: 13, color: scheme.onSurface),
      valueStyle: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      onChanged: (v) => setState(() => _meshDensity = v.round()),
    );
  }

  /// 「変形適用」：変形を確定して選択ツールを抜け、ペンへ戻る。選択範囲は
  /// 残す（変形は操作のたびに実画素へ焼かれ、ツールを替えると確定する）。
  void _applySelectionTransform() => setState(() {
    _resetSelectionSliders();
    _currentTool = DrawingTool.pen;
  });

  /// レイヤーパレットで描くレイヤーを選んだ（選択レイヤーから戻る）。
  void _selectDrawingLayer(String id) => setState(() {
    _currentLayerId = id;
    _editingSelection = false;
  });

  /// レイヤーパレットの一番上の選択レイヤーを選んだ（PCのドックで開いた
  /// ままのフィルターは、選択範囲そのものが対象になる。使えるのは形を変える
  /// フィルターだけで、色調整は選択レイヤーの間は適用できない）。
  void _selectSelectionLayer() {
    if (_editingSelection) return;
    setState(() {
      _editingSelection = true;
      // 選択レイヤーで使えないツールはツールバーからも隠すので、
      // 持ち替えたままにせずペンへ戻す（トーン・スタンプも選択範囲は
      // 描けない）。
      const unusable = {
        DrawingTool.finger,
        DrawingTool.blur,
        DrawingTool.mosaic,
        DrawingTool.text,
        DrawingTool.shape,
        DrawingTool.move,
        DrawingTool.meshTransform,
      };
      if (unusable.contains(_currentTool) ||
          (_currentTool == DrawingTool.pen &&
              (_currentSubTool == PenSubTool.tone ||
                  _currentSubTool == PenSubTool.stamp))) {
        _currentTool = DrawingTool.pen;
        if (_currentSubTool == PenSubTool.tone ||
            _currentSubTool == PenSubTool.stamp) {
          _currentSubTool = PenSubTool.brush;
        }
      }
    });
  }

  void _invertSelectionFromLayer() => setState(() => _invertSelectionToken++);

  /// レイヤーパレットの︙の「選択範囲にする」：そのレイヤーの不透明な
  /// ピクセルから選択範囲を作るようCanvasAreaへ指示する。
  void _selectionFromLayer(String layerId) => setState(() {
    _selectionFromLayerId = layerId;
    _selectionFromLayerToken++;
  });

  /// 選択レイヤーの「選択範囲をリセット」：選択範囲を解除して範囲選択を
  /// 終え、描くレイヤーへ戻る。
  void _resetSelectionFromLayer() => setState(() {
    _clearSelectionToken++;
    _editingSelection = false;
  });

  void _resetSelectionSliders() {
    _selectionMoveX = 0;
    _selectionMoveY = 0;
    _selectionScale = 1;
    _selectionRotateDeg = 0;
  }

  /// 選択ツールを抜けてペンへ戻す（左下バーの終了ボタン）。
  /// 選択範囲は残したままだと他ツールの操作範囲を絞ったままになるため解除する。
  void _exitSelectionTool() => setState(() {
    _clearSelectionToken++;
    _currentTool = DrawingTool.pen;
  });

  // ─── 読み込んだ画像の配置 ───────────────────────────────────────────────

  /// レイヤーパネルの「画像読み込み」：画像を選んでもらい、すぐには書かずに
  /// キャンバスへ出して、適用するまで動かす・大きさを変える・回すことが
  /// できるようにする（画像の配置の窓）。[fill]はキャンバスいっぱいから、
  /// でなければ全体が入る大きさから始める。[replaceLayerId]があればその
  /// レイヤーの絵を差し替え、無ければ新しいレイヤーとしていちばん上に入る。
  /// The window that holds the placed image's controls; the canvas keeps the
  /// image's handles clear of it when the image is placed.
  final GlobalKey _placementWindowKey = GlobalKey();

  Rect? _placementWindowRect() {
    final box = _placementWindowKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _pickImageToPlace({
    required bool fill,
    String? replaceLayerId,
  }) async {
    if (_imagePlacementPicking || _imagePlacement != null) return;
    _imagePlacementPicking = true;
    final ({ui.Image? image, String name})? picked;
    try {
      picked = await pickPlacementImage();
    } finally {
      _imagePlacementPicking = false;
    }
    if (picked == null) return;
    final image = picked.image;
    if (!mounted) {
      image?.dispose();
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    if (image == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.canvasImagePlacementUnreadable)),
      );
      return;
    }
    final tiles = context.read<ProjectService>().tileManagerOf(
      widget.projectId,
    );
    final placement = ImagePlacement(
      image: image,
      name: picked.name,
      sceneId: _currentSceneId,
      frameIndex: _currentFrame,
      canvasWidth: tiles.canvasWidth,
      canvasHeight: tiles.canvasHeight,
      fill: fill,
      replaceLayerId: replaceLayerId,
      selection: _canvasSelectionMask,
    );
    await placement.prepareClip();
    if (!mounted || _imagePlacement != null) {
      placement.dispose();
      return;
    }
    setState(() {
      _layerPanelBeforePlacement =
          _showLayerPanel && !isWideScreen(context, listen: false);
      // 窓とキャンバスのほかは畳む（スマホの浮かぶパネル・未適用の
      // 自由変形も）。
      _closeAllOverlayPanels();
      _imagePlacement = placement;
    });
  }

  /// 置いている画像をやめる（何も書かない）。スマホで開いていたレイヤー
  /// パネルは開き直す。
  void _finishImagePlacement() {
    final placement = _imagePlacement;
    if (placement == null || placement.applying) return;
    setState(() {
      _imagePlacement = null;
      if (_layerPanelBeforePlacement && !isWideScreen(context, listen: false)) {
        _showLayerPanel = true;
      }
      _layerPanelBeforePlacement = false;
    });
    // 画面がこの画像を描かなくなってから破棄する。
    WidgetsBinding.instance.addPostFrameCallback((_) => placement.dispose());
  }

  /// 「キャンセル」：置いている画像をやめ、同じ置き方で画像を選び直して
  /// もらう（選ぶのをやめたら、読み込む前のまま）。
  void _cancelImagePlacement() {
    final placement = _imagePlacement;
    if (placement == null || placement.applying) return;
    final fill = placement.fill;
    final replaceLayerId = placement.replaceLayerId;
    _finishImagePlacement();
    unawaited(_pickImageToPlace(fill: fill, replaceLayerId: replaceLayerId));
  }

  /// 「適用」：いまの位置・大きさ・向きで画像を書く（1回で取り消せる）。
  Future<void> _applyImagePlacement() async {
    final placement = _imagePlacement;
    if (placement == null || placement.applying) return;
    placement.applying = true;
    Uint8List? pixels;
    try {
      pixels = await placement.render();
    } catch (error, stack) {
      AppErrorReporter.record(error, stack);
    }
    if (!mounted || !identical(_imagePlacement, placement)) return;
    final projects = context.read<ProjectService>();
    final tiles = projects.tileManagerOf(widget.projectId);
    final written =
        pixels == null ||
            tiles.canvasWidth != placement.canvasWidth ||
            tiles.canvasHeight != placement.canvasHeight
        ? ImagePlacementWrite.failed
        : writePlacedImage(projects, widget.projectId, placement, pixels);
    placement.applying = false;
    _finishImagePlacement();
    final l10n = AppLocalizations.of(context)!;
    switch (written) {
      case ImagePlacementWrite.placed:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.layerPanelImportImageSuccessSnackbar(placement.name),
            ),
          ),
        );
      case ImagePlacementWrite.locked:
        _showLockedLayerNotice();
      case ImagePlacementWrite.failed:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.canvasImagePlacementUnreadable)),
        );
    }
  }

  /// Apply visibility changes made in the workspace layout editor as soon as
  /// the user returns to the still-mounted canvas route.
  void _applyDesktopDockVisibilityPreferences() {
    final settings = context.read<SettingsService>();
    _setDockPanels(settings.defaultDockedPanels);
    _appliedDockToolKey = null;
    _applyToolDockLayout(settings);
  }

  Future<void> _openDesktopWorkspaceSettings() async {
    await context.push('/settings/workspace');
    if (!mounted) return;
    // 設定の間に窓がスマホの幅になっていたら、パネルは開かずにPC/DeXへ
    // 戻ったときの分として覚えるだけにする（スマホはパネルを閉じて始まる）。
    if (!isWideScreen(context, listen: false)) {
      _panelsBeforePhoneLayout = context
          .read<SettingsService>()
          .defaultDockedPanels
          .toSet();
      return;
    }
    setState(_applyDesktopDockVisibilityPreferences);
  }

  /// タイムラインへ移るボタン（スマホとPCの上部バーのどちらか1つだけに出る）。
  static const Key _timelineModeButtonKey = Key('canvasTimelineModeButton');

  void _openTimelineMode() => _runAutomationBlockedAction(
    () => context.go(
      Uri(
        path: '/timeline/${widget.projectId}',
        queryParameters: {
          'scene': _currentSceneId,
          'frame': '${_frameForTimeline()}',
        },
      ).toString(),
    ),
  );

  /// PCの作業画面の上部バー：タイムラインのPCの上部バーと同じ面・30pxの
  /// ボタン・18pxの印（`PcCommandBar`・`PcToolButton`）。並べるボタンは
  /// スマホの上部バーと同じ（取り消し・やり直しを左、表示・窓・設定/編集・
  /// ホーム・タイムラインへを右）。以前はスマホと同じ26pxの浮かぶ印で、
  /// タイムラインのPCの上部バー（18px）と大きさも面も違った。
  ///
  /// 並びの決まり（タイムラインのPCの上部バーと共通）：左側は取り消し・
  /// やり直しから始め、右側は窓・表示のメニュー、ホーム、最後に画面の
  /// 切り替え（タイムラインへ）。ホームは右側、切り替えは右端で固定。

  /// スマホ横画面の反対側レール：レイヤー・オニオン入切・フレーム一覧
  /// 開閉・編集メニューを縦に常時出す（下段を占めない）。
  Widget _buildPhoneLandscapeRail() {
    final l10n = AppLocalizations.of(context)!;
    final onion = _onionSkinSettings;
    return SizedBox(
      key: const ValueKey('phoneLandscapeUtilityRail'),
      width: ToolbarWidget.verticalRailWidth,
      child: SingleChildScrollView(
        child: Column(
          children: [
            CanvasIconButton(
              key: const ValueKey('phoneLandscapeLayer'),
              icon: Icons.layers,
              tooltip: l10n.toolbarLayerTooltip,
              selected: _showLayerPanel,
              onPressed: () =>
                  _toggleDesktopOrMobileDockPanel(CanvasDockPanel.layer),
            ),
            CanvasIconButton(
              key: const ValueKey('phoneLandscapeOnionToggle'),
              iconBuilder: (color) => OnionSkinIcon(size: 20, color: color),
              tooltip: l10n.onionSkinTitle,
              selected: onion.enabled,
              onPressed: () => setState(
                () => _onionSkinSettings = onion.copyWith(
                  enabled: !onion.enabled,
                ),
              ),
            ),
            CanvasIconButton(
              key: const ValueKey('phoneLandscapeFrameStripToggle'),
              icon: Icons.view_carousel_outlined,
              tooltip: l10n.canvasFrameStripToggleTooltip,
              selected: _showFrameStrip,
              onPressed: _toggleFrameStrip,
            ),
            CanvasIconButton(
              key: const ValueKey('phoneLandscapeReference'),
              icon: _showReferenceWindow
                  ? Icons.dashboard_customize
                  : Icons.dashboard_customize_outlined,
              tooltip: l10n.canvasEditMenuReferenceWindow,
              selected: _showReferenceWindow,
              onPressed: () => _setDesktopPanelVisible(
                CanvasDockPanel.reference,
                !_showReferenceWindow,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPcTopBar(
    AppLocalizations l10n, {
    required bool canUndo,
    required bool canRedo,
  }) {
    final barStyle = pcBarButtonStyle(context);
    final shortcuts = context.watch<ShortcutService>();
    String tip(String base, ShortcutCommand command) {
      final combo = shortcuts.comboLabelForCommand(command);
      return combo == null ? base : '$base ($combo)';
    }

    return PcCommandBar(
      key: const ValueKey('pcCanvasTopBar'),
      // 描画・編集の道具を左ツールバーへ移したので右側は短くなった。
      // 左の取り消し・やり直し・保存表示も要るので、700px未満の窓では
      // 2段に折り返す。
      wrapBelowWidth: 700,
      leading: [
        PcToolButton(
          key: const ValueKey('pcCanvasUndo'),
          icon: Icons.undo,
          tooltip: tip(l10n.commonUndo, ShortcutCommand.undo),
          longPressTooltip: false,
          onPressed: canUndo ? () => _applyArtworkHistory(redo: false) : null,
        ),
        PcToolButton(
          key: const ValueKey('pcCanvasRedo'),
          icon: Icons.redo,
          tooltip: tip(l10n.commonRedo, ShortcutCommand.redo),
          onPressed: canRedo ? () => _applyArtworkHistory(redo: true) : null,
        ),
        Padding(
          padding: const EdgeInsets.only(left: 8),
          // Centerだと2段折り返しのときに幅いっぱいに広がる。
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: LastSavedLabel(
              savedAt: context.read<ProjectService>().lastSavedListenable(
                widget.projectId,
              ),
              color: PcWorkspaceColors.of(context).onChrome,
            ),
          ),
        ),
      ],
      trailing: [
        // 上部ヘッダーは設定・表示・ファイルだけにする（書き出し・
        // オニオンスキン表示・参考窓・ナビゲーター等）。描画・編集の
        // 道具（フィルター・色調・変形・フレーム複数選択・全消し）は
        // 左ツールバーに集めた（所有者の依頼、2026-12-18）。
        PcToolButton(
          key: const ValueKey('pcCanvasEditExport'),
          icon: Icons.file_download_outlined,
          tooltip: l10n.exportScreenTitle,
          onPressed: () => context.push('/export/${widget.projectId}'),
        ),
        PcToolButton(
          key: const ValueKey('pcCanvasEditOnion'),
          iconBuilder: (color) => OnionSkinIcon(size: 18, color: color),
          tooltip: l10n.onionSkinTitle,
          selected: _showOnionSkinPanel,
          onPressed: _toggleOnionSkinPanel,
        ),
        PcToolButton(
          key: const ValueKey('pcCanvasEditReference'),
          icon: _showReferenceWindow
              ? Icons.dashboard_customize
              : Icons.dashboard_customize_outlined,
          tooltip: l10n.canvasEditMenuReferenceWindow,
          selected: _showReferenceWindow,
          onPressed: () => _setDesktopPanelVisible(
            CanvasDockPanel.reference,
            !_showReferenceWindow,
          ),
        ),
        PcToolButton(
          key: const ValueKey('pcCanvasEditNavigator'),
          icon: _showCanvasPreviewPanel ? Icons.map : Icons.map_outlined,
          tooltip: l10n.canvasEditMenuPreviewNavigator,
          selected: _showCanvasPreviewPanel,
          onPressed: () => _setDesktopPanelVisible(
            CanvasDockPanel.canvasPreview,
            !_showCanvasPreviewPanel,
          ),
        ),
        const PcCommandDivider(),
        // 表示だけの左右反転（スマホの上部バーと同じ切り替え）。上下の反転は
        // 設定/編集メニューの「表示」にある。
        Semantics(
          toggled: _viewFlipHorizontal,
          child: PcToolButton(
            key: const ValueKey('pcCanvasViewFlipHorizontal'),
            icon: Icons.flip,
            tooltip: tip(
              l10n.canvasViewFlipHorizontal,
              ShortcutCommand.canvasFlipHorizontal,
            ),
            selected: _viewFlipHorizontal,
            onPressed: () => _toggleViewFlip(horizontal: true),
          ),
        ),
        const PcCommandDivider(),
        PcToolButton(
          key: const ValueKey('pcCanvasRotateLeft'),
          icon: Icons.rotate_left,
          tooltip: tip(
            l10n.canvasViewRotateLeft,
            ShortcutCommand.canvasRotateLeft,
          ),
          onPressed: () => _requestCanvasView(CanvasViewAction.rotateLeft),
        ),
        // 回転を戻すボタンは左右の回転の間（所有者の依頼、2026-12-16）。
        // 印は矢印にしない：restart_altは左回転と同じ向きの矢印に見えて
        // 誤認したため、まっすぐ立ったフレーム＋水平線の印にする
        // （所有者の依頼、2026-12-17）。左右の回転とも少し間隔を空ける。
        PcToolButton(
          key: const ValueKey('pcCanvasResetRotation'),
          iconBuilder: (color) => RotationResetIcon(size: 16, color: color),
          tooltip: tip(
            l10n.canvasViewResetRotation,
            ShortcutCommand.canvasResetRotation,
          ),
          onPressed: () => _requestCanvasView(CanvasViewAction.resetRotation),
        ),
        PcToolButton(
          key: const ValueKey('pcCanvasRotateRight'),
          icon: Icons.rotate_right,
          tooltip: tip(
            l10n.canvasViewRotateRight,
            ShortcutCommand.canvasRotateRight,
          ),
          onPressed: () => _requestCanvasView(CanvasViewAction.rotateRight),
        ),
        PcToolButton(
          key: const ValueKey('pcCanvasZoomOut'),
          icon: Icons.remove,
          tooltip: tip(l10n.canvasViewZoomOut, ShortcutCommand.canvasZoomOut),
          onPressed: () => _requestCanvasView(CanvasViewAction.zoomOut),
        ),
        ValueListenableBuilder<CanvasViewInfo?>(
          valueListenable: _canvasViewInfo,
          builder: (context, info, _) {
            final zoom = info?.zoom;
            final label = zoom == null || !zoom.isFinite
                ? '—'
                : '${(zoom * 100).round()}%';
            return Tooltip(
              message: l10n.canvasViewActions,
              child: Semantics(
                label: l10n.canvasViewActions,
                value: label,
                child: SizedBox(
                  key: const ValueKey('pcCanvasZoomReadout'),
                  width: 36,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        // 上部バー（メニューの面）の文字色。本文の文字色
                        // （labelSmallの既定）だと、本文とメニューで明暗が
                        // 逆のテーマでは面とほぼ同色になり読めない。
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: PcWorkspaceColors.of(context).onChrome,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        PcToolButton(
          key: const ValueKey('pcCanvasZoomIn'),
          icon: Icons.add,
          tooltip: tip(l10n.canvasViewZoomIn, ShortcutCommand.canvasZoomIn),
          onPressed: () => _requestCanvasView(CanvasViewAction.zoomIn),
        ),
        PcToolButton(
          key: const ValueKey('pcCanvasFitView'),
          icon: Icons.fit_screen_outlined,
          tooltip: tip(l10n.pcViewFit, ShortcutCommand.canvasFit),
          onPressed: () => _requestCanvasView(CanvasViewAction.fit),
        ),
        // 等倍表示のボタンは置かない（所有者の依頼、2026-12-16。
        // 等倍そのものはショートカットで使える）。
        const PcCommandDivider(),
        PopupMenuButton<CanvasDockPanel>(
          key: const Key('desktopWindowVisibilityMenu'),
          tooltip: l10n.pcWorkspaceLayoutScreenTitle,
          style: barStyle,
          icon: Icon(
            Icons.view_sidebar_outlined,
            size: 16,
            color: menuSurfaceScheme(context).onSurface,
          ),
          onSelected: (panel) =>
              _setDesktopPanelVisible(panel, !_desktopPanelVisible(panel)),
          itemBuilder: (_) => [
            for (final p in CanvasDockPanel.values)
              CheckedPopupMenuItem<CanvasDockPanel>(
                value: p,
                checked: _desktopPanelVisible(p),
                child: Text(_dockTitle(p)),
              ),
            const PopupMenuDivider(),
            PopupMenuItem(
              onTap: _openDesktopWorkspaceSettings,
              child: Text(l10n.workspacePcLayoutButton),
            ),
          ],
        ),
        const PcCommandDivider(),
        // 保存・ヘルプはファイル／設定側なのでヘッダーに置く
        // （以前は左ツールバーの下の方にあった）。
        PcToolButton(
          key: const ValueKey('pcCanvasSave'),
          icon: Icons.save_outlined,
          tooltip: l10n.toolbarSaveTooltip,
          onPressed: () => _runAutomationBlockedAction(
            () => context.push('/save-tree/${widget.projectId}'),
          ),
        ),
        PcToolButton(
          key: const ValueKey('pcCanvasHelp'),
          icon: Icons.help_outline,
          tooltip: l10n.layerPanelHelpTooltip,
          onPressed: () => context.push('/help'),
        ),
        PcToolButton(
          icon: Icons.settings,
          tooltip: l10n.canvasSettingsMenuTooltip,
          onPressed: () => _showEditMenu(context),
        ),
        PcToolButton(
          icon: Icons.home_outlined,
          tooltip: l10n.timelineBackToProjectListTooltip,
          // ペンで長めに押しても戻る（以前のPCの上部バーと同じ）。
          longPressTooltip: false,
          onPressed: _backToProjectList,
        ),
        PcToolButton(
          key: _timelineModeButtonKey,
          icon: Icons.movie_filter_outlined,
          trailingIcon: Icons.arrow_forward,
          tooltip: l10n.canvasTimelineModeTooltip,
          longPressTooltip: false,
          onPressed: _openTimelineMode,
        ),
      ],
    );
  }

  Widget _buildTopBar() {
    final l10n = AppLocalizations.of(context)!;
    final desktop = isWideScreen(context);
    // 取り消し・やり直しができないときは押せない見た目にする（タイムライン・
    // 作品詳細と同じ。以前はいつも押せる見た目だった）。
    final (canUndo, canRedo) = context.select<UndoManager, (bool, bool)>(
      (h) => (h.canUndoFor(widget.projectId), h.canRedoFor(widget.projectId)),
    );
    if (desktop) {
      return _buildPcTopBar(l10n, canUndo: canUndo, canRedo: canRedo);
    }
    // 上部バーのボタン：取り消し・やり直し｜表示の左右反転・設定/編集・ホーム・
    // タイムラインへ。ボタンの押せる所は横[target]×縦は上部バーの高さ
    // （タイムラインへは矢印の分だけ広い）。所有者の依頼（2026-12-04「キャンバスモードの
    // 上部メニューのアイコンを全部詰めたら見た目反転ボタン追加できますかね」）で
    // 反転を足し、2026-12-06（「キャンバスモード上部の上下反転は不要かもしれませんね」）に
    // 上下の反転は設定/編集メニューの「表示」へ移した。2026-12-06（「それぞれの
    // アイコンをもっと小さくして詰めてください」）に印を22pxにし、隙間なく並べた。
    List<Widget> buttons(double target) {
      final flip = Semantics(
        toggled: _viewFlipHorizontal,
        child: _topBarIconButton(
          context,
          Icons.flip,
          key: const ValueKey('canvasViewFlipHorizontal'),
          target: target,
          selected: _viewFlipHorizontal,
          onPressed: () => _toggleViewFlip(horizontal: true),
          tooltip: l10n.canvasViewFlipHorizontal,
        ),
      );

      return [
        // プロジェクト一覧へ戻るボタンはタイムラインモード側へ移した。
        // キャンバスモードの画面左上（元は戻るボタンの
        // 位置）にはUndo/Redoを配置する。
        _topBarIconButton(
          context,
          Icons.undo,
          target: target,
          onPressed: canUndo ? () => _applyArtworkHistory(redo: false) : null,
          tooltip: l10n.commonUndo,
        ),
        _topBarIconButton(
          context,
          Icons.redo,
          target: target,
          onPressed: canRedo ? () => _applyArtworkHistory(redo: true) : null,
          tooltip: l10n.commonRedo,
        ),
        flip,
        // 設定/編集メニュー（背景色・オニオンスキン・
        // フィルター・フレーム範囲選択を集約）。
        _topBarIconButton(
          context,
          Icons.settings,
          target: target,
          onPressed: () => _showEditMenu(context),
          tooltip: l10n.canvasSettingsMenuTooltip,
        ),
        // 定規・ヘルプはツールバー内へ移設したため、この右上には
        // プロジェクト一覧へ戻るホームボタンを設置する
        // （タイムライン画面の同ボタンと同じ挙動：保存の確認は出さず、
        // そのまま一覧へ戻る。作品は自動保存される）。
        _topBarIconButton(
          context,
          Icons.home_outlined,
          iconSize: 23,
          target: target,
          onPressed: _backToProjectList,
          tooltip: l10n.timelineBackToProjectListTooltip,
        ),
        // Direction cue beside the timeline symbol, sharing one hit target.
        // CanvasIconButton keeps both glyphs transparent and theme-colored.
        CanvasIconButton(
          key: _timelineModeButtonKey,
          iconSize: _topBarIconSize,
          iconWidth: _topBarIconSize + _topBarTimelineExtra,
          padding: (target - _topBarIconSize) / 2,
          verticalPadding: (_phoneTopBarHeight - _topBarIconSize) / 2,
          outlinedIconBuilder: (color, outline) => Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.movie_filter_outlined,
                size: 21,
                color: color,
                shadows: CanvasIconButton.outlineShadows(outline),
              ),
              const SizedBox(width: 1),
              Icon(
                Icons.arrow_forward,
                size: 14,
                color: color,
                shadows: CanvasIconButton.outlineShadows(outline),
              ),
            ],
          ),
          onPressed: _openTimelineMode,
          tooltip: l10n.canvasTimelineModeTooltip,
          longPressTooltip: false,
        ),
      ];
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final inset = width >= 400 ? 8.0 : 4.0;
        const count = 6;
        const controlsWidth = count * _topBarTarget + _topBarTimelineExtra;
        final items = buttons(_topBarTarget);
        if (!width.isFinite || width - inset * 2 < controlsWidth) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: items,
                ),
              ],
            ),
          );
        }
        // 取り消し・やり直しを左に、表示・メニュー・移動を右に、それぞれ
        // 隙間なく並べる（2つのまとまりの間だけを空ける）。
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: Row(
            children: [
              items[0],
              items[1],
              // 空いていた真ん中に最終保存の時刻を小さく出す
              // （狭い画面では出さない）。
              Expanded(
                child: width >= 400
                    ? Center(
                        child: LastSavedLabel(
                          savedAt: context
                              .read<ProjectService>()
                              .lastSavedListenable(widget.projectId),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              items[2],
              items[3],
              items[4],
              items[5],
            ],
          ),
        );
      },
    );
  }

  /// Androidの「戻る」。前の画面があればいつもどおり戻る。新規作成・
  /// タイムラインから来たキャンバスは履歴がこの画面だけで、戻る操作が
  /// 何にも届かずアプリが閉じていた：そのときはホームのボタンと同じく
  /// プロジェクト一覧へ戻る（保存の確認は出さない）。
  Widget _withSystemBack(BuildContext context, Widget child) {
    // Routerの外（部品だけを載せたtest）では戻る操作を受ける所が無い。
    if (Router.maybeOf(context) == null) return child;
    final canPop = Navigator.of(context).canPop();
    return BackButtonListener(
      onBackButtonPressed: () async {
        final route = ModalRoute.of(context);
        if (route == null || !route.isCurrent) return false;
        // 画像を置いている間の「戻る」は、置くのをやめる（窓の×と同じ）。
        if (_imagePlacement != null) {
          _finishImagePlacement();
          return true;
        }
        if (Navigator.of(context).canPop()) return false;
        _backToProjectList();
        return true;
      },
      // 予測型「戻る」でOSがアプリを閉じないよう、戻る前の画面が無いときは
      // 戻る操作をアプリが受ける。
      child: PopScope<Object?>(
        canPop: canPop && _imagePlacement == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _finishImagePlacement();
        },
        child: child,
      ),
    );
  }

  /// プロジェクト一覧へ戻る。手動保存していなくても確認は出さない
  /// （ユーザー決定）：作品は自動保存され、画面を離れるときにも
  /// プロジェクトファイルと自動保存へ書き出される。手動保存の節を
  /// 残したいときは保存ボタンから保存する。
  void _backToProjectList() {
    context.go('/home');
  }

  /// フレーム複数選択モード時のアクションバー（大量処理実行時の
  /// フィルター一括適用）。全選択・全解除・フィルター一括適用・キャンセルを提供する。
  ///
  /// 件数の文と4つの操作を1行に並べ、名前のボタンが1行に入らない幅・文字の
  /// 大きさでは名前の代わりにアイコンのボタン（名前は長押し・ホバーの吹き
  /// 出しと読み上げ。所有者の判断3）、アイコンでも1行に入らなければ件数の文を
  /// 上の行、操作を下の行に分ける（[FirstThatFits]）。1つの`Row`に並べていた
  /// 頃は、日本語360px・文字2倍で253px、文字1倍でも約34pxはみ出し、右の
  /// 「フィルター適用」が画面の外へ切れて押せなかった。どの形でも同じ4つの
  /// 操作を同じ順に置く（形が替わってもキーボードのフォーカスが同じ操作に
  /// 移る）。
  Widget _buildFrameMultiSelectBar() {
    final l10n = AppLocalizations.of(context)!;
    final projects = context.watch<ProjectService>();
    final frameCount = projects.frameCount(widget.projectId, _currentSceneId);
    // The drawings (a held cell shows the drawing before it and is chosen
    // with it).
    final drawings = [
      for (int i = 0; i < frameCount; i++)
        if (!projects.isHeldCell(widget.projectId, _currentSceneId, i)) i,
    ];
    final total = drawings.length;
    const labelStyle = TextStyle(fontSize: 12);
    // 件数の文（韓国語の語・数と単位は途中で折らない）。
    final count = messageText(
      l10n.canvasFrameSelectedCount(_selectedFrameIndices.length, total),
      style: labelStyle,
    );
    void selectAll() =>
        setState(() => _selectedFrameIndices = drawings.toSet());
    void deselectAll() => setState(() => _selectedFrameIndices = {});
    final VoidCallback? applyFilter = _selectedFrameIndices.isEmpty
        ? null
        : () {
            setState(() => _filterBulkFrames = _selectedFrameIndices);
            _setDesktopPanelVisible(CanvasDockPanel.filter, true);
          };
    void cancel() => setState(() {
      _frameMultiSelectMode = false;
      _selectedFrameIndices = {};
      _filterBulkFrames = null;
    });
    // The chosen frames duplicated (each copy right after its frame) or
    // removed, as one undo step (the owner's choice, 2026-11-27; before, the
    // only thing to do with them was to apply a filter).
    final VoidCallback? duplicate = _selectedFrameIndices.isEmpty
        ? null
        : _duplicateSelectedFrames;
    final VoidCallback? remove =
        _selectedFrameIndices.isEmpty || _selectedFrameIndices.length >= total
        ? null
        : _removeSelectedFrames;
    final close = IconButton(
      icon: const Icon(Icons.close, size: 18),
      tooltip: l10n.commonCancel,
      onPressed: cancel,
    );
    final labelled = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton(
          onPressed: selectAll,
          child: Text(l10n.canvasSelectAllButton, style: labelStyle),
        ),
        TextButton(
          onPressed: deselectAll,
          child: Text(l10n.canvasDeselectAllButton, style: labelStyle),
        ),
        TextButton.icon(
          key: const ValueKey('frameMultiSelectDuplicate'),
          onPressed: duplicate,
          icon: const Icon(Icons.copy, size: 14),
          label: Text(l10n.commonDuplicate, style: labelStyle),
        ),
        TextButton.icon(
          key: const ValueKey('frameMultiSelectDelete'),
          onPressed: remove,
          icon: const Icon(Icons.delete_outline, size: 14),
          label: Text(l10n.commonDelete, style: labelStyle),
        ),
        FilledButton.icon(
          onPressed: applyFilter,
          icon: const FilterSparkleIcon(size: 14),
          label: Text(l10n.canvasApplyFilterButton, style: labelStyle),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: Size.zero,
          ),
        ),
        close,
      ],
    );
    final icons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.select_all, size: 20),
          tooltip: l10n.canvasSelectAllButton,
          onPressed: selectAll,
        ),
        IconButton(
          icon: const Icon(Icons.deselect, size: 20),
          tooltip: l10n.canvasDeselectAllButton,
          onPressed: deselectAll,
        ),
        IconButton(
          key: const ValueKey('frameMultiSelectDuplicateIcon'),
          icon: const Icon(Icons.copy, size: 20),
          tooltip: l10n.commonDuplicate,
          onPressed: duplicate,
        ),
        IconButton(
          key: const ValueKey('frameMultiSelectDeleteIcon'),
          icon: const Icon(Icons.delete_outline, size: 20),
          tooltip: l10n.commonDelete,
          onPressed: remove,
        ),
        IconButton.filled(
          icon: const FilterSparkleIcon(size: 20),
          tooltip: l10n.canvasApplyFilterButton,
          onPressed: applyFilter,
        ),
        close,
      ],
    );
    return Container(
      key: const ValueKey('frameMultiSelectBar'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: FirstThatFits(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [count, const SizedBox(width: 8), labelled],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [count, const SizedBox(width: 8), icons],
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: const EdgeInsets.only(top: 4), child: count),
              Align(alignment: AlignmentDirectional.centerEnd, child: icons),
            ],
          ),
        ],
      ),
    );
  }

  /// Duplicates the chosen frames, each copy right after its frame, as one
  /// undo step; the choice then covers the copies too (a frame's copy sits
  /// after it, so the frames chosen move along).
  void _duplicateSelectedFrames() {
    final ps = context.read<ProjectService>();
    final chosen = _selectedFrameIndices.toList()..sort();
    if (chosen.isEmpty) return;
    final premium = context.read<PremiumService>();
    // A drawing held for several cells is copied with its hold.
    final added = chosen.fold<int>(
      0,
      (sum, index) =>
          sum +
          ps.framesAddedByDuplicate(widget.projectId, _currentSceneId, index),
    );
    if (ps.projectedDurationSeconds(widget.projectId, frameDelta: added) >
        premium.maxProjectDurationSeconds) {
      showProjectDurationLimit(
        context,
        hasUnlimitedDuration: premium.isFeatureAvailable(
          PremiumFeature.unlimitedDuration,
        ),
      );
      return;
    }
    ps.editTimeline(widget.projectId, 'Duplicate frames', () {
      for (final index in chosen.reversed) {
        ps.duplicateFrame(widget.projectId, _currentSceneId, index);
      }
    });
    setState(() {
      _frameMultiSelectMode = false;
      _selectedFrameIndices = {};
    });
  }

  /// Removes the chosen frames (each with the cells it is held for) as one
  /// undo step (one frame always stays; the button is off when every frame
  /// is chosen).
  void _removeSelectedFrames() {
    final ps = context.read<ProjectService>();
    final chosen = _selectedFrameIndices.toList()..sort();
    if (chosen.isEmpty) return;
    // The cells going away before the frame shown.
    final before = chosen
        .where((i) => i < _currentFrame)
        .fold<int>(
          0,
          (sum, i) => sum + ps.frameHold(widget.projectId, _currentSceneId, i),
        );
    ps.editTimeline(widget.projectId, 'Delete frames', () {
      for (final index in chosen.reversed) {
        ps.removeFrameWithHold(widget.projectId, _currentSceneId, index);
      }
    });
    final left = ps.frameCount(widget.projectId, _currentSceneId);
    // The frame shown: the same one, or (when it was removed) the first one
    // left after it.
    final next = (_currentFrame - before).clamp(0, left - 1);
    setState(() {
      _frameMultiSelectMode = false;
      _selectedFrameIndices = {};
      _currentFrame = next;
    });
    // まとめて消したことは知らせる。取り消し（元に戻す）は1手順で戻る
    // ので、知らせのボタンからすぐ戻せる。確認ダイアログは出さない
    // （確認の文言は、取り消せる削除には合わないため）。
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.canvasFramesDeletedNotice(chosen.length)),
        action: SnackBarAction(label: l10n.commonUndo, onPressed: _undo),
        persist: false,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  /// 指ツール長押し時のサブツールメニュー（歪み／ガウスぼかし／モザイク）
  void _showFingerSubMenu(BuildContext context, [Offset? at]) {
    final l10n = AppLocalizations.of(context)!;
    if (at != null && isWideScreen(context, listen: false)) {
      final overlay =
          Overlay.of(context).context.findRenderObject() as RenderBox;
      showMenu<DrawingTool>(
        context: context,
        position: RelativeRect.fromRect(
          Rect.fromLTWH(at.dx, at.dy, 1, 1),
          Offset.zero & overlay.size,
        ),
        items: [
          PopupMenuItem(
            value: DrawingTool.finger,
            child: Row(
              children: [
                Icon(
                  Icons.pan_tool_alt,
                  size: 16,
                  color: menuSurfaceScheme(context).onSurface,
                ),
                const SizedBox(width: 8),
                Text(l10n.toolbarFingerSubtoolWarp),
              ],
            ),
          ),
          PopupMenuItem(
            value: DrawingTool.blur,
            child: Row(
              children: [
                Icon(
                  Icons.blur_on,
                  size: 16,
                  color: menuSurfaceScheme(context).onSurface,
                ),
                const SizedBox(width: 8),
                Text(l10n.toolbarItemBlur),
              ],
            ),
          ),
          PopupMenuItem(
            value: DrawingTool.mosaic,
            child: Row(
              children: [
                Icon(
                  Icons.grid_4x4,
                  size: 16,
                  color: menuSurfaceScheme(context).onSurface,
                ),
                const SizedBox(width: 8),
                Text(l10n.toolbarItemMosaic),
              ],
            ),
          ),
        ],
      ).then((tool) {
        if (tool != null && mounted) _chooseTool(tool);
      });
      return;
    }
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.pan_tool_alt),
              title: Text(l10n.toolbarFingerSubtoolWarp),
              selected: _currentTool == DrawingTool.finger,
              onTap: () {
                setState(() => _currentTool = DrawingTool.finger);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.blur_on),
              title: Text(l10n.toolbarItemBlur),
              selected: _currentTool == DrawingTool.blur,
              onTap: () {
                setState(() => _currentTool = DrawingTool.blur);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.grid_4x4),
              title: Text(l10n.toolbarItemMosaic),
              selected: _currentTool == DrawingTool.mosaic,
              onTap: () {
                setState(() => _currentTool = DrawingTool.mosaic);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 図形ツールタップ時のポップアップ（OFF/線/四角形/円）
  void _showShapeMenu(BuildContext context, [Offset? at]) {
    final l10n = AppLocalizations.of(context)!;
    if (at != null && isWideScreen(context, listen: false)) {
      final overlay =
          Overlay.of(context).context.findRenderObject() as RenderBox;
      showMenu<ShapeKind>(
        context: context,
        position: RelativeRect.fromRect(
          Rect.fromLTWH(at.dx, at.dy, 1, 1),
          Offset.zero & overlay.size,
        ),
        items: [
          PopupMenuItem(
            value: ShapeKind.off,
            child: Row(
              children: [
                Icon(
                  Icons.not_interested,
                  size: 16,
                  color: menuSurfaceScheme(context).onSurface,
                ),
                const SizedBox(width: 8),
                Text(l10n.canvasShapeOff),
              ],
            ),
          ),
          PopupMenuItem(
            value: ShapeKind.line,
            child: Row(
              children: [
                Icon(
                  Icons.show_chart,
                  size: 16,
                  color: menuSurfaceScheme(context).onSurface,
                ),
                const SizedBox(width: 8),
                Text(l10n.canvasShapeLine),
              ],
            ),
          ),
          PopupMenuItem(
            value: ShapeKind.rect,
            child: Row(
              children: [
                Icon(
                  Icons.crop_square,
                  size: 16,
                  color: menuSurfaceScheme(context).onSurface,
                ),
                const SizedBox(width: 8),
                Text(l10n.canvasShapeRect),
              ],
            ),
          ),
          PopupMenuItem(
            value: ShapeKind.circle,
            child: Row(
              children: [
                Icon(
                  Icons.circle_outlined,
                  size: 16,
                  color: menuSurfaceScheme(context).onSurface,
                ),
                const SizedBox(width: 8),
                Text(l10n.canvasShapeCircle),
              ],
            ),
          ),
        ],
      ).then((kind) {
        if (kind != null && mounted) {
          setState(() {
            _shapeKind = kind;
            _currentTool = kind == ShapeKind.off
                ? DrawingTool.pen
                : DrawingTool.shape;
          });
        }
      });
      return;
    }
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ScrollableSheetBody(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.not_interested),
              title: Text(l10n.canvasShapeOff),
              selected: _shapeKind == ShapeKind.off,
              onTap: () {
                setState(() {
                  _shapeKind = ShapeKind.off;
                  _currentTool = DrawingTool.pen;
                });
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.show_chart),
              title: Text(l10n.canvasShapeLine),
              selected: _shapeKind == ShapeKind.line,
              onTap: () {
                setState(() {
                  _shapeKind = ShapeKind.line;
                  _currentTool = DrawingTool.shape;
                });
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.crop_square),
              title: Text(l10n.canvasShapeRect),
              selected: _shapeKind == ShapeKind.rect,
              onTap: () {
                setState(() {
                  _shapeKind = ShapeKind.rect;
                  _currentTool = DrawingTool.shape;
                });
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.circle_outlined),
              title: Text(l10n.canvasShapeCircle),
              selected: _shapeKind == ShapeKind.circle,
              onTap: () {
                setState(() {
                  _shapeKind = ShapeKind.circle;
                  _currentTool = DrawingTool.shape;
                });
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// The held cell (保持セル) the timeline opened the canvas at: the canvas
  /// edits the drawing it holds, and going back returns to that cell while
  /// the canvas is still on that drawing.
  ({String sceneId, int frame})? _openedAtHeldCell;

  /// The frame the timeline opens at when going back.
  int _frameForTimeline() {
    final at = _openedAtHeldCell;
    if (at == null || at.sceneId != _currentSceneId) return _currentFrame;
    final projects = context.read<ProjectService>();
    final stillHolds =
        projects.isHeldCell(widget.projectId, at.sceneId, at.frame) &&
        projects.drawnFrameIndex(widget.projectId, at.sceneId, at.frame) ==
            _currentFrame;
    return stillHolds ? at.frame : _currentFrame;
  }

  String get _currentSceneId {
    final projects = context.read<ProjectService>();
    final initialSceneId = _historySceneId ?? widget.initialSceneId;
    if (initialSceneId != null &&
        projects.sceneOf(widget.projectId, initialSceneId) != null) {
      return initialSceneId;
    }
    return projects.scenesOf(widget.projectId).firstOrNull?.id ?? 'Scene0001';
  }

  /// 最後に確定した文字の書式（新しい文字の入力欄の最初の値）。アプリを
  /// 閉じるまで、作品をまたいで覚える。
  static model.TextObject? _lastTextFormat;

  /// テキストツールで押した位置にある文字のレイヤー（上のレイヤーから探す）。
  /// 文字の描かれた範囲の少し外（指の太さ）まで当たりにする。
  ({model.Layer layer, Rect bounds})? _textLayerAt(Offset canvasPos) =>
      _textHitAt(canvasPos, materials: false);

  /// [canvasPos]にある文字のうち一番上のもの。レイヤーは0番が一番上
  /// （以前は下から探し、重なった2つの文字で下の文字が開いた）。
  /// [materials]が偽ならタイムラインの文字の素材は飛ばす（キャンバスの
  /// テキストツールで動かすと、素材の位置の決まりと違う所へ描き直され、
  /// 左上へ跳んだ）。
  ({model.Layer layer, Rect bounds})? _textHitAt(
    Offset canvasPos, {
    required bool materials,
  }) {
    final ps = context.read<ProjectService>();
    final tiles = ps.tileManagerOf(widget.projectId);
    final sceneId = _currentSceneId;
    final layers = ps.layersOf(widget.projectId, sceneId, _currentFrame);
    // 画面の約12px（指の太さの半分ほど）をキャンバスの画素へ。
    final reach =
        _canvasAreaKey.currentState?.canvasPixelsForScreen(12) ?? 12.0;
    for (final layer in layers) {
      if (layer.textObject == null || !layer.isVisible) continue;
      if (!materials && model.isTimelineMaterialLayerType(layer.type)) continue;
      final bounds = tiles.contentBounds(
        ps.tileKeyFor(widget.projectId, sceneId, _currentFrame, layer.id),
      );
      if (bounds == null) continue;
      if (bounds.inflate(reach).contains(canvasPos)) {
        return (layer: layer, bounds: bounds);
      }
    }
    return null;
  }

  Rect? _textBoundsAt(Offset canvasPos) => _textLayerAt(canvasPos)?.bounds;

  /// テキストツール選択中にキャンバスを押して離したときに呼び出す。既にある
  /// 文字の上なら、その文字の編集を開く。何も無い所なら新しい文字の入力を
  /// 開き、OKでテキストレイヤーを作る。
  void onCanvasTapForText(Offset position) {
    if (_currentTool != DrawingTool.text) return;
    final top = _textHitAt(position, materials: true);
    if (top != null && model.isTimelineMaterialLayerType(top.layer.type)) {
      // タイムラインの文字の素材はタイムラインで直す。
      _showMaterialLayerNotice();
      return;
    }
    final hit = _textLayerAt(position);
    if (hit != null) {
      if (hit.layer.isLocked) {
        _showLockedLayerNotice();
        return;
      }
      // The text is edited by its own layer id. The layer to draw on stays
      // the current one, so the pen after a text goes on the drawing.
      editTextLayer(hit.layer.id, hit.layer.textObject!);
      return;
    }
    _showTextInputDialog(position);
  }

  /// テキストツールで文字をつかんで動かした：その文字を[delta]だけ動かして
  /// 描き直す（1回の取り消しで戻る）。
  Future<void> _moveTextAt(Offset from, Offset delta) async {
    final hit = _textLayerAt(from);
    if (hit == null) return;
    if (hit.layer.isLocked) {
      _showLockedLayerNotice();
      return;
    }
    final ps = context.read<ProjectService>();
    final fontService = context.read<FontService>();
    final sceneId = _currentSceneId;
    final frameIndex = _currentFrame;
    final layer = hit.layer;
    final text = layer.textObject!;
    final moved = text.copyWith(position: text.position + delta);
    final tiles = ps.tileManagerOf(widget.projectId);
    // 文字のレイヤーは文字から描き直すので、選択範囲で切らない（切ると
    // 保存した文字と絵が食い違い、次の編集で文字が跳んだ）。
    final bytes = await rasterizeTextObject(
      moved,
      tiles.canvasWidth,
      tiles.canvasHeight,
      pixelMode: fontService.pixelModeForFamily(moved.fontFamily),
    );
    if (!mounted ||
        bytes == null ||
        !identical(tiles, ps.tileManagerOf(widget.projectId)) ||
        frameIndex >= ps.frameCount(widget.projectId, sceneId) ||
        !ps.layersOf(widget.projectId, sceneId, frameIndex).contains(layer)) {
      return;
    }
    ps.replaceLayerPixels(
      projectId: widget.projectId,
      sceneId: sceneId,
      frameIndex: frameIndex,
      layerId: layer.id,
      pixels: bytes,
      updatedLayer: layer.copyWith(textObject: moved),
    );
  }

  /// テキストレイヤーの編集を開く（キャンバスで文字を押したとき・レイヤー
  /// パネルでテキストレイヤーを押したとき）。
  void editTextLayer(String layerId, model.TextObject text) {
    _showTextInputDialog(
      text.position,
      existingLayerId: layerId,
      existing: text,
    );
  }

  void _onEditTextLayerTapped(model.Layer layer) {
    final text = layer.textObject;
    if (text == null) return;
    editTextLayer(layer.id, text);
  }

  void _showTextInputDialog(
    Offset position, {
    String? existingLayerId,
    model.TextObject? existing,
  }) {
    final controller = TextEditingController(text: existing?.text ?? '');
    // 新しい文字は、最後に確定した文字と同じ書式で始める。
    final format = existing ?? _lastTextFormat;
    final canvasTiles = context.read<ProjectService>().tileManagerOf(
      widget.projectId,
    );
    double fontSize =
        format?.fontSize ??
        defaultCanvasTextSize(
          canvasTiles.canvasWidth,
          canvasTiles.canvasHeight,
        );
    int color = format?.color.toARGB32() ?? 0xFF000000;
    // 新しい文字は、前回確定した書式の色をそのまま引き継ぐと、白い背景に
    // 白字（見えない）のまま始まることがあった。背景とのコントラストで
    // 決め直す（既にある文字の編集では、選んだ色を変えない）。
    if (existing == null) {
      final project = context
          .read<ProjectService>()
          .projects
          .where((p) => p.id == widget.projectId)
          .firstOrNull;
      color = readableTextColor(
        Color(color),
        Color(project?.backgroundColor ?? 0xFFFFFFFF),
      ).toARGB32();
    }
    bool isBold = format?.isBold ?? false;
    bool isItalic = format?.isItalic ?? false;
    String fontFamily = format?.fontFamily ?? 'Roboto';
    double lineHeight = format?.lineHeight ?? 1.2;
    double letterSpacing = format?.letterSpacing ?? 0;
    TextAlign textAlign = format?.align ?? TextAlign.left;
    bool outlineEnabled = format?.outline?.enabled ?? false;
    int outlineColor = format?.outline?.color.toARGB32() ?? 0xFF000000;
    double outlineWidth = format?.outline?.width ?? 3;
    model.TextWritingDirection direction =
        format?.direction ?? model.TextWritingDirection.horizontal;
    final fontService = context.read<FontService>();
    final l10n = AppLocalizations.of(context)!;

    model.TextObject textDraft() {
      final base =
          existing ??
          model.TextObject(
            id: '__text_color_draft__',
            text: controller.text,
            position: position,
          );
      return base.copyWith(
        text: controller.text,
        fontSize: fontSize,
        color: Color(color),
        isBold: isBold,
        isItalic: isItalic,
        fontFamily: fontFamily,
        lineHeight: lineHeight,
        letterSpacing: letterSpacing,
        align: textAlign,
        direction: direction,
        outline: model.TextOutline(
          enabled: outlineEnabled,
          color: Color(outlineColor),
          width: outlineWidth,
        ),
      );
    }

    void startTextCanvasEyedropper(
      _TextColorEyedropperTarget target,
      BuildContext dialogContext,
    ) {
      final draft = textDraft();
      Navigator.of(dialogContext).pop();
      setState(() {
        _textColorEyedropperTarget = target;
        _pendingTextColorEyedropper = (picked) {
          final next = target == _TextColorEyedropperTarget.body
              ? draft.copyWith(color: picked)
              : draft.copyWith(
                  outline: model.TextOutline(
                    enabled: true,
                    color: picked,
                    width: draft.outline?.width ?? outlineWidth,
                  ),
                );
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _showTextInputDialog(
              position,
              existingLayerId: existingLayerId,
              existing: next,
            );
          });
        };
      });
    }

    Future<void> pickTextColor(
      BuildContext dialogContext,
      int current,
      ValueChanged<int> onChanged,
    ) async {
      await showDialog<void>(
        context: dialogContext,
        builder: (pickerContext) => Dialog(
          insetPadding: typingDialogInsetPadding(pickerContext),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 720),
            // 動かしている間は色だけを変え、×で閉じる（ほかの色選びと同じ）。
            // 変えるたびに閉じると、色の面・スライダーを動かした最初の1回で
            // 閉じてしまい、思った色に合わせられなかった。
            child: ColorPickerPanel(
              currentColor: Color(current),
              onColorChanged: (picked) => onChanged(picked.toARGB32()),
              onClose: () => Navigator.of(pickerContext).pop(),
            ),
          ),
        ),
      );
    }

    // 文字入力ダイアログは枠外タップで閉じない。入力途中で枠外を触ると
    // 打った文字が確認なしに消えてしまうため（監査 F3）。
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => DisposeOnUnmount(
        controller: controller,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setS) => AlertDialog(
            // スライダーを画面の横幅いっぱいに使えるよう、ダイアログを
            // 既定（左右40px空け、内容が狭ければ幅280）より広く取る。
            insetPadding: typingDialogInsetPadding(
              ctx,
              usual: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            ),
            // ルビ・縦中横・半角英数字回転の説明は題の右に置く（書式の
            // チップの後ろに置くと、狭い画面で「？」だけが次の行へ落ちた）。
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    existingLayerId == null
                        ? l10n.canvasTextInputTitle
                        : l10n.canvasTextEditTitle,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.help_outline, size: 20),
                  tooltip: l10n.canvasTypesettingHelpTooltip,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _showVerticalTextHelp(context),
                ),
              ],
            ),
            // スクロールのつまみは右の余白に置き、中身の右端は題・ボタンの
            // 右端とそろえる（つまみが入力欄・揃えのボタンの縁に重なっていた）。
            contentPadding: const EdgeInsetsDirectional.fromSTEB(
              24,
              16,
              12,
              24,
            ),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: controller,
                      autofocus: true,
                      maxLines: null,
                      decoration: InputDecoration(
                        hintText: l10n.canvasTextInputHint,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // フォントの選択（同梱・ダウンロード済みの書体のほか、
                    // ダウンロードできる書体・端末のフォントファイルもここから
                    // 入れてそのまま選べる）。
                    TextFontField(
                      family: fontFamily,
                      onChanged: (v) => setS(() => fontFamily = v),
                    ),
                    const SizedBox(height: 8),
                    LabeledSlider(
                      label: l10n.brushSettingsSizeLabel,
                      value: fontSize,
                      min: 8,
                      max: 200,
                      sliderLabel: fontSize.round().toString(),
                      valueText: '${fontSize.round()}',
                      onChanged: (v) => setS(() => fontSize = v),
                    ),
                    // 書式・色・揃え・アウトラインは、タイムラインの文字素材の
                    // 編集パネルと同じ並び・同じ部品にする（同じ機能の2か所で
                    // 見た目と押し方をそろえる）。チップは折り返す（1行に並べて
                    // いたので、仏語・320pxで「Horizontal」がはみ出した）。
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilterChip(
                          label: Text(l10n.canvasTextBold),
                          selected: isBold,
                          onSelected: (v) => setS(() => isBold = v),
                        ),
                        FilterChip(
                          label: Text(l10n.canvasTextItalic),
                          selected: isItalic,
                          onSelected: (v) => setS(() => isItalic = v),
                        ),
                        FilterChip(
                          avatar: const Icon(
                            Icons.text_rotate_vertical,
                            size: 16,
                          ),
                          label: Text(l10n.canvasTextVertical),
                          selected:
                              direction == model.TextWritingDirection.vertical,
                          onSelected: (v) => setS(
                            () => direction = v
                                ? model.TextWritingDirection.vertical
                                : model.TextWritingDirection.horizontal,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.timelineColorLabel,
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    _TextColorRow(
                      current: color,
                      onPickColor: () => pickTextColor(
                        ctx,
                        color,
                        (v) => setS(() => color = v),
                      ),
                      onEyedropper: () => startTextCanvasEyedropper(
                        _TextColorEyedropperTarget.body,
                        ctx,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // 揃えは縦書きでも効く（列の上・中央・下に読み替える）ので
                    // 書字方向によらず出す。
                    Row(
                      children: [
                        Text(
                          l10n.canvasTextAlign,
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SegmentedButton<TextAlign>(
                            segments: const [
                              ButtonSegment(
                                value: TextAlign.left,
                                icon: Icon(Icons.format_align_left, size: 16),
                              ),
                              ButtonSegment(
                                value: TextAlign.center,
                                icon: Icon(Icons.format_align_center, size: 16),
                              ),
                              ButtonSegment(
                                value: TextAlign.right,
                                icon: Icon(Icons.format_align_right, size: 16),
                              ),
                            ],
                            selected: {textAlign},
                            // 選んだ印のチェックを足すと、アイコンだけの
                            // 区画が詰まって見えた（塗りで選んだと分かる）。
                            showSelectedIcon: false,
                            onSelectionChanged: (v) =>
                                setS(() => textAlign = v.first),
                          ),
                        ),
                      ],
                    ),
                    LabeledSlider(
                      label: l10n.canvasTextLineHeight,
                      value: lineHeight,
                      min: 0.8,
                      max: 3.0,
                      step: 0.1,
                      isInt: false,
                      sliderLabel: lineHeight.toStringAsFixed(1),
                      valueText: lineHeight.toStringAsFixed(1),
                      onChanged: (v) => setS(() => lineHeight = v),
                    ),
                    LabeledSlider(
                      label: l10n.canvasTextLetterSpacing,
                      value: letterSpacing,
                      min: -2,
                      max: 20,
                      sliderLabel: letterSpacing.toStringAsFixed(0),
                      valueText: letterSpacing.toStringAsFixed(0),
                      onChanged: (v) => setS(() => letterSpacing = v),
                    ),
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      title: Text(
                        l10n.canvasTextOutline,
                        // ほかの項目名（色・揃え・行間・字間）と同じ本文の書体。ListTileの
                        // 題の書体（見出し）を受け継がない。
                        style: TextStyle(
                          fontSize: 13,
                          fontFamily: bodyFontFamilyFor(
                            Localizations.localeOf(ctx),
                          ),
                          fontFamilyFallback: bodyFontFallbackFor(
                            Localizations.localeOf(ctx),
                          ),
                        ),
                      ),
                      value: outlineEnabled,
                      onChanged: (v) => setS(() => outlineEnabled = v),
                    ),
                    if (outlineEnabled) ...[
                      _TextColorRow(
                        current: outlineColor,
                        onPickColor: () => pickTextColor(
                          ctx,
                          outlineColor,
                          (v) => setS(() => outlineColor = v),
                        ),
                        onEyedropper: () => startTextCanvasEyedropper(
                          _TextColorEyedropperTarget.outline,
                          ctx,
                        ),
                      ),
                      LabeledSlider(
                        label: l10n.canvasOutlineWidthLabel,
                        value: outlineWidth,
                        min: 0,
                        max: 20,
                        sliderLabel: outlineWidth.round().toString(),
                        valueText: '${outlineWidth.round()}',
                        onChanged: (v) => setS(() => outlineWidth = v),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                onPressed: () async {
                  if (controller.text.isEmpty) {
                    Navigator.pop(ctx);
                    return;
                  }
                  final ps = context.read<ProjectService>();
                  final sceneId = _currentSceneId;
                  final frameIndex = _currentFrame;
                  final current = existingLayerId == null
                      ? null
                      : ps
                            .layersOf(widget.projectId, sceneId, frameIndex)
                            .where((layer) => layer.id == existingLayerId)
                            .firstOrNull;
                  if (existingLayerId != null && current == null) {
                    Navigator.pop(ctx);
                    return;
                  }
                  final textObject =
                      (existing ??
                              current?.textObject ??
                              model.TextObject(
                                id: '',
                                text: controller.text,
                                position: position,
                              ))
                          .copyWith(
                            text: controller.text,
                            fontSize: fontSize,
                            color: Color(color),
                            isBold: isBold,
                            isItalic: isItalic,
                            fontFamily: fontFamily,
                            lineHeight: lineHeight,
                            letterSpacing: letterSpacing,
                            align: textAlign,
                            direction: direction,
                            outline: model.TextOutline(
                              enabled: outlineEnabled,
                              color: Color(outlineColor),
                              width: outlineWidth,
                            ),
                          );
                  final tiles = ps.tileManagerOf(widget.projectId);
                  // 文字のレイヤーは文字から描き直すので、選択範囲で
                  // 切らない（切ると保存した文字と絵が食い違う）。
                  final bytes = await rasterizeTextObject(
                    textObject,
                    tiles.canvasWidth,
                    tiles.canvasHeight,
                    pixelMode: fontService.pixelModeForFamily(fontFamily),
                  );
                  if (!mounted ||
                      !ctx.mounted ||
                      bytes == null ||
                      !identical(tiles, ps.tileManagerOf(widget.projectId)) ||
                      frameIndex >= ps.frameCount(widget.projectId, sceneId)) {
                    return;
                  }
                  if (current != null) {
                    final stillCurrent = ps
                        .layersOf(widget.projectId, sceneId, frameIndex)
                        .contains(current);
                    if (!stillCurrent) return;
                    ps.replaceLayerPixels(
                      projectId: widget.projectId,
                      sceneId: sceneId,
                      frameIndex: frameIndex,
                      layerId: current.id,
                      pixels: bytes,
                      updatedLayer: current.copyWith(textObject: textObject),
                    );
                  } else {
                    ps.editTimeline(widget.projectId, 'Add text layer', () {
                      final layer = ps.addTextLayer(
                        projectId: widget.projectId,
                        sceneId: sceneId,
                        frameIndex: frameIndex,
                        text: textObject.text,
                        position: position,
                        nameFor: l10n.layerPanelDefaultTextName,
                      );
                      tiles.replaceLayerPixels(
                        ps.tileKeyFor(
                          widget.projectId,
                          sceneId,
                          frameIndex,
                          layer.id,
                        ),
                        bytes,
                      );
                      ps.updateLayer(
                        projectId: widget.projectId,
                        sceneId: sceneId,
                        frameIndex: frameIndex,
                        layer: layer.copyWith(
                          textObject: textObject.copyWith(id: layer.id),
                        ),
                      );
                    });
                  }
                  _lastTextFormat = textObject;
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(l10n.commonOk),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 組版・ルビに関する説明（半角英数字の回転・縦中横・ルビ）。
  void _showVerticalTextHelp(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        // popup-standard-close: タイトル行の右端へ寄せた閉じるボタン。
        // AlertDialogの`icon:`スロットへ入れると、Flutterが
        // タイトルを強制的に中央寄せにするため（dialog.dartの
        // `textAlign: icon == null ? TextAlign.start : TextAlign.center`）、
        // 他のダイアログと不揃いになる。タイトル行へ直接置くこと。
        title: Row(
          children: [
            Expanded(child: Text(l10n.canvasTypesettingHelpTooltip)),
            IconButton(
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.canvasHelpRotationTitle,
                style: localizedHeadingStyle(
                  context,
                  const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(l10n.canvasHelpRotationBody),
              const SizedBox(height: 8),
              Text(
                l10n.canvasHelpTatechuyokoTitle,
                style: localizedHeadingStyle(
                  context,
                  const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(l10n.canvasHelpTatechuyokoBody),
              const SizedBox(height: 8),
              Text(
                l10n.canvasHelpRubyTitle,
                style: localizedHeadingStyle(
                  context,
                  const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(l10n.canvasHelpRubyBody('{${l10n.canvasHelpRubyExample}}')),
            ],
          ),
        ),
      ),
    );
  }
}

/// ドッキングパネルとキャンバスの境界に置く、横方向ドラッグ専用の
/// リサイズハンドル。ドラッグ中は
/// [onDeltaX]で移動量（デバイス非依存の論理px）を都度通知し、指を離した
/// 時点で[onDragEnd]を呼んで確定値の永続化を行わせる。
class _ResizeHandle extends StatelessWidget {
  final ValueChanged<double> onDeltaX;
  final VoidCallback onDragEnd;
  const _ResizeHandle({
    super.key,
    required this.onDeltaX,
    required this.onDragEnd,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (d) => onDeltaX(d.delta.dx),
        onHorizontalDragEnd: (_) => onDragEnd(),
        child: Container(
          width: 18,
          color: Colors.transparent,
          child: Center(
            child: RotatedBox(
              quarterTurns: 1,
              child: Icon(
                Icons.drag_handle,
                size: 20,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _TextColorEyedropperTarget { body, outline }

enum DrawingTool {
  pen,
  eraser,
  bucket,
  lasso,
  eyedropper,
  finger,
  // 指ツールのサブツール：ガウスぼかし・モザイク。
  // 指ツールボタンの長押しメニューから切り替える。
  blur,
  mosaic,
  selectRect,
  selectLasso,
  selectMagicWand,
  move,
  ruler,
  text,
  shape,
  // 手のひらツール：ジェスチャー／ペンボタンからのみ到達する一時ツール。
  // ツールバーには表示せず、描画を行わずキャンバスの平行移動のみを行う。
  pan,
  // レイヤー全体の自由変形・メッシュ変形：範囲選択せずに現在レイヤー全体を
  // 変形できる（格子点を個別にドラッグする自由変形・メッシュ変形）。
  // 選択ツールの移動・拡大縮小・回転が一体変形なのに対し、こちらは各点を
  // 個別に動かせる点が異なる。キャンバス上部バーの「設定/編集」メニューと
  // 選択ツールの操作バーから到達する一時ツール。
  meshTransform,
}

/// 図形ツールの種別（タップでポップアップ表示・OFF/線/四角形/円）
enum ShapeKind { off, line, rect, circle }

/// 文字の色の行：いまの色（押すとカラーピッカーで自由に選ぶ）とスポイト。
/// 決まった色の見本は並べない（所有者の判断、2026-12-01）。最近使った色は
/// カラーピッカーの中にある。
class _TextColorRow extends StatelessWidget {
  const _TextColorRow({
    required this.current,
    required this.onPickColor,
    required this.onEyedropper,
  });

  final int current;
  final VoidCallback onPickColor;
  final VoidCallback onEyedropper;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Tooltip(
          message: l10n.colorPickerTitle,
          child: Semantics(
            button: true,
            label: l10n.colorPickerTitle,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onPickColor,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Color(current),
                    shape: BoxShape.circle,
                    border: Border.all(color: scheme.outline),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          icon: const Icon(Icons.colorize),
          tooltip: l10n.toolbarItemEyedropper,
          onPressed: onEyedropper,
        ),
      ],
    );
  }
}

/// The size a first text starts at on a canvas of [width]×[height]: a
/// twentieth of the short side (54 on 1920×1080, 24 on 640×480), so it reads
/// at the size the canvas is shown at. A fixed 24 came out about 5 px high on
/// a phone showing a Full HD canvas.
@visibleForTesting
double defaultCanvasTextSize(int width, int height) =>
    (math.min(width, height) / 20).roundToDouble().clamp(8, 200).toDouble();

/// 消しゴム・範囲プレビューの市松模様（透明を表す）。
class _CheckerCirclePainter extends CustomPainter {
  const _CheckerCirclePainter(this.scheme);

  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.clipPath(Path()..addOval(rect));
    canvas.drawRect(rect, Paint()..color = scheme.surface);
    final cell = (size.width / 8).clamp(4.0, 16.0);
    final paint = Paint()..color = scheme.surfaceContainerHighest;
    for (var y = 0.0; y < size.height; y += cell) {
      for (var x = 0.0; x < size.width; x += cell) {
        if (((x / cell).floor() + (y / cell).floor()).isEven) {
          canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CheckerCirclePainter oldDelegate) =>
      oldDelegate.scheme != scheme;
}
