import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../engine/bone_fk_engine.dart';
import '../../../engine/bone_mesh_engine.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/bone_rig.dart';
import '../../../services/project_service.dart';
import '../../../widgets/drag_handle_bar.dart';
import '../../../widgets/labeled_slider.dart';

/// ボーン設定シート：関節配置（ドラッグ）・パーツレイヤー割当・
/// 姿勢キー打ち・2ボーンIK・メッシュ変形の切り替え。合成への反映は
/// ProjectService.frameKeyframes経由でキャンバス/書き出し共通。
void showBoneRigSheet(
  BuildContext context, {
  required ProjectService projects,
  required String projectId,
  required String sceneId,
  required int currentFrame,
  required int canvasWidth,
  required int canvasHeight,
  required List<({String id, String name})> layers,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _BoneSheet(
      projects: projects,
      projectId: projectId,
      sceneId: sceneId,
      currentFrame: currentFrame,
      canvasWidth: canvasWidth,
      canvasHeight: canvasHeight,
      layers: layers,
    ),
  );
}

/// PCの詳細ペインへ埋め込むボーン設定（ボトムシートにしない）。
class BoneRigPanel extends StatelessWidget {
  const BoneRigPanel({
    super.key,
    required this.projects,
    required this.projectId,
    required this.sceneId,
    required this.currentFrame,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.layers,
    this.onClose,
  });
  final ProjectService projects;
  final String projectId;
  final String sceneId;
  final int currentFrame;
  final int canvasWidth;
  final int canvasHeight;
  final List<({String id, String name})> layers;
  final VoidCallback? onClose;
  @override
  Widget build(BuildContext context) => _BoneSheet(
    projects: projects,
    projectId: projectId,
    sceneId: sceneId,
    currentFrame: currentFrame,
    canvasWidth: canvasWidth,
    canvasHeight: canvasHeight,
    layers: layers,
    embedded: true,
    onClose: onClose,
  );
}

class _BoneSheet extends StatefulWidget {
  final ProjectService projects;
  final String projectId;
  final String sceneId;
  final int currentFrame;
  final int canvasWidth;
  final int canvasHeight;
  final List<({String id, String name})> layers;
  final bool embedded;
  final VoidCallback? onClose;
  const _BoneSheet({
    required this.projects,
    required this.projectId,
    required this.sceneId,
    required this.currentFrame,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.layers,
    this.embedded = false,
    this.onClose,
  });
  @override
  State<_BoneSheet> createState() => _BoneSheetState();
}

class _BoneSheetState extends State<_BoneSheet> {
  late BoneRig _rig = widget.projects.boneRigOf(
    widget.projectId,
    widget.sceneId,
  );
  String? _selectedId;
  bool _ikMode = false;
  final _fk = BoneFkEngine();
  final _mesh = BoneMeshEngine();

  Bone? get _selected {
    for (final b in _rig.bones) {
      if (b.id == _selectedId) return b;
    }
    return _rig.bones.isEmpty ? null : _rig.bones.first;
  }

  void _persist() {
    widget.projects.updateBoneRig(widget.projectId, widget.sceneId, _rig);
    setState(() {});
  }

  Map<String, double> _offsetsAtFrame() {
    // 現在フレームの補間済みオフセット（姿勢キー編集の土台）。
    final posed = _fk.solve(_rig, widget.currentFrame);
    final rest = _fk.solve(_rig.copyWith(poseKeyframes: const []), 0);
    final restById = {for (final s in rest) s.bone.id: s};
    final byId = {for (final b in _rig.bones) b.id: b};
    final offsets = <String, double>{};
    for (final s in posed) {
      final parent = s.bone.parentId == null ? null : byId[s.bone.parentId];
      final parentWorld = parent == null
          ? 0.0
          : posed.firstWhere((p) => p.bone.id == parent.id).worldAngle;
      final restParentWorld = parent == null
          ? 0.0
          : restById[parent.id]!.worldAngle;
      // 自分の回転差 = 世界角度差 - 親の世界角度差。
      offsets[s.bone.id] =
          (s.worldAngle - restById[s.bone.id]!.worldAngle) -
          (parentWorld - restParentWorld);
    }
    return offsets;
  }

  void _setPoseOffsets(Map<String, double> changes) {
    final base = _offsetsAtFrame();
    final merged = {...base, ...changes}..removeWhere((_, v) => v.abs() < 1e-9);
    final keys = [
      for (final k in _rig.poseKeyframes)
        if (k.frameIndex != widget.currentFrame) k,
      BonePoseKeyframe(frameIndex: widget.currentFrame, angleOffsets: merged),
    ]..sort((a, b) => a.frameIndex.compareTo(b.frameIndex));
    _rig = _rig.copyWith(poseKeyframes: keys);
  }

