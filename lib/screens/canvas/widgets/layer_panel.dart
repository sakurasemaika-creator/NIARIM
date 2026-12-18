import 'package:niarim/services/theme_service.dart';

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';

import '../../../config/signal_colors.dart';
import '../../../engine/autofill_batch_runner.dart';
import '../../../engine/autofill_engine.dart' as autofill;
import '../../../engine/layer_compositor.dart' show pixelLayerTypes;
import '../../../engine/layer_keyframe_engine.dart';
import '../../../engine/timeline_stack.dart' show isTimelineClipType;
import '../../../engine/tile_manager.dart' show TileManager;
import '../../../engine/undo_manager.dart';
import '../../../l10n/app_localizations.dart';
import '../../../widgets/selected_row_ink.dart';
import '../../../widgets/fit_or_hide_title.dart';
import '../../../widgets/menu_surface.dart';
import '../../../widgets/layer_locked_notice.dart';
import '../../../l10n/autofill_names.dart';
import '../../../l10n/creative_preset_labels.dart';
import '../../../models/layer.dart' as model;
import '../../../widgets/layer_state_icons.dart';
import '../../../models/layer_keyframe.dart';
import '../../../models/autofill_preset.dart';
import '../../../services/autofill_preset_service.dart';
import '../../../services/frame_thumbnail_renderer.dart';
import '../../../services/first_use_tooltip_service.dart';
import '../../../services/project_service.dart';
import '../../../services/layer_clipboard_service.dart';
import '../../../services/tone_service.dart';
import '../../../widgets/first_that_fits.dart';
import '../../../widgets/blend_mode_preview.dart';
import '../../../widgets/confirm_delete.dart';
import '../../../widgets/action_beside_or_below.dart';
import '../../../widgets/keep_together_text.dart';
import '../../../widgets/autofill_preset_selection_sheet.dart';
import '../../../widgets/dispose_on_unmount.dart';
import '../../../widgets/empty_state_placeholder.dart';
import '../../../widgets/ellipsized_name_text.dart';
import '../../../widgets/name_entry_dialog.dart';
import '../../../widgets/first_use_tooltip.dart';
import '../../../widgets/labeled_slider.dart';
import '../../../widgets/layer_range_dialog.dart';
import '../../../widgets/list_ink_clip.dart';
import '../../../widgets/scrollable_sheet_body.dart';
import '../../../widgets/tall_sheet.dart';
import '../image_placement.dart';
import 'bone_rig_sheet.dart';
import 'layer_keyframe_sheet.dart';
import '../../../services/layer_thumbnail_renderer.dart';
import 'panel_close_bar.dart';
import 'two_finger_vertical_swipe_detector.dart';
import '../../../config/font_fallback.dart';
import '../../../utils/blend_mode_label.dart';
import '../../../utils/duplicate_name.dart';
import '../../../utils/app_error_reporter.dart';
import '../../../utils/bounded_image_decode.dart';
import '../../../widgets/icon_notice.dart';
import '../../../config/accent_text_theme.dart';
import '../../../widgets/typing_dialog_inset.dart';
import '../../../widgets/autofill_choice_tile.dart';
import '../../../utils/scene_label.dart';
import '../../../widgets/secondary_click_menu.dart';

class LayerPanel extends StatefulWidget {
  final VoidCallback onClose;
  final String projectId;
  final String sceneId;
  final int frameIndex;
  // PC/DeXモードの常時ドッキング表示時はtrue。閉じるボタンを非表示にする。
  final bool dockedMode;
  // テキストレイヤーをタップした時の編集入口（既存テキストを
  // タップすると編集開始）。nullの場合はテキストレイヤーも通常選択のみ行う。
  final void Function(model.Layer layer)? onEditTextLayer;
  // 実際にペンストロークが書き込まれる対象レイヤーのID
  // （canvas_screen.dartの`_currentLayerId`）。パネル初回表示時、この
  // レイヤーの行を選択状態としてハイライトする。
  final String? currentLayerId;
  // レイヤー行をタップして選択を切り替えたときに呼ばれる（フォルダ行を
  // 除く）。呼び出し元でこの値を`_currentLayerId`へ反映することで、
  // 以降のペンストロークが選択したレイヤーへ書き込まれるようにする。
  final void Function(String layerId)? onLayerSelected;
  // ショートカット（Ctrl+A）からレイヤー全選択を起動するためのトークン。
  // 値が変化するたびに全選択を実行する（メッシュ変形の確定/キャンセル
  // トークンと同じ「値の変化そのものをイベントとして使う」方式）。
  final int selectAllToken;
  final Uint8List? selectionMask;

  /// "Import image" with a canvas to place the image on: the canvas asks for
  /// the image and shows it to be moved, resized and turned before it is
  /// written ([fill] and [replaceLayerId] as chosen in the sheet). Without
  /// it the image is written at once, centred.
  final void Function({required bool fill, String? replaceLayerId})?
  onImportImage;

  /// The 「選択レイヤー」 row pinned at the top of the palette (shown when
  /// [onSelectSelectionLayer] is given): choosing it makes the canvas's pen,
  /// eraser and bucket draw the selection instead of the picture
  /// ([selectionLayerActive] while it is the one chosen). The two buttons
  /// at the right of its row reset ([onResetSelection]: the selection
  /// ends) or invert the selection directly (no ︙ menu).
  final bool selectionLayerActive;
  final VoidCallback? onSelectSelectionLayer;
  final VoidCallback? onResetSelection;
  final VoidCallback? onInvertSelection;

  /// レイヤーの︙の「選択範囲にする」：そのレイヤーの不透明なピクセルから
  /// キャンバスの選択範囲を作る（canvas_screen.dart側がCanvasAreaへ
  /// トークンで指示する）。nullなら項目を出さない。
  final ValueChanged<String>? onSelectionFromLayer;

  const LayerPanel({
    super.key,
    required this.onClose,
    required this.projectId,
    required this.sceneId,
    required this.frameIndex,
    this.dockedMode = false,
    this.onEditTextLayer,
    this.currentLayerId,
    this.onLayerSelected,
    this.selectAllToken = 0,
    this.selectionMask,
    this.onImportImage,
    this.selectionLayerActive = false,
    this.onSelectSelectionLayer,
    this.onResetSelection,
    this.onInvertSelection,
    this.onSelectionFromLayer,
  });

  @override
  State<LayerPanel> createState() => _LayerPanelState();
}

class _LayerPanelState extends State<LayerPanel> {
  // レイヤーパネル上部のショートカットと行内操作。PC dock はマウス/
  // スタイラス向けに26px（PC密度、従来34px）、スマホの浮かぶパネルは
  // 従来どおり40pxにする。レイヤー行の高さはこの押せる所で決まるので、
  // 文字（12px）とプレビュー（24px）を変えずに上下の余白だけが縮む。
  double get _controlExtent => widget.dockedMode ? 26.0 : 40.0;
  // レイヤー行の中の押せる所の幅。状態アイコン3つを置くぶん、ドックでは
  // 目・三点・つまみを26から24へ詰めて名前の欄へ回す（高さは26のまま）。
  double get _rowControlExtent => widget.dockedMode ? 24.0 : _controlExtent;

