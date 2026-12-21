import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/font_fallback.dart';
import '../../../config/signal_colors.dart';
import '../../../engine/keyframe_ops.dart';
import '../../../engine/layer_keyframe_engine.dart';
import '../../../engine/undo_manager.dart';
import '../../../l10n/app_localizations.dart';
import '../../../l10n/creative_preset_labels.dart';
import '../../../models/layer.dart' as model;
import '../../../models/layer_keyframe.dart';
import '../../../services/project_service.dart';
import '../../../widgets/confirm_delete.dart';
import '../../../widgets/drag_handle_bar.dart';
import '../../../widgets/keep_together_text.dart';
import '../../../widgets/keyframe_preview.dart';
import '../../../widgets/labeled_slider.dart';
import 'keyframe_graph_editor.dart';

/// イージング種別の表示名（一覧の行・編集シートの選択チップの両方で使う）。
String layerKeyframeEasingLabel(
  AppLocalizations l10n,
  LayerKeyframeEasing easing,
) => switch (easing) {
  LayerKeyframeEasing.linear => l10n.layerKeyframeEasingLinear,
  LayerKeyframeEasing.easeIn => l10n.layerKeyframeEasingEaseIn,
  LayerKeyframeEasing.easeOut => l10n.layerKeyframeEasingEaseOut,
  LayerKeyframeEasing.easeInOut => l10n.layerKeyframeEasingEaseInOut,
  LayerKeyframeEasing.bounceOut => l10n.layerKeyframeEasingBounceOut,
  LayerKeyframeEasing.hold => l10n.layerKeyframeEasingHold,
  LayerKeyframeEasing.easeOutBack => l10n.layerKeyframeEasingEaseOutBack,
  LayerKeyframeEasing.easeInBack => l10n.layerKeyframeEasingEaseInBack,
};

/// プロパティの組の表示名（分離キーのチップ・一覧で使う）。
String layerKeyframePropertyGroupLabel(AppLocalizations l10n, String group) =>
    switch (group) {
      'position' => l10n.keyframePropertyPosition,
      'scale' => l10n.layerKeyframeScaleLabel,
      'rotation' => l10n.layerKeyframeRotationLabel,
      'opacity' => l10n.layerKeyframeOpacityLabel,
      'anchor' => l10n.keyframePropertyAnchor,
      _ => l10n.keyframePropertySkew,
    };

/// そのキーが動かす組の名前（全プロパティのキーでは空）。
List<String> layerKeyframePropertyGroupNames(
  AppLocalizations l10n,
  LayerKeyframe kf,
) => [
  if (kf.properties != null)
    for (final entry in layerKeyframePropertyGroups.entries)
      if (entry.value.any(kf.properties!.contains))
        layerKeyframePropertyGroupLabel(l10n, entry.key),
];

/// "How it goes on to the next keyframe": the curves as chips. Layers,
/// materials and the camera choose it the same way.
class KeyframeEasingChoices extends StatelessWidget {
  final LayerKeyframeEasing easing;
  final ValueChanged<LayerKeyframeEasing> onChanged;

  const KeyframeEasingChoices({
    super.key,
    required this.easing,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.layerKeyframeEasingLabel,
          style: const TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final choice in LayerKeyframeEasing.values)
              ChoiceChip(
                key: ValueKey('keyframeEasing-${choice.name}'),
                label: Text(
                  layerKeyframeEasingLabel(l10n, choice),
                  style: const TextStyle(fontSize: 12),
                ),
                selected: easing == choice,
                onSelected: (_) => onChanged(choice),
              ),
          ],
        ),
      ],
    );
  }
}

