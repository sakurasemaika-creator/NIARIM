import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../widgets/app_toast_messenger.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/toolbar_item.dart';
import '../../../services/settings_service.dart';
import '../../../services/theme_service.dart';
import '../../../services/tone_service.dart';
import '../../../widgets/first_use_tooltip.dart';
import '../../../widgets/help_button.dart';
import '../../../widgets/labeled_slider.dart';
import '../../../widgets/layer_state_icons.dart'
    show ClearDrawingIcon, FilterSparkleIcon;
import '../../../widgets/responsive.dart';
import '../canvas_screen.dart';
import 'canvas_icon_button.dart';
import 'double_tap_to_describe.dart';
import '../../../config/font_fallback.dart';
import '../../../widgets/list_ink_clip.dart';
import '../../../widgets/pc_density.dart';
import '../../../widgets/tool_glyph.dart';
import '../../../l10n/creative_preset_labels.dart';
import 'tone_fill_grid.dart';
import 'pen_sub_tool_panel.dart' show LassoFillToneSheet;
import '../../../widgets/menu_surface.dart';

class ToolbarWidget extends StatelessWidget {
  final DrawingTool currentTool;
  final Color currentColor;
  final ValueChanged<DrawingTool> onToolSelected;
  final VoidCallback onColorTap;
  final VoidCallback onLayerTap;
  final VoidCallback onPenLongPress;
  final VoidCallback onTextTap;
  final VoidCallback onShapeTap;

  /// 右クリック／長押しで図形の種類を選ぶメニューを開く（位置つき）。
  /// 省略時は[onShapeTap]と同じ。
  final ValueChanged<Offset>? onShapeMenuAt;
  final ValueChanged<Offset>? onFingerMenuAt;
  final VoidCallback onQuickToolTap;
  final VoidCallback onQuickToolLongPress;
  final VoidCallback onSaveTap;
  final VoidCallback onLassoFillSelected;
  final VoidCallback onFingerLongPress;
  final VoidCallback onRulerTap;
  final bool isStampSelected;
  final bool vertical;

  /// PCの左ツールバー（縦レール）として出すか。スマホ横画面の縦レールと
  /// 区別する。PCでは描画・編集の道具（フィルター・色調・変形・フレーム
  /// 複数選択・フレーム全消し）をこのレールに集め、設定・表示・ファイル
  /// （保存・ヘルプ等）は上部ヘッダーに置く（所有者の依頼、2026-12-18）。
  final bool pcRail;
  final VoidCallback? onFilterTap;
  final VoidCallback? onColorAdjustTap;
  final VoidCallback? onTransformTap;
  final VoidCallback? onFrameMultiSelectTap;
  final VoidCallback? onClearFrameTap;
  final bool filterSelected;
  final bool colorAdjustSelected;
  final bool transformSelected;
  final bool frameMultiSelectSelected;

  /// 選択レイヤーを選んでいる間。選択範囲を描けないツール（指・ぼかし・
  /// モザイク・テキスト・図形、色調・変形）はツールバーから隠す
  /// （所有者の依頼、2026-12-18。押しても知らせるだけの道具を並べない）。
  final bool selectionLayerActive;

  /// 選択ツールのボタンを押したときに選ぶ選択ツール（最後に使った矩形・
  /// 投げ縄・自動選択）。以前は押すといつも投げ縄になり、長押しで矩形を
  /// 選んだ後でも、次に押すと投げ縄に戻った（印は矩形のまま）。
  final DrawingTool lastSelectTool;

  /// 投げ縄塗りを使っている間か（バケツのボタンを選んだ印にする）。
  final bool isLassoFillActive;

  /// 図形ツールで描く形。図形ツールを使っている間は、図形のボタンの印を
  /// その形の印にする（選択・バケツのボタンと同じ。以前はいつも同じ印で、
  /// 線・四角形・円のどれで描くのかがボタンから分からなかった）。
  final ShapeKind shapeKind;

