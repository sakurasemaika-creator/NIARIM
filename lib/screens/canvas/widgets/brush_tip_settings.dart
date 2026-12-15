import 'dart:io';

import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../l10n/brush_extra_localizations.dart';
import '../../../models/brush.dart';
import '../../../models/brush_dynamics_settings.dart';
import '../../../models/layer.dart';
import '../../../utils/blend_mode_label.dart';
import '../../../widgets/labeled_slider.dart';
import '../../../widgets/menu_surface.dart';

/// Every tip option is shared by built-in and user-created brush definitions.
class BrushTipSettings extends StatelessWidget {
  final Brush brush;
  final ValueChanged<Brush> onChanged;
  final VoidCallback onAddImages;
  const BrushTipSettings({
    super.key,
    required this.brush,
    required this.onChanged,
    required this.onAddImages,
  });

  /// 行の左右の余白（ブラシの設定のシートのほかの行と同じ16px）。
  static const _inset = EdgeInsets.symmetric(horizontal: 16);

  Widget _number(
    String title,
    double value,
    double min,
    double max,
    ValueChanged<double> change, {
    String suffix = '%',
  }) => LabeledSlider(
    label: title,
    value: value,
    min: min,
    max: max,
    valueText: '${value.round()}$suffix',
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    onChanged: change,
  );

  void _setImages(List<String> paths) => onChanged(
    brush.copyWith(customImagePaths: paths, clearCustomImages: paths.isEmpty),
  );
  void _move(int index, int delta) {
    final paths = brush.resolvedCustomImagePaths.toList();
    final path = paths.removeAt(index);
    paths.insert(index + delta, path);
    _setImages(paths);
  }

