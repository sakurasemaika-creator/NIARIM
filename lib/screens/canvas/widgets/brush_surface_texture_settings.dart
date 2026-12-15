import 'dart:io';

import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../l10n/brush_extra_localizations.dart';
import '../../../models/brush.dart';
import '../../../widgets/labeled_slider.dart';

/// Surface relief is separate from the brush tip: the tip defines the stamp's
/// silhouette while this image modulates ink coverage across the canvas.
class BrushSurfaceTextureSettings extends StatelessWidget {
  final Brush brush;
  final ValueChanged<Brush> onChanged;
  final VoidCallback onAddImage;

  const BrushSurfaceTextureSettings({
    super.key,
    required this.brush,
    required this.onChanged,
    required this.onAddImage,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final path = brush.surfaceTexturePath;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(
            l.brushSurfaceTextureHelp,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        if (path == null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: OutlinedButton.icon(
              onPressed: onAddImage,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(l.brushSurfaceTextureAddButton),
            ),
          )
        else ...[
          ListTile(
            leading: Container(
              width: 48,
              height: 48,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
              child: Image.file(
                File(path),
                fit: BoxFit.cover,
                cacheWidth: (48 * MediaQuery.devicePixelRatioOf(context))
                    .round(),
                errorBuilder: (_, error, stack) =>
                    const Icon(Icons.broken_image_outlined),
              ),
            ),
            title: Text(
              path.split(Platform.pathSeparator).last,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              tooltip: l.brushSurfaceTextureRemoveButton,
              onPressed: () => onChanged(
                brush.copyWith(clearSurfaceTexture: true),
              ),
              icon: const Icon(Icons.close),
            ),
          ),
          LabeledSlider(
            key: const ValueKey('brush-surface-texture-strength'),
            label: l.brushSurfaceTextureStrengthLabel,
            value: brush.surfaceTextureStrength.toDouble(),
            min: 0,
            max: 100,
            divisions: 100,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            valueText: '${brush.surfaceTextureStrength}%',
            onChanged: (value) => onChanged(
              brush.copyWith(surfaceTextureStrength: value.round()),
            ),
          ),
          LabeledSlider(
            key: const ValueKey('brush-surface-texture-scale'),
            label: l.brushSurfaceTextureScaleLabel,
            value: brush.surfaceTextureScale,
            min: 0.1,
            max: 8,
            divisions: 79,
            step: 0.1,
            isInt: false,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            valueText: '${brush.surfaceTextureScale.toStringAsFixed(1)}×',
            onChanged: (value) => onChanged(
              brush.copyWith(surfaceTextureScale: value),
            ),
          ),
        ],
      ],
    );
  }
}