  const ToolbarWidget({
    super.key,
    required this.currentTool,
    required this.currentColor,
    required this.onToolSelected,
    required this.onColorTap,
    required this.onLayerTap,
    required this.onPenLongPress,
    required this.onFingerLongPress,
    required this.onTextTap,
    required this.onShapeTap,
    this.onShapeMenuAt,
    this.onFingerMenuAt,
    required this.onQuickToolTap,
    required this.onQuickToolLongPress,
    required this.onSaveTap,
    required this.onLassoFillSelected,
    required this.onRulerTap,
    this.lastSelectTool = DrawingTool.selectLasso,
    this.isLassoFillActive = false,
    this.shapeKind = ShapeKind.off,
    this.isStampSelected = false,
    this.vertical = false,
    this.pcRail = false,
    this.onFilterTap,
    this.onColorAdjustTap,
    this.onTransformTap,
    this.onFrameMultiSelectTap,
    this.onClearFrameTap,
    this.filterSelected = false,
    this.colorAdjustSelected = false,
    this.transformSelected = false,
    this.frameMultiSelectSelected = false,
    this.selectionLayerActive = false,
  });

  /// Whether this toolbar shows what [other] shows: every setting but the
  /// callbacks is the same. The callbacks a screen passes must read its
  /// state when they are called (not values taken while building), so that
  /// the screen can keep [other] instead of this one and spare rebuilding
  /// the whole toolbar when something else changed (the canvas screen
  /// rebuilds on every frame change while the frame strip is scrubbed).
  /// A new setting must be compared here too.
  bool sameSettingsAs(ToolbarWidget other) =>
      key == other.key &&
      currentTool == other.currentTool &&
      currentColor == other.currentColor &&
      isStampSelected == other.isStampSelected &&
      vertical == other.vertical &&
      lastSelectTool == other.lastSelectTool &&
      isLassoFillActive == other.isLassoFillActive &&
      shapeKind == other.shapeKind &&
      pcRail == other.pcRail &&
      filterSelected == other.filterSelected &&
      colorAdjustSelected == other.colorAdjustSelected &&
      transformSelected == other.transformSelected &&
      frameMultiSelectSelected == other.frameMultiSelectSelected &&
      selectionLayerActive == other.selectionLayerActive;

  /// サブツールを持つボタンのフライアウト：右クリック（副ボタン）でも
  /// 長押しと同じ一覧を開く。PCの縦レールでは右下に小さな三角を出し、
  /// 開けることが見て分かるようにする（長押しだけではマウスで気づけない）。
  Widget _subToolFlyout({
    required String keyName,
    required void Function(Offset globalPosition) onOpen,
    required Widget child,
  }) {
    // GestureDetectorのonSecondaryTapUpは子のInkResponseや長押し・
    // 二回タップ説明のジェスチャーと競合して届かないことがあった
    // （2026-12-21監査で右クリックしても開かなかった）。副ボタンの
    // 押下をListenerで直接拾い、ジェスチャーアリーナを通さない。
    return Listener(
      key: ValueKey(keyName),
      behavior: HitTestBehavior.deferToChild,
      onPointerDown: (event) {
        if (event.buttons & kSecondaryMouseButton != 0) {
          onOpen(event.position);
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          if (vertical)
            const Positioned(
              right: 0,
              bottom: 0,
              child: IgnorePointer(child: Icon(Icons.arrow_right, size: 12)),
            ),
        ],
      ),
    );
  }

