import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../../../l10n/app_localizations.dart';
import '../../../models/custom_scatter_settings.dart';
import '../../../services/custom_scatter_preset_service.dart';
import '../../../services/shared_asset_card_service.dart';
import '../../../widgets/labeled_slider.dart';
import '../../../utils/file_failure_reason.dart';
import '../../../widgets/name_entry_dialog.dart';

/// The parameter rows of the custom-scatter effect filter: the picture,
/// every motion value, named presets on this device and share cards.
class CustomScatterParams extends StatelessWidget {
  const CustomScatterParams({
    super.key,
    required this.settings,
    required this.onChanged,
    required this.colorRow,
  });

  final CustomScatterSettings settings;
  final ValueChanged<CustomScatterSettings> onChanged;

  /// The effect-colour row (the star's colour), built by the sheet so it
  /// shares the other effects' colour picker.
  final Widget colorRow;

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> update, {
    String Function(double)? format,
  }) {
    var preview = value.clamp(min, max).toDouble();
    return StatefulBuilder(
      builder: (_, setPreview) {
        final shown = format?.call(preview) ?? preview.round().toString();
        return LabeledSlider(
          label: label,
          value: preview,
          min: min,
          max: max,
          divisions: (max - min).round(),
          sliderLabel: shown,
          valueText: shown,
          onChanged: (next) => setPreview(() => preview = next),
          onChangeEnd: (next) {
            if (next != value) update(next);
          },
        );
      },
    );
  }

  Future<void> _chooseImage(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    final path = result?.files.firstOrNull?.path;
    if (path == null || !context.mounted) return;
    // The picture is shrunk to 256 px for storing, so a huge file or a
    // huge canvas is refused from its size and header before a full
    // decode allocates the whole bitmap (a 100-megapixel pick could
    // otherwise exhaust a low-end device). The failure is shown, not
    // silent: the picture simply not changing read as a broken button.
    img.Image? decoded;
    try {
      final file = File(path);
      if (await file.length() > 64 * 1024 * 1024) {
        throw const FormatException('Scatter picture file too large');
      }
      final bytes = await file.readAsBytes();
      final info = img.findDecoderForData(bytes)?.startDecode(bytes);
      if (info == null ||
          info.width <= 0 ||
          info.height <= 0 ||
          info.width > 8192 ||
          info.height > 8192 ||
          info.width * info.height > 32 * 1024 * 1024) {
        throw const FormatException('Scatter picture size out of range');
      }
      decoded = img.decodeImage(bytes);
    } catch (_) {
      decoded = null;
    }
    if (!context.mounted) return;
    if (decoded == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.canvasImagePlacementUnreadable)),
      );
      return;
    }
    // Keep the stored picture small: it rides in the project file, presets
    // and share cards, and copies are drawn small anyway.
    final longest = decoded.width > decoded.height
        ? decoded.width
        : decoded.height;
    final shrunk = longest > 256
        ? img.copyResize(
            decoded,
            width: decoded.width >= decoded.height ? 256 : null,
            height: decoded.height > decoded.width ? 256 : null,
          )
        : decoded;
    onChanged(
      settings.copyWith(imageBase64: base64Encode(img.encodePng(shrunk))),
    );
  }

  Future<void> _savePreset(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    String? name;
    await showDialog<void>(
      context: context,
      builder: (_) => NameEntryDialog(
        title: l10n.filterSaveSettings,
        labelText: l10n.filterSettingsName,
        confirmLabel: l10n.commonSave,
        cancelLabel: l10n.commonCancel,
        onSubmit: (entered) async => name = entered,
      ),
    );
    if (name == null || name!.trim().isEmpty || !context.mounted) return;
    final trimmed = name!.trim();
    // Overwriting a preset of the same name is confirmed first, as the
    // filter presets do; it used to replace it silently.
    final existing = await CustomScatterPresetService.load();
    if (!context.mounted) return;
    if (existing.any((preset) => preset.name == trimmed)) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(l10n.filterSettingsOverwriteTitle),
          content: Text(l10n.filterSettingsOverwriteBody(trimmed)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const ValueKey('scatter-preset-overwrite-confirm'),
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(l10n.saveTreeOverwriteAction),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }
    await CustomScatterPresetService.save(trimmed, settings);
  }

  Future<void> _loadPreset(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final presets = await CustomScatterPresetService.load();
    if (!context.mounted) return;
    final chosen = await showDialog<CustomScatterPreset>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.filterLoadSettings),
        content: SizedBox(
          width: 320,
          child: presets.isEmpty
              ? Text(l10n.timelineEffectScatterNoPreset)
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final preset in presets)
                      ListTile(
                        title: Text(preset.name),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          tooltip: l10n.commonDelete,
                          onPressed: () async {
                            await CustomScatterPresetService.delete(
                              preset.name,
                            );
                            if (dialog.mounted) Navigator.pop(dialog);
                          },
                        ),
                        onTap: () => Navigator.pop(dialog, preset),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(l10n.commonCancel),
          ),
        ],
      ),
    );
    if (chosen != null && context.mounted) onChanged(chosen.settings);
  }

  Future<void> _exportCard(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    await SharedAssetCardService.exportSettings(
      context,
      kind: CustomScatterPresetService.shareCardKind,
      name: l10n.timelineEffectTypeCustomScatter,
      settings: {
        'name': l10n.timelineEffectTypeCustomScatter,
        'settings': settings.toJson(),
      },
    );
  }

  Future<void> _importCard(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png'],
    );
    final path = result?.files.firstOrNull?.path;
    if (path == null || !context.mounted) return;
    try {
      final raw = await SharedAssetCardService.readSettingsFile(
        path,
        kind: CustomScatterPresetService.shareCardKind,
      );
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('Not a custom-scatter share card');
      }
      if (context.mounted) {
        onChanged(CustomScatterPreset.fromJson(decoded).settings);
      }
    } catch (error) {
      // A card of another kind or a plain picture: the settings stay as
      // they are, and the failure is shown (it used to be silent, so a
      // wrong card looked like a broken button).
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.shareCardImportFailedSnackbar(
                fileFailureReason(l10n, error),
              ),
            ),
          ),
        );
      }
    }
  }

  /// The stored picture's bytes, or null when they are damaged or far
  /// larger than a picture this app stored: decoding them in build used
  /// to throw and take the whole sheet down with it.
  static Uint8List? _previewBytes(String base64) {
    if (base64.length > CustomScatterSettings.maxImageBase64Length) {
      return null;
    }
    try {
      return base64Decode(base64);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final s = settings;
    final previewBytes = s.imageBase64 == null
        ? null
        : _previewBytes(s.imageBase64!);
    String pct(double v) => '${v.round()}%';
    String deg(double v) => '${v.round()}°';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            l10n.timelineEffectScatterHint,
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            FilledButton.tonalIcon(
              key: const ValueKey('scatterChooseImage'),
              icon: const Icon(Icons.image_outlined, size: 18),
              label: Text(l10n.timelineEffectScatterChooseImage),
              onPressed: () => _chooseImage(context),
            ),
            if (s.imageBase64 != null)
              OutlinedButton.icon(
                key: const ValueKey('scatterClearImage'),
                icon: const Icon(Icons.star_outline, size: 18),
                label: Text(l10n.timelineEffectScatterClearImage),
                onPressed: () => onChanged(s.copyWith(clearImage: true)),
              ),
            OutlinedButton.icon(
              key: const ValueKey('scatterReshuffle'),
              icon: const Icon(Icons.shuffle, size: 18),
              label: Text(l10n.timelineEffectScatterReshuffle),
              onPressed: () => onChanged(s.copyWith(seed: s.seed + 1)),
            ),
          ],
        ),
        if (previewBytes != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Image.memory(
              previewBytes,
              height: 64,
              fit: BoxFit.contain,
              // A damaged stored picture shows nothing here (the engine
              // falls back to the star) instead of an error box.
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        colorRow,
        _slider(
          l10n.timelineEffectScatterDensity,
          s.density,
          1,
          200,
          (v) => onChanged(s.copyWith(density: v)),
        ),
        _slider(
          l10n.timelineEffectRainSpeedLabel,
          s.speed,
          0,
          100,
          (v) => onChanged(s.copyWith(speed: v)),
        ),
        _slider(
          l10n.timelineEffectFlowDirectionLabel,
          s.direction,
          -180,
          180,
          (v) => onChanged(s.copyWith(direction: v)),
          format: deg,
        ),
        _slider(
          l10n.timelineEffectScatterRandomness,
          s.randomness,
          0,
          100,
          (v) => onChanged(s.copyWith(randomness: v)),
          format: pct,
        ),
        _slider(
          l10n.timelineEffectScatterSway,
          s.sway,
          0,
          100,
          (v) => onChanged(s.copyWith(sway: v)),
          format: pct,
        ),
        _slider(
          l10n.timelineEffectSizeLabel,
          s.size,
          1,
          60,
          (v) => onChanged(s.copyWith(size: v)),
          format: pct,
        ),
        _slider(
          l10n.timelineEffectScatterSizeVariation,
          s.sizeVariation,
          0,
          100,
          (v) => onChanged(s.copyWith(sizeVariation: v)),
          format: pct,
        ),
        _slider(
          l10n.timelineEffectScatterRotation,
          s.rotation,
          -180,
          180,
          (v) => onChanged(s.copyWith(rotation: v)),
          format: deg,
        ),
        _slider(
          l10n.timelineEffectScatterRotationSpeed,
          s.rotationSpeed,
          -100,
          100,
          (v) => onChanged(s.copyWith(rotationSpeed: v)),
        ),
        _slider(
          l10n.timelineEffectScatterOpacity,
          s.opacity,
          0,
          100,
          (v) => onChanged(s.copyWith(opacity: v)),
          format: pct,
        ),
        _slider(
          l10n.timelineEffectScatterTwinkle,
          s.twinkle,
          0,
          100,
          (v) => onChanged(s.copyWith(twinkle: v)),
          format: pct,
        ),
        _slider(
          l10n.timelineEffectScatterTwinkleSpeed,
          s.twinkleSpeed,
          0,
          100,
          (v) => onChanged(s.copyWith(twinkleSpeed: v)),
          format: pct,
        ),
        _slider(
          l10n.timelineEffectScatterAreaWidth,
          s.areaWidth,
          5,
          200,
          (v) => onChanged(s.copyWith(areaWidth: v)),
          format: pct,
        ),
        _slider(
          l10n.timelineEffectScatterAreaHeight,
          s.areaHeight,
          5,
          200,
          (v) => onChanged(s.copyWith(areaHeight: v)),
          format: pct,
        ),
        _slider(
          l10n.timelineEffectScatterAreaCenterX,
          s.areaCenterX,
          0,
          100,
          (v) => onChanged(s.copyWith(areaCenterX: v)),
          format: pct,
        ),
        _slider(
          l10n.timelineEffectScatterAreaCenterY,
          s.areaCenterY,
          0,
          100,
          (v) => onChanged(s.copyWith(areaCenterY: v)),
          format: pct,
        ),
        _slider(
          l10n.timelineEffectScatterLifetime,
          s.lifetime,
          0,
          600,
          (v) => onChanged(s.copyWith(lifetime: v)),
        ),
        _slider(
          l10n.timelineEffectScatterGravity,
          s.gravity,
          -100,
          100,
          (v) => onChanged(s.copyWith(gravity: v)),
        ),
        _slider(
          l10n.timelineEffectScatterWind,
          s.wind,
          -100,
          100,
          (v) => onChanged(s.copyWith(wind: v)),
        ),
        _slider(
          l10n.timelineEffectScatterHueShift,
          s.hueShift,
          0,
          100,
          (v) => onChanged(s.copyWith(hueShift: v)),
          format: pct,
        ),
        _slider(
          l10n.timelineEffectScatterColorVariation,
          s.colorVariation,
          0,
          100,
          (v) => onChanged(s.copyWith(colorVariation: v)),
          format: pct,
        ),
        SwitchListTile(
          key: const ValueKey('scatterFlip'),
          contentPadding: EdgeInsets.zero,
          title: Text(
            l10n.timelineEffectScatterFlip,
            style: const TextStyle(fontSize: 13),
          ),
          value: s.flipRandom >= 0.5,
          onChanged: (v) => onChanged(s.copyWith(flipRandom: v ? 1 : 0)),
        ),
        SwitchListTile(
          key: const ValueKey('scatterBlendAdd'),
          contentPadding: EdgeInsets.zero,
          title: Text(
            l10n.timelineEffectScatterBlendAdd,
            style: const TextStyle(fontSize: 13),
          ),
          value: s.blendAdd >= 0.5,
          onChanged: (v) => onChanged(s.copyWith(blendAdd: v ? 1 : 0)),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('scatterSavePreset'),
              icon: const Icon(Icons.bookmark_add_outlined, size: 18),
              label: Text(l10n.filterSaveSettings),
              onPressed: () => _savePreset(context),
            ),
            OutlinedButton.icon(
              key: const ValueKey('scatterLoadPreset'),
              icon: const Icon(Icons.bookmarks_outlined, size: 18),
              label: Text(l10n.filterLoadSettings),
              onPressed: () => _loadPreset(context),
            ),
            OutlinedButton.icon(
              key: const ValueKey('scatterExportCard'),
              icon: const Icon(Icons.share_outlined, size: 18),
              label: Text(l10n.shareCardExportMenu),
              onPressed: () => _exportCard(context),
            ),
            OutlinedButton.icon(
              key: const ValueKey('scatterImportCard'),
              icon: const Icon(Icons.file_download_outlined, size: 18),
              label: Text(l10n.timelineEffectScatterImportCard),
              onPressed: () => _importCard(context),
            ),
          ],
        ),
      ],
    );
  }
}