  void _addJoint() {
    if (_rig.bones.length >= BoneRig.maxBones) return;
    final parent = _selected;
    final id = 'bone_${DateTime.now().microsecondsSinceEpoch}';
    final bone = Bone(
      id: id,
      name: 'Bone${_rig.bones.length + 1}',
      parentId: parent?.id,
      x: parent == null ? widget.canvasWidth / 2 : 0,
      y: parent == null ? widget.canvasHeight / 2 : 0,
      length: math.max(20.0, widget.canvasWidth * 0.15),
      angle: parent == null ? -90 : 0,
    );
    _rig = _rig.copyWith(bones: [..._rig.bones, bone]);
    _selectedId = id;
    _persist();
  }

  void _deleteJoint() {
    final target = _selected;
    if (target == null) return;
    _rig = _rig.copyWith(
      bones: [
        for (final b in _rig.bones)
          if (b.id != target.id)
            b.parentId == target.id ? b.copyWith(parentId: target.parentId) : b,
      ],
      poseKeyframes: [
        for (final k in _rig.poseKeyframes)
          k.copyWith(angleOffsets: {...k.angleOffsets}..remove(target.id)),
      ],
    );
    _selectedId = null;
    _persist();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final selected = _selected;
    final offsets = _offsetsAtFrame();
    Widget content(ScrollController? scrollCtrl) => Column(
      children: [
        if (!widget.embedded) const DragHandleBar(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.boneSheetTitle,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ChoiceChip(
                label: Text(l10n.boneIkLabel),
                selected: _ikMode,
                onSelected: (v) => setState(() => _ikMode = v),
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
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              l10n.boneHint,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        Expanded(flex: 5, child: _buildCanvas(context)),
        Expanded(
          flex: 4,
          child: ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.add),
                    label: Text(l10n.boneAddJoint),
                    onPressed: _addJoint,
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.delete_outline),
                    label: Text(l10n.boneDeleteJoint),
                    onPressed: selected == null ? null : _deleteJoint,
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.diamond_outlined),
                    label: Text(l10n.bonePoseKey),
                    onPressed: _rig.bones.isEmpty
                        ? null
                        : () {
                            _setPoseOffsets(const {});
                            _persist();
                          },
                  ),
                ],
              ),
              if (selected != null) ...[
                const SizedBox(height: 8),
                Text(
                  selected.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Row(
                  children: [
                    Expanded(child: Text(l10n.boneAssignLayer)),
                    DropdownButton<String?>(
                      value: widget.layers.any((l) => l.id == selected.layerId)
                          ? selected.layerId
                          : null,
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: Text(l10n.boneNoLayer),
                        ),
                        for (final layer in widget.layers)
                          DropdownMenuItem(
                            value: layer.id,
                            child: Text(layer.name),
                          ),
                      ],
                      onChanged: (v) {
                        _rig = _rig.copyWith(
                          bones: [
                            for (final b in _rig.bones)
                              b.id == selected.id ? b.copyWith(layerId: v) : b,
                          ],
                        );
                        _persist();
                      },
                    ),
                  ],
                ),
                LabeledSlider(
                  label: l10n.boneAngleLabel,
                  value: (offsets[selected.id] ?? 0).clamp(-180, 180),
                  min: -180,
                  max: 180,
                  onChanged: (v) {
                    _setPoseOffsets({selected.id: v});
                    setState(() {});
                  },
                  onChangeEnd: (_) => _persist(),
                  valueText: '${(offsets[selected.id] ?? 0).round()}°',
                ),
                LabeledSlider(
                  label: l10n.boneLengthLabel,
                  value: selected.length.clamp(
                    10,
                    math.max(20.0, widget.canvasWidth.toDouble()),
                  ),
                  min: 10,
                  max: math.max(20.0, widget.canvasWidth.toDouble()),
                  onChanged: (v) {
                    _rig = _rig.copyWith(
                      bones: [
                        for (final b in _rig.bones)
                          b.id == selected.id ? b.copyWith(length: v) : b,
                      ],
                    );
                    setState(() {});
                  },
                  onChangeEnd: (_) => _persist(),
                  valueText: selected.length.round().toString(),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.boneMeshLabel),
                value: _rig.meshEnabled,
                onChanged: (v) {
                  _rig = _rig.copyWith(meshEnabled: v);
                  _persist();
                },
              ),
              if (_rig.meshEnabled)
                LabeledSlider(
                  label: l10n.boneStiffnessLabel,
                  value: _rig.stiffness,
                  min: 0,
                  max: 1,
                  onChanged: (v) {
                    _rig = _rig.copyWith(stiffness: v);
                    setState(() {});
                  },
                  onChangeEnd: (_) => _persist(),
                  valueText: _rig.stiffness.toStringAsFixed(2),
                ),
            ],
          ),
        ),
      ],
    );
    if (widget.embedded) return content(null);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.96,
      builder: (ctx, scrollCtrl) => content(scrollCtrl),
    );
  }

  Widget _buildCanvas(BuildContext context) {
    final posed = _fk.solve(_rig, widget.currentFrame);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final scale = math.min(
          size.width / math.max(1, widget.canvasWidth),
          size.height / math.max(1, widget.canvasHeight),
        );
        final origin = Offset(
          (size.width - widget.canvasWidth * scale) / 2,
          (size.height - widget.canvasHeight * scale) / 2,
        );
        Offset toPx(double x, double y) =>
            origin + Offset(x * scale, y * scale);
        Offset toCanvas(Offset p) => (p - origin) / scale;
        String? dragId;
        return GestureDetector(
          onPanStart: (d) {
            dragId = null;
            var best = 36.0;
            for (final s in posed) {
              // IK時は先端、それ以外は付け根を掴む。
              final point = _ikMode
                  ? toPx(s.tipX, s.tipY)
                  : toPx(s.rootX, s.rootY);
              final dist = (point - d.localPosition).distance;
              if (dist < best) {
                best = dist;
                dragId = s.bone.id;
              }
            }
            if (dragId != null) setState(() => _selectedId = dragId);
          },
          onPanUpdate: (d) {
            if (dragId == null) return;
            final target = toCanvas(d.localPosition);
            if (_ikMode) {
              final changes = _mesh.solveTwoBoneIk(
                _rig,
                widget.currentFrame,
                dragId!,
                target.dx,
                target.dy,
              );
              if (changes.isNotEmpty) {
                _setPoseOffsets(changes);
                setState(() {});
              }
              return;
            }
            // 静止姿勢の付け根を動かす。子は親の先端基準の相対座標へ変換。
            final bone = _rig.bones.firstWhere((b) => b.id == dragId);
            double nx, ny;
            if (bone.parentId == null) {
              nx = target.dx;
              ny = target.dy;
            } else {
              final rest = _fk.solve(_rig.copyWith(poseKeyframes: const []), 0);
              final parent = rest.firstWhere((s) => s.bone.id == bone.parentId);
              final rad = -parent.worldAngle * math.pi / 180;
              final dx = target.dx - parent.tipX;
              final dy = target.dy - parent.tipY;
              nx = dx * math.cos(rad) - dy * math.sin(rad);
              ny = dx * math.sin(rad) + dy * math.cos(rad);
            }
            _rig = _rig.copyWith(
              bones: [
                for (final b in _rig.bones)
                  b.id == dragId ? b.copyWith(x: nx, y: ny) : b,
              ],
            );
            setState(() {});
          },
          onPanEnd: (_) {
            if (dragId != null) _persist();
          },
          child: CustomPaint(
            size: size,
            painter: _BonePainter(
              frameRect: Rect.fromLTWH(
                origin.dx,
                origin.dy,
                widget.canvasWidth * scale,
                widget.canvasHeight * scale,
              ),
              bones: [
                for (final s in posed)
                  (
                    root: toPx(s.rootX, s.rootY),
                    tip: toPx(s.tipX, s.tipY),
                    selected: s.bone.id == _selected?.id,
                    assigned: s.bone.layerId != null,
                  ),
              ],
              color: Theme.of(context).colorScheme.primary,
              gridColor: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        );
      },
    );
  }
}

class _BonePainter extends CustomPainter {
  final Rect frameRect;
  final List<({Offset root, Offset tip, bool selected, bool assigned})> bones;
  final Color color;
  final Color gridColor;
  const _BonePainter({
    required this.frameRect,
    required this.bones,
    required this.color,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      frameRect,
      Paint()
        ..color = gridColor
        ..style = PaintingStyle.stroke,
    );
    for (final bone in bones) {
      final paint = Paint()
        ..color = bone.selected ? color : color.withValues(alpha: 0.55)
        ..strokeWidth = bone.selected ? 4 : 3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(bone.root, bone.tip, paint);
      canvas.drawCircle(
        bone.root,
        bone.selected ? 9 : 7,
        Paint()..color = color,
      );
      canvas.drawCircle(
        bone.root,
        bone.selected ? 9 : 7,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawCircle(
        bone.tip,
        5,
        Paint()..color = bone.assigned ? color : gridColor,
      );
    }
  }

  @override
  bool shouldRepaint(_BonePainter old) => old.bones != bones;
}