  Widget _buildToolItem(
    BuildContext context,
    AppLocalizations l10n,
    ToolbarItemId id,
  ) {
    return switch (id) {
      ToolbarItemId.pen => FirstUseTooltip(
        tooltipKey: 'pen_tool',
        message: l10n.toolbarPenFirstUseTip,
        child: _subToolFlyout(
          keyName: 'toolbarPenFlyout',
          onOpen: (_) => onPenLongPress(),
          child: GestureDetector(
            onLongPress: () {
              showIconActionDescription(context, l10n.toolbarPenTooltip);
              onPenLongPress();
            },
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) < -200) onPenLongPress();
            },
            child: _toolButton(
              context,
              Icons.brush,
              DrawingTool.pen,
              l10n.toolbarPenTooltip,
              longPressTooltip: false,
            ),
          ),
        ),
      ),
      ToolbarItemId.eraser => DoubleTapToDescribe(
        onDoubleTap: () =>
            showIconActionDescription(context, l10n.toolbarItemEraser),
        child: CanvasIconButton(
          iconBuilder: (color) =>
              ToolGlyph(ToolGlyphs.eraser, size: 20, color: color),
          onPressed: () => onToolSelected(DrawingTool.eraser),
          tooltip: l10n.toolbarItemEraser,
          selected: currentTool == DrawingTool.eraser,
        ),
      ),
      ToolbarItemId.bucket => FirstUseTooltip(
        tooltipKey: 'bucket_tool',
        message: l10n.toolbarBucketFirstUseTip,
        child: _subToolFlyout(
          keyName: 'toolbarBucketFlyout',
          onOpen: (_) => _showBucketToneMenu(context),
          child: GestureDetector(
            onLongPress: () {
              showIconActionDescription(context, l10n.toolbarBucketTooltip);
              _showBucketToneMenu(context);
            },
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) < -200) {
                _showBucketToneMenu(context);
              }
            },
            // トーンで塗る間は印もトーンにする（以前はベタ塗りと同じ印のままで、
            // 気づかずにトーンで塗った）。
            // 投げ縄塗り（バケツの長押しから選ぶ）の間は、バケツのボタンを
            // 投げ縄塗りの印で選んだ形にする（以前はどのボタンも選んだ形に
            // ならなかった）。
            child: Builder(
              builder: (context) => _toolButton(
                context,
                isLassoFillActive
                    ? Icons.gesture
                    : context.select<ToneService, bool>((t) => t.bucketUseTone)
                    ? Icons.texture
                    : Icons.format_color_fill,
                DrawingTool.bucket,
                l10n.toolbarBucketTooltip,
                isSelected:
                    currentTool == DrawingTool.bucket || isLassoFillActive,
                longPressTooltip: false,
              ),
            ),
          ),
        ),
      ),
      ToolbarItemId.eyedropper => _toolButton(
        context,
        Icons.colorize,
        DrawingTool.eyedropper,
        l10n.toolbarItemEyedropper,
      ),
      ToolbarItemId.finger => _subToolFlyout(
        keyName: 'toolbarFingerFlyout',
        onOpen: (pos) {
          if (onFingerMenuAt != null) {
            onFingerMenuAt!(pos);
          } else {
            onFingerLongPress();
          }
        },
        child: GestureDetector(
          onLongPress: () {
            showIconActionDescription(context, l10n.toolbarItemFinger);
            onFingerLongPress();
          },
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) < -200) onFingerLongPress();
          },
          // ぼかし・モザイクを使っている間は、その印にする（長押しのメニューの
          // 行と同じ印。以前はいつも指の印で、どれを使っているのか分からな
          // かった）。
          child: _toolButton(
            context,
            switch (currentTool) {
              DrawingTool.blur => Icons.blur_on,
              DrawingTool.mosaic => Icons.grid_4x4,
              _ => Icons.pan_tool_alt,
            },
            DrawingTool.finger,
            l10n.toolbarItemFinger,
            longPressTooltip: false,
            isSelected:
                currentTool == DrawingTool.finger ||
                currentTool == DrawingTool.blur ||
                currentTool == DrawingTool.mosaic,
          ),
        ),
      ),
      ToolbarItemId.pan => _toolButton(
        context,
        Icons.back_hand,
        DrawingTool.pan,
        l10n.toolbarItemPan,
      ),
      ToolbarItemId.select => _selectToolButton(context, l10n),
      ToolbarItemId.text => FirstUseTooltip(
        tooltipKey: 'text_tool',
        message: l10n.toolbarTextFirstUseTip,
        child: _toolButton(
          context,
          Icons.text_fields,
          DrawingTool.text,
          l10n.toolbarItemText,
          onTap: onTextTap,
        ),
      ),
      ToolbarItemId.shape => _subToolFlyout(
        keyName: 'toolbarShapeFlyout',
        onOpen: (pos) {
          if (onShapeMenuAt != null) {
            onShapeMenuAt!(pos);
          } else {
            onShapeTap();
          }
        },
        child: _toolButton(
          context,
          currentTool == DrawingTool.shape
              ? switch (shapeKind) {
                  ShapeKind.line => Icons.show_chart,
                  ShapeKind.rect => Icons.crop_square,
                  ShapeKind.circle => Icons.circle_outlined,
                  ShapeKind.off => Icons.category,
                }
              : Icons.category,
          DrawingTool.shape,
          l10n.toolbarShapeTooltip,
          onTap: onShapeTap,
          // 押すと形のメニューを開くので、2回目の押下はメニューの外側に
          // 当たる。押した直後に動く必要のある持ち替えではないので、今までどおり
          // 2回押しを待ってから開く。
          opensMenu: true,
        ),
      ),
      ToolbarItemId.color => _colorSwatch(context, l10n),
      ToolbarItemId.layer => _borderedIconButton(
        context,
        Icons.layers,
        onPressed: onLayerTap,
        tooltip: l10n.toolbarLayerTooltip,
      ),
    };
  }

  /// 今の色の見本（押すとカラーピッカー）。
  Widget _colorSwatch(BuildContext context, AppLocalizations l10n) {
    final settings = context.read<SettingsService>();
    // 色見本も縦レールではほかの印と同じ倍率で小さくする（以前は
    // スマホ基準の倍率のままで、レールの中で見本だけ大きかった）。
    final iconScale =
        SettingsService.toolbarIconScaleForLevel(settings.toolbarSizeLevel) *
        (vertical ? verticalIconFactor : 1.0);
    final colorScheme = Theme.of(context).colorScheme;
    // A contrasting opaque theme-token ring also keeps the color swatch
    // recognizable if the drawing happens to match its current color.
    final outlineColor = CanvasIconButton.outlineColor(
      currentColor,
      colorScheme,
    );
    return GestureDetector(
      // 色見本はアイコンではなく色付きのContainerなので、テストから
      // find.byIconで特定できない。カラーピッカーを開く監査
      // （`test/dialog_screenshot_audit_test.dart`）が到達できるよう
      // キーを付けてある。
      key: const ValueKey('canvasColorSwatch'),
      behavior: HitTestBehavior.opaque,
      onTap: isStampSelected
          ? () => ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(l10n.toolbarStampColorLockedSnackbar)),
            )
          : onColorTap,
      child: Stack(
        alignment: Alignment.center,
        fit: StackFit.expand,
        children: [
          Center(
            child: Transform.scale(
              scale: iconScale,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: vertical ? 20 : 28,
                    height: vertical ? 20 : 28,
                    decoration: BoxDecoration(
                      color: currentColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: outlineColor, width: 2),
                    ),
                  ),
                  if (isStampSelected)
                    Container(
                      width: vertical ? 20 : 28,
                      height: vertical ? 20 : 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: outlineColor, width: 2),
                      ),
                      // キャンバスの上に浮かぶアイコンと同じ差し色（赤は
                      // 差し色から作られる色で、テーマで選ぶ色ではない）。
                      child: Icon(
                        Icons.block,
                        color: ThemeService.activeColorScheme.primary,
                        size: 20,
                        shadows: CanvasIconButton.foregroundShadows(
                          Theme.of(context).colorScheme.primary,
                          Theme.of(context).colorScheme,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsService>();
    final savedIconScale = SettingsService.toolbarIconScaleForLevel(
      settings.toolbarSizeLevel,
    );
    // The PC rail is a dedicated mouse/stylus surface at PC density
    // (CLIP STUDIO PAINT級): glyphs smaller than the phone setting
    // (20px→15px at the default size level), which itself stays
    // exactly as the user set it. The user's size level still scales
    // the rail glyphs proportionally.
    final iconScale = savedIconScale * (vertical ? verticalIconFactor : 1.0);
    context.watch<ThemeService>();
    final colorScheme = Theme.of(context).colorScheme;
    final spacer = vertical
        ? const SizedBox(height: 2)
        : const SizedBox(width: 4);
    final items = [
      for (final id in settings.toolbarOrder)
        if ((id.alwaysShown || !settings.hiddenToolbarItems.contains(id)) &&
            (id != ToolbarItemId.pan || canShowPanTool(context)) &&
            !(selectionLayerActive &&
                (id == ToolbarItemId.finger ||
                    id == ToolbarItemId.text ||
                    id == ToolbarItemId.shape)))
          _buildToolItem(context, l10n, id),
      spacer,
      FirstUseTooltip(
        tooltipKey: 'quick_tool',
        message: l10n.toolbarQuickToolFirstUseTip,
        child: _subToolFlyout(
          keyName: 'toolbarQuickToolFlyout',
          onOpen: (_) => onQuickToolLongPress(),
          child: GestureDetector(
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) < -200) {
                onQuickToolLongPress();
              }
            },
            child: CanvasIconButton(
              icon: Icons.loop,
              onPressed: onQuickToolTap,
              tooltip: l10n.toolbarQuickToolTooltip,
              onTooltipLongPress: onQuickToolLongPress,
            ),
          ),
        ),
      ),
      // 保存はファイル操作なのでPCでは上部ヘッダーに置く。
      if (!pcRail)
        _borderedIconButton(
          context,
          Icons.save_outlined,
          onPressed: onSaveTap,
          tooltip: l10n.toolbarSaveTooltip,
        ),
      FirstUseTooltip(
        tooltipKey: 'ruler_tool',
        message: l10n.canvasRulerFirstUseTip,
        child: _borderedIconButton(
          context,
          Icons.straighten,
          onPressed: onRulerTap,
          tooltip: l10n.canvasRulerTooltip,
          selected: currentTool == DrawingTool.ruler,
        ),
      ),
      if (pcRail) ...[
        // 描画・編集の道具はPCの左ツールバーに集める（上部ヘッダーは
        // 設定・表示・ファイル）。フィルター・色調の設定は左ドックに出る。
        _borderedIconButton(
          context,
          null,
          iconBuilder: (color) => FilterSparkleIcon(size: 20, color: color),
          key: const ValueKey('pcToolbarFilter'),
          onPressed: onFilterTap,
          tooltip: l10n.filterPanelTitle,
          selected: filterSelected,
        ),
        if (!selectionLayerActive)
          _borderedIconButton(
            context,
            Icons.color_lens_outlined,
            key: const ValueKey('pcToolbarColorAdjust'),
            onPressed: onColorAdjustTap,
            tooltip: l10n.canvasColorAdjustMenuTitle,
            selected: colorAdjustSelected,
          ),
        if (!selectionLayerActive)
          _borderedIconButton(
            context,
            Icons.crop_free,
            key: const ValueKey('pcToolbarTransform'),
            onPressed: onTransformTap,
            tooltip: l10n.canvasEditMenuMeshTransform,
            selected: transformSelected,
          ),
        _borderedIconButton(
          context,
          frameMultiSelectSelected ? Icons.checklist_rtl : Icons.checklist,
          key: const ValueKey('pcToolbarFrameMultiSelect'),
          onPressed: onFrameMultiSelectTap,
          tooltip: l10n.canvasEditMenuFrameMultiSelect,
          selected: frameMultiSelectSelected,
        ),
        _borderedIconButton(
          context,
          null,
          iconBuilder: (color) => ClearDrawingIcon(size: 20, color: color),
          key: const ValueKey('pcToolbarClearFrame'),
          onPressed: onClearFrameTap,
          tooltip: l10n.canvasClearFrame,
        ),
      ],
      // ヘルプはPCでは上部ヘッダーに置く。
      if (!pcRail)
        HelpButton(
          iconColor: colorScheme.onSurface,
          iconShadows: CanvasIconButton.foregroundShadows(
            colorScheme.onSurface,
            colorScheme,
          ),
          iconSize: 24 * iconScale,
        ),
    ];

    // PCの縦レールはマウス/スタイラス向けの24〜26pxピッチで並べ、
    // スマホの44pxタップ領域とは分ける。高さが足りない場合だけ24pxまで
    // 詰め、それでも収まらないツールはレール内をスクロールする。
    Widget bar(double itemExtent) {
      final scaledItems = [
        for (final item in items)
          if (identical(item, spacer))
            spacer
          else
            SizedBox(
              width: vertical ? verticalRailWidth : itemExtent,
              height: itemExtent,
              child: Center(child: item),
            ),
      ];
      return Container(
        height: vertical ? null : horizontalItemExtent,
        width: vertical ? verticalRailWidth : null,
        padding: EdgeInsets.symmetric(
          horizontal: vertical ? 0 : 4,
          vertical: vertical ? 2 : 0,
        ),
        color: Colors.transparent,
        child: CanvasToolbarMetrics(
          iconScale: iconScale,
          targetSize: itemExtent,
          targetWidth: vertical ? verticalRailWidth : itemExtent,
          // The buttons' hover and press colours stay inside the bar when it
          // is scrolled (they were painted on the screen behind it).
          child: SingleChildScrollView(
            scrollDirection: vertical ? Axis.vertical : Axis.horizontal,
            child: vertical
                ? Column(children: scaledItems)
                : Row(children: scaledItems),
          ).clipListInk(),
        ),
      );
    }

    if (!vertical) return bar(horizontalItemExtent);
    final buttons = items.where((item) => !identical(item, spacer)).length;
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxHeight - 4 - 2;
        if (!room.isFinite || buttons == 0) {
          return bar(verticalItemExtentMax);
        }
        return bar(
          (room / buttons).floorToDouble().clamp(
            verticalItemExtentMin,
            verticalItemExtentMax,
          ),
        );
      },
    );
  }

  /// スマホの横のツールバーの高さとボタンの間隔（押せる所は44×44）。48pxでは
  /// キャンバスの下の段が高く、紙の見える所が狭かった（所有者の依頼、
  /// 2026-12-04）。
  static const double horizontalItemExtent = 44;

  /// The vertical (PC) toolbar's rail width and button pitch: the
  /// largest pitch that fits the window, between these two. The values
  /// live in [PcDensity] so the rail follows the same density tokens
  /// as the rest of the PC layout (38px/26〜30px→32px/24〜26px).
  static const double verticalRailWidth = PcDensity.toolRailWidth;
  static const double verticalItemExtentMax = PcDensity.toolRailPitchMax;
  static const double verticalItemExtentMin = PcDensity.toolRailPitchMin;

  /// 縦レールの印の倍率（スマホ基準の印20px→15px、ヘルプ24px→18px、
  /// 消しゴム18px→約14px。押せる所はレール幅32px×ピッチ24〜26pxのまま）。
  static const double verticalIconFactor = 0.75;

  Widget _toolButton(
    BuildContext context,
    IconData icon,
    DrawingTool tool,
    String tooltip, {
    VoidCallback? onTap,
    bool? isSelected,
    // 外側で独自の長押しメニューを持つボタンはfalseにする
    // （Tooltipの長押しに取られて外側のonLongPressが発火しなくなるため）。
    bool longPressTooltip = true,
    bool opensMenu = false,
  }) {
    final selected = isSelected ?? (currentTool == tool);
    final button = _borderedIconButton(
      context,
      icon,
      onPressed: onTap ?? () => onToolSelected(tool),
      tooltip: tooltip,
      selected: selected,
      longPressTooltip: longPressTooltip,
    );
    void describe() => showIconActionDescription(context, tooltip);
    // ツールの持ち替えは押してすぐ効かせる（GestureDetectorのonDoubleTapは
    // 2回目を待つ約0.3秒の間、1回目の押下を止めていて、持ち替えてすぐ描いた
    // 線が前のツールで描かれた）。
    if (!opensMenu) {
      return DoubleTapToDescribe(onDoubleTap: describe, child: button);
    }
    return GestureDetector(onDoubleTap: describe, child: button);
  }

  static Widget _borderedIconButton(
    BuildContext context,
    IconData? icon, {
    Widget Function(Color color)? iconBuilder,
    Key? key,
    required VoidCallback? onPressed,
    required String tooltip,
    bool selected = false,
    bool longPressTooltip = true,
  }) {
    return CanvasIconButton(
      key: key,
      icon: icon,
      iconBuilder: iconBuilder,
      onPressed: onPressed,
      tooltip: tooltip,
      selected: selected,
      longPressTooltip: longPressTooltip,
    );
  }

  Widget _selectToolButton(BuildContext context, AppLocalizations l10n) {
    final isSelected =
        currentTool == DrawingTool.selectRect ||
        currentTool == DrawingTool.selectLasso ||
        currentTool == DrawingTool.selectMagicWand;
    final icon = switch (currentTool) {
      DrawingTool.selectLasso => Icons.gesture,
      DrawingTool.selectMagicWand => Icons.auto_awesome,
      _ => Icons.highlight_alt,
    };
    return _subToolFlyout(
      keyName: 'toolbarSelectFlyout',
      onOpen: (pos) => _showSelectMenu(context, l10n, pos),
      child: GestureDetector(
        onLongPress: () {
          showIconActionDescription(context, l10n.toolbarSelectTooltip);
          _showSelectMenu(context, l10n);
        },
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) < -200) {
            _showSelectMenu(context, l10n);
          }
        },
        child: DoubleTapToDescribe(
          onDoubleTap: () =>
              showIconActionDescription(context, l10n.toolbarSelectTooltip),
          child: _borderedIconButton(
            context,
            icon,
            onPressed: () =>
                onToolSelected(isSelected ? currentTool : lastSelectTool),
            tooltip: l10n.toolbarSelectTooltip,
            selected: isSelected,
            longPressTooltip: false,
          ),
        ),
      ),
    );
  }

  void _showBucketToneMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer2<ToneService, SettingsService>(
        builder: (ctx, toneService, settings, _) {
          final tones = toneService.tones;
          final useTone = toneService.bucketUseTone;
          final lastBucketTone = toneService.lastBucketTone;
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
              ),
              // 行を押したときの色・選んだ行の色をスクロールの中に限る（シートの
              // 面へ描くと、半分隠れた行の色が下の余白〔ナビゲーションバーの
              // 下〕へはみ出す）。
              child: CustomScrollView(
                primary: false,
                shrinkWrap: true,
                slivers: [
                  SliverList.list(
                    children: [
                      // 行は指先・図形・選択の長押しのシートと同じ大きさ
                      // （以前はこのシートだけ13pxの詰めた行だった）。
                      // 選んだ行は今の塗り方（投げ縄塗りの間はその行。以前は
                      // 投げ縄塗りの間もベタ塗りの行が選んだ形のままだった）。
                      ListTile(
                        leading: const Icon(Icons.format_color_fill),
                        title: Text(l10n.toolbarBucketFlatFill),
                        selected: !useTone && !isLassoFillActive,
                        onTap: () {
                          toneService.setBucketUseTone(false);
                          // 選んだ塗り方のバケツに持ち替える（以前は塗り方だけ
                          // 変わり、ツールは前のままだった）。
                          onToolSelected(DrawingTool.bucket);
                          Navigator.pop(ctx);
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.gesture),
                        title: Text(l10n.penSubToolTabLassoFill),
                        selected: isLassoFillActive,
                        onTap: () {
                          onLassoFillSelected();
                          Navigator.pop(ctx);
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            builder: (sheetCtx) => SizedBox(
                              height: MediaQuery.sizeOf(sheetCtx).height * 0.6,
                              child: LassoFillToneSheet(
                                onClose: () => Navigator.pop(sheetCtx),
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1),
                      // 一覧の見出しは設定/編集メニューのまとまりの見出しと
                      // 同じ形（以前は11pxの注釈の文字で、見出しに見えなかった）。
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          16,
                          12,
                          16,
                          4,
                        ),
                        child: Text(
                          l10n.toolbarBucketToneListLabel,
                          style: localizedHeadingStyle(
                            context,
                            TextStyle(
                              fontSize: 13,
                              color: ThemeService
                                  .activeColorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SliverToneFillGrid(
                    tones: tones,
                    selectedId: useTone && !isLassoFillActive
                        ? lastBucketTone?.id
                        : null,
                    labelOf: (tone) => creativePresetLabel(
                      l10n,
                      tone.name,
                      builtIn: toneService.isBuiltIn(tone.id),
                    ),
                    onSelected: (tone) {
                      toneService.setBucketUseTone(true);
                      toneService.setLastBucketTone(tone);
                      onToolSelected(DrawingTool.bucket);
                      Navigator.pop(ctx);
                    },
                  ),
                  SliverList.list(
                    children: [
                      const Divider(height: 1),
                      Theme(
                        data: Theme.of(
                          ctx,
                        ).copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          leading: const Icon(Icons.tune),
                          title: Text(
                            l10n.bucketSettingsTitle,
                            style: localizedHeadingStyle(
                              context,
                              const TextStyle(),
                            ),
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            16,
                            0,
                            16,
                            12,
                          ),
                          children: [
                            _bucketDetailSlider(
                              ctx: ctx,
                              label: l10n.bucketSettingsToleranceSection,
                              value: settings.bucketTolerance,
                              min: 0,
                              max: 100,
                              divisions: 100,
                              onChanged: (v) => settings.setBucketTolerance(v),
                            ),
                            _bucketDetailSlider(
                              ctx: ctx,
                              label: l10n.bucketSettingsExpandSection,
                              value: settings.bucketExpandPx.toDouble(),
                              min: 0,
                              max: 10,
                              divisions: 10,
                              onChanged: (v) =>
                                  settings.setBucketExpandPx(v.round()),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: Text(
                                l10n.bucketSettingsUnderLineTitle,
                                style: const TextStyle(fontSize: 13),
                              ),
                              value: settings.bucketFillUnderLine,
                              onChanged: (v) =>
                                  settings.setBucketFillUnderLine(v),
                            ),
                            SwitchListTile(
                              key: const ValueKey(
                                'bucket-menu-join-open-strokes',
                              ),
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: Text(
                                l10n.fillJoinOpenStrokesTitle,
                                style: const TextStyle(fontSize: 13),
                              ),
                              value: settings.bucketJoinOpenStrokes,
                              onChanged: (v) =>
                                  settings.setBucketJoinOpenStrokes(v),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ).clipListInk(),
            ),
          );
        },
      ),
    );
  }

  Widget _bucketDetailSlider({
    required BuildContext ctx,
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    return LabeledSlider(
      label: label,
      value: value,
      min: min,
      max: max,
      divisions: divisions,
      onChanged: onChanged,
      valueText: value.round().toString(),
    );
  }

  void _showSelectMenu(
    BuildContext context,
    AppLocalizations l10n, [
    Offset? at,
  ]) {
    // 選択ツールを使っていない間は、ボタンを押すと選ぶ種類（最後に使った
    // 種類）を選んだ行にする（以前はどの行も選んだ形にならなかった）。
    final shown =
        currentTool == DrawingTool.selectRect ||
            currentTool == DrawingTool.selectLasso ||
            currentTool == DrawingTool.selectMagicWand
        ? currentTool
        : lastSelectTool;
    if (pcRail && at != null) {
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
            value: DrawingTool.selectRect,
            child: Row(
              children: [
                Icon(
                  Icons.highlight_alt,
                  size: 16,
                  color: menuSurfaceScheme(context).onSurface,
                ),
                const SizedBox(width: 8),
                Text(l10n.toolbarSelectRect),
              ],
            ),
          ),
          PopupMenuItem(
            value: DrawingTool.selectLasso,
            child: Row(
              children: [
                Icon(
                  Icons.gesture,
                  size: 16,
                  color: menuSurfaceScheme(context).onSurface,
                ),
                const SizedBox(width: 8),
                Text(l10n.toolbarSelectLasso),
              ],
            ),
          ),
          PopupMenuItem(
            value: DrawingTool.selectMagicWand,
            child: Row(
              children: [
                Icon(
                  Icons.auto_awesome,
                  size: 16,
                  color: menuSurfaceScheme(context).onSurface,
                ),
                const SizedBox(width: 8),
                Text(l10n.toolbarSelectMagicWand),
              ],
            ),
          ),
        ],
      ).then((tool) {
        if (tool != null) onToolSelected(tool);
      });
      return;
    }
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 印はツールバーの選択のボタンが種類ごとに出す印と同じ
            // （矩形に魔法の杖の印を出していて、自動選択と見分けにくかった）。
            // 今の種類は選んだ行の色で分かるようにする。
            ListTile(
              leading: const Icon(Icons.highlight_alt),
              title: Text(l10n.toolbarSelectRect),
              selected: shown == DrawingTool.selectRect,
              onTap: () {
                onToolSelected(DrawingTool.selectRect);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.gesture),
              title: Text(l10n.toolbarSelectLasso),
              selected: shown == DrawingTool.selectLasso,
              onTap: () {
                onToolSelected(DrawingTool.selectLasso);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.auto_awesome),
              title: Text(l10n.toolbarSelectMagicWand),
              selected: shown == DrawingTool.selectMagicWand,
              onTap: () {
                onToolSelected(DrawingTool.selectMagicWand);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }
}