/// 保存先フレームに既存のキーフレームがあるときの上書き確認。true なら
/// 上書きしてよい。上書きもタイムラインの Undo で戻せる操作のため、削除確認
/// の既定文言（取り消せません）は使わず専用の文言にする。
Future<bool> _confirmKeyframeOverwrite(
  BuildContext context, {
  required int frameNumber,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.layerKeyframeEditTitle(frameNumber)),
      content: messageText(l10n.layerKeyframeOverwriteConfirmBody(frameNumber)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          style: warningFilledButtonStyle(ctx),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l10n.layerKeyframeOverwriteAction),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// レイヤー単位の位置・拡大縮小・回転キーフレーム（パーツ単位アニメーション）を
/// 一覧・追加・編集・削除するシート。カメラキーフレームと違い専用のタイムライン
/// トラックは持たせず、レイヤーパネルの「詳細設定」から開く一覧形式にすることで、
/// レイヤーの数だけトラックが増える複雑さを避けている。
/// [onChanged]は保存後のキーフレーム一覧を呼び出し元へ渡すコールバック。
void showLayerKeyframeSheet(
  BuildContext context, {
  required model.Layer layer,
  required ProjectService projects,
  required String projectId,
  required String sceneId,
  required int currentFrame,
  required int totalFrames,
  required int canvasWidth,
  required int canvasHeight,
  required ValueChanged<List<LayerKeyframe>> onChanged,
  ValueChanged<String?>? onParentChanged,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _LayerKeyframeListSheet(
      projects: projects,
      projectId: projectId,
      sceneId: sceneId,
      layerId: layer.id,
      parentLayerId: layer.parentLayerId,
      onParentChanged: onParentChanged,
      layerName: editingLayerLabel(AppLocalizations.of(context)!, layer),
      initialKeyframes: layer.keyframes,
      currentFrame: currentFrame,
      totalFrames: totalFrames,
      canvasWidth: canvasWidth,
      canvasHeight: canvasHeight,
      onChanged: onChanged,
    ),
  );
}

/// レイヤーグループのキーフレームを一覧・追加・編集・削除するシート。
/// 中身は[showLayerKeyframeSheet]と共通（対象が1レイヤーかグループかの
/// 違いだけで、キーフレームの構造・補間方法は同じため）。
void showLayerGroupKeyframeSheet(
  BuildContext context, {
  required String groupName,
  required List<LayerKeyframe> initialKeyframes,
  required ProjectService projects,
  required String projectId,
  required String sceneId,
  required String groupId,
  required int currentFrame,
  required int totalFrames,
  required int canvasWidth,
  required int canvasHeight,
  required ValueChanged<List<LayerKeyframe>> onChanged,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _LayerKeyframeListSheet(
      projects: projects,
      projectId: projectId,
      sceneId: sceneId,
      groupId: groupId,
      layerName: groupName,
      initialKeyframes: initialKeyframes,
      currentFrame: currentFrame,
      totalFrames: totalFrames,
      canvasWidth: canvasWidth,
      canvasHeight: canvasHeight,
      onChanged: onChanged,
    ),
  );
}

/// PCの詳細ペインへ埋め込むキーフレーム一覧（ボトムシートにしない）。
class LayerKeyframePanel extends StatelessWidget {
  const LayerKeyframePanel({
    super.key,
    required this.layer,
    required this.projects,
    required this.projectId,
    required this.sceneId,
    required this.currentFrame,
    required this.totalFrames,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.onChanged,
    this.onParentChanged,
    this.onClose,
  });
  final model.Layer layer;
  final ProjectService projects;
  final String projectId;
  final String sceneId;
  final int currentFrame;
  final int totalFrames;
  final int canvasWidth;
  final int canvasHeight;
  final ValueChanged<List<LayerKeyframe>> onChanged;
  final ValueChanged<String?>? onParentChanged;
  final VoidCallback? onClose;
  @override
  Widget build(BuildContext context) => _LayerKeyframeListSheet(
    projects: projects,
    projectId: projectId,
    sceneId: sceneId,
    layerId: layer.id,
    parentLayerId: layer.parentLayerId,
    onParentChanged: onParentChanged,
    layerName: editingLayerLabel(AppLocalizations.of(context)!, layer),
    initialKeyframes: layer.keyframes,
    currentFrame: currentFrame,
    totalFrames: totalFrames,
    canvasWidth: canvasWidth,
    canvasHeight: canvasHeight,
    onChanged: onChanged,
    embedded: true,
    onClose: onClose,
  );
}

class LayerGroupKeyframePanel extends StatelessWidget {
  const LayerGroupKeyframePanel({
    super.key,
    required this.groupName,
    required this.initialKeyframes,
    required this.projects,
    required this.projectId,
    required this.sceneId,
    required this.groupId,
    required this.currentFrame,
    required this.totalFrames,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.onChanged,
    this.onClose,
  });
  final String groupName;
  final List<LayerKeyframe> initialKeyframes;
  final ProjectService projects;
  final String projectId;
  final String sceneId;
  final String groupId;
  final int currentFrame;
  final int totalFrames;
  final int canvasWidth;
  final int canvasHeight;
  final ValueChanged<List<LayerKeyframe>> onChanged;
  final VoidCallback? onClose;
  @override
  Widget build(BuildContext context) => _LayerKeyframeListSheet(
    projects: projects,
    projectId: projectId,
    sceneId: sceneId,
    groupId: groupId,
    layerName: groupName,
    initialKeyframes: initialKeyframes,
    currentFrame: currentFrame,
    totalFrames: totalFrames,
    canvasWidth: canvasWidth,
    canvasHeight: canvasHeight,
    onChanged: onChanged,
    embedded: true,
    onClose: onClose,
  );
}

class _LayerKeyframeListSheet extends StatefulWidget {
  final ProjectService projects;
  final String projectId;
  final String sceneId;
  final String? layerId;
  final String? groupId;
  final String? parentLayerId;
  final ValueChanged<String?>? onParentChanged;
  final String layerName;
  final List<LayerKeyframe> initialKeyframes;
  final int currentFrame;
  final int totalFrames;
  final int canvasWidth;
  final int canvasHeight;
  final ValueChanged<List<LayerKeyframe>> onChanged;
  final bool embedded;
  final VoidCallback? onClose;
  const _LayerKeyframeListSheet({
    required this.projects,
    required this.projectId,
    required this.sceneId,
    this.layerId,
    this.groupId,
    this.parentLayerId,
    this.onParentChanged,
    required this.layerName,
    required this.initialKeyframes,
    required this.currentFrame,
    required this.totalFrames,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.onChanged,
    this.embedded = false,
    this.onClose,
  });

  @override
  State<_LayerKeyframeListSheet> createState() =>
      _LayerKeyframeListSheetState();
}

class _LayerKeyframeListSheetState extends State<_LayerKeyframeListSheet> {
  late List<LayerKeyframe> _keyframes = [...widget.initialKeyframes];
  final _engine = LayerKeyframeEngine();
  late String? _parentLayerId = widget.parentLayerId;

  /// コピーしたキーフレーム（シートを閉じても残る）。
  static List<LayerKeyframe> _clipboard = const [];

  /// 削除の知らせ（シートの中に置く、取り消し付きの帯）。モーダルシートの
  /// 上から出す SnackBar は、シートの下の Scaffold に描かれてシートに
  /// 隠れ、「元に戻す」が押せなかった（シートが知らせを覆う）。そのため
  /// 知らせはシートの中に置き、4秒で消える。
  LayerKeyframe? _deletedKeyframe;
  VoidCallback? _deletedUndo;
  Timer? _deletedNoticeTimer;

  @override
  void dispose() {
    _deletedNoticeTimer?.cancel();
    super.dispose();
  }

  void _undoDelete() {
    final undo = _deletedUndo;
    _deletedNoticeTimer?.cancel();
    _deletedNoticeTimer = null;
    _deletedUndo = null;
    _deletedKeyframe = null;
    undo?.call();
  }

  void _persist() {
    _keyframes.sort((a, b) => a.frameIndex.compareTo(b.frameIndex));
    widget.onChanged(_keyframes);
    setState(() {});
  }

  /// アプリ全体の Undo 履歴。画面に提供されていない場合は null になり、
  /// 削除の知らせには取り消しボタンを付けない。
  UndoManager? _undoManagerOrNull() {
    try {
      return context.read<UndoManager>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  void _addAtCurrentFrame() async {
    final exists = _keyframes.any((k) => k.frameIndex == widget.currentFrame);
    if (exists) {
      final overwrite = await _confirmKeyframeOverwrite(
        context,
        frameNumber: widget.currentFrame + 1,
      );
      if (!overwrite || !mounted) return;
    }
    // 既存キーフレームから現在フレームの補間値を初期値にすることで、
    // 「今見えている位置」からの微調整として編集を始められるようにする。
    final base = _engine.valueAt(_keyframes, widget.currentFrame);
    final kf = base.copyWith(frameIndex: widget.currentFrame);
    _editKeyframe(
      kf,
      isNew: true,
      // 追加時に確認済みのフレームは、編集シートの保存時に再度確認しない。
      confirmedOverwriteFrameIndex: exists ? widget.currentFrame : null,
    );
  }

  void _editKeyframe(
    LayerKeyframe kf, {
    required bool isNew,
    int? confirmedOverwriteFrameIndex,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _LayerKeyframeEditSheet(
        projects: widget.projects,
        projectId: widget.projectId,
        sceneId: widget.sceneId,
        layerId: widget.layerId,
        groupId: widget.groupId,
        keyframe: kf,
        totalFrames: widget.totalFrames,
        canvasWidth: widget.canvasWidth,
        canvasHeight: widget.canvasHeight,
        isNew: isNew,
        occupiedKeys: _keyframes,
        confirmedOverwriteFrameIndex: confirmedOverwriteFrameIndex,
        onSave: (newKf) {
          setState(() {
            // 同じフレームでもプロパティが重ならない分離キーは残す。
            // 重なる分だけ新しいキーへ置き換える（従来キーの残りは
            // 分離キーとして残す）。
            final kept = <LayerKeyframe>[];
            for (final k in _keyframes) {
              final isEdited =
                  !isNew &&
                  k.frameIndex == kf.frameIndex &&
                  k.properties == kf.properties;
              if (isEdited) continue;
              if (k.frameIndex != newKf.frameIndex ||
                  !k.overlapsProperties(newKf)) {
                kept.add(k);
              } else if (newKf.properties != null) {
                final rest = LayerKeyframeProperty.values
                    .where(
                      (prop) =>
                          k.hasProperty(prop) &&
                          !newKf.properties!.contains(prop),
                    )
                    .toSet();
                if (rest.isNotEmpty) {
                  kept.add(k.copyWith(properties: rest));
                }
              }
            }
            _keyframes = kept..add(newKf);
          });
          _persist();
        },
        onDelete: isNew ? null : () => _removeKeyframeAndNotify(kf),
      ),
    );
  }

  /// 一覧の行のゴミ箱：確認してから削除する。
  Future<void> _deleteFromList(LayerKeyframe kf) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await confirmDelete(
      context,
      message: l10n.layerKeyframeDeleteConfirmBody(kf.frameIndex + 1),
    );
    if (!confirmed || !mounted) return;
    _removeKeyframeAndNotify(kf);
  }

  /// 削除の除去・保存・知らせまでを一か所で行う（編集シートのゴミ箱も、
  /// 確認後にここへ来る）。取り消しは、削除がアプリ全体の Undo 履歴に
  /// 積まれた直後の1件へ戻す。
  void _removeKeyframeAndNotify(LayerKeyframe kf) {
    final undoManager = _undoManagerOrNull();
    final beforePoint = undoManager?.historyPointFor(widget.projectId);
    setState(
      () => _keyframes = _keyframes
          .where(
            (k) =>
                k.frameIndex != kf.frameIndex || k.properties != kf.properties,
          )
          .toList(),
    );
    _persist();
    final afterPoint = undoManager?.historyPointFor(widget.projectId);
    // 削除が履歴に1件積まれたかどうか。積まれていない（元々一覧と実データが
    // 食い違っていた等）場合は、取り消しで全体の Undo を呼ばず一覧へ戻す。
    final pushed =
        beforePoint != null &&
        afterPoint != null &&
        afterPoint.count == beforePoint.count + 1;
    if (!mounted) return;
    // 知らせはシートの中の帯で出す（上の _deletedKeyframe 参照）。
    // SnackBar にするとシートに隠れて「元に戻す」が押せない。
    _deletedNoticeTimer?.cancel();
    _deletedKeyframe = kf;
    _deletedUndo = undoManager == null
        ? null
        : () {
            final current = undoManager.historyPointFor(widget.projectId);
            final stillOnTop =
                pushed &&
                current.newest == afterPoint.newest &&
                current.count == afterPoint.count;
            if (stillOnTop) {
              undoManager.undo(projectId: widget.projectId);
            }
            if (!mounted) return;
            setState(() {
              _keyframes = [..._keyframes, kf]
                ..sort((a, b) => a.frameIndex.compareTo(b.frameIndex));
            });
            if (!stillOnTop) {
              // 削除の後に別のタイムライン編集が入っていた場合：
              // 全体の Undo は呼ばず、一覧へ戻した内容をそのまま保存する。
              _persist();
            }
          };
    _deletedNoticeTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      setState(() {
        _deletedKeyframe = null;
        _deletedUndo = null;
      });
    });
    setState(() {});
  }

  Future<void> _showLoopDialog() async {
    final l10n = AppLocalizations.of(context)!;
    var repeats = 1;
    var pingPong = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(l10n.keyframeLoopKeys),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove),
                    tooltip: l10n.commonDecrease,
                    onPressed: repeats > 1
                        ? () => setLocal(() => repeats--)
                        : null,
                  ),
                  Text('$repeats'),
                  IconButton(
                    icon: const Icon(Icons.add),
                    tooltip: l10n.commonIncrease,
                    onPressed: repeats < 20
                        ? () => setLocal(() => repeats++)
                        : null,
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.keyframePingPong),
                value: pingPong,
                onChanged: (v) => setLocal(() => pingPong = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.commonSave),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      _keyframes = KeyframeOps.looped(
        _keyframes,
        repeats: repeats,
        pingPong: pingPong,
      );
      _persist();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final sorted = [..._keyframes]
      ..sort((a, b) => a.frameIndex.compareTo(b.frameIndex));
    Widget content(ScrollController? scrollCtrl) => Column(
      children: [
        if (!widget.embedded) const DragHandleBar(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.layerKeyframeSheetTitle(widget.layerName),
                  style: localizedHeadingStyle(
                    context,
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              if (widget.embedded && widget.onClose != null)
                IconButton(
                  tooltip: l10n.commonClose,
                  icon: const Icon(Icons.close, size: 16),
                  constraints: const BoxConstraints.tightFor(
                    width: 24,
                    height: 24,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: widget.onClose,
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            l10n.layerKeyframeSheetDesc,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.add),
              label: Text(
                l10n.layerKeyframeAddAtCurrentFrame(widget.currentFrame + 1),
              ),
              onPressed: _addAtCurrentFrame,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.show_chart, size: 18),
                label: Text(l10n.keyframeGraphEditor),
                onPressed: _keyframes.isEmpty
                    ? null
                    : () => showKeyframeGraphEditor(
                        context,
                        keyframes: _keyframes,
                        totalFrames: widget.totalFrames,
                        canvasWidth: widget.canvasWidth,
                        canvasHeight: widget.canvasHeight,
                        onChanged: (keys) {
                          _keyframes = keys;
                          _persist();
                        },
                      ),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.copy, size: 18),
                label: Text(l10n.keyframeCopyKeys),
                onPressed: _keyframes.isEmpty
                    ? null
                    : () => setState(() => _clipboard = [..._keyframes]),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.paste, size: 18),
                label: Text(l10n.keyframePasteKeys),
                onPressed: _clipboard.isEmpty
                    ? null
                    : () {
                        _keyframes = KeyframeOps.paste(
                          _keyframes,
                          _clipboard,
                          widget.currentFrame,
                        );
                        _persist();
                      },
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.swap_horiz, size: 18),
                label: Text(l10n.keyframeReverseKeys),
                onPressed: _keyframes.length < 2
                    ? null
                    : () {
                        _keyframes = KeyframeOps.reversed(_keyframes);
                        _persist();
                      },
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.repeat, size: 18),
                label: Text(l10n.keyframeLoopKeys),
                onPressed: _keyframes.length < 2 ? null : _showLoopDialog,
              ),
            ],
          ),
        ),
        if (widget.onParentChanged != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(child: Text(l10n.layerParentLabel)),
                DropdownButton<String?>(
                  value:
                      widget.projects
                          .displayLayersOf(
                            widget.projectId,
                            widget.sceneId,
                            widget.currentFrame,
                          )
                          .any((l) => l.id == _parentLayerId)
                      ? _parentLayerId
                      : null,
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(l10n.layerParentNone),
                    ),
                    for (final layer in widget.projects.displayLayersOf(
                      widget.projectId,
                      widget.sceneId,
                      widget.currentFrame,
                    ))
                      if (layer.id != widget.layerId)
                        DropdownMenuItem(
                          value: layer.id,
                          child: Text(layer.name),
                        ),
                  ],
                  onChanged: (v) {
                    setState(() => _parentLayerId = v);
                    widget.onParentChanged!(v);
                  },
                ),
              ],
            ),
          ),
        const Divider(height: 16),
        Expanded(
          child: sorted.isEmpty
              ? Center(
                  child: Text(
                    l10n.layerKeyframeEmpty,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : ListView.builder(
                  controller: scrollCtrl,
                  itemCount: sorted.length,
                  itemBuilder: (ctx, i) {
                    final kf = sorted[i];
                    return ListTile(
                      dense: widget.embedded,
                      leading: const Icon(Icons.diamond_outlined, size: 18),
                      title: Text('F${kf.frameIndex + 1}'),
                      subtitle: Text(
                        'X:${kf.x.round()} Y:${kf.y.round()} '
                        '${l10n.layerKeyframeScaleShort}:${kf.scale.toStringAsFixed(2)} '
                        '${l10n.layerKeyframeRotationShort}:${kf.rotation.round()}° '
                        '${layerKeyframeEasingLabel(l10n, kf.easing)}'
                        '${layerKeyframePropertyGroupNames(l10n, kf).isEmpty ? '' : ' · ${layerKeyframePropertyGroupNames(l10n, kf).join(' · ')}'}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onTap: () => _editKeyframe(kf, isNew: false),
                      trailing: IconButton(
                        tooltip: l10n.commonDelete,
                        icon: const Icon(Icons.delete, size: 20),
                        onPressed: () => _deleteFromList(kf),
                      ),
                    );
                  },
                ),
        ),
        // 削除の知らせと取り消し（シートの中の帯。SnackBar はシートに
        // 隠れて「元に戻す」が押せないためここに置く）。
        if (_deletedKeyframe != null)
          Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.inverseSurface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.layerKeyframeDeletedNotice(
                      _deletedKeyframe!.frameIndex + 1,
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onInverseSurface,
                    ),
                  ),
                ),
                if (_deletedUndo != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(
                        context,
                      ).colorScheme.inversePrimary,
                    ),
                    onPressed: _undoDelete,
                    child: Text(l10n.commonUndo),
                  ),
              ],
            ),
          ),
      ],
    );
    if (widget.embedded) return content(null);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      minChildSize: 0.35,
      maxChildSize: 0.9,
      builder: (ctx, scrollCtrl) => content(scrollCtrl),
    );
  }
}

