import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import '../../../widgets/app_toast_messenger.dart';
import '../../../widgets/project_duration_limit_dialog.dart';
import 'package:provider/provider.dart';

import '../../../engine/layer_compositor.dart';
import '../../../engine/tile_manager.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/layer.dart';
import '../../../models/scene.dart';
import '../../../services/premium_service.dart';
import '../../../services/project_service.dart';
import '../../../widgets/labeled_slider.dart';
import '../../../widgets/frame_hold_marks.dart';
import '../../../widgets/frame_preview_background.dart';
import '../../../widgets/keep_together_text.dart';
import '../../../widgets/menu_action_label.dart';
import '../../../config/accent_text_theme.dart';
import '../../../widgets/typing_dialog_inset.dart';

class FrameStripWidget extends StatefulWidget {
  final int currentFrame;
  final String projectId;
  final String sceneId;
  final ValueChanged<int> onFrameSelected;
  final bool multiSelectMode;
  final Set<int> selectedFrames;
  final ValueChanged<int>? onFrameToggle;

  /// Whether the canvas is showing transparency (its checkerboard) instead
  /// of the project's background colour; the previews follow it.
  final bool showTransparency;

  /// PC/DeX uses smaller thumbnails to expose more frames without taking
  /// mobile's larger touch-oriented cells away.
  final bool desktopMode;
  const FrameStripWidget({
    super.key,
    required this.currentFrame,
    required this.projectId,
    required this.sceneId,
    required this.onFrameSelected,
    this.multiSelectMode = false,
    this.selectedFrames = const {},
    this.onFrameToggle,
    this.showTransparency = false,
    this.desktopMode = false,
  });

  /// Phone strip: 50px cells plus 3px above and below.
  static const double height = 56;

  /// Desktop strip: 36px cells plus 3px above and below (PC密度、
  /// 従来44pxセル・50px）。
  static const double desktopHeight = 42;

  @override
  State<FrameStripWidget> createState() => _FrameStripWidgetState();
}

class _FrameStripWidgetState extends State<FrameStripWidget> {
  final Map<int, int> _refreshTick = {};
  final ScrollController _scrollController = ScrollController();
  bool _userScrolled = false;
  bool _dragScrolled = false;
  int? _scrollSelectedFrame;
  Timer? _wheelSnap;

  /// Bumped when the strip's scroll metrics change. When frames are removed
  /// (undo of an add) the list shrinks and the scroll position is corrected
  /// during layout without notifying the controller, so the "+" cell, which
  /// is placed from the offset, would stay where it was and cover the current
  /// frame (the current-frame outline then looked as if it were on "+").
  final ValueNotifier<int> _metricsChanged = ValueNotifier<int>(0);
  static const double _phoneItemExtent = 50;
  static const double _desktopItemExtent = 36;

  double get _itemExtent =>
      widget.desktopMode ? _desktopItemExtent : _phoneItemExtent;

  double get _stripHeight => widget.desktopMode
      ? FrameStripWidget.desktopHeight
      : FrameStripWidget.height;

