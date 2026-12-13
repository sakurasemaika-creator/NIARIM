import 'dart:convert';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/filter_def.dart';
import '../services/filter_service.dart';
import '../services/shared_asset_card_service.dart';
import '../utils/file_failure_reason.dart';
import '../utils/filter_display_name.dart';
import 'confirm_delete.dart';
import 'filter_sample_preview.dart';
import 'list_ink_clip.dart';
import 'name_entry_dialog.dart';

/// Saving, loading and sharing named filter settings (presets), shared by
/// the filter panel and the colour-adjust sheet so both offer the same
/// named presets on the device and the same share cards.

/// Asks for a name and saves [source] as a named preset. A preset of the
/// same kind and name is overwritten only after confirming. Returns true
/// when something was saved.
Future<bool> saveFilterPresetWithConfirm(
  BuildContext context,
  FilterService service,
  FilterDef source,
) async {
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
  if (name == null || !context.mounted) return false;
  var overwrite = false;
  if (service.settingsPresetNamed(source.kind, name!) != null) {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.filterSettingsOverwriteTitle),
        content: Text(l10n.filterSettingsOverwriteBody(name!)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const ValueKey('filter-settings-overwrite-confirm'),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l10n.saveTreeOverwriteAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return false;
    overwrite = true;
  }
  try {
    await service.saveSettingsPreset(source, name!, overwrite: overwrite);
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(fileFailureReason(l10n, error))));
    }
    return false;
  }
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.filterSettingsSaved)));
  }
  return true;
}

/// Lists the saved presets of [kind] (name, sample, share-card export,
/// delete) and returns the one the user picks, or null.
Future<FilterDef?> showSavedFilterPresets(
  BuildContext context,
  FilterService service,
  FilterKind kind, {
  bool Function(FilterDef preset)? where,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final candidates = service
      .savedSettingsFor(kind)
      .where((preset) => where?.call(preset) ?? true)
      .toList();
  return showDialog<FilterDef>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setDialogState) => AlertDialog(
        title: Text(l10n.filterLoadSettings),
        content: candidates.isEmpty
            ? Text(l10n.filterSettingsEmpty)
            : SizedBox(
                width: 360,
                height: math.min(
                  candidates.length * 82.0,
                  MediaQuery.sizeOf(dialog).height * .45,
                ),
                child: ListView.builder(
                  itemCount: candidates.length,
                  itemBuilder: (_, index) {
                    final preset = candidates[index];
                    return ListTile(
                      key: ValueKey('filter-saved-settings-${preset.id}'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      leading: FilterSamplePreview(
                        preset,
                        width: 82,
                        height: 52,
                      ),
                      title: Text(
                        filterDisplayName(l10n, preset),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: ValueKey(
                              'filter-saved-settings-share-${preset.id}',
                            ),
                            icon: const Icon(Icons.ios_share_outlined),
                            tooltip: l10n.shareCardExportMenu,
                            onPressed: () => exportFilterPresetCard(
                              dialog,
                              preset.copyWith(isSettingsPreset: true),
                            ),
                          ),
                          IconButton(
                            key: ValueKey(
                              'filter-saved-settings-delete-${preset.id}',
                            ),
                            icon: const Icon(Icons.delete_outline),
                            tooltip: l10n.commonDelete,
                            onPressed: () async {
                              if (!await confirmDelete(
                                dialog,
                                itemName: filterDisplayName(l10n, preset),
                              )) {
                                return;
                              }
                              if (!service.deleteSettingsPreset(preset.id)) {
                                if (dialog.mounted) {
                                  ScaffoldMessenger.of(dialog).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        l10n.commonFavoriteDeleteBlocked,
                                      ),
                                    ),
                                  );
                                }
                                return;
                              }
                              setDialogState(() => candidates.removeAt(index));
                            },
                          ),
                        ],
                      ),
                      onTap: () => Navigator.pop(dialog, preset),
                    );
                  },
                ).clipListInk(),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(l10n.commonCancel),
          ),
        ],
      ),
    ),
  );
}

/// Writes [preset] out as a share card image.
Future<void> exportFilterPresetCard(
  BuildContext context,
  FilterDef preset,
) async {
  final l10n = AppLocalizations.of(context)!;
  await SharedAssetCardService.exportSettings(
    context,
    kind: 'filter',
    name: filterDisplayName(l10n, preset),
    settings: preset.toJson(),
  );
}

/// Reads a filter share card the user picks and saves it as a named preset
/// (overwriting a same-name preset of the same kind after confirming, as
/// [saveFilterPresetWithConfirm] does). Returns the saved preset, or null
/// when nothing was imported. Throws nothing; failures show a snackbar.
Future<FilterDef?> importFilterPresetCard(
  BuildContext context,
  FilterService service,
) async {
  final l10n = AppLocalizations.of(context)!;
  try {
    final selection = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png'],
    );
    final path = selection?.files.firstOrNull?.path;
    if (path == null || !context.mounted) return null;
    final data =
        jsonDecode(
              await SharedAssetCardService.readSettingsFile(
                path,
                kind: 'filter',
              ),
            )
            as Map<String, dynamic>;
    if (!FilterDef.hasKnownKind(data)) {
      throw const FormatException('Unknown filter');
    }
    if (!context.mounted) return null;
    final filter = FilterDef.fromJson(data);
    final existing = service.settingsPresetNamed(filter.kind, filter.name);
    var overwrite = false;
    if (existing != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(l10n.filterSettingsOverwriteTitle),
          content: Text(l10n.filterSettingsOverwriteBody(filter.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const ValueKey('filter-settings-overwrite-confirm'),
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(l10n.saveTreeOverwriteAction),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return null;
      overwrite = true;
    }
    await service.saveSettingsPreset(filter, filter.name, overwrite: overwrite);
    return service.settingsPresetNamed(filter.kind, filter.name) ??
        service.savedSettingsFor(filter.kind).lastOrNull;
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.shareCardImportFailedSnackbar(fileFailureReason(l10n, error)),
          ),
        ),
      );
    }
    return null;
  }
}