class _LayerKeyframeEditSheet extends StatefulWidget {
  final ProjectService projects;
  final String projectId;
  final String sceneId;
  final String? layerId;
  final String? groupId;
  final LayerKeyframe keyframe;
  final int totalFrames;
  final int canvasWidth;
  final int canvasHeight;
  final ValueChanged<LayerKeyframe> onSave;
  final VoidCallback? onDelete;
  final bool isNew;
  final List<LayerKeyframe> occupiedKeys;
  final int? confirmedOverwriteFrameIndex;
  const _LayerKeyframeEditSheet({
    required this.projects,
    required this.projectId,
    required this.sceneId,
    required this.layerId,
    required this.groupId,
    required this.keyframe,
    required this.totalFrames,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.onSave,
    this.onDelete,
    required this.isNew,
    required this.occupiedKeys,
    this.confirmedOverwriteFrameIndex,
  });

  @override
  State<_LayerKeyframeEditSheet> createState() =>
      _LayerKeyframeEditSheetState();
}

class _LayerKeyframeEditSheetState extends State<_LayerKeyframeEditSheet> {
  late LayerKeyframe _kf = widget.keyframe;
  late LayerKeyframe _gestureStart = _kf;

  void _transform(Offset delta, double scale, double degrees) {
    final start = _gestureStart;
    // A group transform is applied outside the selected layer's transform.
    final group = widget.layerId == null
        ? null
        : widget.projects.groupContainingLayer(
            widget.projectId,
            widget.sceneId,
            widget.layerId!,
          );
    if (group != null && group.keyframes.isNotEmpty) {
      final parent = LayerKeyframeEngine().valueAt(
        group.keyframes,
        _kf.frameIndex,
      );
      final angle = -parent.rotation * math.pi / 180;
      final zoom = parent.scale == 0 ? 1.0 : parent.scale;
      delta = Offset(
        (delta.dx * math.cos(angle) - delta.dy * math.sin(angle)) / zoom,
        (delta.dx * math.sin(angle) + delta.dy * math.cos(angle)) / zoom,
      );
    }
    setState(
      () => _kf = start.copyWith(
        x: (start.x + delta.dx).clamp(
          -widget.canvasWidth.toDouble(),
          widget.canvasWidth.toDouble(),
        ),
        y: (start.y + delta.dy).clamp(
          -widget.canvasHeight.toDouble(),
          widget.canvasHeight.toDouble(),
        ),
        scale: (start.scale * scale).clamp(.1, 3.0),
        rotation: (start.rotation + degrees + 180) % 360 - 180,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final frameCount = widget.totalFrames.clamp(1, 1 << 30);
    final frameNumber = (_kf.frameIndex + 1).clamp(1, frameCount);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.91,
      minChildSize: 0.65,
      maxChildSize: 0.96,
      builder: (ctx, scrollCtrl) => Column(
        children: [
          const DragHandleBar(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.layerKeyframeEditTitle(_kf.frameIndex + 1),
                    style: localizedHeadingStyle(
                      context,
                      const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                if (widget.onDelete != null)
                  IconButton(
                    tooltip: l10n.commonDelete,
                    icon: const Icon(Icons.delete),
                    onPressed: () async {
                      final confirmed = await confirmDelete(
                        context,
                        message: l10n.layerKeyframeDeleteConfirmBody(
                          widget.keyframe.frameIndex + 1,
                        ),
                      );
                      if (!confirmed || !context.mounted) return;
                      Navigator.pop(context);
                      widget.onDelete!();
                    },
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: KeyframePreview(
                projects: widget.projects,
                projectId: widget.projectId,
                sceneId: widget.sceneId,
                frameIndex: _kf.frameIndex,
                layerId: widget.layerId,
                groupId: widget.groupId,
                layerTransform: _kf,
                onGestureStart: () => _gestureStart = _kf,
                onTransform: _transform,
              ),
            ),
          ),
          const KeyframePreviewHint(),
          Expanded(
            flex: 4,
            child: ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                _row(
                  l10n.layerKeyframeFrameLabel,
                  frameNumber.toDouble(),
                  1,
                  frameCount.toDouble(),
                  frameCount - 1,
                  (v) => setState(
                    () => _kf = _kf.copyWith(frameIndex: v.round() - 1),
                  ),
                  'F$frameNumber',
                  isInt: true,
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.keyframePropertiesLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final entry in layerKeyframePropertyGroups.entries)
                      FilterChip(
                        key: ValueKey('keyframeProperty-${entry.key}'),
                        label: Text(
                          layerKeyframePropertyGroupLabel(l10n, entry.key),
                        ),
                        selected: entry.value.any(_kf.hasProperty),
                        onSelected: (selected) {
                          final current =
                              _kf.properties ??
                              LayerKeyframeProperty.values.toSet();
                          final next = selected
                              ? {...current, ...entry.value}
                              : current.difference(entry.value);
                          if (next.isEmpty) return;
                          setState(
                            () => _kf = _kf.copyWith(
                              properties:
                                  next.length ==
                                      LayerKeyframeProperty.values.length
                                  ? null
                                  : next,
                            ),
                          );
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                _row(
                  'X',
                  _kf.x,
                  -widget.canvasWidth.toDouble(),
                  widget.canvasWidth.toDouble(),
                  0,
                  (v) => setState(() => _kf = _kf.copyWith(x: v)),
                  _kf.x.round().toString(),
                  enabled: _kf.hasProperty(LayerKeyframeProperty.x),
                ),
                _row(
                  'Y',
                  _kf.y,
                  -widget.canvasHeight.toDouble(),
                  widget.canvasHeight.toDouble(),
                  0,
                  (v) => setState(() => _kf = _kf.copyWith(y: v)),
                  _kf.y.round().toString(),
                  enabled: _kf.hasProperty(LayerKeyframeProperty.y),
                ),
                _row(
                  l10n.layerKeyframeScaleLabel,
                  _kf.scale,
                  0.1,
                  3.0,
                  0,
                  (v) => setState(
                    () => _kf = _kf.copyWith(
                      scale: v,
                      scaleX: null,
                      scaleY: null,
                    ),
                  ),
                  '${(_kf.scale * 100).round()}%',
                  isInt: false,
                  step: 0.05,
                  enabled: _kf.hasProperty(LayerKeyframeProperty.scale),
                ),
                _row(
                  l10n.layerKeyframeRotationLabel,
                  _kf.rotation,
                  -180,
                  180,
                  0,
                  (v) => setState(() => _kf = _kf.copyWith(rotation: v)),
                  '${_kf.rotation.round()}°',
                  enabled: _kf.hasProperty(LayerKeyframeProperty.rotation),
                ),
                _row(
                  l10n.layerKeyframeScaleXLabel,
                  _kf.effectiveScaleX,
                  0.1,
                  3.0,
                  0,
                  (v) => setState(() => _kf = _kf.copyWith(scaleX: v)),
                  '${(_kf.effectiveScaleX * 100).round()}%',
                  step: 0.05,
                  enabled: _kf.hasProperty(LayerKeyframeProperty.scaleX),
                ),
                _row(
                  l10n.layerKeyframeScaleYLabel,
                  _kf.effectiveScaleY,
                  0.1,
                  3.0,
                  0,
                  (v) => setState(() => _kf = _kf.copyWith(scaleY: v)),
                  '${(_kf.effectiveScaleY * 100).round()}%',
                  step: 0.05,
                  enabled: _kf.hasProperty(LayerKeyframeProperty.scaleY),
                ),
                _row(
                  l10n.layerKeyframeOpacityLabel,
                  _kf.opacity * 100,
                  0,
                  100,
                  0,
                  (v) => setState(() => _kf = _kf.copyWith(opacity: v / 100)),
                  '${(_kf.opacity * 100).round()}%',
                  enabled: _kf.hasProperty(LayerKeyframeProperty.opacity),
                ),
                _row(
                  l10n.layerKeyframeAnchorXLabel,
                  _kf.anchorX * 100,
                  0,
                  100,
                  0,
                  (v) => setState(() => _kf = _kf.copyWith(anchorX: v / 100)),
                  '${(_kf.anchorX * 100).round()}%',
                  enabled: _kf.hasProperty(LayerKeyframeProperty.anchorX),
                ),
                _row(
                  l10n.layerKeyframeAnchorYLabel,
                  _kf.anchorY * 100,
                  0,
                  100,
                  0,
                  (v) => setState(() => _kf = _kf.copyWith(anchorY: v / 100)),
                  '${(_kf.anchorY * 100).round()}%',
                  enabled: _kf.hasProperty(LayerKeyframeProperty.anchorY),
                ),
                const SizedBox(height: 8),
                KeyframeEasingChoices(
                  easing: _kf.easing,
                  onChanged: (easing) =>
                      setState(() => _kf = _kf.copyWith(easing: easing)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  final target = _kf.frameIndex;
                  final occupiedByOther =
                      target != widget.confirmedOverwriteFrameIndex &&
                      widget.occupiedKeys.any(
                        (k) =>
                            k.frameIndex == target &&
                            k.overlapsProperties(_kf) &&
                            (widget.isNew ||
                                target != widget.keyframe.frameIndex ||
                                k.properties != widget.keyframe.properties),
                      );
                  if (occupiedByOther) {
                    final overwrite = await _confirmKeyframeOverwrite(
                      context,
                      frameNumber: target + 1,
                    );
                    if (!overwrite || !context.mounted) return;
                  }
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  widget.onSave(_kf);
                },
                child: Text(l10n.commonSave),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    String label,
    double value,
    double min,
    double max,
    int divisions,
    ValueChanged<double> onChanged,
    String valueText, {
    bool isInt = false,
    double step = 1,
    bool enabled = true,
  }) {
    final slider = LabeledSlider(
      label: label,
      value: value,
      min: min,
      max: max,
      divisions: divisions > 0 ? divisions : null,
      step: step,
      onChanged: onChanged,
      valueText: valueText,
      valueStyle: const TextStyle(fontSize: 11),
      isInt: isInt,
    );
    // このキーで動かさないプロパティは薄くして触れないようにする。
    return enabled
        ? slider
        : Opacity(opacity: 0.4, child: IgnorePointer(child: slider));
  }
}