  /// 一覧の左右の空き（最初のコマの前・最後のコマの後）の幅。組み立ての
  /// たびに覚えておき、長押しメニューの位置決め（押したコマの枠）に使う。
  /// 幅は組み立て時にしか変わらない（送り量は押したときに読む）ため、
  /// 組み立て時の値で足りる。
  double _sidePadding = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
  }

  @override
  void didUpdateWidget(covariant FrameStripWidget old) {
    super.didUpdateWidget(old);
    if (old.multiSelectMode != widget.multiSelectMode) _wheelSnap?.cancel();
    if (old.currentFrame != widget.currentFrame ||
        old.sceneId != widget.sceneId) {
      final left = old.currentFrame;
      _refreshTick[left] = (_refreshTick[left] ?? 0) + 1;
      final followedScroll =
          old.sceneId == widget.sceneId &&
          _scrollSelectedFrame == widget.currentFrame;
      _scrollSelectedFrame = null;
      if (followedScroll) return;
      _wheelSnap?.cancel();
      _userScrolled = false;
      _dragScrolled = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
    }
  }

  // レイアウト切り替えの途中は古い段と新しい段が一瞬並び、同じ
  // コントローラーが2つのスクロールに付く。その間にoffset/positionを
  // 読むと「attached to multiple scroll views」で落ちたので、1つに
  // 定まらない間は先頭の位置を使い、送る操作は次のフレームへ回す。
  double get _scrollOffset =>
      _scrollController.positions.firstOrNull?.pixels ?? 0;

  void _scrollToCurrent() {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.positions.singleOrNull;
    if (position == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
      return;
    }
    final target = (widget.currentFrame * _itemExtent).clamp(
      0.0,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < 0.001) return;
    _scrollController.jumpTo(target);
  }

  bool _handleScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is UserScrollNotification &&
        notification.direction != ScrollDirection.idle) {
      _userScrolled = true;
      _wheelSnap?.cancel();
    } else if (notification is ScrollUpdateNotification && _userScrolled) {
      _dragScrolled |= notification.dragDetails != null;
      _selectNearestFrame();
    } else if (notification is ScrollEndNotification && _userScrolled) {
      _userScrolled = false;
      final wasDrag = _dragScrolled;
      _dragScrolled = false;
      if (wasDrag) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_userScrolled && !widget.multiSelectMode) _scrollToCurrent();
        });
      } else {
        // Wheel scrolling sends an end notification for each increment.
        // Snap after the increments stop so small deltas add up to a frame.
        _wheelSnap = Timer(const Duration(milliseconds: 120), () {
          if (!_userScrolled && !widget.multiSelectMode) _scrollToCurrent();
        });
      }
    }
    return false;
  }

  void _selectNearestFrame() {
    if (!mounted || widget.multiSelectMode || !_scrollController.hasClients) {
      return;
    }
    final total = context.read<ProjectService>().frameCount(
      widget.projectId,
      widget.sceneId,
    );
    if (total == 0) return;
    final nearest = (_scrollOffset / _itemExtent).round().clamp(0, total - 1);
    // A held cell selects the drawing it holds.
    final drawn = context.read<ProjectService>().drawnFrameIndex(
      widget.projectId,
      widget.sceneId,
      nearest,
    );
    if (drawn != (_scrollSelectedFrame ?? widget.currentFrame)) {
      _scrollSelectedFrame = drawn;
      widget.onFrameSelected(drawn);
    }
  }

  @override
  void dispose() {
    _wheelSnap?.cancel();
    _scrollController.dispose();
    _metricsChanged.dispose();
    super.dispose();
  }

  bool _canAddFrames(BuildContext context, ProjectService service, int count) {
    final premium = context.read<PremiumService>();
    final maxSeconds = premium.maxProjectDurationSeconds;
    final isPremium = premium.isFeatureAvailable(
      PremiumFeature.unlimitedDuration,
    );
    final projected = service.projectedDurationSeconds(
      widget.projectId,
      frameDelta: count,
    );
    if (projected <= maxSeconds) return true;
    showProjectDurationLimit(context, hasUnlimitedDuration: isPremium);
    return false;
  }

  void _showBatchAddDialog(BuildContext context, ProjectService service) {
    final l10n = AppLocalizations.of(context)!;
    var count = 2;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          return AlertDialog(
            // スライダーを画面の横幅いっぱいに使えるよう、ダイアログを
            // 既定（左右40px空け、内容が狭ければ幅280）より広く取る。
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 24,
            ),
            title: Row(
              children: [
                Icon(Icons.library_add_rounded, color: AccentTextTheme.of(ctx)),
                const SizedBox(width: 8),
                Expanded(child: Text(l10n.frameStripBulkAddTitle)),
              ],
            ),
            // アプリのほかのスライダーと同じ形：1行目に名前と枚数（押すと
            // 打てる）、2行目に［－］スライダー［＋］。
            content: SizedBox(
              width: 480,
              child: LabeledSlider(
                key: const ValueKey('frameStripBulkAddCount'),
                label: l10n.timelineDurationFramesLabel,
                valueText: '$count',
                unit: l10n.frameStripBulkAddUnit,
                value: count.toDouble(),
                min: 1,
                max: 100,
                divisions: 99,
                sliderLabel: '$count',
                onChanged: (v) => setS(() => count = v.round().clamp(1, 100)),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.commonCancel),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.add_rounded),
                onPressed: () {
                  final addCount = count.clamp(1, 100);
                  if (!_canAddFrames(context, service, addCount)) return;
                  service.editTimeline(
                    widget.projectId,
                    l10n.frameStripBulkAddTitle,
                    () {
                      for (var i = 0; i < addCount; i++) {
                        service.addFrame(widget.projectId, widget.sceneId);
                      }
                    },
                    changesTiles: false,
                  );
                  Navigator.pop(ctx);
                },
                label: Text(l10n.commonOk),
              ),
            ],
          );
        },
      ),
    );
  }

  void _duplicateFrameAt(ProjectService service, int index) {
    final hold = service.frameHold(widget.projectId, widget.sceneId, index);
    if (!_canAddFrames(context, service, hold)) return;
    service.duplicateFrame(widget.projectId, widget.sceneId, index);
    widget.onFrameSelected(index + hold);
  }

  void _deleteFrameAt(ProjectService service, int index) {
    service.removeFrameWithHold(widget.projectId, widget.sceneId, index);
    final left = service.frameCount(widget.projectId, widget.sceneId);
    widget.onFrameSelected(index.clamp(0, left - 1));
  }

  void _holdFrameAt(ProjectService service, int index) {
    _showHoldDialog(
      context,
      service,
      index,
      service.frameHold(widget.projectId, widget.sceneId, index),
    );
  }

  /// PCでは今のコマの複製・削除・保持を帯の左に常時出す（長押し／
  /// 右クリックのメニューだけでは、よく使う操作が隠れてしまう）。
  Widget _frameActionCluster(
    ProjectService service,
    AppLocalizations l10n,
    int total,
  ) {
    final drawn = service.drawnFrameIndex(
      widget.projectId,
      widget.sceneId,
      widget.currentFrame.clamp(0, total == 0 ? 0 : total - 1),
    );
    final enabled = !widget.multiSelectMode && total > 0;
    Widget button(Key key, IconData icon, String tooltip, VoidCallback? onTap) {
      return IconButton(
        key: key,
        icon: Icon(icon, size: 18),
        tooltip: tooltip,
        // compactだと34×40px指定の最小値が8px引かれて縮む。
        visualDensity: VisualDensity.standard,
        constraints: const BoxConstraints.tightFor(width: 34, height: 40),
        padding: EdgeInsets.zero,
        onPressed: onTap,
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(
          const ValueKey('frameStripDuplicateButton'),
          Icons.copy_all_outlined,
          l10n.commonDuplicate,
          enabled ? () => _duplicateFrameAt(service, drawn) : null,
        ),
        button(
          const ValueKey('frameStripDeleteButton'),
          Icons.delete_outline,
          l10n.commonDelete,
          enabled && total > 1 ? () => _deleteFrameAt(service, drawn) : null,
        ),
        button(
          const ValueKey('frameStripHoldButton'),
          Icons.timer_outlined,
          l10n.frameStripHoldMenuItem,
          enabled ? () => _holdFrameAt(service, drawn) : null,
        ),
        const VerticalDivider(width: 9, indent: 8, endIndent: 8),
      ],
    );
  }

  /// コマの長押しのメニュー：押したコマを対象に、複製・削除・保持セル数を
  /// 選べる（所有者の指定、2026-11-27「フレーム一覧の長押しで現在表示中の
  /// フレームを複製、削除、保持セル数変更できるようにします」）。メニューを
  /// 開いただけでは表示中のコマは変えない（監査11。以前は開いた時点で
  /// そのコマへ移っていた）。並べ替えはタイムラインで行う（横のスクロールと
  /// ぶつかるため）。複製・削除は取り消せる。
  ///
  /// [index] は押したコマの絵（保持セルでは先頭の絵）の番号で、複製・削除の
  /// 対象。[cellIndex] は一覧での押したコマの位置で、メニューの表示位置
  /// （押したコマの枠）にだけ使う。
  Future<void> _showFrameMenu(
    ProjectService service,
    int index,
    int cellIndex,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final box = context.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;
    // メニューは押したコマの枠へ出す（今のコマの枠ではない）。押したコマの
    // 横位置は、左右の空き＋コマ幅×位置－送り量で決まる。
    final offset = _scrollOffset;
    final cell = Rect.fromCenter(
      center: box.localToGlobal(
        Offset(
          _sidePadding + cellIndex * _itemExtent + _itemExtent / 2 - offset,
          box.size.height / 2,
        ),
        ancestor: overlay,
      ),
      width: _itemExtent,
      height: _itemExtent,
    );
    final total = service.frameCount(widget.projectId, widget.sceneId);
    final menuItemHeight = widget.desktopMode ? 40.0 : 56.0;
    final menuFontSize = widget.desktopMode ? 14.0 : 16.0;
    final choice = await showMenu<_FrameMenuAction>(
      context: context,
      position: RelativeRect.fromRect(cell, Offset.zero & overlay.size),
      items: [
        PopupMenuItem(
          key: const Key('frameStripMenuDuplicate'),
          value: _FrameMenuAction.duplicate,
          // PCはポインター向け40px、スマホは押しやすい56px。
          height: menuItemHeight,
          child: MenuActionLabel(
            icon: Icons.copy_all_outlined,
            label: l10n.commonDuplicate,
            fontSize: menuFontSize,
          ),
        ),
        PopupMenuItem(
          key: const Key('frameStripMenuDelete'),
          value: _FrameMenuAction.delete,
          // 最後の1コマは消せない（ProjectService.removeFrameも残す）。
          enabled: total > 1,
          height: menuItemHeight,
          child: MenuActionLabel(
            icon: Icons.delete_outline,
            label: l10n.commonDelete,
            fontSize: menuFontSize,
          ),
        ),
        PopupMenuItem(
          key: const Key('frameStripMenuHold'),
          value: _FrameMenuAction.hold,
          height: menuItemHeight,
          child: MenuActionLabel(
            icon: Icons.timer_outlined,
            label: l10n.frameStripHoldMenuItem,
            fontSize: menuFontSize,
          ),
        ),
      ],
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case _FrameMenuAction.duplicate:
        _duplicateFrameAt(service, index);
      case _FrameMenuAction.delete:
        _deleteFrameAt(service, index);
      case _FrameMenuAction.hold:
        _holdFrameAt(service, index);
    }
  }

  /// How the last hold change treated the frames after it; the dialog starts
  /// with it (while the app is open).
  static FrameHoldChange _lastHoldChange = FrameHoldChange.shift;

  void _showHoldDialog(
    BuildContext context,
    ProjectService service,
    int frameIndex,
    int currentHold,
  ) {
    final l10n = AppLocalizations.of(context)!;
    int hold = currentHold;
    var change = _lastHoldChange;
    const subtitleStyle = TextStyle(fontSize: 13, height: 1.4);
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          insetPadding: dialogInsetPadding(ctx),
          title: Text(l10n.frameStripHoldDialogTitle(frameIndex + 1)),
          scrollable: true,
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove),
                      tooltip: l10n.commonDecrease,
                      onPressed: hold > 1 ? () => setS(() => hold--) : null,
                    ),
                    Expanded(
                      child: Center(
                        heightFactor: 1,
                        child: Text(
                          '$hold',
                          style: const TextStyle(fontSize: 24),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add),
                      tooltip: l10n.commonIncrease,
                      onPressed: hold < ProjectService.maxFrameHold
                          ? () => setS(() => hold++)
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // 選択状態と変更通知はRadioGroupがまとめて持つ。
                RadioGroup<FrameHoldChange>(
                  groupValue: change,
                  onChanged: (value) {
                    if (value != null) setS(() => change = value);
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RadioListTile<FrameHoldChange>(
                        key: const Key('frameStripHoldShift'),
                        value: FrameHoldChange.shift,
                        titleAlignment: ListTileTitleAlignment.top,
                        contentPadding: EdgeInsets.zero,
                        title: wordsText(ctx, l10n.frameStripHoldShiftTitle),
                        subtitle: wordsText(
                          ctx,
                          l10n.frameStripHoldShiftSubtitle,
                          style: subtitleStyle,
                        ),
                      ),
                      RadioListTile<FrameHoldChange>(
                        key: const Key('frameStripHoldOverwrite'),
                        value: FrameHoldChange.overwrite,
                        titleAlignment: ListTileTitleAlignment.top,
                        contentPadding: EdgeInsets.zero,
                        title: wordsText(
                          ctx,
                          l10n.frameStripHoldOverwriteTitle,
                        ),
                        subtitle: wordsText(
                          ctx,
                          l10n.frameStripHoldOverwriteSubtitle,
                          style: subtitleStyle,
                        ),
                      ),
                    ],
                  ),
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
                // Frames added (shifted later, or past the end when
                // overwriting) count towards the work's length limit.
                final total = service.frameCount(
                  widget.projectId,
                  widget.sceneId,
                );
                final added = switch (change) {
                  FrameHoldChange.shift => hold - currentHold,
                  FrameHoldChange.overwrite => frameIndex + hold - total,
                };
                if (added > 0 && !_canAddFrames(ctx, service, added)) return;
                _lastHoldChange = change;
                service.setFrameHold(
                  widget.projectId,
                  widget.sceneId,
                  frameIndex,
                  hold,
                  change: change,
                );
                Navigator.pop(ctx);
              },
              child: Text(l10n.commonOk),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<ProjectService>();
    final l10n = AppLocalizations.of(context)!;
    final total = service.frameCount(widget.projectId, widget.sceneId);
    final tiles = service.tileManagerOf(widget.projectId);
    final scheme = Theme.of(context).colorScheme;
    // 「＋」セルのヒントは、アイコンと一緒にセル内へ2行で入るときだけ出す。
    // PCの小さいセルでも、はみ出す場合は「＋」だけにして長押しの説明へ任せる。
    final addHintStyle = TextStyle(
      fontSize: 9,
      height: 1.2,
      color: scheme.onSurfaceVariant,
    );
    final addHintPainter = TextPainter(
      text: TextSpan(text: l10n.frameStripBulkAddHint, style: addHintStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: _itemExtent - 6);
    // 印20px＋間1px＋ヒント2行がセルの内側に収まるか。
    final showAddHint = 20 + 1 + addHintPainter.height <= _itemExtent - 2;
    addHintPainter.dispose();
    final project = service.projects
        .where((p) => p.id == widget.projectId)
        .firstOrNull;
    final runs = HoldRuns.of(
      service.sceneOf(widget.projectId, widget.sceneId)?.frames ?? const [],
    );
    // 一覧の左右の空き（最初のコマの前・最後のコマの後）は何も無い所なので、
    // 押した指は下のキャンバスへ届ける（2本指で拡大縮小・移動できる）。
    // 透明な色で塗ると、塗った所全部が押せる所になって指を止めるので塗らない。
    final strip = SizedBox(
      height: _stripHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final sidePadding = ((constraints.maxWidth - _itemExtent) / 2).clamp(
            0.0,
            double.infinity,
          );
          _sidePadding = sidePadding;
          return NotificationListener<ScrollNotification>(
            onNotification: _handleScroll,
            child: Stack(
              children: [
                NotificationListener<ScrollMetricsNotification>(
                  onNotification: (notification) {
                    if (notification.depth == 0) _metricsChanged.value++;
                    return false;
                  },
                  child: ListView.builder(
                    controller: _scrollController,
                    scrollDirection: Axis.horizontal,
                    // コマ（と、その上で始めた横の送り）だけが一覧の操作。
                    hitTestBehavior: HitTestBehavior.deferToChild,
                    padding: EdgeInsets.symmetric(horizontal: sidePadding),
                    itemExtent: _itemExtent,
                    itemCount: total,
                    itemBuilder: (context, index) {
                      // A held cell shows the drawing before it for one more
                      // cell; choosing it chooses that drawing.
                      final drawn = service.drawnFrameIndex(
                        widget.projectId,
                        widget.sceneId,
                        index,
                      );
                      final heldCell = drawn != index;
                      final isChecked = widget.selectedFrames.contains(drawn);
                      final isSelected = widget.multiSelectMode && isChecked;
                      final hold = heldCell ? 1 : runs.holdOf(index);
                      return GestureDetector(
                        key: ValueKey('frameStripCell$index'),
                        // コマの上下の余白（3px）もコマの押せる所・送れる所。
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.multiSelectMode
                            ? () => widget.onFrameToggle?.call(drawn)
                            : () => widget.onFrameSelected(drawn),
                        onLongPress: widget.multiSelectMode
                            ? null
                            : () => _showFrameMenu(service, drawn, index),
                        // 右クリックでも同じメニュー（PCのマウス操作）。
                        onSecondaryTapUp: widget.multiSelectMode
                            ? null
                            : (_) => _showFrameMenu(service, drawn, index),
                        child: Container(
                          width: _itemExtent,
                          height: _itemExtent,
                          margin: const EdgeInsets.symmetric(vertical: 3),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? scheme.surfaceContainerHighest
                                : scheme.surfaceContainerHigh,
                            border: Border.all(
                              color: isSelected
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                              width: isSelected ? 2 : 1,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                // The background behind the picture's
                                // own rectangle, as on the canvas.
                                FramePreviewBackground(
                                  backgroundColor:
                                      project?.backgroundColor ?? 0xFFFFFFFF,
                                  showTransparency: widget.showTransparency,
                                  // The whole canvas's shape (its
                                  // picture fits in the cell).
                                  aspectRatio: project == null
                                      ? null
                                      : project.drawingWidth /
                                            project.drawingHeight,
                                  child: _FrameThumbnail(
                                    key: ValueKey(
                                      '$index-${_refreshTick[drawn] ?? 0}',
                                    ),
                                    projectId: widget.projectId,
                                    sceneId: widget.sceneId,
                                    frameIndex: index,
                                    tileManager: tiles,
                                    layers: service.layersOf(
                                      widget.projectId,
                                      widget.sceneId,
                                      index,
                                    ),
                                    backgroundColor: widget.showTransparency
                                        ? null
                                        : project?.backgroundColor,
                                  ),
                                ),
                                if (heldCell) HeldCellVeil(drawnFrame: drawn),
                                if (hold > 1)
                                  Positioned(
                                    top: 2,
                                    // Beside the check box while choosing.
                                    right: widget.multiSelectMode ? 18 : 2,
                                    child: HoldCountBadge(count: hold),
                                  ),
                                if (widget.multiSelectMode)
                                  Positioned(
                                    right: 2,
                                    top: 2,
                                    child: Icon(
                                      isChecked
                                          ? Icons.check_box
                                          : Icons.check_box_outline_blank,
                                      size: 14,
                                      color: isChecked
                                          ? scheme.primary
                                          : scheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                // The held ranges: one line from each drawn cell across the
                // cells it is held for, and the current frame's range.
                HoldRangeOverlay(
                  key: const Key('frameStripHoldRanges'),
                  runs: runs,
                  geometry: HoldCellGeometry(
                    lead: sidePadding,
                    extent: _itemExtent,
                    boxTop: (constraints.maxHeight - _itemExtent) / 2,
                    boxHeight: _itemExtent,
                  ),
                  scroll: _scrollController,
                  current: widget.currentFrame,
                ),
                AnimatedBuilder(
                  animation: Listenable.merge([
                    _scrollController,
                    _metricsChanged,
                  ]),
                  builder: (context, child) {
                    final offset = _scrollOffset;
                    final left = sidePadding + _itemExtent * total - offset;
                    if (left >= constraints.maxWidth) {
                      return const SizedBox.shrink();
                    }
                    return Positioned(
                      left: left,
                      top: 0,
                      bottom: 0,
                      width: _itemExtent,
                      child: child!,
                    );
                  },
                  child: GestureDetector(
                    // 自動テストがコマを番号指定でタップできるよう
                    // にするためのKey（見た目・挙動には影響しない）。
                    key: const ValueKey('frameStripAddCell'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (!_canAddFrames(context, service, 1)) return;
                      service.addFrame(widget.projectId, widget.sceneId);
                    },
                    onLongPress: () {
                      showIconActionDescription(
                        context,
                        AppLocalizations.of(context)!.frameStripBulkAddTitle,
                      );
                      _showBatchAddDialog(context, service);
                    },
                    onSecondaryTapUp: (_) =>
                        _showBatchAddDialog(context, service),
                    child: Container(
                      width: _itemExtent,
                      height: _itemExtent,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      decoration: BoxDecoration(
                        border: Border.all(color: scheme.outline),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add,
                            size: widget.desktopMode ? 18 : 20,
                            color: scheme.onSurfaceVariant,
                          ),
                          if (showAddHint) ...[
                            const SizedBox(height: 1),
                            // 長押しでまとめて追加できることが画面から分かるよう、
                            // 小さなヒントを付ける（監査10）。
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                              ),
                              child: Text(
                                l10n.frameStripBulkAddHint,
                                style: addHintStyle,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: Center(
                    child: Container(
                      key: const Key('canvasCurrentFrameOutline'),
                      width: _itemExtent,
                      height: _itemExtent,
                      // 今のコマの縁は選択の縁なので差し色の塗り（更新マーク
                      // 色は更新・注意の印だけ）。
                      decoration: BoxDecoration(
                        border: Border.all(color: scheme.primary, width: 3),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (!widget.desktopMode) return strip;
    return SizedBox(
      height: _stripHeight,
      child: Row(
        children: [
          _frameActionCluster(service, l10n, total),
          Expanded(child: strip),
        ],
      ),
    );
  }
}

enum _FrameMenuAction { duplicate, delete, hold }

class _FrameThumbnail extends StatefulWidget {
  final String projectId;
  final String sceneId;
  final int frameIndex;
  final TileManager tileManager;
  final List<Layer> layers;

  /// The project's opaque background, when the strip shows it (not the
  /// transparency checkerboard): blend modes act on it.
  final int? backgroundColor;
  const _FrameThumbnail({
    super.key,
    required this.projectId,
    required this.sceneId,
    required this.frameIndex,
    required this.tileManager,
    required this.layers,
    this.backgroundColor,
  });
  @override
  State<_FrameThumbnail> createState() => _FrameThumbnailState();
}

class _FrameThumbnailState extends State<_FrameThumbnail> {
  ui.Image? _image;
  int _renderRequest = 0;
  bool _refreshScheduled = false;
  @override
  void initState() {
    super.initState();
    widget.tileManager.addLayerContentListener(_layerChanged);
    widget.tileManager.addStrokeCommitListener(_layerChanged);
    _generate();
  }

  @override
  void didUpdateWidget(covariant _FrameThumbnail old) {
    super.didUpdateWidget(old);
    if (old.tileManager != widget.tileManager) {
      old.tileManager.removeLayerContentListener(_layerChanged);
      old.tileManager.removeStrokeCommitListener(_layerChanged);
      widget.tileManager.addLayerContentListener(_layerChanged);
      widget.tileManager.addStrokeCommitListener(_layerChanged);
    }
    if (old.tileManager != widget.tileManager ||
        old.projectId != widget.projectId ||
        old.sceneId != widget.sceneId ||
        old.frameIndex != widget.frameIndex ||
        old.backgroundColor != widget.backgroundColor ||
        !listEquals(old.layers, widget.layers)) {
      _generate();
    }
  }

  void _layerChanged(String key) {
    if (_refreshScheduled) return;
    final frame = widget;
    final projects = context.read<ProjectService>();
    final usesLayer = frame.layers.any(
      (layer) =>
          projects.tileKeyFor(
            frame.projectId,
            frame.sceneId,
            frame.frameIndex,
            layer.id,
          ) ==
          key,
    );
    if (!usesLayer) return;
    _refreshScheduled = true;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      _refreshScheduled = false;
      if (mounted) _generate();
    });
    binding.ensureVisualUpdate();
  }

  Future<void> _generate() async {
    final request = ++_renderRequest;
    final frame = widget;
    final ps = context.read<ProjectService>();
    final tileManager = frame.tileManager;
    final drawW = tileManager.canvasWidth;
    final drawH = tileManager.canvasHeight;
    if (drawW <= 0 || drawH <= 0) return;
    // The whole canvas, not only the exported frame (the owner's request,
    // 2026-12-06: previews show the whole canvas by default).
    final layers = frame.layers;
    final keyframes = ps.frameKeyframes(
      frame.projectId,
      frame.sceneId,
      frame.frameIndex,
    );
    final fullImage = await LayerCompositor.composite(
      tileManager,
      layers,
      (l) =>
          ps.tileKeyFor(frame.projectId, frame.sceneId, frame.frameIndex, l.id),
      drawW,
      drawH,
      keyframeOf: keyframes.keyframeOf,
      groupKeyframeOf: keyframes.groupKeyframeOf,
      transformOf: keyframes.transformOf,
      meshOf: keyframes.meshOf,
      paperColor: LayerCompositor.paperForBlendModes(
        layers,
        frame.backgroundColor,
      ),
    );
    const thumbW = 96;
    final thumbH = (thumbW * drawH / drawW).round().clamp(1, 300).toInt();
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawImageRect(
      fullImage,
      ui.Rect.fromLTWH(0, 0, drawW.toDouble(), drawH.toDouble()),
      ui.Rect.fromLTWH(0, 0, thumbW.toDouble(), thumbH.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    fullImage.dispose();
    final picture = recorder.endRecording();
    final thumb = await picture.toImage(thumbW, thumbH);
    picture.dispose();
    if (!mounted || request != _renderRequest) {
      thumb.dispose();
      return;
    }
    final old = _image;
    setState(() => _image = thumb);
    old?.dispose();
  }

  @override
  void dispose() {
    widget.tileManager.removeLayerContentListener(_layerChanged);
    widget.tileManager.removeStrokeCommitListener(_layerChanged);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) return const SizedBox.shrink();
    // Keeps the canvas's proportions (FramePreviewBackground has already
    // given it the picture's own rectangle, so it fills that exactly).
    return RawImage(image: image, fit: BoxFit.contain);
  }
}