  ButtonStyle get _shortcutButtonStyle => TextButton.styleFrom(
    minimumSize: Size(0, _controlExtent),
    padding: EdgeInsets.symmetric(
      horizontal: widget.dockedMode ? 3 : 4,
      vertical: widget.dockedMode ? 2 : 4,
    ),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  /// レイヤーパネル上部のショートカットボタン（新規レイヤー・新規フォルダ・
  /// 追加・画像読込）の段。
  ///
  /// 名前が全部1行に入る幅では、アイコンと名前のボタンを並べる。1つでも
  /// 入らない幅（狭いドック・大きな文字・名前の長い言語）では、どのボタンも
  /// アイコンだけにする（名前は長押し・ホバーの吹き出しと読み上げ。所有者の
  /// 判断3）。以前は4つをExpandedで等分して名前を1行で「…」と切っていて、
  /// 簡体字のドック200pxでは「新…」「导…」と1字しか読めなかった。文字は
  /// 縮めない・省略記号で切らない（`test/layer_panel_action_row_test.dart`・
  /// `test/canvas_pc_dock_labels_fit_test.dart`）。
  Widget _shortcutRow(
    List<({IconData icon, String label, VoidCallback onPressed})> items,
  ) {
    Widget button(
      ({IconData icon, String label, VoidCallback onPressed}) item, {
      required bool labelled,
      bool shared = false,
    }) => Tooltip(
      message: item.label,
      // 名前つきのボタンは名前を読み上げる（吹き出しの文を重ねて読まない）。
      excludeFromSemantics: labelled,
      child: TextButton(
        // 追加の操作は中立の色（差し色は選んでいるレイヤーと主な操作のため）。
        style:
            (labelled
                    ? _shortcutButtonStyle
                    : shared
                    ? _shortcutSharedIconButtonStyle
                    : _shortcutIconButtonStyle)
                .copyWith(
                  // パネルの面の配色（スマホはメニューの面、ドックは用紙）。
                  foregroundColor: WidgetStatePropertyAll(
                    (widget.dockedMode
                            ? Theme.of(context).colorScheme
                            : menuSurfaceScheme(context))
                        .onSurfaceVariant,
                  ),
                ),
        onPressed: item.onPressed,
        child: labelled
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(item.icon, size: widget.dockedMode ? 14 : 16),
                  const SizedBox(width: 4),
                  Text(
                    item.label,
                    style: const TextStyle(fontSize: 12),
                    maxLines: 1,
                    softWrap: false,
                  ),
                ],
              )
            : Icon(item.icon, size: widget.dockedMode ? 16 : 20),
      ),
    );
    return FirstThatFits(
      children: [
        for (final labelled in [true, false])
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final item in items) button(item, labelled: labelled),
            ],
          ),
        // 印だけでも並ばない狭い窓（PCの作業画面の幅600pxの窓のドック）では、
        // 幅を等しく分けて並べる（以前は右の印が窓の外へはみ出した）。
        Row(
          children: [
            for (final item in items)
              Expanded(child: button(item, labelled: false, shared: true)),
          ],
        ),
      ],
    );
  }

  /// アイコンだけのショートカットボタン（押せる所を名前つきより少し広く）。
  ButtonStyle get _shortcutIconButtonStyle => TextButton.styleFrom(
    minimumSize: Size(_controlExtent, _controlExtent),
    padding: EdgeInsets.symmetric(
      horizontal: widget.dockedMode ? 5 : 10,
      vertical: widget.dockedMode ? 2 : 4,
    ),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  /// 幅を等しく分けて並べるときのアイコンだけのボタン（左右の余白なし）。
  ButtonStyle get _shortcutSharedIconButtonStyle => TextButton.styleFrom(
    minimumSize: Size(0, _controlExtent),
    padding: EdgeInsets.symmetric(vertical: widget.dockedMode ? 2 : 4),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  int _selectedIndex = 0;
  String? _selectedFolderId;
  bool _isSelectionMode = false;
  final Set<String> _selectedIds = {};
  model.LayerType? _selectionBaseType;
  bool _showSearch = false;
  String _searchQuery = '';
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  // レイヤーサムネイル更新用（サムネイルはペンを離した瞬間に
  // 現在レイヤーのみ更新する。全レイヤー一括更新はしない）。
  // UndoManagerはストローク確定（push）・Undo・Redoのたびに必ず
  // notifyListeners()するため、これを「ペンが離れた（＝描画内容が変わり
  // 得た）」タイミングの検知に利用する。undoCountの値そのものは増減する
  // （Undo時は減る）が、値が変化したこと自体が「内容が変わった」ことの
  // 十分条件になる。
  int _lastUndoCount = -1;
  final Map<String, int> _thumbRevision = {};

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// 2本指スワイプの初回ヒントを出したか（このStateでの確認済み印。
  /// 一度だけ出すことは FirstUseTooltipService 側でも覚えている）。
  bool _twoFingerSwipeHintChecked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeShowTwoFingerSwipeHint();
  }

  /// 2本指スワイプの初回ヒントの記録キー。初回のキャンバスの案内と同じ
  /// 記録に入れるので、設定の「機能の説明をもう一度表示」でまた出る。
  static const _layerTwoFingerSwipeFirstUseKey = 'layer_two_finger_swipe';

  /// レイヤーパネルを初めて開くときの案内。一度だけ出す（2回目以降は
  /// 出さない）。2本指スワイプは画面にヒントがない隠し操作のため、開いた
  /// ときにコピー（上スワイプ）・貼り付け（下スワイプ）のしかたを伝える
  /// （監査24。出し方はコミット 17047768 の F1・初回キャンバス案内と同型）。
  /// 記録は組み立ての後に付ける。markSeenはすぐ聞き手へ知らせるので、
  /// didChangeDependencies（組み立ての途中）から呼ぶと、記録を見ている
  /// 部品の作り直しが組み立ての途中に起き、例外になった。
  void _maybeShowTwoFingerSwipeHint() {
    if (_twoFingerSwipeHintChecked) return;
    _twoFingerSwipeHintChecked = true;
    final firstUse = context.read<FirstUseTooltipService>();
    if (firstUse.hasSeen(_layerTwoFingerSwipeFirstUseKey)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(firstUse.markSeen(_layerTwoFingerSwipeFirstUseKey));
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.layerPanelTwoFingerSwipeHint),
          duration: const Duration(seconds: 5),
          persist: false,
          action: SnackBarAction(label: l10n.commonClose, onPressed: () {}),
        ),
      );
    });
  }

  @override
  void didUpdateWidget(LayerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.projectId != oldWidget.projectId ||
        widget.sceneId != oldWidget.sceneId ||
        widget.frameIndex != oldWidget.frameIndex) {
      _selectedFolderId = null;
      _selectedIndex = 0;
      _isSelectionMode = false;
      _selectedIds.clear();
      _selectionBaseType = null;
    }
    if (widget.selectAllToken != oldWidget.selectAllToken) {
      final allLayers = context.read<ProjectService>().layersOf(
        widget.projectId,
        widget.sceneId,
        widget.frameIndex,
      );
      final layers = _visibleLayers(
        _inDrawnOrder(context.read<ProjectService>(), allLayers),
      );
      setState(() {
        _isSelectionMode = true;
        _selectionBaseType = null;
        _selectedIds
          ..clear()
          ..addAll(layers.map((l) => l.id));
      });
    }
  }

  List<model.Layer> _inDrawnOrder(
    ProjectService projects,
    List<model.Layer> palette,
  ) {
    if (!palette.any((l) => isTimelineClipType(l.type))) return palette;
    return layersInDrawnOrder(
      palette,
      projects.displayLayersOf(
        widget.projectId,
        widget.sceneId,
        widget.frameIndex,
      ),
    );
  }

  /// Whether [layer] is found by the lower-cased search [query]: by the name
  /// the row shows (the first layer of a new project in the app's language).
  bool _matchesSearch(model.Layer layer, String query) => editingLayerLabel(
    AppLocalizations.of(context)!,
    layer,
  ).toLowerCase().contains(query);

  List<model.Layer> _visibleLayers(List<model.Layer> layers) {
    // 選択レイヤー（LayerType.selection）は以前は「内部専用・パネル非表示」
    // だったが、眼鏡断層フィルター等のマスク編集用にユーザーへ常設表示・
    // 通常のレイヤーと同様に操作できるようにする方針へ変更したため、
    // ここでの除外はしない（通常合成からの除外はlayer_compositor.dartの
    // pixelLayerTypes側で引き続き行う）。
    final base = layers.toList();
    final visible = base
        .where((l) => !_isHiddenByCollapsedFolder(l, base))
        .toList();
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return visible;
    // 検索中は名前が一致するレイヤーと、その祖先フォルダ（階層表示を保つため）のみ表示する。
    final byId = {for (final l in base) l.id: l};
    bool isAncestorOfMatch(model.Layer folder) {
      return base.any((l) {
        if (!_matchesSearch(l, query)) return false;
        String? pid = l.parentFolderId;
        final visited = <String>{};
        while (pid != null && visited.add(pid)) {
          if (pid == folder.id) return true;
          pid = byId[pid]?.parentFolderId;
        }
        return false;
      });
    }

    return visible
        .where((l) => _matchesSearch(l, query) || isAncestorOfMatch(l))
        .toList();
  }

  /// A reorder in which the dragged layer or the one it is dropped on is a
  /// common layer kept in another frame: this frame's own layers take the
  /// new order and every such layer takes its new place in this frame only
  /// (the owner's choice, 2026-11-27: "後から各フレームごとに個別でレイヤー順を
  /// 入れ替えられる"). Before, the drag did nothing. One undo step. False when
  /// both are this frame's own layers.
  bool _reorderWithCommonLayers(
    ProjectService projects,
    model.Layer source,
    model.Layer drop, {
    required bool after,
  }) {
    final own = {
      for (final l in projects.storedLayersOf(
        widget.projectId,
        widget.sceneId,
        widget.frameIndex,
      ))
        l.id,
    };
    if (own.contains(source.id) && own.contains(drop.id)) return false;
    final order = [
      ...projects.layersOf(widget.projectId, widget.sceneId, widget.frameIndex),
    ]..removeWhere((l) => l.id == source.id);
    var at = order.indexWhere((l) => l.id == drop.id);
    if (at < 0) return false;
    if (after) at++;
    order.insert(at, source);
    projects.editTimeline(widget.projectId, 'Reorder layers', () {
      if (own.contains(source.id)) {
        // Beside its new neighbour among this frame's own layers.
        final mine = [
          for (final l in order)
            if (own.contains(l.id)) l,
        ];
        final i = mine.indexWhere((l) => l.id == source.id);
        model.Layer? below;
        for (final l in mine.skip(i + 1)) {
          if (l.parentFolderId == source.parentFolderId) {
            below = l;
            break;
          }
        }
        model.Layer? above;
        for (final l in mine.take(i).toList().reversed) {
          if (l.parentFolderId == source.parentFolderId) {
            above = l;
            break;
          }
        }
        final sibling = below ?? above;
        if (sibling != null) {
          projects.reorderLayerRelative(
            projectId: widget.projectId,
            sceneId: widget.sceneId,
            frameIndex: widget.frameIndex,
            layerId: source.id,
            siblingId: sibling.id,
            after: below == null,
          );
        }
      }
      for (final (index, layer) in order.indexed) {
        if (own.contains(layer.id)) continue;
        projects.setCommonLayerSlot(
          projectId: widget.projectId,
          sceneId: widget.sceneId,
          frameIndex: widget.frameIndex,
          layerId: layer.id,
          slot: index,
        );
      }
    }, changesTiles: false);
    setState(() {});
    return true;
  }

  /// A dragged layer dropped among another folder's layers goes into that
  /// folder, and one dropped among the layers outside its folder comes out
  /// (the owner's choice, 2026-11-27; before, a drag only reordered within
  /// the same folder, and moving went through the menu). Dropped [after] an
  /// open folder's row, it goes to the top inside that folder. One undo
  /// step. False when the layer stays in its folder (an ordinary reorder).
  bool _dropIntoOrOutOfFolder(
    ProjectService projects,
    model.Layer source,
    model.Layer drop, {
    required bool after,
  }) {
    if (drop.id == source.id || model.isRangeLayerType(source.type)) {
      return false;
    }
    final intoOpenFolder =
        after &&
        drop.type == model.LayerType.folder &&
        projects.isLayerFolderExpanded(widget.projectId, drop);
    final folderId = intoOpenFolder ? drop.id : drop.parentFolderId;
    if (folderId == source.parentFolderId) return false;
    var moved = false;
    projects.editTimeline(widget.projectId, 'Move layer to folder', () {
      moved = projects.moveLayerToFolder(
        projectId: widget.projectId,
        sceneId: widget.sceneId,
        frameIndex: widget.frameIndex,
        layerId: source.id,
        folderId: folderId,
      );
      // Then beside the row it was dropped on (the top of an open folder is
      // where moving into it puts it).
      if (moved && !intoOpenFolder) {
        projects.reorderLayerRelative(
          projectId: widget.projectId,
          sceneId: widget.sceneId,
          frameIndex: widget.frameIndex,
          layerId: source.id,
          siblingId: drop.id,
          after: after,
        );
      }
    }, changesTiles: false);
    if (moved) setState(() {});
    return moved;
  }

  /// フォルダの折りたたみ状態に基づき、祖先フォルダが折りたたまれている場合はtrue
  bool _isHiddenByCollapsedFolder(model.Layer layer, List<model.Layer> all) {
    final byId = {for (final l in all) l.id: l};
    String? pid = layer.parentFolderId;
    final visited = <String>{};
    while (pid != null && visited.add(pid)) {
      final parent = byId[pid];
      if (parent == null) break;
      if (!context.read<ProjectService>().isLayerFolderExpanded(
        widget.projectId,
        parent,
      )) {
        return true;
      }
      pid = parent.parentFolderId;
    }
    return false;
  }

  int _depthOf(model.Layer layer, List<model.Layer> all) {
    final byId = {for (final l in all) l.id: l};
    int depth = 0;
    String? pid = layer.parentFolderId;
    final visited = <String>{};
    while (pid != null && visited.add(pid)) {
      depth++;
      final parent = byId[pid];
      pid = parent?.parentFolderId;
    }
    return depth;
  }

  /// PCドックのレイヤーパレット上部（CLIP STUDIO PAINT方式、所有者の
  /// 依頼、2026-12-18）：今のレイヤーへの操作（表示・ロック・不透明度
  /// ロック・クリッピング・結合・削除・︙）と不透明度スライダー・
  /// 合成モードをここにまとめる。各レイヤーの行には名前・合成モード・
  /// 不透明度などの現在の情報だけを書き、名前が広く見えるようにする。
  /// オニオンスキンの表示設定はヘッダーで行うので、ここには出さない。
  /// クリッピングは常に1つ下のレイヤーに掛かり、その下もクリッピング
  /// なら大元のレイヤーに掛かる（所有者の訂正、2026-12-18）。元が無い
  /// クリッピングは存在しないので、同じフォルダの中で一番下の絵のある
  /// レイヤーではクリッピングを入れられない（ボタンはdisabled）。
  bool _clippingEnabled(model.Layer layer, List<model.Layer> ordered) {
    if (layer.hasClipping) return true;
    final index = ordered.indexWhere((l) => l.id == layer.id);
    if (index < 0) return false;
    for (var i = index + 1; i < ordered.length; i++) {
      if (ordered[i].parentFolderId != layer.parentFolderId) break;
      if (pixelLayerTypes.contains(ordered[i].type)) return true;
    }
    return false;
  }

  /// レイヤーウィンドウ上部のボタン行（1行目のフレーム全体への操作と、
  /// 2行目の選択中レイヤーへの操作）。どちらも7ボタンなので、同じ7列
  /// グリッドに置いてボタンサイズと間隔をそろえる（所有者の依頼、
  /// 2026-12-18）。押せる所は列いっぱい、高さは[_controlExtent]。
  Widget _topGridRow(List<Widget> cells) => Row(
    children: [
      for (final cell in cells)
        Expanded(
          child: SizedBox(height: _controlExtent, child: cell),
        ),
    ],
  );

  /// [_topGridRow]の1列に入るアイコンボタン。列いっぱいが押せる所で、
  /// 印は16pxで真ん中に置く（1行目・2行目で同じ大きさ・間隔）。
  Widget _topGridIconButton({
    required String tooltip,
    required Widget icon,
    required VoidCallback onPressed,
  }) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      label: tooltip,
      onTap: onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: SizedBox.expand(child: Center(child: icon)),
      ),
    ),
  );

  Widget _currentLayerInspector(
    BuildContext context,
    List<model.Layer> allLayers,
    List<model.Layer> layers,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final layer =
        allLayers.where((l) => l.id == widget.currentLayerId).firstOrNull ??
        allLayers.firstOrNull;
    void updateLayer(model.Layer Function(model.Layer) change) {
      if (layer == null) return;
      context.read<ProjectService>().updateLayer(
        projectId: widget.projectId,
        sceneId: widget.sceneId,
        frameIndex: widget.frameIndex,
        layer: change(layer),
      );
    }

    return Padding(
      key: const ValueKey('layerPanelCurrentLayerInspector'),
      padding: const EdgeInsets.fromLTRB(6, 2, 6, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _topGridRow([
            _rowStateToggle(
              context: context,
              keyName: 'pcInspectorLayerVisible',
              tooltip: layer?.isVisible ?? true
                  ? l10n.layerPanelHideLayerTooltip
                  : l10n.layerPanelShowLayerTooltip,
              value: layer?.isVisible ?? true,
              rowSelected: false,
              icon: (color) => Icon(
                (layer?.isVisible ?? true)
                    ? Icons.visibility
                    : Icons.visibility_off,
                size: 16,
                color: color,
              ),
              onTap: layer == null
                  ? () {}
                  : () =>
                        updateLayer((l) => l.copyWith(isVisible: !l.isVisible)),
            ),
            _rowStateToggle(
              context: context,
              keyName: 'pcInspectorLayerLock',
              tooltip: l10n.layerPanelLockLabel,
              value: layer?.isLocked ?? false,
              rowSelected: false,
              icon: (color) => Icon(
                (layer?.isLocked ?? false)
                    ? Icons.lock
                    : Icons.lock_open_outlined,
                size: 16,
                color: color,
              ),
              onTap: layer == null
                  ? () {}
                  : () => updateLayer((l) => l.copyWith(isLocked: !l.isLocked)),
            ),
            _rowStateToggle(
              context: context,
              keyName: 'pcInspectorOpacityLock',
              tooltip: l10n.layerPanelOpacityLockLabel,
              value: layer?.opacityLocked ?? false,
              rowSelected: false,
              icon: (color) => OpacityLockIcon(size: 16, color: color),
              onTap: layer == null
                  ? () {}
                  : () => updateLayer(
                      (l) => l.copyWith(opacityLocked: !l.opacityLocked),
                    ),
            ),
            _rowStateToggle(
              context: context,
              keyName: 'pcInspectorClipping',
              tooltip: l10n.layerPanelClippingBadge,
              value: layer?.hasClipping ?? false,
              rowSelected: false,
              icon: (color) => ClippingIcon(size: 16, color: color),
              // 一番下のレイヤーでは元が無いのでdisabled。
              enabled: layer != null && _clippingEnabled(layer, layers),
              onTap: layer == null
                  ? null
                  : () => updateLayer(
                      (l) => l.copyWith(hasClipping: !l.hasClipping),
                    ),
            ),
            Tooltip(
              message: l10n.layerPanelMergeDownTooltip,
              child: GestureDetector(
                key: ValueKey('canvasLayerMerge_${layer?.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: layer != null && _layerBelow(layer, layers) != null
                    ? () => _mergeWithLayerBelow(context, layer, layers)
                    : null,
                child: _RowActionTarget(
                  extent: _controlExtent,
                  child: MergeDownLayerIcon(
                    size: 16,
                    color: layer != null && _layerBelow(layer, layers) != null
                        ? null
                        : Theme.of(context).disabledColor,
                  ),
                ),
              ),
            ),
            Tooltip(
              message: l10n.commonDelete,
              child: GestureDetector(
                key: ValueKey('canvasLayerDelete_${layer?.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: layer != null && _canDeleteLayerRow(layer, layers)
                    ? () => _deleteLayerRow(context, layer, layers)
                    : null,
                child: _RowActionTarget(
                  extent: _controlExtent,
                  child: Icon(
                    Icons.delete_outline,
                    size: 16,
                    color: layer != null && _canDeleteLayerRow(layer, layers)
                        ? null
                        : Theme.of(context).disabledColor,
                  ),
                ),
              ),
            ),
            Tooltip(
              message: MaterialLocalizations.of(context).showMenuTooltip,
              child: GestureDetector(
                key: ValueKey('canvasLayerMenu_${layer?.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: layer == null
                    ? null
                    : () {
                        if (_isTimelineMaterial(layer.type) ||
                            layer.type == model.LayerType.common ||
                            layer.type == model.LayerType.autoFillLineart) {
                          _showTimelineLayerMenu(context, layer);
                        } else {
                          _showLayerOptions(context, layer);
                        }
                      },
                child: _RowActionTarget(
                  extent: _controlExtent,
                  child: const Icon(Icons.more_vert, size: 16),
                ),
              ),
            ),
          ]),
          // 不透明度は文字ではなくアイコンで、スライダーのマイナスの
          // 左隣に置き、パーセントとペンはプラスの右隣に置いて1行に
          // する（所有者の依頼、2026-12-18）。
          LabeledSlider(
            padding: EdgeInsets.zero,
            compact: true,
            compactSliderWidth: null,
            labelIcon: Icons.opacity,
            label: l10n.layerPanelOpacityLabel,
            labelStyle: const TextStyle(fontSize: 12),
            valueStyle: const TextStyle(fontSize: 12),
            value: (layer?.opacity ?? 100).toDouble(),
            min: 0,
            max: 100,
            divisions: 100,
            stepperExtent: 26,
            sliderKey: const ValueKey('pcInspectorLayerOpacity'),
            sliderLabel: '${layer?.opacity ?? 100}%',
            valueText: '${layer?.opacity ?? 100}%',
            onChanged: layer == null
                ? null
                : (v) => updateLayer((l) => l.copyWith(opacity: v.round())),
          ),
          Row(
            children: [
              Expanded(
                child: DropdownButton<model.LayerBlendMode>(
                  key: const ValueKey('pcInspectorBlendMode'),
                  value: layer?.blendMode ?? model.LayerBlendMode.normal,
                  isExpanded: true,
                  isDense: true,
                  underline: const SizedBox.shrink(),
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurface,
                    fontFamilyFallback: bodyFontFallbackFor(
                      Localizations.localeOf(context),
                    ),
                  ),
                  items: [
                    for (final mode in model.LayerBlendMode.values)
                      DropdownMenuItem(
                        value: mode,
                        child: Text(blendModeLabel(l10n, mode)),
                      ),
                  ],
                  onChanged: layer == null
                      ? null
                      : (mode) {
                          if (mode == null) return;
                          updateLayer((l) => l.copyWith(blendMode: mode));
                        },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 上部の状態アイコン（表示・ロック・不透明度ロック・クリッピング）。
  /// 入っているときはテーマの強調色＋薄い地、切れているときは薄い色で、
  /// 状態が一目で分かる。[enabled]がfalseのときは押せない薄さにする。
  Widget _rowStateToggle({
    required BuildContext context,
    required String keyName,
    required String tooltip,
    required bool value,
    required bool rowSelected,
    required Widget Function(Color color) icon,
    required VoidCallback? onTap,
    bool enabled = true,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final color = !enabled
        ? scheme.onSurfaceVariant.withValues(alpha: 0.25)
        : value
        ? selectedRowInk(
            context,
            selected: rowSelected,
            usual: AccentTextTheme.of(context),
          )
        : selectedRowInk(
            context,
            selected: rowSelected,
            usual: scheme.onSurfaceVariant,
          ).withValues(alpha: 0.45);
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        toggled: value,
        label: tooltip,
        onTap: enabled ? onTap : null,
        child: GestureDetector(
          key: ValueKey(keyName),
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onTap : null,
          child: SizedBox(
            width: double.infinity,
            height: _controlExtent,
            child: Center(
              child: Container(
                width: 20,
                height: 20,
                decoration: value
                    ? BoxDecoration(
                        color: color.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                      )
                    : null,
                child: Center(child: icon(color)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final projectService = context.watch<ProjectService>();
    final allLayers = projectService.layersOf(
      widget.projectId,
      widget.sceneId,
      widget.frameIndex,
    );
    final layers = _visibleLayers(_inDrawnOrder(projectService, allLayers));
    final canvasBackground =
        projectService.projects
            .where((project) => project.id == widget.projectId)
            .firstOrNull
            ?.backgroundColor ??
        0xFFFFFFFF;

    // The row and the canvas use the same layer ID, even after a reorder.
    if (widget.currentLayerId != null) {
      _selectedIndex = layers.indexWhere(
        (layer) => layer.id == widget.currentLayerId,
      );
    }

    // ストロークが確定した（＝ペンが離れた）タイミングを検知し、現在
    // 選択中のレイヤーのサムネイルだけを再生成対象とする。
    final undoCount = context.watch<UndoManager>().undoCount;
    if (_lastUndoCount != undoCount) {
      _lastUndoCount = undoCount;
      if (_selectedIndex >= 0 && _selectedIndex < layers.length) {
        final id = layers[_selectedIndex].id;
        _thumbRevision[id] = (_thumbRevision[id] ?? 0) + 1;
      }
    }

    final addItems = <({IconData icon, String label, VoidCallback onPressed})>[
      (
        icon: Icons.add,
        label: l10n.layerPanelNewLayerButton,
        onPressed: () => _addLayer(
          context,
          model.LayerType.normal,
          (n) => l10n.layerPanelDefaultLayerName(n),
        ),
      ),
      (
        icon: Icons.folder,
        label: l10n.layerPanelNewFolderButton,
        onPressed: () => _addLayer(
          context,
          model.LayerType.folder,
          (n) => l10n.layerPanelDefaultFolderName(n),
        ),
      ),
      // 共通レイヤー・自動塗り線画・自動塗りレイヤー等のその他種別を
      // 選ぶメニュー。新規レイヤーボタンとアイコンが被らないよう
      // library_addを使用。
      (
        icon: Icons.library_add,
        label: l10n.layerPanelAddTooltip,
        onPressed: () => _showAddLayerMenu(context),
      ),
      (
        icon: Icons.photo,
        label: l10n.layerPanelImportImageButton,
        onPressed: () => _showImportImageMenu(context),
      ),
    ];
    void toggleSearch() {
      setState(() {
        _showSearch = !_showSearch;
        if (!_showSearch) {
          _searchQuery = '';
          _searchController.clear();
        }
      });
      if (_showSearch) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _showSearch) _searchFocus.requestFocus();
        });
      }
    }

    final header = <Widget>[
      // ヘッダー：題・一括結合・ヘルプ・検索と、閉じる×を1行に置く（以前は
      // ×だけの行が題の上にあり、一覧が1行ぶん下がっていた。他の浮かぶ
      // パネルと同じ並び）。×の押せる所はパネルの右端まで。
      Container(
        padding: EdgeInsetsDirectional.fromSTEB(
          widget.dockedMode ? 6 : 8,
          widget.dockedMode ? 1 : 4,
          widget.dockedMode ? 6 : 0,
          widget.dockedMode ? 1 : 4,
        ),
        // ドック（PC版・スマホアプリ版PC UI共通）では、2行目の選択中
        // レイヤーへの操作と同じ7列グリッドに置き、ボタンサイズと
        // 間隔をそろえる。追加系もアイコンだけで、名前はホバーの
        // 吹き出しと読み上げで伝える。
        child: widget.dockedMode
            ? _topGridRow([
                _topGridIconButton(
                  tooltip: l10n.layerPanelMergeAllVisibleTooltip,
                  icon: const MergeAllLayersIcon(size: 16),
                  onPressed: () => _mergeAllVisibleLayers(context, layers),
                ),
                _topGridIconButton(
                  tooltip: l10n.layerPanelHelpTooltip,
                  icon: const Icon(Icons.help_outline, size: 16),
                  onPressed: () => _showHelp(context),
                ),
                _topGridIconButton(
                  tooltip: l10n.creativePanelSearchTooltip,
                  icon: Icon(
                    _showSearch ? Icons.search_off : Icons.search,
                    size: 16,
                  ),
                  onPressed: toggleSearch,
                ),
                for (final item in addItems)
                  _topGridIconButton(
                    tooltip: item.label,
                    icon: Icon(item.icon, size: 16),
                    onPressed: item.onPressed,
                  ),
              ])
            : Row(
                children: [
                  Expanded(
                    child: DefaultTextStyle.merge(
                      style: localizedHeadingStyle(
                        context,
                        const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      child: FitOrHideTitle(l10n.layerPanelTitle),
                    ),
                  ),
                  IconButton(
                    icon: const MergeAllLayersIcon(size: 18),
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints.tightFor(
                      width: _controlExtent,
                      height: _controlExtent,
                    ),
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => _mergeAllVisibleLayers(context, layers),
                    tooltip: l10n.layerPanelMergeAllVisibleTooltip,
                  ),
                  IconButton(
                    icon: const Icon(Icons.help_outline, size: 18),
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints.tightFor(
                      width: _controlExtent,
                      height: _controlExtent,
                    ),
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => _showHelp(context),
                    tooltip: l10n.layerPanelHelpTooltip,
                  ),
                  IconButton(
                    icon: Icon(
                      _showSearch ? Icons.search_off : Icons.search,
                      size: 18,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints.tightFor(
                      width: _controlExtent,
                      height: _controlExtent,
                    ),
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: toggleSearch,
                    tooltip: l10n.creativePanelSearchTooltip,
                  ),
                  Expanded(flex: 3, child: _shortcutRow(addItems)),
                  PanelCenterCloseBar(onClose: widget.onClose),
                ],
              ),
      ),
      if (_showSearch)
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: widget.dockedMode ? 6 : 8,
            vertical: widget.dockedMode ? 2 : 4,
          ),
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocus,
            style: TextStyle(fontSize: widget.dockedMode ? 12 : 13),
            decoration: InputDecoration(
              isDense: true,
              hintText: l10n.layerPanelSearchHint,
              prefixIcon: const Icon(Icons.search, size: 16),
            ),
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
        ),
      // 選択モードバー
      if (_isSelectionMode)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton(
                onPressed: () => setState(() {
                  final base = _selectionBaseType;
                  if (base == null) return;
                  _selectedIds.addAll(
                    layers.where((l) => l.type == base).map((l) => l.id),
                  );
                }),
                child: Text(
                  l10n.layerPanelSelectAll,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _selectedIds.clear();
                  _isSelectionMode = false;
                  _selectionBaseType = null;
                }),
                child: Text(
                  l10n.layerPanelDeselectAll,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              Text(
                l10n.homeSelectionCount(_selectedIds.length),
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      const Divider(height: 1),
      // PCドック：現在のレイヤーへの操作は上部にまとめ、行には情報だけ
      // 書く（CLIP STUDIO PAINT方式、2026-12-18）。
      if (widget.dockedMode)
        _currentLayerInspector(
          context,
          allLayers,
          _inDrawnOrder(projectService, allLayers),
        ),
    ];
    final footer = <Widget>[
      // パネル下部の三点メニュー・ゴミ箱は各レイヤー右側へ移動したため削除した。
      // 「追加」ボタンも上部ショートカット行へ移動済み。削除・結合は
      // 各レイヤー行のボタンとヘッダーの「全レイヤー結合」ボタンへ
      // ワンタップ化したため、複数選択モードはグループ化専用として残す
      // （グループ化は性質上、複数レイヤーの選択が必要なため）。
      if (_isSelectionMode) ...[
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                icon: const Icon(Icons.visibility, size: 18),
                onPressed: _selectedIds.isEmpty
                    ? null
                    : () => _setVisibilityForSelected(context, layers, true),
                tooltip: l10n.layerPanelShowSelectedTooltip,
              ),
              IconButton(
                icon: const Icon(Icons.visibility_off, size: 18),
                onPressed: _selectedIds.isEmpty
                    ? null
                    : () => _setVisibilityForSelected(context, layers, false),
                tooltip: l10n.layerPanelHideSelectedTooltip,
              ),
              IconButton(
                icon: const Icon(Icons.workspaces_outline, size: 18),
                onPressed: _selectedIds.length >= 2
                    ? () => _showCreateGroupDialog(context)
                    : null,
                tooltip: l10n.layerPanelGroupTooltip,
              ),
            ],
          ),
        ),
      ],
    ];

    // Container(color:)はColoredBoxとして描画されるため、内部のListTile
    // （選択中ハイライト・タップ時のインクスプラッシュ）が隠れてしまう
    // （「ListTile background color or ink splashes may be invisible」）。
    // Materialに替えることで、背景色を保ちつつ内部のリップル効果も
    // 正しく表示されるようにする。
    // 面の色は他のパネルとそろえる：ドックでは窓の面（colorScheme.surface、
    // PanelSurfaceのドックと同じ）、スマホの横のシートでは浮かぶパネルの
    // カードと同じメニューの背景色（以前はこのパネルだけ灰色の
    // surfaceContainerHighで、隣の窓・パネルと別の面に見えた）。中の文字は
    // ダイアログ・シートと同じメニューの面のテーマで描く。
    final theme = Theme.of(context);
    final surfaceColor = widget.dockedMode
        ? theme.colorScheme.surface
        : theme.cardTheme.color ?? theme.colorScheme.surfaceContainerLow;
    final panel = Material(
      color: surfaceColor,
      child: LayoutBuilder(
        builder: (context, limits) {
          // 上部（ボタン・検索欄・現在のレイヤーの不透明度・合成）は
          // 一覧の外に固定し、スクロールするのはレイヤー一覧だけにする
          // （所有者の依頼、2026-12-18）。以前は短いドックで上部も一覧の
          // 中に入れて一緒にスクロールしていた。
          // 上部だけで窓の高さを使い切る極端に短い窓では、上部だけを
          // 別にスクロールできる領域にして、一覧の場所を残す（一覧を
          // スクロールしても上部は動かない）。「選択レイヤー」の行は
          // その場合も一覧の上に固定するので、高さの見積もりに含める。
          final controlsHeight =
              (widget.dockedMode ? 196.0 : 150.0) +
              (_isSelectionMode ? 160.0 : 0) +
              (_showSearch ? (widget.dockedMode ? 48.0 : 72.0) : 0) +
              _selectionLayerRowHeight(context, limits.maxWidth);
          final shortPanel = limits.maxHeight < controlsHeight;
          return Column(
            children: [
              if (!shortPanel)
                ...header
              else
                Flexible(
                  child: SingleChildScrollView(child: Column(children: header)),
                ),
              // 選択レイヤーはいつも一覧の上に固定する（一覧をスクロール
              // しても隠れない。所有者の依頼、2026-12-06）。
              if (widget.onSelectSelectionLayer != null) ...[
                _selectionLayerRow(context, canvasBackground),
                const Divider(height: 1),
              ],
              // 選んだ行の背景を一覧の外（上のボタン）へはみ出させない
              // （末尾のclipListInk）。
              Expanded(
                child: LayoutBuilder(
                  builder: (context, listBox) {
                    // PCドックでは操作ボタンは上部にまとめ、各行には
                    // 名前・合成モード・不透明度などの情報だけを書く
                    // （CLIP STUDIO PAINT方式）。スマホの浮かぶパネルは
                    // 従来どおり行に操作を置く。
                    // 行に4つ（三点・結合・削除・並べ替え）を置いても、
                    // 名前の欄に12pxの8文字ぶん（文字の大きさ込み）が残る幅か。
                    final rowActionsInline =
                        listBox.maxWidth - 12 - 96 - 4 * _controlExtent >=
                        MediaQuery.textScalerOf(context).scale(96);
                    return ReorderableListView.builder(
                      // 選んだ行の塗りがパネルの端に接しないよう左右を少し空ける
                      // （ブラシ・トーン・スタンプの一覧と同じく、塗りの角が
                      // 面の中に収まる）。
                      padding: EdgeInsets.symmetric(
                        horizontal: widget.dockedMode ? 2 : 4,
                      ),
                      // 標準の自動ドラッグハンドル（PC/DeXモードなどマウス操作環境で
                      // 自動的に行の末尾へ付与される）は、ゴミ箱アイコンなど自前の
                      // 末尾アイコン群と重なって表示されてしまっていたため無効化し、
                      // 代わりに専用のハンドルアイコンを一番右に明示的に配置する。
                      buildDefaultDragHandles: false,
                      itemCount: layers.length,
                      onReorderItem: (oldIdx, newIdx) {
                        if (_searchQuery.trim().isNotEmpty) {
                          return; // 検索中はフィルタ表示のため並び替え不可
                        }
                        if (oldIdx == newIdx) return;
                        final source = layers[oldIdx];
                        final byId = {
                          for (final layer in allLayers) layer.id: layer,
                        };
                        if (_reorderWithCommonLayers(
                          projectService,
                          source,
                          layers[newIdx],
                          after: newIdx > oldIdx,
                        )) {
                          return;
                        }
                        if (_dropIntoOrOutOfFolder(
                          projectService,
                          source,
                          layers[newIdx],
                          after: newIdx > oldIdx,
                        )) {
                          return;
                        }
                        final visited = <String>{};
                        model.Layer? target = layers[newIdx];
                        while (target != null &&
                            target.parentFolderId != source.parentFolderId &&
                            visited.add(target.id)) {
                          target = byId[target.parentFolderId];
                        }
                        if (target == null) return;
                        projectService.reorderLayerRelative(
                          projectId: widget.projectId,
                          sceneId: widget.sceneId,
                          frameIndex: widget.frameIndex,
                          layerId: source.id,
                          siblingId: target.id,
                          after: newIdx > oldIdx,
                        );
                      },
                      itemBuilder: (context, index) {
                        final layer = layers[index];
                        // The selected background identifies the drawing layer.
                        // A folder chosen for adding children has its own accent.
                        // 選択レイヤーを選んでいる間は、描くレイヤーの行は
                        // 選んだ形にしない（描く先は選択範囲）。
                        final isSelected =
                            !widget.selectionLayerActive &&
                            (widget.currentLayerId == null
                                ? index == _selectedIndex
                                : layer.id == widget.currentLayerId);
                        final isChecked = _selectedIds.contains(layer.id);
                        final depth = _depthOf(layer, layers);
                        // ReorderableListViewの直接の子に安定したキーが
                        // 必要なため、キーは内側ではなく最外側に付ける。
                        // クリッピングのまとまり：連続したクリッピング行は
                        // その下の最初の非クリッピング行を元にする。行の
                        // 左の括弧線で、どの行がどの元に切り取られるか示す。
                        final isClipped = layer.hasClipping;
                        // クリッピングは1つ下に掛かり、その下も
                        // クリッピングなら大元まで辿る。括弧線は
                        // 大元の行まで途切れずつながる。
                        var clipHasBase = false;
                        if (isClipped) {
                          for (var i = index + 1; i < layers.length; i++) {
                            if (layers[i].parentFolderId !=
                                layer.parentFolderId) {
                              break;
                            }
                            if (!pixelLayerTypes.contains(layers[i].type)) {
                              continue;
                            }
                            if (!layers[i].hasClipping) {
                              clipHasBase = true;
                              break;
                            }
                          }
                        }
                        final isClipBase =
                            !isClipped &&
                            pixelLayerTypes.contains(layer.type) &&
                            index > 0 &&
                            layers[index - 1].hasClipping &&
                            layers[index - 1].parentFolderId ==
                                layer.parentFolderId;
                        final isClipGroupTop =
                            isClipped &&
                            (index == 0 ||
                                !layers[index - 1].hasClipping ||
                                layers[index - 1].parentFolderId !=
                                    layer.parentFolderId);
                        final rowActions = Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // 自動塗り更新マーク：初回使用時の吹き出し説明
                            if (layer.needsAutofillUpdate)
                              FirstUseTooltip(
                                tooltipKey: 'autofill_mark',
                                message: l10n.layerPanelAutofillMarkTooltip,
                                child: Semantics(
                                  button: true,
                                  label: l10n.layerPanelAutofillMarkTooltip,
                                  onTap: () =>
                                      _showAutofillDialog(context, layer),
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () =>
                                        _showAutofillDialog(context, layer),
                                    onLongPress: () =>
                                        _showAutofillUpdateHelp(context),
                                    // 見た目は14pxのまま、押せる所は
                                    // スマホ40px・PCドック26px。
                                    child: SizedBox(
                                      width: _controlExtent,
                                      height: _controlExtent,
                                      child: Icon(
                                        Icons.error,
                                        color: ThemeService
                                            .activeColorScheme
                                            .tertiary,
                                        size: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            // 入っている状態の印だけ出す（入切は三点
                            // メニューのスイッチ。PCドックは上部のボタン）。
                            if (layer.opacityLocked)
                              OpacityLockIcon(
                                size: 14,
                                color: AccentTextTheme.of(context),
                              ),
                            if (layer.isLocked)
                              const Icon(Icons.lock, size: 14),
                            // 三点メニュー・ゴミ箱は各レイヤーの右側に配置する
                            // （対象レイヤーが常に明確になり、選択状態に依存しない）。
                            // 押せる所はどれも40×40（以前は22×40で、指では隣を
                            // 押した）。行が狭い（スマホの幅280pxのパネル・
                            // 狭いドック）ときは、名前の欄を残すため「下の
                            // レイヤーと結合」と「削除」をその行の三点メニューの
                            // 中へ移す（どちらもその行のレイヤーに効く）。
                            Tooltip(
                              message: MaterialLocalizations.of(
                                context,
                              ).showMenuTooltip,
                              child: GestureDetector(
                                key: ValueKey('canvasLayerMenu_${layer.id}'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  final merge =
                                      !rowActionsInline &&
                                          _layerBelow(layer, layers) != null
                                      ? () => _mergeWithLayerBelow(
                                          context,
                                          layer,
                                          layers,
                                        )
                                      : null;
                                  if (_isTimelineMaterial(layer.type) ||
                                      layer.type == model.LayerType.common ||
                                      layer.type ==
                                          model.LayerType.autoFillLineart) {
                                    _showTimelineLayerMenu(
                                      context,
                                      layer,
                                      onMergeDown: merge,
                                    );
                                  } else {
                                    _showLayerOptions(
                                      context,
                                      layer,
                                      onMergeDown: merge,
                                      onDelete:
                                          !rowActionsInline &&
                                              _canDeleteLayerRow(layer, layers)
                                          ? () => _deleteLayerRow(
                                              context,
                                              layer,
                                              layers,
                                            )
                                          : null,
                                    );
                                  }
                                },
                                child: _RowActionTarget(
                                  extent: _rowControlExtent,
                                  child: Icon(
                                    Icons.more_vert,
                                    size: widget.dockedMode ? 16 : 18,
                                  ),
                                ),
                              ),
                            ),
                            // 下のレイヤーとワンタップで結合（複数選択モードを使わずに
                            // 済む一括操作の一つ）。ゴミ箱アイコンのすぐ隣に置くことで
                            // 「レイヤーへの操作」としてまとまって見えるようにしている。
                            if (rowActionsInline) ...[
                              Tooltip(
                                message: l10n.layerPanelMergeDownTooltip,
                                child: GestureDetector(
                                  key: ValueKey('canvasLayerMerge_${layer.id}'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: _layerBelow(layer, layers) != null
                                      ? () => _mergeWithLayerBelow(
                                          context,
                                          layer,
                                          layers,
                                        )
                                      : null,
                                  child: _RowActionTarget(
                                    extent: _rowControlExtent,
                                    child: MergeDownLayerIcon(
                                      size: widget.dockedMode ? 16 : 18,
                                      // 押せない印も、選んだ行（選択色の地）では
                                      // 名前の色を薄くして描く。
                                      color: _layerBelow(layer, layers) != null
                                          ? null
                                          : selectedRowInk(
                                              context,
                                              selected: isSelected,
                                              usual: Theme.of(
                                                context,
                                              ).disabledColor,
                                              disabled: true,
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                              Tooltip(
                                message: l10n.commonDelete,
                                child: GestureDetector(
                                  key: ValueKey(
                                    'canvasLayerDelete_${layer.id}',
                                  ),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: _canDeleteLayerRow(layer, layers)
                                      ? () => _deleteLayerRow(
                                          context,
                                          layer,
                                          layers,
                                        )
                                      : null,
                                  child: _RowActionTarget(
                                    extent: _rowControlExtent,
                                    child: Icon(
                                      Icons.delete_outline,
                                      size: widget.dockedMode ? 16 : 18,
                                      color: _canDeleteLayerRow(layer, layers)
                                          ? IconTheme.of(context).color
                                          : selectedRowInk(
                                              context,
                                              selected: isSelected,
                                              usual: Theme.of(
                                                context,
                                              ).disabledColor,
                                              disabled: true,
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            // ドラッグハンドル（並び替え用）。ゴミ箱等の操作アイコンと
                            // 重ならないよう、常にこの位置に明示的に配置する。
                            ReorderableDragStartListener(
                              index: index,
                              child: _RowActionTarget(
                                extent: _rowControlExtent,
                                child: Icon(
                                  Icons.drag_handle,
                                  size: widget.dockedMode ? 16 : 18,
                                ),
                              ),
                            ),
                          ],
                        );
                        return SecondaryClickMenu(
                          key: ValueKey(layer.id),
                          child: TwoFingerVerticalSwipeDetector(
                            onSwipeUp: () =>
                                _copyLayerWithGesture(context, layer),
                            onSwipeDown: () =>
                                _pasteLayerBeforeWithGesture(context, layer),
                            // クリッピング中は行の左端に縦線を出す（CLIP
                            // STUDIO PAINTの表示。行のアイコンと合わせて、
                            // どのレイヤーが下に切り取られているか分かる）。
                            child: Stack(
                              children: [
                                ListTile(
                                  key: ValueKey(layer.id),
                                  selected: isSelected,
                                  dense: true,
                                  // レイヤーパネルは幅が約250dpしか無い。ListTileの既定
                                  // （左右24dpずつの余白＋タイトル前16dpの隙間）のままだと、
                                  // leading（目・種別・サムネイル）とtrailing（更新マーク・
                                  // 三点・結合・ゴミ箱・ドラッグハンドル）に挟まれた
                                  // レイヤー名の領域が30dpほどしか残らず、名前がほぼ
                                  // 省略記号だけになってしまう。余白を詰めて名前へ回す。
                                  // クリッピング行は少し下げて（右へ寄せて）
                                  // 元のレイヤーに従属して見せる。
                                  contentPadding: EdgeInsetsDirectional.only(
                                    start:
                                        (widget.dockedMode ? 4 : 6) +
                                        (isClipped ? 10 : 0),
                                    end: widget.dockedMode ? 4 : 6,
                                  ),
                                  horizontalTitleGap: widget.dockedMode ? 4 : 6,
                                  minLeadingWidth: 0,
                                  minVerticalPadding: 0,
                                  // PCドックの行は文字12px・プレビュー24pxの
                                  // まま、押せる所26px＋上下1pxずつの28pxに
                                  // 詰める（従来は34pxの押せる所で約36px）。
                                  minTileHeight: widget.dockedMode ? 48 : null,
                                  leading: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (depth > 0)
                                        SizedBox(
                                          width: depth.clamp(0, 4) * 12.0,
                                        ),
                                      if (layer.type == model.LayerType.folder)
                                        Tooltip(
                                          message: l10n
                                              .layerPanelToggleFolderTooltip,
                                          child: GestureDetector(
                                            onTap: () {
                                              final projects = context
                                                  .read<ProjectService>();
                                              projects.setLayerFolderExpanded(
                                                widget.projectId,
                                                layer,
                                                !projects.isLayerFolderExpanded(
                                                  widget.projectId,
                                                  layer,
                                                ),
                                              );
                                              setState(() {});
                                            },
                                            child: Icon(
                                              context
                                                      .read<ProjectService>()
                                                      .isLayerFolderExpanded(
                                                        widget.projectId,
                                                        layer,
                                                      )
                                                  ? Icons.expand_more
                                                  : Icons.chevron_right,
                                              color:
                                                  layer.id == _selectedFolderId
                                                  ? AccentTextTheme.of(context)
                                                  : null,
                                              size: 16,
                                            ),
                                          ),
                                        )
                                      else if (depth > 0)
                                        const SizedBox(width: 16),
                                      if (_isSelectionMode)
                                        Checkbox(
                                          value: isChecked,
                                          onChanged:
                                              layer.type == _selectionBaseType
                                              ? (_) => setState(() {
                                                  if (isChecked) {
                                                    _selectedIds.remove(
                                                      layer.id,
                                                    );
                                                    if (_selectedIds.isEmpty) {
                                                      _isSelectionMode = false;
                                                      _selectionBaseType = null;
                                                    }
                                                  } else {
                                                    _selectedIds.add(layer.id);
                                                  }
                                                })
                                              : null,
                                        )
                                      else
                                        Tooltip(
                                          message: layer.isVisible
                                              ? l10n.layerPanelHideLayerTooltip
                                              : l10n.layerPanelShowLayerTooltip,
                                          child: GestureDetector(
                                            key: ValueKey(
                                              'layerRowVisible_${layer.id}',
                                            ),
                                            // 押せる所は印の周り（40×40）。以前は16pxの
                                            // 印だけで、押し損ねると行を選んでいた（20×40でも
                                            // 指では小さかった）。
                                            behavior: HitTestBehavior.opaque,
                                            onTap: () => context
                                                .read<ProjectService>()
                                                .updateLayer(
                                                  projectId: widget.projectId,
                                                  sceneId: widget.sceneId,
                                                  frameIndex: widget.frameIndex,
                                                  layer: layer.copyWith(
                                                    isVisible: !layer.isVisible,
                                                  ),
                                                ),
                                            child: SizedBox(
                                              // 目の右の余白を狭くし、プレビュー
                                              // との距離を近くする。
                                              width: widget.dockedMode
                                                  ? 20
                                                  : _controlExtent,
                                              height: _controlExtent,
                                              child: Align(
                                                alignment: Alignment.center,
                                                child: Icon(
                                                  layer.isVisible
                                                      ? Icons.visibility
                                                      : Icons.visibility_off,
                                                  size: widget.dockedMode
                                                      ? 16
                                                      : 18,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (_isSelectionMode)
                                        const SizedBox(width: 4),
                                      // 通常レイヤーは種別の印が無いので、
                                      // PCドックではその空きも名前へ回す。
                                      if (!widget.dockedMode ||
                                          layer.type !=
                                              model.LayerType.normal) ...[
                                        _layerTypeIcon(context, layer.type),
                                        SizedBox(
                                          width: widget.dockedMode ? 2 : 4,
                                        ),
                                      ],
                                      GestureDetector(
                                        key: ValueKey(
                                          'layer-preview-tap-${layer.id}',
                                        ),
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () =>
                                            _openLayerFullscreenPreview(
                                              layer,
                                              canvasBackground,
                                            ),
                                        child: _LayerThumbnail(
                                          // Visibility affects the canvas composition,
                                          // never the layer's own thumbnail/preview.
                                          key: ValueKey(
                                            '${widget.sceneId}:${widget.frameIndex}:${layer.id}:'
                                            '${_thumbRevision[layer.id] ?? 0}:$canvasBackground:'
                                            '${layer.opacity}',
                                          ),
                                          projectId: widget.projectId,
                                          sceneId: widget.sceneId,
                                          frameIndex: widget.frameIndex,
                                          layerId: layer.id,
                                          backgroundColor: canvasBackground,
                                          layerOpacity: layer.opacity,
                                          // プレビューは名前＋アイコン群の
                                          // 2行分の高さを使う。
                                          width: widget.dockedMode ? 40 : 24,
                                          height: widget.dockedMode ? 44 : 24,
                                        ),
                                      ),
                                    ],
                                  ),
                                  // ListTileのleading（目・種別アイコン・サムネイル）と
                                  // trailing（更新マーク・三点・結合・ゴミ箱・ハンドル）で
                                  // 幅を取られ、パネル幅約250dpだと名前に約50dpしか残らない。
                                  // 折り返しを許すと日本語名が**1文字ずつ縦に積まれて**
                                  // 行の高さが3倍になり読めなくなるため、必ず1行で省略する。
                                  // PCドック：名前で1行使い、2行目は
                                  // 合成モード・不透明度などの現在の情報
                                  // だけ（操作は上部）。名前の欄が右端まで
                                  // 広がる。
                                  title: widget.dockedMode
                                      ? Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            EllipsizedNameText(
                                              text: editingLayerLabel(
                                                l10n,
                                                layer,
                                              ),
                                              style: localizedHeadingStyle(
                                                context,
                                                const TextStyle(fontSize: 12),
                                              ),
                                              child: Text(
                                                editingLayerLabel(l10n, layer),
                                                maxLines: 1,
                                                softWrap: false,
                                                overflow: TextOverflow.ellipsis,
                                                style: localizedHeadingStyle(
                                                  context,
                                                  const TextStyle(fontSize: 12),
                                                ),
                                              ),
                                            ),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    layer.type ==
                                                            model
                                                                .LayerType
                                                                .common
                                                        ? '${layer.opacity}% '
                                                              '${blendModeLabel(l10n, layer.blendMode)} '
                                                              '${_rangeSummary(l10n, layer)}'
                                                        : '${layer.opacity}% '
                                                              '${blendModeLabel(l10n, layer.blendMode)}',
                                                    maxLines: 1,
                                                    softWrap: false,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: selectedRowInk(
                                                        context,
                                                        selected: isSelected,
                                                        usual: Theme.of(context)
                                                            .colorScheme
                                                            .onSurfaceVariant,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                // 入っている状態の印だけ
                                                // （入切は上部のボタン）。
                                                if (layer.isLocked)
                                                  Icon(
                                                    Icons.lock,
                                                    size: 14,
                                                    color: AccentTextTheme.of(
                                                      context,
                                                    ),
                                                  ),
                                                if (layer.opacityLocked)
                                                  OpacityLockIcon(
                                                    size: 14,
                                                    color: AccentTextTheme.of(
                                                      context,
                                                    ),
                                                  ),
                                                // クリッピングの状態は左の
                                                // 括弧線で表すので、ここに
                                                // 印は出さない（所有者の
                                                // 依頼、2026-12-18）。
                                                if (layer.needsAutofillUpdate)
                                                  GestureDetector(
                                                    behavior:
                                                        HitTestBehavior.opaque,
                                                    onTap: () =>
                                                        _showAutofillDialog(
                                                          context,
                                                          layer,
                                                        ),
                                                    child: Icon(
                                                      Icons.error,
                                                      size: 14,
                                                      color: ThemeService
                                                          .activeColorScheme
                                                          .tertiary,
                                                    ),
                                                  ),
                                                // 並べ替えのつまみは情報の行の
                                                // 右端（名前の幅を取らない）。
                                                ReorderableDragStartListener(
                                                  index: index,
                                                  child: _RowActionTarget(
                                                    extent: _rowControlExtent,
                                                    child: const Icon(
                                                      Icons.drag_handle,
                                                      size: 16,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        )
                                      : EllipsizedNameText(
                                          text: editingLayerLabel(l10n, layer),
                                          style: localizedHeadingStyle(
                                            context,
                                            const TextStyle(fontSize: 12),
                                          ),
                                          child: Text(
                                            editingLayerLabel(l10n, layer),
                                            maxLines: 1,
                                            softWrap: false,
                                            overflow: TextOverflow.ellipsis,
                                            style: localizedHeadingStyle(
                                              context,
                                              const TextStyle(fontSize: 12),
                                            ),
                                          ),
                                        ),
                                  subtitle: widget.dockedMode
                                      ? null
                                      : layer.type == model.LayerType.common
                                      ? Text(
                                          _rangeSummary(l10n, layer),
                                          maxLines: 1,
                                          softWrap: false,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color:
                                                ThemeService.activeAccentText,
                                          ),
                                        )
                                      : layer.hasClipping
                                      ? Text(
                                          l10n.layerPanelClippingBadge,
                                          maxLines: 1,
                                          softWrap: false,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AccentTextTheme.of(context),
                                          ),
                                        )
                                      : null,
                                  trailing: widget.dockedMode
                                      ? null
                                      : rowActions,
                                  onTap: () {
                                    setState(() {
                                      if (_isSelectionMode) {
                                        if (layer.type != _selectionBaseType) {
                                          return;
                                        }
                                        if (_selectedIds.contains(layer.id)) {
                                          _selectedIds.remove(layer.id);
                                          if (_selectedIds.isEmpty) {
                                            _isSelectionMode = false;
                                            _selectionBaseType = null;
                                          }
                                        } else {
                                          _selectedIds.add(layer.id);
                                        }
                                      } else {
                                        _selectedIndex = index;
                                        _selectedFolderId =
                                            layer.type == model.LayerType.folder
                                            ? layer.id
                                            : null;
                                      }
                                    });
                                    if (!_isSelectionMode &&
                                        layer.type == model.LayerType.text &&
                                        widget.onEditTextLayer != null) {
                                      widget.onEditTextLayer!(layer);
                                    }
                                    // フォルダ・ヌル行は描画対象になり得ないため、実際の描画先
                                    // レイヤーの切り替え通知からは除外する（グループ化用の
                                    // 見出し行としての選択ハイライトのみ）。
                                    if (!_isSelectionMode &&
                                        layer.type != model.LayerType.folder &&
                                        layer.type !=
                                            model.LayerType.nullObject) {
                                      widget.onLayerSelected?.call(layer.id);
                                    }
                                  },
                                  onLongPress: () => setState(() {
                                    if (!_isSelectionMode) {
                                      _isSelectionMode = true;
                                      _selectionBaseType = layer.type;
                                      _selectedIds.add(layer.id);
                                    }
                                  }),
                                ),
                                if (isClipped || isClipBase)
                                  Positioned(
                                    left: depth.clamp(0, 4) * 12.0,
                                    top: 0,
                                    bottom: 0,
                                    width: 10,
                                    child: IgnorePointer(
                                      child: CustomPaint(
                                        key: ValueKey(
                                          isClipped
                                              ? 'layerRowClippingBar_${layer.id}'
                                              : 'layerRowClippingBase_${layer.id}',
                                        ),
                                        painter: _ClippingBracketPainter(
                                          color: AccentTextTheme.of(context),
                                          // 大元が一覧の外（検索・折り畳み）
                                          // のときも線は途切れさせない。
                                          isBase:
                                              isClipBase ||
                                              (isClipped && !clipHasBase),
                                          isGroupTop: isClipGroupTop,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ).clipListInk();
                  },
                ),
              ),
              ...footer,
            ],
          );
        },
      ),
    );
    return widget.dockedMode ? panel : MenuSurface(child: panel);
  }

  /// Height of the pinned 「選択レイヤー」 row (plus its divider), or 0 when
  /// the canvas does not show it. The row's name wraps instead of being cut
  /// ([_selectionLayerRow]), so in a narrow dock at large text it grows by
  /// one line (12px x text scale x [kHeadingLineHeight], 33.6px at x2.0)
  /// per wrapped line. Measure it with the real name and width so the
  /// short-panel decision counts it; one spare line covers
  /// [wordsText]'s keep-together chunks breaking a line earlier than a
  /// plain [Text] would.
  double _selectionLayerRowHeight(BuildContext context, double maxWidth) {
    if (widget.onSelectSelectionLayer == null) return 0;
    final scaler = MediaQuery.textScalerOf(context);
    // Title slot: panel width minus the row's fixed parts (the leading
    // mark and thumbnail, and the reset/invert buttons at the right).
    final titleWidth =
        (maxWidth - (66 + _controlExtent + _rowControlExtent * 2)).clamp(
          0.0,
          double.infinity,
        );
    final painter = TextPainter(
      text: TextSpan(
        text: AppLocalizations.of(context)!.layerPanelSelectionLayerName,
        style: localizedHeadingStyle(
          context,
          const TextStyle(fontSize: 12, height: kHeadingLineHeight),
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout(maxWidth: titleWidth);
    final lineHeight = scaler.scale(12) * kHeadingLineHeight;
    final textHeight = painter.height + lineHeight;
    // Keep phone targets comfortably tall; the desktop dock uses the
    // compact list rhythm and shorter icon targets.
    final minimum = widget.dockedMode ? 30.0 : 48.0;
    return math.max(minimum, textHeight + (widget.dockedMode ? 2 : 8)) + 1;
  }

  /// One of the two buttons at the right of the 「選択レイヤー」 row
  /// (「選択範囲をリセット」・「選択範囲を反転」). The name is the tooltip
  /// (hover on PC, long-press on the phone) and the semantics label. A
  /// disabled button still takes the tap, so pressing it does not choose
  /// the row underneath.
  Widget _selectionLayerActionButton({
    required BuildContext context,
    required String keyName,
    required String tooltip,
    required IconData icon,
    required bool enabled,
    required VoidCallback? onPressed,
  }) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      onTap: enabled ? onPressed : null,
      child: GestureDetector(
        key: ValueKey(keyName),
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onPressed : () {},
        child: _RowActionTarget(
          extent: _rowControlExtent,
          child: Icon(
            icon,
            size: widget.dockedMode ? 16 : 18,
            color: enabled
                ? IconTheme.of(context).color
                : selectedRowInk(
                    context,
                    selected: widget.selectionLayerActive,
                    usual: Theme.of(context).disabledColor,
                    disabled: true,
                  ),
          ),
        ),
      ),
    ),
  );

  /// The 「選択レイヤー」 row: chosen with a tap; the thumbnail shows the
  /// selection on the paper. At the right, 「選択範囲をリセット」 (ends the
  /// selection and goes back to drawing on the layer) and
  /// 「選択範囲を反転」 sit as direct buttons instead of a ︙ menu (the
  /// owner's request, 2026-12-18; the same row in the PC dock and the
  /// phone's PC UI).
  Widget _selectionLayerRow(BuildContext context, int canvasBackground) {
    final l10n = AppLocalizations.of(context)!;
    final tiles = context.read<ProjectService>().tileManagerOf(
      widget.projectId,
    );
    final hasSelection = widget.selectionMask != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ListTile(
        key: const ValueKey('layerPanelSelectionLayer'),
        selected: widget.selectionLayerActive,
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 6),
        horizontalTitleGap: 6,
        minLeadingWidth: 0,
        minVerticalPadding: widget.dockedMode ? 1 : 4,
        minTileHeight: widget.dockedMode ? 28 : null,
        // 名前の始まりを描くレイヤーの行（目・種別の印12＋4・絵24）に
        // そろえる。
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: _controlExtent,
              height: _controlExtent,
              child: Center(
                child: Icon(
                  Icons.highlight_alt,
                  size: widget.dockedMode ? 16 : 18,
                ),
              ),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 24,
              height: 24,
              child: CustomPaint(
                painter: _SelectionMaskThumbnailPainter(
                  mask: widget.selectionMask,
                  canvasWidth: tiles.canvasWidth,
                  canvasHeight: tiles.canvasHeight,
                  paper: Color(canvasBackground),
                ),
              ),
            ),
          ],
        ),
        // The row's own name (not a name the user gave): wraps to a second
        // line instead of being cut.
        title: wordsText(
          context,
          l10n.layerPanelSelectionLayerName,
          style: localizedHeadingStyle(
            context,
            const TextStyle(fontSize: 12, height: kHeadingLineHeight),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _selectionLayerActionButton(
              context: context,
              keyName: 'selectionLayerReset',
              tooltip: l10n.layerPanelSelectionReset,
              icon: Icons.deselect,
              enabled:
                  widget.onResetSelection != null &&
                  (hasSelection || widget.selectionLayerActive),
              onPressed: widget.onResetSelection,
            ),
            _selectionLayerActionButton(
              context: context,
              keyName: 'selectionLayerInvert',
              tooltip: l10n.canvasInvertSelectionTooltip,
              icon: Icons.invert_colors_outlined,
              enabled: widget.onInvertSelection != null && hasSelection,
              onPressed: widget.onInvertSelection,
            ),
          ],
        ),
        onTap: widget.onSelectSelectionLayer,
      ),
    );
  }

  /// 「描画内容をクリア」：今のコマのこのレイヤーの絵を消す（選択範囲が
  /// あればその中だけ）。1手で取り消せる。
  void _clearLayer(BuildContext context, model.Layer layer) {
    try {
      context.read<ProjectService>().clearLayerPixels(
        projectId: widget.projectId,
        sceneId: widget.sceneId,
        frameIndex: widget.frameIndex,
        layerId: layer.id,
        selection: widget.selectionMask,
      );
    } on LayerLockedException catch (e) {
      showLayerLockedNotice(context, clearOpacity: e.opacity);
      return;
    }
    setState(
      () => _thumbRevision[layer.id] = (_thumbRevision[layer.id] ?? 0) + 1,
    );
  }

  /// 「描画内容をクリア」の確認：破壊的操作なので、消す前に確かめる。
  /// 選択範囲があればその中だけ、共通レイヤーは表示されるすべての
  /// フレームで消えることを文面で伝える。ロック中は確認を出さず、
  /// これまで通りロックの知らせを出す。
  Future<void> _confirmClearLayer(
    BuildContext context,
    model.Layer layer,
  ) async {
    if (layer.isLocked || layer.opacityLocked) {
      showLayerLockedNotice(
        context,
        clearOpacity: !layer.isLocked && layer.opacityLocked,
      );
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final isCommon = layer.type == model.LayerType.common;
    final body = widget.selectionMask != null
        ? isCommon
              ? '${l10n.layerPanelClearConfirmBodyInSelection} '
                    '${l10n.layerPanelClearConfirmCommonNote}'
              : l10n.layerPanelClearConfirmBodyInSelection
        : isCommon
        ? l10n.layerPanelClearConfirmBodyCommon
        : l10n.layerPanelClearConfirmBody;
    final confirmed = await confirmDelete(
      context,
      title: l10n.layerPanelClearConfirmTitle(editingLayerLabel(l10n, layer)),
      message: body,
      confirmLabel: l10n.layerPanelClearPixels,
      confirmKey: const ValueKey('layerClearConfirm'),
    );
    if (!confirmed || !context.mounted) return;
    _clearLayer(context, layer);
  }

  /// The ︙ item 「描画内容をクリア」 for a layer whose picture is drawn.
  Widget _clearLayerTile(
    BuildContext context,
    BuildContext sheet,
    model.Layer layer,
  ) {
    final l10n = AppLocalizations.of(context)!;
    return ListTile(
      key: const ValueKey('layerOptionsClear'),
      leading: const Icon(Icons.layers_clear),
      title: wordsText(context, l10n.layerPanelClearPixels),
      subtitle: widget.selectionMask == null
          ? null
          : wordsText(context, l10n.layerPanelClearPixelsInSelection),
      onTap: () {
        Navigator.pop(sheet);
        _confirmClearLayer(context, layer);
      },
    );
  }

  Future<void> _copyLayerWithGesture(
    BuildContext context,
    model.Layer layer,
  ) async {
    // 非同期の待ちの後に使うものは、待ちの前に取っておく（待ちの後の
    // BuildContextの使用は、Stateのmountedでは守られないため）。
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final projectService = context.read<ProjectService>();
    final copied = await LayerClipboardService.instance.copy(
      projectService: projectService,
      projectId: widget.projectId,
      sceneId: widget.sceneId,
      frameIndex: widget.frameIndex,
      layerId: layer.id,
    );
    if (!mounted) return;
    if (!copied) {
      // コピーできないレイヤー（行が消えた直後など）も無言にしない（監査24）。
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.layerCopyFailedNotice),
          duration: const Duration(seconds: 5),
          persist: false,
        ),
      );
      return;
    }
    final refreshed = _visibleLayers(
      projectService.layersOf(
        widget.projectId,
        widget.sceneId,
        widget.frameIndex,
      ),
    );
    final index = refreshed.indexWhere((item) => item.id == layer.id);
    if (index >= 0) setState(() => _selectedIndex = index);
    // 2本指スワイプは隠し操作のため、コピーしたことを知らせる。
    // 貼り付け方（下スワイプ）もここで伝える。
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.layerCopiedNotice),
        duration: const Duration(seconds: 5),
        persist: false,
      ),
    );
  }

  void _pasteLayerBeforeWithGesture(BuildContext context, model.Layer target) {
    final l10n = AppLocalizations.of(context)!;
    final projectService = context.read<ProjectService>();
    final pasted = LayerClipboardService.instance.pasteBefore(
      projectService: projectService,
      projectId: widget.projectId,
      targetSceneId: widget.sceneId,
      targetFrameIndex: widget.frameIndex,
      beforeLayerId: target.id,
      copyName: (name, taken) =>
          numberedCopyName(AppLocalizations.of(context)!, name, taken),
    );
    if (pasted == null) {
      // 貼り付け元がない（まだ何もコピーしていない等）も無言にしない（監査24）。
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.layerPasteEmptyNotice),
          duration: const Duration(seconds: 5),
          persist: false,
        ),
      );
      return;
    }
    final refreshed = _visibleLayers(
      projectService.layersOf(
        widget.projectId,
        widget.sceneId,
        widget.frameIndex,
      ),
    );
    final index = refreshed.indexWhere((item) => item.id == pasted.id);
    if (index >= 0) setState(() => _selectedIndex = index);
    if (pasted.type != model.LayerType.folder) {
      widget.onLayerSelected?.call(pasted.id);
    }
    // 2本指スワイプは隠し操作のため、貼り付けたことを知らせる。
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)!.layerPastedNotice),
        duration: const Duration(seconds: 5),
        persist: false,
      ),
    );
  }

  Widget _layerTypeIcon(BuildContext context, model.LayerType type) {
    return switch (type) {
      model.LayerType.autoFillLineart => Icon(
        Icons.edit,
        size: 12,
        color: ThemeService.activeColorScheme.tertiary,
      ),
      model.LayerType.autoFill => Icon(
        Icons.palette,
        size: 12,
        color: ThemeService.activeColorScheme.secondary,
      ),
      model.LayerType.common => Icon(
        Icons.link,
        size: 12,
        color: ThemeService.activeAccentText,
      ),
      model.LayerType.folder => Icon(
        Icons.folder,
        size: 12,
        color: ThemeService.activeColorScheme.tertiary,
      ),
      model.LayerType.nullObject => Icon(
        Icons.control_camera,
        size: 12,
        color: ThemeService.activeAccentText,
      ),
      model.LayerType.text => Icon(
        Icons.text_fields,
        size: 12,
        color: ThemeService.activeColorScheme.secondary,
      ),
      model.LayerType.timelineImage => Icon(
        Icons.image,
        size: 12,
        color: ThemeService.activeColorScheme.secondary,
      ),
      model.LayerType.timelineVideo => Icon(
        Icons.videocam,
        size: 12,
        color: ThemeService.activeAccentText,
      ),
      model.LayerType.timelineText => Icon(
        Icons.title,
        size: 12,
        color: ThemeService.activeColorScheme.secondary,
      ),
      model.LayerType.watermark => Icon(
        Icons.branding_watermark,
        size: 12,
        color: ThemeService.activeColorScheme.secondary,
      ),
      // 選択レイヤーは他の種別と異なり、固定の意味色ではなく、ユーザーが
      // カスタマイズできるテーマの選択色を使う。
      model.LayerType.selection => Icon(
        Icons.highlight_alt,
        size: 12,
        color: Theme.of(context).colorScheme.secondary,
      ),
      _ => const SizedBox(width: 12),
    };
  }

  // 結合可能なレイヤー種別（共通レイヤー・フォルダ・タイムライン
  // 素材は結合不可）。
  static const _mergeableLayerTypesForPanel = {
    model.LayerType.normal,
    model.LayerType.autoFillLineart,
    model.LayerType.autoFill,
  };

  /// このレイヤーのすぐ下にある結合可能なレイヤーを探す（フラット表示上の
  /// 直後の要素。フォルダ・共通レイヤー等は対象外）。見つからなければnull。
  model.Layer? _layerBelow(model.Layer layer, List<model.Layer> layers) {
    if (!_mergeableLayerTypesForPanel.contains(layer.type)) return null;
    final idx = layers.indexWhere((l) => l.id == layer.id);
    if (idx < 0 || idx + 1 >= layers.length) return null;
    final below = layers[idx + 1];
    return below.parentFolderId == layer.parentFolderId &&
            _mergeableLayerTypesForPanel.contains(below.type)
        ? below
        : null;
  }

  /// このレイヤーとすぐ下のレイヤーをワンタップで結合する。
  /// ロックしたレイヤーは結合しない（ロックは編集を禁じる）。
  void _showLockedNotice(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)!.canvasLayerLockedNotice),
      ),
    );
  }

  Future<void> _mergeWithLayerBelow(
    BuildContext context,
    model.Layer layer,
    List<model.Layer> layers,
  ) async {
    final below = _layerBelow(layer, layers);
    if (below == null) return;
    if (layer.isLocked || below.isLocked) {
      _showLockedNotice(context);
      return;
    }
    await context.read<ProjectService>().mergeLayers(
      projectId: widget.projectId,
      sceneId: widget.sceneId,
      frameIndex: widget.frameIndex,
      layerIds: [layer.id, below.id],
    );
    if (!mounted) return;
    setState(() => _selectedIndex = 0);
  }

  /// 複数選択モードで選択中のレイヤーを一括で表示・非表示にする
  /// （タスク#147：複数選択時の全表示・全非表示ボタン）。
  void _setVisibilityForSelected(
    BuildContext context,
    List<model.Layer> layers,
    bool visible,
  ) {
    final projectService = context.read<ProjectService>();
    for (final layer in layers) {
      if (!_selectedIds.contains(layer.id) || layer.isVisible == visible) {
        continue;
      }
      projectService.updateLayer(
        projectId: widget.projectId,
        sceneId: widget.sceneId,
        frameIndex: widget.frameIndex,
        layer: layer.copyWith(isVisible: visible),
      );
    }
  }

  /// 表示中（isVisible）の結合可能なレイヤーを全てワンタップで結合する。
  Future<void> _mergeAllVisibleLayers(
    BuildContext context,
    List<model.Layer> layers,
  ) async {
    final ids = layers
        .where(
          (l) => l.isVisible && _mergeableLayerTypesForPanel.contains(l.type),
        )
        .map((l) => l.id)
        .toList();
    if (ids.length < 2) return;
    if (layers.any((l) => ids.contains(l.id) && l.isLocked)) {
      _showLockedNotice(context);
      return;
    }
    await context.read<ProjectService>().mergeLayers(
      projectId: widget.projectId,
      sceneId: widget.sceneId,
      frameIndex: widget.frameIndex,
      layerIds: ids,
    );
    if (!mounted) return;
    setState(() => _selectedIndex = 0);
  }

  /// 選択中の複数レイヤーをグループ化する（複数レイヤーを1つのキーフレームで
  /// まとめて動かす機能）。名前を入力後、すぐにグループのキーフレーム編集
  /// シートを開き、そのまま動きを設定できるようにする。
  void _showCreateGroupDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final nameCtrl = TextEditingController(
      text: l10n.layerPanelGroupDefaultName,
    );
    showDialog(
      context: context,
      builder: (ctx) => DisposeOnUnmount(
        controller: nameCtrl,
        builder: (ctx) => AlertDialog(
          insetPadding: typingDialogInsetPadding(ctx),
          title: wordsText(context, l10n.layerPanelGroupTooltip),
          content: TextField(controller: nameCtrl, autofocus: true),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () {
                final ids = _selectedIds.toList();
                final name = nameCtrl.text.trim().isEmpty
                    ? l10n.layerPanelGroupDefaultName
                    : nameCtrl.text.trim();
                final group = context.read<ProjectService>().addLayerGroup(
                  widget.projectId,
                  widget.sceneId,
                  name,
                  ids,
                );
                Navigator.pop(ctx);
                setState(() {
                  _selectedIds.clear();
                  _isSelectionMode = false;
                  _selectionBaseType = null;
                });
                final tm = context.read<ProjectService>().tileManagerOf(
                  widget.projectId,
                );
                showLayerGroupKeyframeSheet(
                  context,
                  projects: context.read<ProjectService>(),
                  projectId: widget.projectId,
                  sceneId: widget.sceneId,
                  groupId: group.id,
                  groupName: group.name,
                  initialKeyframes: group.keyframes,
                  currentFrame: widget.frameIndex,
                  totalFrames:
                      context
                          .read<ProjectService>()
                          .sceneOf(widget.projectId, widget.sceneId)
                          ?.frames
                          .length ??
                      1,
                  canvasWidth: tm.canvasWidth,
                  canvasHeight: tm.canvasHeight,
                  onChanged: (kfs) =>
                      context.read<ProjectService>().updateLayerGroup(
                        widget.projectId,
                        widget.sceneId,
                        group.copyWith(keyframes: kfs),
                      ),
                );
              },
              child: Text(l10n.commonAdd),
            ),
          ],
        ),
      ),
    );
  }

  bool _isTimelineMaterial(model.LayerType type) =>
      type == model.LayerType.timelineImage ||
      type == model.LayerType.timelineVideo ||
      type == model.LayerType.timelineText ||
      type == model.LayerType.watermark;

  /// [layer]を各レイヤー行のゴミ箱アイコンから単体削除できるかどうか
  /// （最後の1枚の通常レイヤーは削除不可、という既存の制約を踏襲）。
  bool _canDeleteLayerRow(model.Layer layer, List<model.Layer> layers) {
    if (layer.type == model.LayerType.normal) {
      return layers.where((l) => l.type == model.LayerType.normal).length > 1;
    }
    return true;
  }

  /// 各レイヤー行のゴミ箱アイコンからの単体削除（三点メニュー・
  /// ゴミ箱は各レイヤーの右側に配置）。タイムライン素材は既存通り確認ダイアログ
  /// を経由し、共通レイヤーは表示範囲のトリミング（タスク#148）、
  /// それ以外は即時削除する。
  Future<void> _deleteLayerRow(
    BuildContext context,
    model.Layer layer,
    List<model.Layer> layers,
  ) async {
    if (_isTimelineMaterial(layer.type)) {
      _showTimelineDeleteConfirm(context, layer);
      return;
    }
    if (layer.type == model.LayerType.common) {
      _showCommonDeleteDialog(context, layer, thisFrameOnly: true);
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    if (!await confirmDelete(
      context,
      message: l10n.layerPanelDeleteConfirmTitle(
        editingLayerLabel(l10n, layer),
      ),
    )) {
      return;
    }
    if (!context.mounted) return;
    context.read<ProjectService>().removeLayer(
      projectId: widget.projectId,
      sceneId: widget.sceneId,
      frameIndex: widget.frameIndex,
      layerId: layer.id,
    );
    setState(() {
      if (_selectedIndex >= layers.length - 1) {
        _selectedIndex = layers.length - 2;
      }
      if (_selectedIndex < 0) _selectedIndex = 0;
    });
  }

  /// Deleting a common layer: from every frame, or (the box ticked) from
  /// this frame only (the owner's choice, 2026-11-27). The row's bin starts
  /// with the box ticked, as it used to delete from this frame; the menu's
  /// "Delete" starts with it clear.
  void _showCommonDeleteDialog(
    BuildContext context,
    model.Layer layer, {
    required bool thisFrameOnly,
  }) {
    final l10n = AppLocalizations.of(context)!;
    var onlyHere = thisFrameOnly;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          insetPadding: dialogInsetPadding(ctx),
          title: Text(
            l10n.layerPanelDeleteConfirmTitle(editingLayerLabel(l10n, layer)),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!onlyHere) messageText(l10n.layerPanelDeleteConfirmBody),
              CheckboxListTile(
                key: const ValueKey('commonDeleteThisFrameOnly'),
                contentPadding: EdgeInsets.zero,
                value: onlyHere,
                onChanged: (v) => setDialog(() => onlyHere = v ?? false),
                title: Text(
                  l10n.layerCommonDeleteThisFrameOnly(widget.frameIndex + 1),
                ),
                subtitle: messageText(l10n.layerCommonDeleteThisFrameOnlyDesc),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const ValueKey('commonDeleteConfirm'),
              style: warningFilledButtonStyle(ctx),
              onPressed: () {
                Navigator.pop(ctx);
                if (onlyHere) {
                  _removeCommonFromThisFrame(layer);
                } else {
                  context.read<ProjectService>().removeLayer(
                    projectId: widget.projectId,
                    sceneId: widget.sceneId,
                    frameIndex: widget.frameIndex,
                    layerId: layer.id,
                  );
                }
                setState(() => _selectedIndex = 0);
              },
              child: Text(l10n.commonDelete),
            ),
          ],
        ),
      ),
    );
  }

  /// Takes a common layer out of this frame. At either end of a frame range
  /// the range gets one frame shorter (the timeline's bar shortens with it);
  /// in the middle, or for a layer over whole scenes, the frame alone drops
  /// it. A range of one frame deletes the layer.
  void _removeCommonFromThisFrame(model.Layer layer) {
    final projects = context.read<ProjectService>();
    final range = _effectiveCommonRange(layer);
    final current = widget.frameIndex;
    if (layer.rangeMode == model.LayerRangeMode.frameRange) {
      if (range.start >= range.end) {
        projects.removeLayer(
          projectId: widget.projectId,
          sceneId: widget.sceneId,
          frameIndex: widget.frameIndex,
          layerId: layer.id,
        );
        return;
      }
      final trimmed = model.trimCommonLayerRange(
        start: range.start,
        end: range.end,
        frameIndex: current,
      );
      if (trimmed != null) {
        projects.updateLayer(
          projectId: widget.projectId,
          sceneId: widget.sceneId,
          frameIndex: widget.frameIndex,
          layer: layer.copyWith(
            rangeStart: trimmed.start + 1,
            rangeEnd: trimmed.end + 1,
            rangeSceneId: null,
          ),
        );
        return;
      }
    }
    projects.hideCommonLayerInFrame(
      projectId: widget.projectId,
      sceneId: widget.sceneId,
      frameIndex: current,
      layerId: layer.id,
    );
  }

  /// Duplicating a common layer: as another common layer (every frame), or
  /// (the box ticked) as a normal layer in this frame only (the owner's
  /// choice, 2026-11-27).
  void _showCommonDuplicateDialog(BuildContext context, model.Layer layer) {
    final l10n = AppLocalizations.of(context)!;
    var onlyHere = false;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          insetPadding: dialogInsetPadding(ctx),
          title: wordsText(context, l10n.themeDuplicateAction),
          content: CheckboxListTile(
            key: const ValueKey('commonDuplicateThisFrameOnly'),
            contentPadding: EdgeInsets.zero,
            value: onlyHere,
            onChanged: (v) => setDialog(() => onlyHere = v ?? false),
            title: Text(
              l10n.layerCommonDuplicateThisFrameOnly(widget.frameIndex + 1),
            ),
            subtitle: messageText(l10n.layerCommonDuplicateThisFrameOnlyDesc),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const ValueKey('commonDuplicateConfirm'),
              onPressed: () {
                Navigator.pop(ctx);
                _duplicateCommonLayer(context, layer, thisFrameOnly: onlyHere);
              },
              child: Text(l10n.themeDuplicateAction),
            ),
          ],
        ),
      ),
    );
  }

  void _duplicateCommonLayer(
    BuildContext context,
    model.Layer layer, {
    required bool thisFrameOnly,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final projects = context.read<ProjectService>();
    final projectId = widget.projectId;
    if (thisFrameOnly) {
      projects.duplicateCommonIntoFrame(
        projectId: projectId,
        sceneId: widget.sceneId,
        frameIndex: widget.frameIndex,
        layerId: layer.id,
        name: numberedEditorCopyName(l10n, editingLayerLabel(l10n, layer), {
          for (final other in projects.layersOf(
            projectId,
            widget.sceneId,
            widget.frameIndex,
          ))
            editingLayerLabel(l10n, other),
        }),
      );
      return;
    }
    final home = projects.homeOf(projectId, layer.id);
    final sceneId = home?.sceneId ?? widget.sceneId;
    final frameIndex = home?.frameIndex ?? widget.frameIndex;
    final name = numberedEditorCopyName(l10n, editingLayerLabel(l10n, layer), {
      for (final other in projects.layersOf(projectId, sceneId, frameIndex))
        editingLayerLabel(l10n, other),
      for (final entry in projects.commonLayersOf(projectId))
        editingLayerLabel(l10n, entry.layer),
    });
    projects.editTimeline(projectId, 'Duplicate layer', () {
      projects.duplicateLayer(
        projectId: projectId,
        sceneId: sceneId,
        frameIndex: frameIndex,
        layerId: layer.id,
        nameOverride: name,
      );
    });
  }

  void _showTimelineDeleteConfirm(BuildContext context, model.Layer layer) {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          l10n.layerPanelDeleteConfirmTitle(editingLayerLabel(l10n, layer)),
        ),
        content: messageText(l10n.layerPanelDeleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: warningFilledButtonStyle(ctx),
            onPressed: () {
              Navigator.pop(ctx);
              context.read<ProjectService>().removeLayer(
                projectId: widget.projectId,
                sceneId: widget.sceneId,
                frameIndex: widget.frameIndex,
                layerId: layer.id,
              );
              setState(() => _selectedIndex = 0);
            },
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
  }

  /// 共通レイヤーの実際の表示範囲（現在のシーン内、0始まり）を計算する。
  /// timeline_screen.dartの_buildCommonLayerTrackと同じロジック
  /// （タスク#148：フレーム内削除での長さ変更のために、フレームパネル側
  /// でも同じ計算が必要になったため複製）。
  ({int start, int end}) _effectiveCommonRange(model.Layer layer) {
    final total = context.read<ProjectService>().frameCount(
      widget.projectId,
      widget.sceneId,
    );
    switch (layer.rangeMode) {
      case model.LayerRangeMode.allFrames:
      case model.LayerRangeMode.currentScene:
      case model.LayerRangeMode.sceneRange:
        return (start: 0, end: (total - 1).clamp(0, total - 1));
      case model.LayerRangeMode.frameRange:
        final start = ((layer.rangeStart ?? 1) - 1).clamp(0, total - 1);
        final end = ((layer.rangeEnd ?? start + 1) - 1).clamp(start, total - 1);
        return (start: start, end: end);
    }
  }

  /// 共通レイヤーの表示範囲を「リンクアイコン 名前（開始〜終了）」の形式で要約する
  String _rangeSummary(AppLocalizations l10n, model.Layer layer) {
    switch (layer.rangeMode) {
      case model.LayerRangeMode.allFrames:
        return l10n.layerPanelRangeAllFrames;
      case model.LayerRangeMode.currentScene:
        return l10n.layerPanelRangeCurrentScene;
      case model.LayerRangeMode.sceneRange:
        if (layer.rangeSceneId == null) {
          return l10n.layerPanelRangeSceneSpecified;
        }
        final scenes = context.read<ProjectService>().scenesOf(
          widget.projectId,
        );
        final scene = scenes
            .where((s) => s.id == layer.rangeSceneId)
            .firstOrNull;
        return scene != null
            ? sceneLabel(l10n, scene)
            : l10n.layerPanelRangeSceneSpecified;
      case model.LayerRangeMode.frameRange:
        final s = layer.rangeStart ?? 1;
        final e = layer.rangeEnd ?? s;
        return l10n.layerPanelRangeFrameSpan(s, e);
    }
  }

  void _showTimelineLayerMenu(
    BuildContext context,
    model.Layer layer, {
    VoidCallback? onMergeDown,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final isCommon = layer.type == model.LayerType.common;
    final isLineart = layer.type == model.LayerType.autoFillLineart;
    // 対応する線画レイヤーを持たない自動塗りレイヤー（線画レイヤーを
    // 削除した後に残った状態）かどうかを判定する。
    final allLayers = context.read<ProjectService>().layersOf(
      widget.projectId,
      widget.sceneId,
      widget.frameIndex,
    );
    final isOrphanedAutofill = isOrphanedAutofillLayer(allLayers, layer);
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ScrollableSheetBody(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                editingLayerLabel(l10n, layer),
                style: localizedHeadingStyle(
                  context,
                  const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
            if (!isLineart)
              ListTile(
                leading: const Icon(Icons.tune),
                title: Text(
                  isCommon
                      ? l10n.layerPanelMenuFrameRangeChange
                      : l10n.layerPanelMenuRangeChange,
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _showRangeChangeDialog(context, layer);
                },
              ),
            if (isLineart)
              ListTile(
                key: const ValueKey('layerMenuPartAssign'),
                leading: const Icon(Icons.category),
                title: wordsText(context, l10n.layerPanelMenuPartAssign),
                onTap: () {
                  Navigator.pop(ctx);
                  _showPartAssignDialog(context, layer);
                },
              ),
            if (isCommon || isLineart) _clearLayerTile(context, ctx, layer),
            // そのレイヤーの不透明なピクセルからキャンバスの選択範囲を作る
            // （タイルに実ピクセルを持つレイヤーだけ。所有者の決定、2026-12-07）。
            // 絵のない所は選択範囲に入らない。絵が何も無ければ選択範囲は空になる。
            if (widget.onSelectionFromLayer != null &&
                pixelLayerTypes.contains(layer.type))
              ListTile(
                key: const ValueKey('layerMenuSelectionFromLayer'),
                leading: const Icon(Icons.highlight_alt),
                title: wordsText(
                  context,
                  l10n.layerPanelMenuSelectionFromLayer,
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.onSelectionFromLayer!(layer.id);
                },
              ),
            if (isLineart)
              ListTile(
                leading: const Icon(Icons.auto_fix_high),
                title: wordsText(context, l10n.layerPanelMenuRunAutofill),
                onTap: () {
                  Navigator.pop(ctx);
                  _showAutofillDialog(context, layer, isLineartLayer: true);
                },
              ),
            // 線画レイヤーを削除して残った孤立した自動塗りレイヤー：
            // 領域再判定はできないため、不透明度ロック＋最新色での塗りつぶしのみ実行
            if (isOrphanedAutofill)
              ListTile(
                leading: const Icon(Icons.format_color_fill),
                title: wordsText(context, l10n.layerPanelMenuOrphanFill),
                subtitle: wordsText(
                  context,
                  l10n.layerPanelMenuOrphanFillSubtitle,
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _runOrphanedAutofill(context, layer);
                },
              ),
            if (!isCommon && !isLineart)
              ListTile(
                leading: const Icon(Icons.swap_horiz),
                title: wordsText(context, l10n.layerPanelMenuReplaceMaterial),
                onTap: () {
                  Navigator.pop(ctx);
                  _replaceMaterial(context, layer);
                },
              ),
            if (isCommon)
              ListTile(
                key: const ValueKey('commonLayerDuplicate'),
                leading: const Icon(Icons.copy),
                title: wordsText(context, l10n.themeDuplicateAction),
                onTap: () {
                  Navigator.pop(ctx);
                  _showCommonDuplicateDialog(context, layer);
                },
              ),
            if (isCommon)
              ListTile(
                leading: const Icon(Icons.edit),
                title: wordsText(context, l10n.commonRename),
                onTap: () {
                  Navigator.pop(ctx);
                  _showRenameDialog(context, layer);
                },
              ),
            // A common layer's keyframes, here as well as on the timeline
            // (the owner's choice, 2026-11-27). They count this scene's
            // frames, as when the layer is drawn.
            if (isCommon)
              ListTile(
                key: const ValueKey('commonLayerKeyframes'),
                leading: const Icon(Icons.animation_outlined),
                title: wordsText(context, l10n.layerPanelKeyframeLabel),
                trailing: layer.keyframes.isEmpty
                    ? null
                    : Icon(
                        Icons.diamond,
                        size: 14,
                        color: AccentTextTheme.of(context),
                      ),
                onTap: () {
                  Navigator.pop(ctx);
                  final projects = context.read<ProjectService>();
                  final tm = projects.tileManagerOf(widget.projectId);
                  showLayerKeyframeSheet(
                    context,
                    layer: layer,
                    projects: projects,
                    projectId: widget.projectId,
                    sceneId: widget.sceneId,
                    currentFrame: widget.frameIndex,
                    totalFrames: projects.frameCount(
                      widget.projectId,
                      widget.sceneId,
                    ),
                    canvasWidth: tm.canvasWidth,
                    canvasHeight: tm.canvasHeight,
                    onChanged: (keyframes) {
                      // The layer as stored at its home frame.
                      final home = projects.homeOf(widget.projectId, layer.id);
                      final latest = projects
                          .storedLayersOf(
                            widget.projectId,
                            home?.sceneId ?? widget.sceneId,
                            home?.frameIndex ?? widget.frameIndex,
                          )
                          .where((l) => l.id == layer.id)
                          .firstOrNull;
                      if (latest == null) return;
                      projects.updateLayer(
                        projectId: widget.projectId,
                        sceneId: widget.sceneId,
                        frameIndex: widget.frameIndex,
                        layer: latest.copyWith(keyframes: keyframes),
                      );
                    },
                  );
                },
              ),
            if (onMergeDown != null)
              ListTile(
                leading: const MergeDownLayerIcon(),
                title: wordsText(context, l10n.layerPanelMergeDownTooltip),
                onTap: () {
                  Navigator.pop(ctx);
                  onMergeDown();
                },
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: wordsText(context, l10n.commonDelete),
              onTap: () {
                Navigator.pop(ctx);
                if (isCommon) {
                  _showCommonDeleteDialog(context, layer, thisFrameOnly: false);
                } else {
                  _showTimelineDeleteConfirm(context, layer);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 名前の変更：空白だけの名前は確定させず、前後の空白を除き、Enterでも
  /// 確定する（NameEntryDialog。以前は自前の欄で、空白だけの名前が通って
  /// 名前が消え、Enterでは何も起きなかった）。
  void _showRenameDialog(BuildContext context, model.Layer layer) {
    final l10n = AppLocalizations.of(context)!;
    final projects = context.read<ProjectService>();
    showDialog<void>(
      context: context,
      builder: (_) => NameEntryDialog(
        title: l10n.commonRename,
        confirmLabel: l10n.commonChange,
        cancelLabel: l10n.commonCancel,
        initialName: editingLayerLabel(l10n, layer),
        onSubmit: (name) async => projects.updateLayer(
          projectId: widget.projectId,
          sceneId: widget.sceneId,
          frameIndex: widget.frameIndex,
          layer: layer.copyWith(name: name),
        ),
      ),
    );
  }

  /// 表示範囲設定ダイアログ（共通レイヤー・タイムライン素材レイヤー）。
  /// 既存レイヤーの変更（[onConfirm]省略時はupdateLayerを直接呼ぶ）・新規作成時の
  /// 設定（[onConfirm]を渡すとその関数へ結果を渡すのみで自動更新しない）の両方に使う。
  void _showRangeChangeDialog(
    BuildContext context,
    model.Layer layer, {
    String? title,
    String? confirmLabel,
    void Function(
      model.LayerRangeMode mode,
      int start,
      int end,
      String? rangeSceneId,
    )?
    onConfirm,
  }) {
    final ps = context.read<ProjectService>();
    final homeSceneId =
        ps.homeOf(widget.projectId, layer.id)?.sceneId ?? widget.sceneId;
    showDialog<void>(
      context: context,
      builder: (_) => LayerRangeDialog(
        layer: layer,
        homeSceneId: homeSceneId,
        totalFrames: ps.frameCount(widget.projectId, homeSceneId),
        scenes: ps.scenesOf(widget.projectId),
        title: title,
        confirmLabel: confirmLabel,
        onConfirm:
            onConfirm ??
            (mode, start, end, rangeSceneId) {
              ps.updateLayer(
                projectId: widget.projectId,
                sceneId: widget.sceneId,
                frameIndex: widget.frameIndex,
                layer: layer.copyWith(
                  rangeMode: mode,
                  rangeStart: start,
                  rangeEnd: end,
                  rangeSceneId: rangeSceneId,
                ),
              );
            },
      ),
    );
  }

  void _showAddLayerMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ScrollableSheetBody(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.layers),
              title: wordsText(context, l10n.layerPanelMenuNormalLayer),
              onTap: () {
                Navigator.pop(ctx);
                _addLayer(
                  context,
                  model.LayerType.normal,
                  (n) => l10n.layerPanelDefaultLayerName(n),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.link, color: ThemeService.activeAccentText),
              title: wordsText(context, l10n.layerPanelMenuCommonLayer),
              onTap: () {
                Navigator.pop(ctx);
                _addCommonLayer(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.folder),
              title: wordsText(context, l10n.creativePanelFolderButton),
              onTap: () {
                Navigator.pop(ctx);
                _addLayer(
                  context,
                  model.LayerType.folder,
                  (n) => l10n.layerPanelDefaultFolderName(n),
                );
              },
            ),
            Divider(),
            ListTile(
              leading: Icon(
                Icons.edit,
                color: ThemeService.activeColorScheme.tertiary,
              ),
              title: wordsText(context, l10n.layerPanelMenuLineartLayer),
              onTap: () {
                Navigator.pop(ctx);
                _addAutofillLayer(context, model.LayerType.autoFillLineart);
              },
            ),
            ListTile(
              leading: Icon(
                Icons.palette,
                color: ThemeService.activeColorScheme.secondary,
              ),
              title: wordsText(context, l10n.layerPanelMenuAutofillLayer),
              onTap: () {
                Navigator.pop(ctx);
                _addAutofillLayer(context, model.LayerType.autoFill);
              },
            ),
            Divider(),
            ListTile(
              key: const ValueKey('layerPanelAddNullLayer'),
              leading: Icon(
                Icons.control_camera,
                color: ThemeService.activeAccentText,
              ),
              title: wordsText(context, l10n.layerPanelMenuNullLayer),
              onTap: () {
                Navigator.pop(ctx);
                _addLayer(
                  context,
                  model.LayerType.nullObject,
                  (n) => l10n.layerPanelDefaultNullName(n),
                );
              },
            ),
            // テキストレイヤーはテキストツールからキャンバスタップで自動生成するため追加しない
          ],
        ),
      ),
    );
  }

  /// 自動塗り用線画レイヤー・自動塗りレイヤーを、塗るパーツを選んでから
  /// 追加する（所有者の依頼、2026-12-06「どの自動塗り設定のどのパーツにするか
  /// 選択できるように」。以前はパーツの無いレイヤーができ、自動塗りが0件で
  /// 終わった）。選ぶ前に閉じたら何も足さない。
  Future<void> _addAutofillLayer(
    BuildContext context,
    model.LayerType type,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final choice = await _pickAutofillPart(context, offerNoPart: true);
    if (choice == null || !context.mounted) return;
    final part = choice.part;
    final lineart = type == model.LayerType.autoFillLineart;
    _addLayer(context, type, (n) {
      if (part == null) {
        return lineart
            ? l10n.layerPanelDefaultLineartName(n)
            : l10n.layerPanelDefaultAutofillName(n);
      }
      final name = part.displayName(l10n);
      return lineart
          ? l10n.layerPanelAutofillLineartLayerName(name)
          : l10n.layerPanelAutofillFillLayerName(name);
    }, partId: part?.id);
  }

  /// 塗るパーツを選ぶシート。作品で使う設定に絞り込んでいれば、その設定の
  /// パーツだけを並べる。設定が1つも無いときは自動塗り設定の画面へ進む道と、
  /// [offerNoPart]ならパーツなしで足す道を出す。閉じたらnull。
  Future<_AutofillPartChoice?> _pickAutofillPart(
    BuildContext context, {
    String? selectedPartId,
    bool offerNoPart = false,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final allPresets = context.read<AutofillPresetService>().presets;
    final project = context
        .read<ProjectService>()
        .projects
        .where((p) => p.id == widget.projectId)
        .firstOrNull;
    final withParts = allPresets
        .where((preset) => preset.parts.isNotEmpty)
        .toList();
    final chosen = enabledAutofillPresets(
      withParts,
      project?.enabledAutofillPresetIds,
    );
    // 作品の絞り込みに残る設定が無ければ、全部の設定から選べるようにする
    // （設定はあるのに「設定がありません」と出さない）。
    final presets = chosen.isEmpty ? withParts : chosen;
    return showTallSheet<_AutofillPartChoice>(
      context: context,
      title: l10n.layerPanelAutofillPickPartTitle,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        if (presets.isEmpty) {
          return Padding(
            key: const ValueKey('autofillPartPickerEmpty'),
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const EmptyStateIcon(icon: Icons.palette_outlined),
                const SizedBox(height: 12),
                emptyStateText(ctx, l10n.autofillPresetEmpty),
                const SizedBox(height: 4),
                emptyStateText(
                  ctx,
                  l10n.layerPanelAutofillPickPartEmptyHint,
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const ValueKey('autofillPartPickerOpenPresets'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    context.push('/autofill-presets');
                  },
                  child: wordsText(ctx, l10n.layerPanelAutofillOpenPresets),
                ),
                if (offerNoPart) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    key: const ValueKey('autofillPartPickerNoPart'),
                    onPressed: () =>
                        Navigator.pop(ctx, const _AutofillPartChoice(null)),
                    child: wordsText(
                      ctx,
                      l10n.layerPanelAutofillAddWithoutPart,
                    ),
                  ),
                ],
              ],
            ),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final preset in presets) ...[
              Padding(
                key: ValueKey('autofillPartPickPreset-${preset.id}'),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: wordsText(
                  ctx,
                  preset.displayName(l10n),
                  style: localizedHeadingStyle(
                    ctx,
                    const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              for (final part in preset.parts)
                ListTile(
                  key: ValueKey('autofillPartPick-${part.id}'),
                  dense: true,
                  leading: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Color(part.color),
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  title: wordsText(ctx, part.displayName(l10n)),
                  selected: selectedPartId == part.id,
                  onTap: () => Navigator.pop(ctx, _AutofillPartChoice(part)),
                ),
            ],
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }

  /// 共通レイヤーの新規追加。追加前に表示範囲
  /// （共通レイヤー範囲）を設定するダイアログを表示してから作成する。
  void _addCommonLayer(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final layers = context.read<ProjectService>().layersOf(
      widget.projectId,
      widget.sceneId,
      widget.frameIndex,
    );
    final visible = _visibleLayers(layers);
    final placeholder = model.Layer(
      id: '',
      name: '',
      type: model.LayerType.common,
    );
    _showRangeChangeDialog(
      context,
      placeholder,
      title: l10n.layerPanelCommonRangeTitle,
      confirmLabel: l10n.commonCreate,
      onConfirm: (mode, start, end, rangeSceneId) {
        final ps = context.read<ProjectService>();
        final created = ps.editTimeline(
          widget.projectId,
          'Add common layer',
          () {
            final created = ps.addLayer(
              projectId: widget.projectId,
              sceneId: widget.sceneId,
              frameIndex: widget.frameIndex,
              type: model.LayerType.common,
              name: l10n.layerPanelDefaultCommonName(visible.length + 1),
            );
            ps.updateLayer(
              projectId: widget.projectId,
              sceneId: widget.sceneId,
              frameIndex: widget.frameIndex,
              layer: created.copyWith(
                rangeMode: mode,
                rangeStart: start,
                rangeEnd: end,
                rangeSceneId: rangeSceneId,
              ),
            );
            return created;
          },
          changesTiles: false,
        );
        setState(() => _selectedIndex = 0);
        widget.onLayerSelected?.call(created.id);
      },
    );
  }

  void _addLayer(
    BuildContext context,
    model.LayerType type,
    String Function(int n) nameBuilder, {
    String? partId,
  }) {
    final projects = context.read<ProjectService>();
    final layers = projects.layersOf(
      widget.projectId,
      widget.sceneId,
      widget.frameIndex,
    );
    final folder = layers
        .where((layer) => layer.id == _selectedFolderId)
        .firstOrNull;
    final created = projects.addLayer(
      projectId: widget.projectId,
      sceneId: widget.sceneId,
      frameIndex: widget.frameIndex,
      type: type,
      name: nameBuilder(layers.length + 1),
      parentFolderId: folder?.id,
      partId: partId,
    );
    if (folder != null && created.parentFolderId == folder.id) {
      projects.setLayerFolderExpanded(widget.projectId, folder, true);
    }
    final visible = _visibleLayers(
      projects.layersOf(widget.projectId, widget.sceneId, widget.frameIndex),
    );
    setState(() {
      _selectedIndex = visible.indexWhere((layer) => layer.id == created.id);
      _selectedFolderId = type == model.LayerType.folder ? created.id : null;
    });
    if (type != model.LayerType.folder && type != model.LayerType.nullObject) {
      widget.onLayerSelected?.call(created.id);
    }
  }

  List<model.Layer> _layerFolderChoices(model.Layer layer) {
    final all = context.read<ProjectService>().layersOf(
      widget.projectId,
      widget.sceneId,
      widget.frameIndex,
    );
    final byId = {for (final item in all) item.id: item};
    return all.where((candidate) {
      if (candidate.type != model.LayerType.folder ||
          candidate.id == layer.parentFolderId) {
        return false;
      }
      final visited = <String>{};
      String? parent = candidate.id;
      while (parent != null && visited.add(parent)) {
        if (parent == layer.id) return false;
        parent = byId[parent]?.parentFolderId;
      }
      return parent == null;
    }).toList();
  }

  Future<void> _showLayerFolderPicker(model.Layer layer) async {
    final l10n = AppLocalizations.of(context)!;
    final choices = _layerFolderChoices(layer);
    final selected = await showDialog<({String? folderId})>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: wordsText(context, l10n.folderMoveToTitle),
        children: [
          if (layer.parentFolderId != null)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, (folderId: null)),
              child: Text(l10n.projectListFolderRootOption),
            ),
          for (final folder in choices)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, (folderId: folder.id)),
              child: Text(folder.name),
            ),
        ],
      ),
    );
    if (!mounted || selected == null) return;
    final projects = context.read<ProjectService>();
    if (!projects.moveLayerToFolder(
      projectId: widget.projectId,
      sceneId: widget.sceneId,
      frameIndex: widget.frameIndex,
      layerId: layer.id,
      folderId: selected.folderId,
    )) {
      return;
    }
    final target = choices
        .where((folder) => folder.id == selected.folderId)
        .firstOrNull;
    if (target != null) {
      projects.setLayerFolderExpanded(widget.projectId, target, true);
    }
    setState(() {});
  }

  /// [frameIndex]時点のキーフレーム値（拡大縮小・回転）を書き換えた
  /// キーフレーム一覧を返す。キーフレームが1つも無い、または1つだけの
  /// 状態であれば、単一のキーフレーム値がすべてのフレームへクランプ
  /// 適用される（[LayerKeyframeEngine.valueAt]）ため、この操作は事実上
  /// レイヤー（素材）全体への一括適用になる。既にアニメーション用の
  /// 複数キーフレームが打たれている場合は、現在フレーム位置の値だけを
  /// 書き換える（既存のキーフレーム編集シートと同じ挙動）。
  List<LayerKeyframe> _updateKeyframeAtCurrentFrame(
    List<LayerKeyframe> keyframes,
    int frameIndex,
    LayerKeyframe Function(LayerKeyframe base) modifier,
  ) {
    // With one keyframe or none the layer does not move: the change is for
    // the whole layer and keeps that keyframe where it is (as a material's
    // placement does). Before, changing the size on another frame quietly
    // made a second keyframe and the layer started to move.
    if (keyframes.length <= 1) {
      final base = keyframes.isEmpty
          ? LayerKeyframe(frameIndex: frameIndex)
          : keyframes.single;
      return [modifier(base).copyWith(frameIndex: base.frameIndex)];
    }
    final base = LayerKeyframeEngine()
        .valueAt(keyframes, frameIndex)
        .copyWith(frameIndex: frameIndex);
    final updated = modifier(base);
    final list = [...keyframes];
    final idx = list.indexWhere((k) => k.frameIndex == frameIndex);
    if (idx >= 0) {
      list[idx] = updated;
    } else {
      list.add(updated);
    }
    return list;
  }

  /// レイヤー詳細設定（不透明度・ブレンドモード・ロック・クリッピング等）。
  /// パネル下部の共通ボタン（`_selectedIndex`使用）と、各レイヤー行の
  /// 三点メニュー（[layer]を直接指定）の両方から呼び出せる。
  /// [onMergeDown]・[onDelete]は、行が狭くてその行に「下のレイヤーと結合」・
  /// 「削除」のボタンを置かないとき、複製の下に出す（無いときはnull）。
  void _showLayerOptions(
    BuildContext context,
    model.Layer layer, {
    VoidCallback? onMergeDown,
    VoidCallback? onDelete,
  }) {
    final l10n = AppLocalizations.of(context)!;
    // The sheet edits the layer as it now is: each change builds on the
    // previous one (a scale change after an opacity change keeps the new
    // opacity), and the sliders show what was last set.
    var latest = layer;
    void update(model.Layer Function(model.Layer) updater) {
      latest = updater(latest);
      context.read<ProjectService>().updateLayer(
        projectId: widget.projectId,
        sceneId: widget.sceneId,
        frameIndex: widget.frameIndex,
        layer: latest,
      );
    }

    // 項目が多く画面の高さを超えるので、通知の帯の下に出し、つまみで高さを
    // 変え、×・一番上からさらに下へ引く操作で閉じられるシートにする。
    showTallSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              editingLayerLabel(l10n, layer),
              style: localizedHeadingStyle(
                context,
                const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          // A normal layer's name and a copy of it, as for a common
          // layer (the owner's choice, 2026-11-27; before, only by
          // copy and paste).
          ListTile(
            key: const ValueKey('layerOptionsRename'),
            leading: const Icon(Icons.edit),
            title: wordsText(context, l10n.commonRename),
            onTap: () {
              Navigator.pop(ctx);
              _showRenameDialog(context, latest);
            },
          ),
          ListTile(
            key: const ValueKey('layerOptionsDuplicate'),
            leading: const Icon(Icons.copy),
            title: wordsText(context, l10n.themeDuplicateAction),
            onTap: () {
              Navigator.pop(ctx);
              final projects = context.read<ProjectService>();
              final name = numberedEditorCopyName(
                l10n,
                editingLayerLabel(l10n, latest),
                {
                  for (final other in projects.layersOf(
                    widget.projectId,
                    widget.sceneId,
                    widget.frameIndex,
                  ))
                    editingLayerLabel(l10n, other),
                },
              );
              projects.duplicateLayer(
                projectId: widget.projectId,
                sceneId: widget.sceneId,
                frameIndex: widget.frameIndex,
                layerId: latest.id,
                nameOverride: name,
              );
            },
          ),
          // 行が狭くて行に置けない「下のレイヤーと結合」「削除」は、
          // 名前の変更・複製と並べてシートの始めに出す（長いシートの
          // 終わりまでスクロールしなくても見つかる）。
          if (onMergeDown != null)
            ListTile(
              key: const ValueKey('layerOptionsMergeDown'),
              leading: const MergeDownLayerIcon(),
              title: wordsText(context, l10n.layerPanelMergeDownTooltip),
              onTap: () {
                Navigator.pop(ctx);
                onMergeDown();
              },
            ),
          if (onDelete != null)
            ListTile(
              key: const ValueKey('layerOptionsDelete'),
              leading: const Icon(Icons.delete_outline),
              title: wordsText(context, l10n.commonDelete),
              onTap: () {
                Navigator.pop(ctx);
                onDelete();
              },
            ),
          if (layer.parentFolderId != null ||
              _layerFolderChoices(layer).isNotEmpty)
            ListTile(
              leading: const Icon(Icons.drive_file_move_outline),
              title: wordsText(context, l10n.folderMoveToTitle),
              onTap: () {
                Navigator.pop(ctx);
                _showLayerFolderPicker(layer);
              },
            ),
          // レイヤーの絵そのものを左右・上下に反転する（キャンバスの上部
          // バーの反転は表示だけ。所有者の依頼、2026-12-04「実際に反転
          // するのはレイヤーパレット内とかでいい」）。選択範囲があっても
          // レイヤー全体。文字のレイヤーは文字から描き直すので出さない。
          if (ProjectService.canFlipLayerPixels(layer.type))
            for (final horizontal in const [true, false])
              ListTile(
                key: ValueKey(
                  horizontal
                      ? 'layerOptionsFlipHorizontal'
                      : 'layerOptionsFlipVertical',
                ),
                leading: horizontal
                    ? const Icon(Icons.flip)
                    : const RotatedBox(
                        quarterTurns: 1,
                        child: Icon(Icons.flip),
                      ),
                title: wordsText(
                  context,
                  horizontal
                      ? l10n.timelineRegionFlipHorizontal
                      : l10n.timelineRegionFlipVertical,
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _flipLayer(context, layer, horizontal: horizontal);
                },
              ),
          // 描いた絵を消す（選択範囲があればその中だけ。所有者の依頼、
          // 2026-12-06）。文字・素材は自分のデータから描き直すので出さない。
          if (ProjectService.canFlipLayerPixels(layer.type))
            _clearLayerTile(context, ctx, layer),
          // そのレイヤーの不透明なピクセルからキャンバスの選択範囲を作る
          // （タイルに実ピクセルを持つレイヤーだけ。所有者の決定、2026-12-07）。
          // 絵のない所は選択範囲に入らない。絵が何も無ければ選択範囲は空になる。
          if (widget.onSelectionFromLayer != null &&
              pixelLayerTypes.contains(layer.type))
            ListTile(
              key: const ValueKey('layerOptionsSelectionFromLayer'),
              leading: const Icon(Icons.highlight_alt),
              title: wordsText(context, l10n.layerPanelMenuSelectionFromLayer),
              onTap: () {
                Navigator.pop(ctx);
                widget.onSelectionFromLayer!(layer.id);
              },
            ),
          // 線画の上に無い自動塗りレイヤーは、自分のパーツの色で塗る。
          // そのパーツをここで選び直せる（線画の下の自動塗りレイヤーは
          // 線画のパーツで塗るので、線画の︙の「パーツ設定」で選ぶ）。
          if (isOrphanedAutofillLayer(
            context.read<ProjectService>().layersOf(
              widget.projectId,
              widget.sceneId,
              widget.frameIndex,
            ),
            layer,
          ))
            ListTile(
              key: const ValueKey('layerOptionsPartAssign'),
              leading: const Icon(Icons.category),
              title: wordsText(context, l10n.layerPanelMenuPartAssign),
              onTap: () {
                Navigator.pop(ctx);
                _showPartAssignDialog(context, layer);
              },
            ),
          // 線画レイヤーを消して残った自動塗りレイヤー：最新の色で
          // 塗り直す（以前はタイムラインの︙にだけあり、自動塗りレイヤーの
          // ︙で開くこのシートからは選べなかった）。
          if (isOrphanedAutofillLayer(
            context.read<ProjectService>().layersOf(
              widget.projectId,
              widget.sceneId,
              widget.frameIndex,
            ),
            layer,
          ))
            ListTile(
              key: const ValueKey('layerOptionsOrphanFill'),
              leading: const Icon(Icons.format_color_fill),
              title: wordsText(context, l10n.layerPanelMenuOrphanFill),
              subtitle: wordsText(
                context,
                l10n.layerPanelMenuOrphanFillSubtitle,
              ),
              onTap: () {
                Navigator.pop(ctx);
                _runOrphanedAutofill(context, layer);
              },
            ),
          // 不透明度スライダー
          StatefulBuilder(
            builder: (ctx, setS) => LabeledSlider(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              label: l10n.layerPanelOpacityLabel,
              labelStyle: const TextStyle(fontSize: 13),
              value: latest.opacity.toDouble(),
              min: 0,
              max: 100,
              divisions: 100,
              sliderLabel: '${latest.opacity}%',
              valueText: '${latest.opacity}%',
              onChanged: (v) {
                setS(() {});
                update((l) => l.copyWith(opacity: v.round()));
              },
            ),
          ),
          // 拡大縮小・回転スライダー：不透明度と同様、レイヤー
          // （素材）全体へ一気に適用する操作として直接編集できる
          // ようにする（アニメーション用のキーフレームを個別に
          // 打ちたい場合は引き続きキーフレーム設定シートを使う）。
          StatefulBuilder(
            builder: (ctx, setS) {
              final current = LayerKeyframeEngine()
                  .valueAt(latest.keyframes, widget.frameIndex)
                  .scale;
              return LabeledSlider(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                label: l10n.layerKeyframeScaleLabel,
                labelStyle: const TextStyle(fontSize: 13),
                value: current,
                min: 0.1,
                max: 3.0,
                divisions: 29,
                sliderLabel: current.toStringAsFixed(2),
                // The number shows and can be typed (before, only the
                // slider: no way to set an exact size).
                valueText: '×${current.toStringAsFixed(2)}',
                onChanged: (v) {
                  setS(() {});
                  update(
                    (l) => l.copyWith(
                      keyframes: _updateKeyframeAtCurrentFrame(
                        l.keyframes,
                        widget.frameIndex,
                        (base) => base.copyWith(scale: v),
                      ),
                    ),
                  );
                },
              );
            },
          ),
          StatefulBuilder(
            builder: (ctx, setS) {
              final current = LayerKeyframeEngine()
                  .valueAt(latest.keyframes, widget.frameIndex)
                  .rotation;
              return LabeledSlider(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                label: l10n.layerKeyframeRotationLabel,
                labelStyle: const TextStyle(fontSize: 13),
                value: current,
                min: -180,
                max: 180,
                divisions: 360,
                sliderLabel: '${current.round()}°',
                valueText: '${current.round()}°',
                onChanged: (v) {
                  setS(() {});
                  update(
                    (l) => l.copyWith(
                      keyframes: _updateKeyframeAtCurrentFrame(
                        l.keyframes,
                        widget.frameIndex,
                        (base) => base.copyWith(rotation: v),
                      ),
                    ),
                  );
                },
              );
            },
          ),
          // Whether the size and angle are the whole layer's or this
          // frame's keyframe.
          StatefulBuilder(
            builder: (ctx, setS) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: wordsText(
                ctx,
                latest.keyframes.length >= 2
                    ? l10n.timelineKeyframeAnimHint(
                        latest.keyframes.length,
                        widget.frameIndex + 1,
                      )
                    : l10n.layerTransformWholeHint(
                        l10n.layerPanelKeyframeLabel,
                      ),
                key: const ValueKey('layerTransformHint'),
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          // ブレンドモード
          ListTile(
            title: wordsText(context, l10n.autofillPartBlendModeLabel),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    _blendModeName(l10n, layer.blendMode),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: AccentTextTheme.of(context),
                    ),
                  ),
                ),
                Icon(Icons.chevron_right, color: AccentTextTheme.of(context)),
              ],
            ),
            onTap: () {
              Navigator.pop(ctx);
              _showBlendModeDialog(context, latest, update);
            },
          ),
          SwitchListTile(
            title: wordsText(context, l10n.layerPanelLockLabel),
            value: latest.isLocked,
            onChanged: (v) {
              update((l) => l.copyWith(isLocked: v));
              Navigator.pop(ctx);
            },
          ),
          SwitchListTile(
            title: wordsText(context, l10n.layerPanelOpacityLockLabel),
            value: latest.opacityLocked,
            onChanged: (v) {
              update((l) => l.copyWith(opacityLocked: v));
              Navigator.pop(ctx);
            },
          ),
          SwitchListTile(
            title: wordsText(context, l10n.layerPanelClippingBadge),
            subtitle: wordsText(context, l10n.layerPanelClippingDescription),
            value: latest.hasClipping,
            // 一番下のレイヤーでは元が無いのでdisabled。
            onChanged:
                _clippingEnabled(
                  latest,
                  _inDrawnOrder(
                    context.read<ProjectService>(),
                    context.read<ProjectService>().layersOf(
                      widget.projectId,
                      widget.sceneId,
                      widget.frameIndex,
                    ),
                  ),
                )
                ? (v) {
                    update((l) => l.copyWith(hasClipping: v));
                    Navigator.pop(ctx);
                  }
                : null,
          ),
          ListTile(
            leading: const Icon(Icons.animation_outlined),
            title: wordsText(context, l10n.layerPanelKeyframeLabel),
            trailing: layer.keyframes.isEmpty
                ? null
                : Icon(
                    Icons.diamond,
                    size: 14,
                    color: AccentTextTheme.of(context),
                  ),
            onTap: () {
              Navigator.pop(ctx);
              final tm = context.read<ProjectService>().tileManagerOf(
                widget.projectId,
              );
              showLayerKeyframeSheet(
                context,
                layer: layer,
                projects: context.read<ProjectService>(),
                projectId: widget.projectId,
                sceneId: widget.sceneId,
                currentFrame: widget.frameIndex,
                totalFrames:
                    context
                        .read<ProjectService>()
                        .sceneOf(widget.projectId, widget.sceneId)
                        ?.frames
                        .length ??
                    1,
                canvasWidth: tm.canvasWidth,
                canvasHeight: tm.canvasHeight,
                onChanged: (kfs) => update((l) => l.copyWith(keyframes: kfs)),
                onParentChanged: (parentId) =>
                    update((l) => l.copyWith(parentLayerId: parentId)),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.account_tree_outlined),
            title: wordsText(context, l10n.boneSheetTitle),
            onTap: () {
              Navigator.pop(ctx);
              final ps = context.read<ProjectService>();
              final tm = ps.tileManagerOf(widget.projectId);
              showBoneRigSheet(
                context,
                projects: ps,
                projectId: widget.projectId,
                sceneId: widget.sceneId,
                currentFrame: widget.frameIndex,
                canvasWidth: tm.canvasWidth,
                canvasHeight: tm.canvasHeight,
                layers: [
                  for (final l in ps.displayLayersOf(
                    widget.projectId,
                    widget.sceneId,
                    widget.frameIndex,
                  ))
                    (id: l.id, name: l.name),
                ],
              );
            },
          ),
          Builder(
            builder: (context) {
              final group = context.read<ProjectService>().groupContainingLayer(
                widget.projectId,
                widget.sceneId,
                layer.id,
              );
              if (group == null) return const SizedBox.shrink();
              return ListTile(
                leading: const Icon(Icons.workspaces_outline),
                title: Text(l10n.layerPanelGroupMembershipLabel(group.name)),
                trailing: TextButton(
                  onPressed: () {
                    final ps = context.read<ProjectService>();
                    final remaining = group.memberLayerIds
                        .where((id) => id != layer.id)
                        .toList();
                    if (remaining.isEmpty) {
                      ps.removeLayerGroup(
                        widget.projectId,
                        widget.sceneId,
                        group.id,
                      );
                    } else {
                      ps.updateLayerGroup(
                        widget.projectId,
                        widget.sceneId,
                        group.copyWith(memberLayerIds: remaining),
                      );
                    }
                    Navigator.pop(ctx);
                  },
                  child: Text(l10n.layerPanelGroupLeaveAction),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  final tm = context.read<ProjectService>().tileManagerOf(
                    widget.projectId,
                  );
                  showLayerGroupKeyframeSheet(
                    context,
                    projects: context.read<ProjectService>(),
                    projectId: widget.projectId,
                    sceneId: widget.sceneId,
                    groupId: group.id,
                    groupName: group.name,
                    initialKeyframes: group.keyframes,
                    currentFrame: widget.frameIndex,
                    totalFrames:
                        context
                            .read<ProjectService>()
                            .sceneOf(widget.projectId, widget.sceneId)
                            ?.frames
                            .length ??
                        1,
                    canvasWidth: tm.canvasWidth,
                    canvasHeight: tm.canvasHeight,
                    onChanged: (kfs) =>
                        context.read<ProjectService>().updateLayerGroup(
                          widget.projectId,
                          widget.sceneId,
                          group.copyWith(keyframes: kfs),
                        ),
                  );
                },
              );
            },
          ),
          if (layer.type == model.LayerType.normal)
            ListTile(
              leading: Icon(Icons.link, color: ThemeService.activeAccentText),
              title: wordsText(context, l10n.layerPanelConvertToCommonLabel),
              onTap: () {
                Navigator.pop(ctx);
                _showConvertToCommonDialog(context, layer);
              },
            ),
          // 明度で透過：下描きレイヤーに誤って線画を描いてしまった時などに、
          // 白い部分ほど透明になるようレイヤーの不透明度を作り直す
          // 色を保つ「カラー」と、輝度だけで単純に
          // 透過させる「グレー」の2種類。画素の差分を履歴に残す。
          if (layer.type == model.LayerType.normal)
            ListTile(
              leading: const Icon(Icons.opacity),
              title: wordsText(context, l10n.layerPanelBrightnessToAlphaLabel),
              // 説明の横にボタンを並べると、スマホでは説明の欄が64〜130pxしか
              // 残らず「色 / はそのまま」と細切れに折れた。説明の欄が12字分
              // より狭くなるときは、ボタンを説明の下（行の終わりの側）へ回す。
              subtitle: ActionBesideOrBelow(
                minTextWidth: MediaQuery.textScalerOf(context).scale(12) * 12,
                text: wordsText(context, l10n.layerPanelBrightnessToAlphaHint),
                action: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  widthFactor: 1,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      TextButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _applyBrightnessToAlpha(
                            context,
                            layer,
                            grayMode: false,
                          );
                        },
                        child: Text(
                          l10n.layerPanelBrightnessToAlphaColorButton,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _applyBrightnessToAlpha(
                            context,
                            layer,
                            grayMode: true,
                          );
                        },
                        child: Text(l10n.layerPanelBrightnessToAlphaGrayButton),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// レイヤーの絵を左右・上下に反転し、サムネイルを更新する。ロックした
  /// レイヤーは変えずに知らせる（不透明度ロックは止めない：絵を動かすだけ）。
  void _flipLayer(
    BuildContext context,
    model.Layer layer, {
    required bool horizontal,
  }) {
    try {
      context.read<ProjectService>().flipLayerPixels(
        projectId: widget.projectId,
        sceneId: widget.sceneId,
        frameIndex: widget.frameIndex,
        layerId: layer.id,
        horizontal: horizontal,
      );
    } on LayerLockedException {
      showLayerLockedNotice(context);
      return;
    }
    setState(
      () => _thumbRevision[layer.id] = (_thumbRevision[layer.id] ?? 0) + 1,
    );
  }

  /// 「明度で透過」を実行し、サムネイル・プレビューを更新する。
  Future<void> _applyBrightnessToAlpha(
    BuildContext context,
    model.Layer layer, {
    required bool grayMode,
  }) async {
    final projectService = context.read<ProjectService>();
    try {
      await projectService.applyBrightnessToAlpha(
        projectId: widget.projectId,
        sceneId: widget.sceneId,
        frameIndex: widget.frameIndex,
        layerId: layer.id,
        grayMode: grayMode,
        selection: widget.selectionMask,
      );
    } on LayerLockedException catch (locked) {
      // Transparency from Brightness only changes opacity: a locked layer
      // and an opacity-locked layer say why nothing happens.
      if (context.mounted) {
        showLayerLockedNotice(context, opacity: locked.opacity);
      }
      return;
    }
    if (!mounted) return;
    setState(
      () => _thumbRevision[layer.id] = (_thumbRevision[layer.id] ?? 0) + 1,
    );
  }

  /// 共通レイヤー化ダイアログ。「現在レイヤーを共通化」／
  /// 「表示中レイヤーを複製して全統合して共通化」の2択→表示範囲設定→変換実行。
  void _showConvertToCommonDialog(BuildContext context, model.Layer layer) {
    final l10n = AppLocalizations.of(context)!;
    int selected = 0;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: wordsText(context, l10n.layerPanelConvertToCommonLabel),
          // 選択状態と変更通知はRadioGroupがまとめて持つ
          // （groupValue/onChangedはFlutter 3.32で非推奨）。
          content: RadioGroup<int>(
            groupValue: selected,
            onChanged: (v) => setS(() => selected = v!),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RadioListTile<int>(
                  title: wordsText(context, l10n.layerPanelConvertOption1Title),
                  subtitle: wordsText(
                    context,
                    l10n.layerPanelConvertOption1Subtitle,
                  ),
                  value: 0,
                ),
                RadioListTile<int>(
                  title: wordsText(context, l10n.layerPanelConvertOption2Title),
                  subtitle: wordsText(
                    context,
                    l10n.layerPanelConvertOption2Subtitle,
                  ),
                  value: 1,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                final placeholder = model.Layer(
                  id: '',
                  name: '',
                  type: model.LayerType.common,
                );
                _showRangeChangeDialog(
                  context,
                  placeholder,
                  title: l10n.layerPanelCommonRangeTitle,
                  confirmLabel: l10n.commonCreate,
                  onConfirm: (mode, start, end, rangeSceneId) {
                    final ps = context.read<ProjectService>();
                    if (selected == 0) {
                      ps.convertLayerToCommon(
                        projectId: widget.projectId,
                        sceneId: widget.sceneId,
                        frameIndex: widget.frameIndex,
                        layer: layer,
                        rangeMode: mode,
                        rangeStart: start,
                        rangeEnd: end,
                        rangeSceneId: rangeSceneId,
                      );
                    } else {
                      ps.addFlattenedCommonLayer(
                        projectId: widget.projectId,
                        sceneId: widget.sceneId,
                        frameIndex: widget.frameIndex,
                        rangeMode: mode,
                        rangeStart: start,
                        rangeEnd: end,
                        rangeSceneId: rangeSceneId,
                        nameFor: l10n.layerPanelDefaultCommonName,
                      );
                    }
                    setState(() => _selectedIndex = 0);
                  },
                );
              },
              child: Text(l10n.commonOk),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showBlendModeDialog(
    BuildContext context,
    model.Layer layer,
    void Function(model.Layer Function(model.Layer)) update,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final projects = context.read<ProjectService>();
    final project = projects.projects
        .where((p) => p.id == widget.projectId)
        .firstOrNull;
    final exportWidth = project?.exportWidth ?? 0;
    final exportHeight = project?.exportHeight ?? 0;
    // Two columns of tiles, each mode's name above a large picture of its
    // look; the tapped mode shows on this frame above them.
    final mode = await showBlendModePicker(
      context,
      current: layer.blendMode,
      title: l10n.autofillPartBlendModeLabel,
      label: (mode) => _blendModeName(l10n, mode),
      preview: (mode, maxSize) => compositeFrameThumbnail(
        projects,
        projectId: widget.projectId,
        sceneId: widget.sceneId,
        frameIndex: widget.frameIndex,
        maxSize: maxSize,
        editLayers: (layers) => [
          for (final l in layers)
            l.id == layer.id ? l.copyWith(blendMode: mode) : l,
        ],
      ),
      previewBackground: project?.backgroundColor ?? 0xFFFFFFFF,
      previewAspectRatio: exportWidth > 0 && exportHeight > 0
          ? exportWidth / exportHeight
          : 16 / 9,
    );
    if (mode != null) update((l) => l.copyWith(blendMode: mode));
  }

  String _blendModeName(AppLocalizations l10n, model.LayerBlendMode mode) =>
      blendModeLabel(l10n, mode);

  void _showHelp(BuildContext context) {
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
            Expanded(child: Text(l10n.layerPanelHelpDialogTitle)),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.autofillPartBlendModeLabel,
                style: localizedHeadingStyle(
                  context,
                  const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(l10n.layerPanelHelpBlendModeBody),
              const SizedBox(height: 8),
              Text(
                l10n.layerPanelClippingBadge,
                style: localizedHeadingStyle(
                  context,
                  const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(l10n.layerPanelHelpClippingBody),
              const SizedBox(height: 8),
              Text(
                l10n.layerPanelCommonLayerLabel,
                style: localizedHeadingStyle(
                  context,
                  const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(l10n.layerPanelHelpCommonLayerBody),
            ],
          ),
        ),
      ),
    );
  }

  /// [layer] は警告アイコンが表示された自動塗りレイヤー、または三点メニューから起動した場合は
  /// 自動塗り用線画レイヤー（[isLineartLayer]=true）。実行対象の線画レイヤーを特定してから
  /// ダイアログを表示する。
  void _showAutofillDialog(
    BuildContext context,
    model.Layer layer, {
    bool isLineartLayer = false,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final projectService = context.read<ProjectService>();
    final allLayers = projectService.layersOf(
      widget.projectId,
      widget.sceneId,
      widget.frameIndex,
    );
    model.Layer? lineartLayer;
    if (isLineartLayer) {
      lineartLayer = layer;
    } else {
      final idx = allLayers.indexWhere((l) => l.id == layer.id);
      if (idx > 0 &&
          allLayers[idx - 1].type == model.LayerType.autoFillLineart) {
        lineartLayer = allLayers[idx - 1];
      }
    }
    if (lineartLayer == null) {
      // 線画レイヤーを削除して自動塗りレイヤーのみが残っている場合（
      // 「線画レイヤーなし・塗りレイヤーあり」の状態）は、参照する線画が無いため
      // 領域の再判定はできない。不透明度ロック＋最新色での塗りつぶしのみを行う。
      if (layer.type == model.LayerType.autoFill && layer.partId != null) {
        _runOrphanedAutofill(context, layer);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.layerPanelAutofillNoLineartSnackbar)),
      );
      return;
    }
    final resolvedLineart = lineartLayer;
    int selected = 0;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          // 大きな文字・狭い画面では選択肢が画面に入らないので、中をスクロールする。
          scrollable: true,
          title: wordsText(context, l10n.layerPanelAutofillMethodTitle),
          // 選択状態と変更通知はRadioGroupがまとめて持つ
          // （groupValue/onChangedはFlutter 3.32で非推奨）。
          content: RadioGroup<int>(
            groupValue: selected,
            onChanged: (v) => setS(() => selected = v!),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                wordKeptText(
                  ctx,
                  l10n.layerPanelAutofillNote1,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                wordKeptText(
                  ctx,
                  l10n.layerPanelAutofillNote2,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                AutofillChoiceTile<int>(
                  value: 0,
                  title: l10n.layerPanelAutofillSmartUpdateTitle,
                  notes: [
                    l10n.layerPanelAutofillSmartUpdateHint,
                    l10n.layerPanelAutofillSmartUpdateNote,
                  ],
                ),
                AutofillChoiceTile<int>(
                  value: 1,
                  title: l10n.layerPanelAutofillRepaintTitle,
                  notes: [
                    l10n.layerPanelAutofillRepaintHint,
                    l10n.layerPanelAutofillRepaintNote,
                  ],
                ),
                AutofillChoiceTile<int>(
                  value: 2,
                  title: l10n.layerPanelAutofillColorUpdateTitle,
                  notes: [
                    l10n.layerPanelAutofillColorUpdateHint,
                    l10n.layerPanelAutofillColorUpdateNote,
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                _executeAutofill(context, resolvedLineart, switch (selected) {
                  1 => autofill.AutofillMode.repaint,
                  2 => autofill.AutofillMode.colorUpdate,
                  _ => autofill.AutofillMode.smartUpdate,
                });
              },
              child: Text(l10n.layerPanelExecuteButton),
            ),
          ],
        ),
      ),
    );
  }

  /// 自動塗りエンジンを実行し、結果を対象自動塗りレイヤーのタイルへ書き戻す
  /// 本処理自体はautofill_batch_runner.dart（タイムラインの
  /// 一括実行とも共通）に集約し、ここではUI固有のエラー案内のみ行う。
  Future<void> _executeAutofill(
    BuildContext context,
    model.Layer lineartLayer,
    autofill.AutofillMode mode,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    if (lineartLayer.partId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.layerPanelAutofillPartMissingSnackbar)),
      );
      return;
    }
    if (context.read<AutofillPresetService>().findPart(lineartLayer.partId!) ==
        null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.layerPanelAutofillPresetMissingSnackbar)),
      );
      return;
    }
    await runAutofillForLayer(
      projectService: context.read<ProjectService>(),
      presetService: context.read<AutofillPresetService>(),
      toneService: context.read<ToneService>(),
      projectId: widget.projectId,
      sceneId: widget.sceneId,
      frameIndex: widget.frameIndex,
      lineartLayer: lineartLayer,
      selection: widget.selectionMask,
      mode: mode,
      fillLayerName: (part) =>
          l10n.layerPanelAutofillFillLayerName(part.displayName(l10n)),
    );
    if (mounted) setState(() {});
  }

  /// 対応する自動塗り用線画レイヤーが存在しない自動塗りレイヤー（線画レイヤーを
  /// 削除した後に残った状態）を処理する。
  /// 「線画レイヤーなし・塗りレイヤーあり」の行。参照する線画が無いため
  /// 領域の再判定はできず、不透明度ロック＋最新色での塗りつぶしのみを行う
  /// （モード選択の余地がないため確認ダイアログは出さず直接実行する）。
  Future<void> _runOrphanedAutofill(
    BuildContext context,
    model.Layer autofillLayer,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final projectService = context.read<ProjectService>();
    final presetService = context.read<AutofillPresetService>();
    final result = await runAutofillForOrphanedLayer(
      projectService: projectService,
      presetService: presetService,
      projectId: widget.projectId,
      sceneId: widget.sceneId,
      frameIndex: widget.frameIndex,
      autofillLayer: autofillLayer,
      selection: widget.selectionMask,
    );
    if (!context.mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result == AutofillBatchResult.applied
              ? l10n.layerPanelOrphanFillSuccessSnackbar
              : l10n.layerPanelOrphanFillFailSnackbar,
        ),
      ),
    );
  }

  /// 自動塗り用線画レイヤーへプリセットパーツを割り当てるダイアログ（パーツID管理）。
  Future<void> _showPartAssignDialog(
    BuildContext context,
    model.Layer layer,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final choice = await _pickAutofillPart(
      context,
      selectedPartId: layer.partId,
    );
    final part = choice?.part;
    if (part == null || !context.mounted) return;
    context.read<ProjectService>().assignAutofillPart(
      projectId: widget.projectId,
      sceneId: widget.sceneId,
      frameIndex: widget.frameIndex,
      lineartLayerId: layer.id,
      partId: part.id,
      lineartName: l10n.layerPanelAutofillLineartLayerName(
        part.displayName(l10n),
      ),
      fillName: l10n.layerPanelAutofillFillLayerName(part.displayName(l10n)),
    );
  }

  void _showAutofillUpdateHelp(BuildContext context) {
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
            Expanded(child: Text(l10n.layerPanelAutofillUpdateHelpTitle)),
            IconButton(
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        content: Text(l10n.layerPanelAutofillUpdateHelpBody),
      ),
    );
  }

  /// 画像を選択し、キャンバスサイズへアスペクト比維持で中央フィットさせて
  /// ラスタライズし、通常レイヤーとして追加する（画像読み込みは
  /// タイムライン素材ではなく描画レイヤーとして扱う）。
  /// レイヤーのピクセル内容を新しい画像で丸ごと差し替える（位置・トランスフォームは
  /// 維持したまま、キャンバス全体に収まるよう中央寄せ・アスペクト比維持で描き直す）。
  Future<void> _replaceMaterial(BuildContext context, model.Layer layer) async {
    final l10n = AppLocalizations.of(context)!;
    ui.Image? image;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;
      final path = result.files.first.path;
      if (path == null) return;

      if (await File(path).length() > maxImageFileBytes) {
        throw const FormatException('Image file is too large');
      }
      final bytes = await File(path).readAsBytes();
      // Scaled down to the artwork bound past it, instead of a
      // full-size decode that can run out of memory.
      image = await decodeBoundedImage(bytes, ImageDecodeLimits.artwork);
      if (!context.mounted) return;

      final projectService = context.read<ProjectService>();
      final tileManager = projectService.tileManagerOf(widget.projectId);
      final w = tileManager.canvasWidth;
      final h = tileManager.canvasHeight;

      final scale = math.min(w / image.width, h / image.height);
      final drawW = image.width * scale;
      final drawH = image.height * scale;
      final dx = (w - drawW) / 2;
      final dy = (h - drawH) / 2;

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawImageRect(
        image,
        ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        ui.Rect.fromLTWH(dx, dy, drawW, drawH),
        ui.Paint(),
      );
      final picture = recorder.endRecording();
      final rendered = await picture.toImage(w, h);
      picture.dispose();
      final byteData = await rendered.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      rendered.dispose();
      if (byteData == null || !context.mounted) return;

      projectService.replaceLayerPixels(
        projectId: widget.projectId,
        sceneId: widget.sceneId,
        frameIndex: widget.frameIndex,
        layerId: layer.id,
        pixels: byteData.buffer.asUint8List(),
        selection: widget.selectionMask,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.layerPanelReplaceMaterialSuccessSnackbar(layer.name),
          ),
        ),
      );
    } catch (error, stackTrace) {
      // A damaged image (or one deleted after picking) used to fail
      // silently: no replacement and no word to the user.
      AppErrorReporter.record(error, stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.layerPanelReplaceMaterialFailedSnackbar)),
      );
    } finally {
      image?.dispose();
    }
  }

  /// How to bring in an image: the whole of it on the canvas or the canvas
  /// filled with it, on a new layer or in place of the current normal layer
  /// (the owner's choice, 2026-11-27; before, it always went whole onto a new
  /// layer at the top).
  void _showImportImageMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final current = context
        .read<ProjectService>()
        .layersOf(widget.projectId, widget.sceneId, widget.frameIndex)
        .where((l) => l.id == widget.currentLayerId)
        .firstOrNull;
    final canReplace =
        current != null &&
        current.type == model.LayerType.normal &&
        !current.isLocked;
    var replace = false;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => ScrollableSheetBody(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  l10n.layerPanelImportImageButton,
                  style: localizedHeadingStyle(
                    context,
                    const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              if (canReplace)
                CheckboxListTile(
                  key: const ValueKey('layerImportReplace'),
                  value: replace,
                  onChanged: (v) => setSheet(() => replace = v ?? false),
                  title: wordsText(context, l10n.layerImportReplace),
                  subtitle: messageText(l10n.layerImportReplaceDesc),
                ),
              ListTile(
                key: const ValueKey('layerImportFit'),
                leading: const Icon(Icons.fit_screen_outlined),
                title: wordsText(context, l10n.layerImportFit),
                subtitle: messageText(l10n.layerImportFitDesc),
                onTap: () {
                  Navigator.pop(ctx);
                  _placeImage(
                    context,
                    fill: false,
                    replaceLayerId: replace ? current?.id : null,
                  );
                },
              ),
              ListTile(
                key: const ValueKey('layerImportFill'),
                leading: const Icon(Icons.crop_free),
                title: wordsText(context, l10n.layerImportFill),
                subtitle: messageText(l10n.layerImportFillDesc),
                onTap: () {
                  Navigator.pop(ctx);
                  _placeImage(
                    context,
                    fill: true,
                    replaceLayerId: replace ? current?.id : null,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Brings in an image the person picks: on the canvas to adjust before it
  /// is written, or, with no canvas to place it on, written at once.
  void _placeImage(
    BuildContext context, {
    required bool fill,
    String? replaceLayerId,
  }) {
    final place = widget.onImportImage;
    if (place != null) {
      place(fill: fill, replaceLayerId: replaceLayerId);
      return;
    }
    unawaited(
      _importImage(context, fill: fill, replaceLayerId: replaceLayerId),
    );
  }

  /// Reads an image the person picks onto the canvas at once: [fill] covers
  /// the canvas (the parts outside are cut off), otherwise the whole image
  /// fits. With [replaceLayerId] it becomes that layer's picture (one undo
  /// step); otherwise a new layer.
  Future<void> _importImage(
    BuildContext context, {
    bool fill = false,
    String? replaceLayerId,
  }) async {
    final selection = widget.selectionMask;
    final l10n = AppLocalizations.of(context)!;
    final picked = await pickPlacementImage();
    if (picked == null) return;
    final image = picked.image;
    if (!context.mounted) {
      image?.dispose();
      return;
    }
    if (image == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.canvasImagePlacementUnreadable)),
      );
      return;
    }
    final projectService = context.read<ProjectService>();
    final tileManager = projectService.tileManagerOf(widget.projectId);
    final placement = ImagePlacement(
      image: image,
      name: picked.name,
      sceneId: widget.sceneId,
      frameIndex: widget.frameIndex,
      canvasWidth: tileManager.canvasWidth,
      canvasHeight: tileManager.canvasHeight,
      fill: fill,
      replaceLayerId: replaceLayerId,
      selection: selection,
    );
    try {
      final pixels = await placement.render();
      if (pixels == null || !context.mounted) return;
      if (!identical(
        tileManager,
        projectService.tileManagerOf(widget.projectId),
      )) {
        return;
      }
      switch (writePlacedImage(
        projectService,
        widget.projectId,
        placement,
        pixels,
      )) {
        case ImagePlacementWrite.placed:
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                l10n.layerPanelImportImageSuccessSnackbar(placement.name),
              ),
            ),
          );
        case ImagePlacementWrite.locked:
          showLayerLockedNotice(context);
        case ImagePlacementWrite.failed:
          break;
      }
    } finally {
      placement.dispose();
    }
  }

  void _openLayerFullscreenPreview(model.Layer layer, int backgroundColor) {
    showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (_) => Dialog.fullscreen(
        child: _LayerFullscreenPreview(
          projectId: widget.projectId,
          sceneId: widget.sceneId,
          frameIndex: widget.frameIndex,
          layerId: layer.id,
          layerName: editingLayerLabel(AppLocalizations.of(context)!, layer),
          backgroundColor: backgroundColor,
          layerOpacity: layer.opacity,
        ),
      ),
    );
  }
}

