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
import '../../../widgets/typing_dialog_inset.dart';
import '../../canvas/widgets/color_picker_panel.dart';

/// The parameter rows of the custom-scatter effect filter: the picture,
/// every motion value, named presets on this device and share cards.
class CustomScatterParams extends StatelessWidget {
  const CustomScatterParams({
    super.key,
    required this.settings,
    required this.onChanged,
    this.colorRow,
    this.name,
    this.onNameChanged,
  });

  final CustomScatterSettings settings;
  final ValueChanged<CustomScatterSettings> onChanged;

  /// The effect-colour row (the star's colour). When null the row is
  /// built here and writes [CustomScatterSettings.colorArgb], so the
  /// colour rides along in presets and share cards.
  final Widget? colorRow;

  /// The name this scatter goes by (a saved entry or the applied
  /// instance), so a share card carries it and reading one back
  /// restores it. Null while creating a new one unnamed.
  final String? name;
  final ValueChanged<String>? onNameChanged;

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> update, {
    String Function(double)? format,
    bool enabled = true,
    Widget? labelTrailing,
  }) {
    var preview = value.clamp(min, max).toDouble();
    return StatefulBuilder(
      builder: (_, setPreview) {
        final shown = format?.call(preview) ?? preview.round().toString();
        return LabeledSlider(
          label: label,
          labelTrailing: labelTrailing,
          value: preview,
          min: min,
          max: max,
          divisions: (max - min).round(),
          sliderLabel: shown,
          valueText: shown,
          onChanged: enabled
              ? (next) => setPreview(() => preview = next)
              : null,
          onChangeEnd: enabled
              ? (next) {
                  if (next != value) update(next);
                }
              : null,
        );
      },
    );
  }

  /// The ON/OFF beside a slider's label. Off keeps the slider's value
  /// stored (greyed out) instead of forcing it to 0, so switching back
  /// on restores the motion exactly.
  Widget _toggle(
    String key,
    bool on,
    ValueChanged<bool> update, {
    String? label,
  }) {
    final sw = Switch(
      key: ValueKey(key),
      value: on,
      onChanged: update,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    if (label == null) return sw;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontSize: 13)),
        const SizedBox(width: 6),
        sw,
      ],
    );
  }

  Widget _ownColorRow(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return InkWell(
      key: const ValueKey('scatterColorRow'),
      onTap: () => showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          insetPadding: typingDialogInsetPadding(ctx),
          backgroundColor: Colors.transparent,
          child: ColorPickerPanel(
            currentColor: Color(settings.colorArgb),
            onColorChanged: (c) =>
                onChanged(settings.copyWith(colorArgb: c.toARGB32())),
            onClose: () => Navigator.of(ctx).pop(),
          ),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Text(l10n.timelineColorLabel, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 8),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Color(settings.colorArgb),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outline,
                ),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
      ),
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
    onNameChanged?.call(trimmed);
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
    if (chosen != null && context.mounted) {
      onChanged(chosen.settings);
      onNameChanged?.call(chosen.name);
    }
  }

  Future<void> _exportCard(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final cardName = (name == null || name!.trim().isEmpty)
        ? l10n.timelineEffectTypeCustomScatter
        : name!.trim();
    await SharedAssetCardService.exportSettings(
      context,
      kind: CustomScatterPresetService.shareCardKind,
      name: cardName,
      settings: {'name': cardName, 'settings': settings.toJson()},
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
        final preset = CustomScatterPreset.fromJson(decoded);
        onChanged(preset.settings);
        if (preset.name.trim().isNotEmpty) {
          onNameChanged?.call(preset.name.trim());
        }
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
        colorRow ?? _ownColorRow(context),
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
          enabled: s.moveOn,
          labelTrailing: _toggle(
            'scatterMoveSwitch',
            s.moveOn,
            (v) => onChanged(s.copyWith(moveEnabled: v ? 1 : 0)),
            label: l10n.timelineEffectScatterMove,
          ),
        ),
        _slider(
          l10n.timelineEffectFlowDirectionLabel,
          s.direction,
          -180,
          180,
          (v) => onChanged(s.copyWith(direction: v)),
          format: deg,
          enabled: s.moveOn,
        ),
        _slider(
          l10n.timelineEffectScatterRandomness,
          s.randomness,
          0,
          100,
          (v) => onChanged(s.copyWith(randomness: v)),
          format: pct,
          enabled: s.randomnessOn,
          labelTrailing: _toggle(
            'scatterRandomnessSwitch',
            s.randomnessOn,
            (v) => onChanged(s.copyWith(randomnessEnabled: v ? 1 : 0)),
          ),
        ),
        _slider(
          l10n.timelineEffectScatterSway,
          s.sway,
          0,
          100,
          (v) => onChanged(s.copyWith(sway: v)),
          format: pct,
          enabled: s.swayOn,
          labelTrailing: _toggle(
            'scatterSwaySwitch',
            s.swayOn,
            (v) => onChanged(s.copyWith(swayEnabled: v ? 1 : 0)),
          ),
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
          enabled: s.sizeVariationOn,
          labelTrailing: _toggle(
            'scatterSizeVariationSwitch',
            s.sizeVariationOn,
            (v) => onChanged(s.copyWith(sizeVariationEnabled: v ? 1 : 0)),
          ),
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
          enabled: s.rotationOn,
          labelTrailing: _toggle(
            'scatterRotationSwitch',
            s.rotationOn,
            (v) => onChanged(s.copyWith(rotationEnabled: v ? 1 : 0)),
          ),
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
          enabled: s.twinkleOn,
          labelTrailing: _toggle(
            'scatterTwinkleSwitch',
            s.twinkleOn,
            (v) => onChanged(s.copyWith(twinkleEnabled: v ? 1 : 0)),
          ),
        ),
        _slider(
          l10n.timelineEffectScatterTwinkleSpeed,
          s.twinkleSpeed,
          0,
          100,
          (v) => onChanged(s.copyWith(twinkleSpeed: v)),
          format: pct,
          enabled: s.twinkleOn,
        ),
        _slider(
          l10n.timelineEffectScatterAreaWidth,
          s.areaWidth,
          5,
          200,
          (v) => onChanged(s.copyWith(areaWidth: v)),
          format: pct,
          enabled: s.areaOn,
          labelTrailing: _toggle(
            'scatterAreaSwitch',
            s.areaOn,
            (v) => onChanged(s.copyWith(areaEnabled: v ? 1 : 0)),
          ),
        ),
        _slider(
          l10n.timelineEffectScatterAreaHeight,
          s.areaHeight,
          5,
          200,
          (v) => onChanged(s.copyWith(areaHeight: v)),
          format: pct,
          enabled: s.areaOn,
        ),
        _slider(
          l10n.timelineEffectScatterAreaCenterX,
          s.areaCenterX,
          0,
          100,
          (v) => onChanged(s.copyWith(areaCenterX: v)),
          format: pct,
          enabled: s.areaOn,
        ),
        _slider(
          l10n.timelineEffectScatterAreaCenterY,
          s.areaCenterY,
          0,
          100,
          (v) => onChanged(s.copyWith(areaCenterY: v)),
          format: pct,
          enabled: s.areaOn,
        ),
        _slider(
          l10n.timelineEffectScatterLifetime,
          s.lifetime,
          0,
          600,
          (v) => onChanged(s.copyWith(lifetime: v)),
          enabled: s.lifetimeOn,
          labelTrailing: _toggle(
            'scatterLifetimeSwitch',
            s.lifetimeOn,
            (v) => onChanged(s.copyWith(lifetimeEnabled: v ? 1 : 0)),
          ),
        ),
        _slider(
          l10n.timelineEffectScatterGravity,
          s.gravity,
          -100,
          100,
          (v) => onChanged(s.copyWith(gravity: v)),
          enabled: s.moveOn && s.gravityOn,
          labelTrailing: _toggle(
            'scatterGravitySwitch',
            s.gravityOn,
            (v) => onChanged(s.copyWith(gravityEnabled: v ? 1 : 0)),
          ),
        ),
        _slider(
          l10n.timelineEffectScatterWind,
          s.wind,
          -100,
          100,
          (v) => onChanged(s.copyWith(wind: v)),
          enabled: s.moveOn && s.windOn,
          labelTrailing: _toggle(
            'scatterWindSwitch',
            s.windOn,
            (v) => onChanged(s.copyWith(windEnabled: v ? 1 : 0)),
          ),
        ),
        _slider(
          l10n.timelineEffectScatterHueShift,
          s.hueShift,
          0,
          100,
          (v) => onChanged(s.copyWith(hueShift: v)),
          format: pct,
          enabled: s.hueOn,
          labelTrailing: _toggle(
            'scatterHueSwitch',
            s.hueOn,
            (v) => onChanged(s.copyWith(hueEnabled: v ? 1 : 0)),
          ),
        ),
        _slider(
          l10n.timelineEffectScatterColorVariation,
          s.colorVariation,
          0,
          100,
          (v) => onChanged(s.copyWith(colorVariation: v)),
          format: pct,
          enabled: s.hueOn,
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

/// The screen for making a custom scatter: every parameter, then Apply.
/// Applying asks whether to save the custom content (a name is required
/// there); saved, it joins the effect filter list as its own entry and
/// can be picked again from there. Editing a saved entry saves over it
/// without applying it to the scene.
class CustomScatterEditorDialog extends StatefulWidget {
  const CustomScatterEditorDialog({
    super.key,
    required this.initialSettings,
    this.initialName,
    required this.onApply,
  });

  final CustomScatterSettings initialSettings;

  /// The saved entry being edited, or null when making a new one.
  final String? initialName;

  /// Called with the name and settings once the user has named and
  /// saved them (new) or saved over the entry (editing). The caller
  /// applies a new one to the scene; an edited entry is only stored.
  final Future<void> Function(String name, CustomScatterSettings settings)
  onApply;

  @override
  State<CustomScatterEditorDialog> createState() =>
      _CustomScatterEditorDialogState();
}

class _CustomScatterEditorDialogState extends State<CustomScatterEditorDialog> {
  late CustomScatterSettings _settings = widget.initialSettings;
  String? _name;

  @override
  void initState() {
    super.initState();
    _name = widget.initialName;
  }

  bool get _editing => widget.initialName != null;

  Future<void> _apply() async {
    final l10n = AppLocalizations.of(context)!;
    if (_editing) {
      await widget.onApply(widget.initialName!, _settings);
      if (mounted) Navigator.pop(context);
      return;
    }
    // Applying asks to save the custom content, and a name is required:
    // the name dialog cannot be confirmed empty, and cancelling it
    // returns here without applying.
    String? entered;
    await showDialog<void>(
      context: context,
      builder: (_) => NameEntryDialog(
        title: l10n.timelineEffectScatterSavePromptTitle,
        labelText: l10n.filterSettingsName,
        hint: Text(
          l10n.timelineEffectScatterSavePromptHint,
          style: const TextStyle(fontSize: 12),
        ),
        initialName: _name ?? '',
        confirmLabel: l10n.timelineEffectScatterSaveAndApply,
        cancelLabel: l10n.commonCancel,
        onSubmit: (name) async => entered = name,
      ),
    );
    if (entered == null || entered!.trim().isEmpty || !mounted) return;
    final name = entered!.trim();
    final existing = await CustomScatterPresetService.load();
    if (!mounted) return;
    if (existing.any((preset) => preset.name == name)) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(l10n.filterSettingsOverwriteTitle),
          content: Text(l10n.filterSettingsOverwriteBody(name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const ValueKey('scatter-editor-overwrite-confirm'),
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(l10n.saveTreeOverwriteAction),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    await widget.onApply(name, _settings);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(
        _editing ? widget.initialName! : l10n.timelineEffectTypeCustomScatter,
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: CustomScatterParams(
            settings: _settings,
            name: _name,
            onNameChanged: (name) => setState(() => _name = name),
            onChanged: (settings) => setState(() => _settings = settings),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const ValueKey('scatterEditorApply'),
          onPressed: _apply,
          child: Text(_editing ? l10n.commonSave : l10n.commonApply),
        ),
      ],
    );
  }
}