  bool _isStandardShape(String path) =>
      path == 'assets/brushes/round_tip.png' ||
      path == 'assets/brushes/square_tip.png' ||
      path == 'assets/brushes/hexagon_tip.png' ||
      path.startsWith('assets/brushes/chain_') ||
      path.split('/').last.startsWith('chain_tip_');

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final shapes = {
      BrushTipShape.round: l.brushTipRound,
      BrushTipShape.hollowSquare: l.brushTipSquare,
      BrushTipShape.hexagon: l.brushTipHexagon,
      BrushTipShape.chainLink: l.brushTipChain,
      BrushTipShape.ballChain: l.brushTipBallChain,
    };
    final inks = {
      BrushImageInkMode.dark: l.brushImageInkDark,
      BrushImageInkMode.light: l.brushImageInkLight,
      BrushImageInkMode.alpha: l.brushImageInkAlpha,
      BrushImageInkMode.silhouette: l.toolbarBucketFlatFill,
    };
    final paths = brush.resolvedCustomImagePaths;
    final usesStandardShape = paths.every(_isStandardShape);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: MenuSurface(
            child: DropdownButtonFormField<BrushTipShape>(
              key: ValueKey('tip-shape-${brush.tipShape.name}'),
              decoration: InputDecoration(labelText: l.brushTipShapeLabel),
              initialValue: brush.tipShape,
              items: [
                for (final entry in shapes.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (value) {
                if (value == null) return;
                onChanged(
                  brush.copyWith(
                    tipShape: value,
                    clearCustomImages:
                        value != brush.tipShape &&
                        paths.every(_isStandardShape),
                  ),
                );
              },
            ),
          ),
        ),
        SwitchListTile(
          title: Text(l.brushTipRelativeSpacing),
          value: brush.tipSpacingFactor > 0,
          onChanged: (enabled) =>
              onChanged(brush.copyWith(tipSpacingFactor: enabled ? 1 : 0)),
        ),
        if (brush.tipSpacingFactor > 0)
          _number(
            l.brushTipSpacingRatio,
            brush.tipSpacingFactor * 100,
            1,
            400,
            (v) => onChanged(brush.copyWith(tipSpacingFactor: v / 100)),
          ),
        if (brush.tipShape == BrushTipShape.chainLink && usesStandardShape) ...[
          _number(
            l.brushChainAspect,
            brush.chainAspect * 100,
            10,
            100,
            (v) => onChanged(
              brush.copyWith(chainAspect: v / 100, clearCustomImages: true),
            ),
          ),
          _number(
            l.brushChainThickness,
            brush.chainThickness * 100,
            5,
            90,
            (v) => onChanged(
              brush.copyWith(chainThickness: v / 100, clearCustomImages: true),
            ),
          ),
        ],
        SwitchListTile(
          title: Text(l.brushNibFlat),
          value: brush.calligraphyAngle != null,
          onChanged: (enabled) => onChanged(
            brush.copyWith(
              calligraphyAngle: enabled ? 0 : null,
              clearCalligraphyAngle: !enabled,
            ),
          ),
        ),
        if (brush.calligraphyAngle != null) ...[
          _number(
            l.brushNibWidthRatio,
            brush.nibWidthRatio * 100,
            kMinNibWidthRatio * 100,
            kMaxNibWidthRatio * 100,
            (v) => onChanged(brush.copyWith(nibWidthRatio: v / 100)),
          ),
          _number(
            l.brushNibAngle,
            brush.calligraphyAngle!,
            0,
            359,
            (v) => onChanged(brush.copyWith(calligraphyAngle: v)),
            suffix: '°',
          ),
        ],
        const Divider(height: 16, indent: 16, endIndent: 16),
        Padding(
          padding: _inset,
          child: OutlinedButton.icon(
            onPressed: onAddImages,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: Text(l.brushImagesAdd),
          ),
        ),
        for (var i = 0; i < paths.length; i++)
          ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xff9e9e9e),
                borderRadius: BorderRadius.circular(4),
              ),
              clipBehavior: Clip.antiAlias,
              child: paths[i].startsWith('assets/')
                  ? Image.asset(
                      paths[i],
                      fit: BoxFit.contain,
                      errorBuilder: (_, error, stack) =>
                          const Icon(Icons.broken_image_outlined),
                    )
                  : Image.file(
                      File(paths[i]),
                      fit: BoxFit.contain,
                      // Decoded at the 40px it is shown at (an imported
                      // brush image can be thousands of pixels wide).
                      cacheWidth: (40 * MediaQuery.devicePixelRatioOf(context))
                          .round(),
                      errorBuilder: (_, error, stack) =>
                          const Icon(Icons.broken_image_outlined),
                    ),
            ),
            title: Text(
              '${i + 1}. ${paths[i].split('/').last}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: l.brushImageMoveUp,
                  onPressed: i > 0 ? () => _move(i, -1) : null,
                  icon: const Icon(Icons.arrow_upward),
                ),
                IconButton(
                  tooltip: l.brushImageMoveDown,
                  onPressed: i + 1 < paths.length ? () => _move(i, 1) : null,
                  icon: const Icon(Icons.arrow_downward),
                ),
                IconButton(
                  tooltip: l.brushImageRemove,
                  onPressed: () => _setImages(paths.toList()..removeAt(i)),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
        if (paths.isNotEmpty) ...[
          Padding(
            padding: _inset,
            child: MenuSurface(
              child: DropdownButtonFormField<BrushImageInkMode>(
                key: ValueKey('image-ink-${brush.imageInkMode.name}'),
                decoration: InputDecoration(labelText: l.brushImageInkLabel),
                initialValue: brush.imageInkMode,
                items: [
                  for (final entry in inks.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    onChanged(brush.copyWith(imageInkMode: value));
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: _inset,
            child: Text(
              l.brushImageInkHelp,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: _inset,
            child: MenuSurface(
              child: DropdownButtonFormField<BrushImageSelectionMode>(
                key: ValueKey(
                  'image-order-${brush.customImageSelectionMode.name}',
                ),
                decoration: InputDecoration(labelText: l.brushImageOrderLabel),
                initialValue: brush.customImageSelectionMode,
                items: [
                  DropdownMenuItem(
                    value: BrushImageSelectionMode.random,
                    child: Text(l.brushImageOrderRandom),
                  ),
                  DropdownMenuItem(
                    value: BrushImageSelectionMode.sequential,
                    child: Text(l.brushImageOrderSequential),
                  ),
                  DropdownMenuItem(
                    value: BrushImageSelectionMode.randomPerStamp,
                    child: Text(l.brushImageOrderRandomPerStamp),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    onChanged(brush.copyWith(customImageSelectionMode: value));
                  }
                },
              ),
            ),
          ),
        ],
        const Divider(height: 16, indent: 16, endIndent: 16),
        Padding(padding: _inset, child: Text(l.brushDynamicsTitle, style: Theme.of(context).textTheme.titleSmall)),
        _number(l.brushDynamicsTiltSize, brush.dynamicsSettings.tiltSizeStrength.toDouble(), -100, 100,
          (v) => onChanged(brush.copyWith(dynamicsSettings: brush.dynamicsSettings.copyWith(tiltSizeStrength: v.round())))),
        _number(l.brushDynamicsTiltOpacity, brush.dynamicsSettings.tiltOpacityStrength.toDouble(), -100, 100,
          (v) => onChanged(brush.copyWith(dynamicsSettings: brush.dynamicsSettings.copyWith(tiltOpacityStrength: v.round())))),
        _number(l.brushDynamicsSpeedSize, brush.dynamicsSettings.speedSizeStrength.toDouble(), -100, 100,
          (v) => onChanged(brush.copyWith(dynamicsSettings: brush.dynamicsSettings.copyWith(speedSizeStrength: v.round())))),
        _number(l.brushDynamicsSpeedOpacity, brush.dynamicsSettings.speedOpacityStrength.toDouble(), -100, 100,
          (v) => onChanged(brush.copyWith(dynamicsSettings: brush.dynamicsSettings.copyWith(speedOpacityStrength: v.round())))),
        _number(l.brushDynamicsSpeedReference, brush.dynamicsSettings.speedReference, 100, 5000,
          (v) => onChanged(brush.copyWith(dynamicsSettings: brush.dynamicsSettings.copyWith(speedReference: v))),
          suffix: ' px/s'),
        if (paths.length > 1) ...[
          const Divider(height: 16, indent: 16, endIndent: 16),
          Padding(padding: _inset, child: Text(l.brushDualTitle, style: Theme.of(context).textTheme.titleSmall)),
          Padding(
            padding: _inset,
            child: MenuSurface(
              child: DropdownButtonFormField<String?>(
                key: const Key('brush-dual-path'),
                initialValue: paths.contains(brush.dualBrushPath) ? brush.dualBrushPath : null,
                isExpanded: true,
                decoration: InputDecoration(labelText: l.brushDualPath),
                items: [
                  DropdownMenuItem<String?>(value: null, child: Text(l.brushDualOff)),
                  for (final path in paths)
                    DropdownMenuItem<String?>(
                      value: path,
                      child: Text(path.split('/').last, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => onChanged(brush.copyWith(
                  dualBrushPath: value, clearDualBrush: value == null,
                )),
              ),
            ),
          ),
          if (brush.dualBrushPath != null) ...[
            _number(l.brushDualScale, brush.dualBrushScale, 0.1, 4,
              (v) => onChanged(brush.copyWith(dualBrushScale: v)), suffix: '×'),
            _number(l.brushDualAngle, brush.dualBrushAngle, -180, 180,
              (v) => onChanged(brush.copyWith(dualBrushAngle: v)), suffix: '°'),
            Padding(
              padding: _inset,
              child: MenuSurface(
                child: DropdownButtonFormField<BrushDualBlendMode>(
                  key: ValueKey('brush-dual-mode-${brush.dualBrushBlendMode.name}'),
                  initialValue: brush.dualBrushBlendMode,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l.brushDualBlend),
                  items: [
                    for (final mode in BrushDualBlendMode.values)
                      DropdownMenuItem(
                        value: mode,
                        child: Text(blendModeLabel(l, switch (mode) {
                          BrushDualBlendMode.multiply => LayerBlendMode.multiply,
                          BrushDualBlendMode.screen => LayerBlendMode.screen,
                          BrushDualBlendMode.darken => LayerBlendMode.darken,
                          BrushDualBlendMode.lighten => LayerBlendMode.lighten,
                          BrushDualBlendMode.addition => LayerBlendMode.addition,
                          BrushDualBlendMode.subtract => LayerBlendMode.subtract,
                          BrushDualBlendMode.difference => LayerBlendMode.difference,
                        })),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) onChanged(brush.copyWith(dualBrushBlendMode: value));
                  },
                ),
              ),
            ),
          ],
        ],
        const Divider(height: 16, indent: 16, endIndent: 16),
        Padding(
          padding: _inset,
          child: MenuSurface(
            child: DropdownButtonFormField<LayerBlendMode>(
              key: ValueKey('brush-stroke-blend-${brush.strokeBlendMode.name}'),
              initialValue: brush.strokeBlendMode,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: l.brushStrokeBlendMode,
                helperText: l.brushStrokeBlendModeHelp,
                helperMaxLines: 3,
              ),
              items: [
                for (final mode in LayerBlendMode.values)
                  DropdownMenuItem(
                    value: mode,
                    child: Text(blendModeLabel(l, mode), maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (mode) {
                if (mode != null) onChanged(brush.copyWith(strokeBlendMode: mode));
              },
            ),
          ),
        ),
      ],
    );
  }
}