/// 描画の表示/非表示に関係なく、このレイヤーだけを原寸データから
/// 読み込み、全画面でピンチ拡大・縮小とドラッグ移動を提供する。
class _LayerFullscreenPreview extends StatefulWidget {
  const _LayerFullscreenPreview({
    required this.projectId,
    required this.sceneId,
    required this.frameIndex,
    required this.layerId,
    required this.layerName,
    required this.backgroundColor,
    required this.layerOpacity,
  });

  final String projectId;
  final String sceneId;
  final int frameIndex;
  final String layerId;
  final String layerName;
  final int backgroundColor;
  final int layerOpacity;

  @override
  State<_LayerFullscreenPreview> createState() =>
      _LayerFullscreenPreviewState();
}

class _LayerFullscreenPreviewState extends State<_LayerFullscreenPreview> {
  ui.Image? _image;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    try {
      final ps = context.read<ProjectService>();
      final key = ps.tileKeyFor(
        widget.projectId,
        widget.sceneId,
        widget.frameIndex,
        widget.layerId,
      );
      // Full resolution; do not scale up the 48px list thumbnail.
      final image = await ps
          .tileManagerOf(widget.projectId)
          .compositeLayerToImage(key);
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() => _image = image);
    } catch (error, stackTrace) {
      // The exception goes to the error log; the screen says it plainly.
      AppErrorReporter.record(error, stackTrace);
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.layerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  key: const ValueKey('layer-preview-close'),
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Expanded(
            child: image == null
                ? Center(
                    child: !_loadFailed
                        ? const CircularProgressIndicator()
                        : Padding(
                            padding: const EdgeInsets.all(24),
                            child: IconNotice.caution(
                              AppLocalizations.of(
                                context,
                              )!.layerPreviewLoadFailed,
                            ),
                          ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final iw = image.width.toDouble();
                      final ih = image.height.toDouble();
                      final fitScale = math.min(
                        constraints.maxWidth / iw,
                        constraints.maxHeight / ih,
                      );
                      return InteractiveViewer(
                        key: const ValueKey('layer-preview-interactive'),
                        constrained: false,
                        alignment: Alignment.center,
                        minScale: 0.25,
                        maxScale: 8,
                        boundaryMargin: const EdgeInsets.all(256),
                        panEnabled: true,
                        scaleEnabled: true,
                        child: SizedBox(
                          width: iw * fitScale,
                          height: ih * fitScale,
                          child: ColoredBox(
                            color: Color(widget.backgroundColor),
                            child: Opacity(
                              opacity: (widget.layerOpacity / 100).clamp(
                                0.0,
                                1.0,
                              ),
                              child: RawImage(image: image, fit: BoxFit.fill),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// クリッピングのまとまりを示す左の括弧線。連続したクリッピング行を
/// 縦線でつなぎ、大元のレイヤーの行で横線を引いて終わる。
class _ClippingBracketPainter extends CustomPainter {
  const _ClippingBracketPainter({
    required this.color,
    required this.isBase,
    required this.isGroupTop,
  });

  final Color color;
  final bool isBase;
  final bool isGroupTop;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    const x = 2.0;
    final midY = size.height / 2;
    final top = isBase ? 0.0 : (isGroupTop ? 8.0 : 0.0);
    final bottom = isBase ? midY : size.height;
    canvas.drawLine(Offset(x, top), Offset(x, bottom), paint);
    // 行の中央からプレビューへ向かう横線。
    canvas.drawLine(Offset(x, midY), Offset(size.width - 1, midY), paint);
  }

  @override
  bool shouldRepaint(covariant _ClippingBracketPainter old) =>
      old.color != color ||
      old.isBase != isBase ||
      old.isGroupTop != isGroupTop;
}

/// レイヤー一覧の各行に表示するサムネイル。
///
/// `TileManager.compositeLayerToImage()`は合成結果を内部キャッシュして
/// おり、対象レイヤーのタイルに変更が無ければ再合成せずキャッシュ済み
/// 画像のclone()を返す。そのため呼び出し自体は軽量で、実際に重い
/// フル合成が走るのは対象レイヤーへ描画があった直後のみ。
///
/// 初回表示時に一度だけ生成しキャッシュする。以降の更新は
/// [_LayerPanelState]がストローク確定（UndoManagerのpush）を検知して
/// 現在選択中のレイヤーのみキーを変えて再生成させる仕組みに任せる
/// （「サムネイルはペンを離した瞬間に現在レイヤーのみ更新する」）。
class _LayerThumbnail extends StatefulWidget {
  final String projectId;
  final String sceneId;
  final int frameIndex;
  final String layerId;
  final int backgroundColor;
  final int layerOpacity;
  final double width;
  final double height;

  const _LayerThumbnail({
    super.key,
    required this.projectId,
    required this.sceneId,
    required this.frameIndex,
    required this.layerId,
    required this.backgroundColor,
    required this.layerOpacity,
    this.width = 24,
    this.height = 24,
  });

  @override
  State<_LayerThumbnail> createState() => _LayerThumbnailState();
}

class _LayerThumbnailState extends State<_LayerThumbnail> {
  ui.Image? _image;
  TileManager? _tiles;
  String? _key;
  bool _generating = false;
  bool _generateAgain = false;

  @override
  void initState() {
    super.initState();
    final ps = context.read<ProjectService>();
    _tiles = ps.tileManagerOf(widget.projectId);
    _key = ps.tileKeyFor(
      widget.projectId,
      widget.sceneId,
      widget.frameIndex,
      widget.layerId,
    );
    // 結合・フィルター・取り消しなどでこのレイヤーの画素が置き換わったら
    // 描き直す（取り消しの数だけで見ると、選んでいないレイヤーの絵が変わった
    // とき〔下と結合した結合先〕に古いまま残った）。
    _tiles!.addLayerContentListener(_onLayerContentChanged);
    _generate();
  }

  void _onLayerContentChanged(String key) {
    if (key == _key && mounted) _generate();
  }

  Future<void> _generate() async {
    if (_generating) {
      _generateAgain = true;
      return;
    }
    _generating = true;
    final tileManager = _tiles!;
    // Render this layer's actual raster tiles over the PROJECT'S paper
    // colour. A transparent layer alone would otherwise look like the
    // palette's grey placeholder and fail to show the intended result.
    final full = await tileManager.compositeLayerToImage(_key!);
    ui.Image thumb;
    try {
      thumb = await renderLayerThumbnail(
        full,
        backgroundColor: widget.backgroundColor,
        opacity: widget.layerOpacity,
        size: 48,
      );
    } finally {
      full.dispose();
      _generating = false;
    }
    if (!mounted) {
      thumb.dispose();
      return;
    }
    final old = _image;
    setState(() => _image = thumb);
    old?.dispose();
    if (_generateAgain) {
      _generateAgain = false;
      _generate();
    }
  }

  @override
  void dispose() {
    _tiles?.removeLayerContentListener(_onLayerContentChanged);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return Container(
      width: widget.width,
      height: widget.height,
      color: Color(widget.backgroundColor),
      child: image == null ? null : RawImage(image: image, fit: BoxFit.contain),
    );
  }
}

/// The selection layer's thumbnail: the selection in the canvas's selection
/// colour over the paper, fitted like a layer's thumbnail.
class _SelectionMaskThumbnailPainter extends CustomPainter {
  _SelectionMaskThumbnailPainter({
    required this.mask,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.paper,
  });

  final Uint8List? mask;
  final int canvasWidth;
  final int canvasHeight;
  final Color paper;

  // The canvas shows the selection in this blue (see-through there); here it
  // is drawn stronger so the small shape reads.
  static const Color _tint = Color(0xCC2196F3);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = paper);
    final mask = this.mask;
    if (mask == null ||
        canvasWidth <= 0 ||
        canvasHeight <= 0 ||
        mask.length != canvasWidth * canvasHeight) {
      return;
    }
    final fit = math.min(size.width / canvasWidth, size.height / canvasHeight);
    final w = canvasWidth * fit;
    final h = canvasHeight * fit;
    final left = (size.width - w) / 2;
    final top = (size.height - h) / 2;
    // Two samples per logical pixel are enough for a 24px mark.
    final cols = math.max(1, (w * 2).round());
    final rows = math.max(1, (h * 2).round());
    final cellW = w / cols;
    final cellH = h / rows;
    final path = Path();
    for (var r = 0; r < rows; r++) {
      final y = ((r + 0.5) / rows * canvasHeight).floor().clamp(
        0,
        canvasHeight - 1,
      );
      for (var c = 0; c < cols; c++) {
        final x = ((c + 0.5) / cols * canvasWidth).floor().clamp(
          0,
          canvasWidth - 1,
        );
        if (mask[y * canvasWidth + x] == 0) continue;
        path.addRect(
          Rect.fromLTWH(left + c * cellW, top + r * cellH, cellW, cellH),
        );
      }
    }
    canvas.drawPath(path, Paint()..color = _tint);
  }

  @override
  bool shouldRepaint(_SelectionMaskThumbnailPainter old) =>
      !identical(old.mask, mask) ||
      old.canvasWidth != canvasWidth ||
      old.canvasHeight != canvasHeight ||
      old.paper != paper;
}

/// レイヤーの行の右の操作（︙・結合・削除・並べ替え）の押せる所。
///
/// 印は16pxのまま、印の間の隙間（以前は8pxずつの空白）を押せる所に含めて
/// ドックでは26×26、スマホでは40×40。印と印の間も押せる所に含める。
class _RowActionTarget extends StatelessWidget {
  const _RowActionTarget({required this.child, required this.extent});

  final Widget child;
  final double extent;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: extent,
    height: extent,
    child: Center(child: child),
  );
}

/// [palette] (the layer list of a frame, front first) with the timeline
/// materials (text, image, video) where the canvas draws them ([drawn]). The
/// scene's 重なり順 puts each material in front of or behind the frame's
/// drawing, whatever its place in the layer list, and a material kept in
/// another frame is listed after this frame's own layers. Shown in the list's
/// order, a material drawn in front was listed under the drawing on every
/// frame but its first.
List<model.Layer> layersInDrawnOrder(
  List<model.Layer> palette,
  List<model.Layer> drawn,
) {
  final at = {for (var i = 0; i < drawn.length; i++) drawn[i].id: i};
  final clips = [
    for (final l in palette)
      // A material put into a folder stays with its folder.
      if (isTimelineClipType(l.type) &&
          l.parentFolderId == null &&
          at.containsKey(l.id))
        l,
  ]..sort((a, b) => at[a.id]!.compareTo(at[b.id]!));
  if (clips.isEmpty) return palette;
  final clipIds = {for (final l in clips) l.id};
  var frameStart = drawn.length;
  for (final l in palette) {
    final i = at[l.id];
    if (i != null && !clipIds.contains(l.id) && i < frameStart) {
      frameStart = i;
    }
  }
  return [
    for (final c in clips)
      if (at[c.id]! < frameStart) c,
    for (final l in palette)
      if (!clipIds.contains(l.id)) l,
    for (final c in clips)
      if (at[c.id]! > frameStart) c,
  ];
}

/// [_pickAutofillPart]で選んだ結果（[part]がnullなら、パーツなしで足す）。
class _AutofillPartChoice {
  const _AutofillPartChoice(this.part);

  final AutofillPart? part;
}
