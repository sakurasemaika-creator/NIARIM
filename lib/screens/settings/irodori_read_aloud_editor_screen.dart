import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/irodori_read_aloud_labels.dart';
import '../../services/irodori_tts_service.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/menu_card.dart';
import '../timeline/widgets/irodori_tts_options_panel.dart';

/// Manage reusable voices and the device-wide Irodori-TTS reading defaults.
class IrodoriReadAloudEditorScreen extends StatefulWidget {
  const IrodoriReadAloudEditorScreen({super.key});

  @override
  State<IrodoriReadAloudEditorScreen> createState() =>
      _IrodoriReadAloudEditorScreenState();
}

class _IrodoriReadAloudEditorScreenState
    extends State<IrodoriReadAloudEditorScreen> {
  final IrodoriTtsService _service = IrodoriTtsService.instance;
  final TextEditingController _previewText = TextEditingController(
    text: 'こんにちは。今日は、少しゆっくりお話しします。',
  );
  final AudioPlayer _player = AudioPlayer();

  StreamSubscription<void>? _completeSubscription;
  File? _previewFile;
  List<IrodoriVoiceProfile> _profiles = const [];
  String? _selectedProfileId;
  Map<String, Object?> _draftOptions = const {};
  IrodoriTtsSynthesisOptions? _latestOptions;
  bool _loading = true;
  bool _busy = false;
  bool _saving = false;
  bool _dirty = false;
  bool _previewing = false;
  int _downloadPercent = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _completeSubscription = _player.onPlayerComplete.listen((_) {
      unawaited(_finishPreview());
    });
    _refresh();
  }

  @override
  void dispose() {
    _completeSubscription?.cancel();
    _previewText.dispose();
    unawaited(_player.stop());
    unawaited(_player.dispose());
    unawaited(_deletePreviewFile());
    super.dispose();
  }

  Future<void> _refresh() async {
    if (mounted) setState(() => _loading = true);
    try {
      final profiles = await _service.listVoiceProfiles();
      final selected = await _service.selectedVoiceProfile();
      final options = await _service.loadSavedSynthesisOptions();
      if (!mounted) return;
      setState(() {
        _profiles = profiles;
        _selectedProfileId = selected?.id;
        if (!_dirty) _draftOptions = options;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _onOptionsChanged(IrodoriTtsSynthesisOptions value) {
    final previous = _latestOptions?.parameters;
    final changed = previous != null && !mapEquals(previous, value.parameters);
    setState(() {
      _latestOptions = value;
      _draftOptions = value.parameters;
      if (changed) _dirty = true;
    });
  }

  Future<void> _addCharacter() async {
    if (_busy) return;
    await context.push('/settings/irodori-voice');
    if (mounted) await _refresh();
  }

  Future<void> _selectCharacter(IrodoriVoiceProfile profile) async {
    if (_busy || profile.id == _selectedProfileId) return;
    final labels = IrodoriReadAloudLabels.of(context);
    setState(() => _busy = true);
    try {
      await _service.selectVoiceProfile(profile.id);
      if (!mounted) return;
      setState(() {
        _selectedProfileId = profile.id;
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(labels.characterSelected)),
      );
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _renameCharacter(IrodoriVoiceProfile profile) async {
    final l10n = AppLocalizations.of(context)!;
    final labels = IrodoriReadAloudLabels.of(context);
    final controller = TextEditingController(text: profile.name);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(labels.renameCharacter),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.irodoriProfileNameLabel,
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty || !mounted) return;
    try {
      await _service.renameVoiceProfile(profile.id, name);
      await _refresh();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _deleteCharacter(IrodoriVoiceProfile profile) async {
    final l10n = AppLocalizations.of(context)!;
    final labels = IrodoriReadAloudLabels.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(labels.deleteCharacter),
        content: Text(labels.deleteCharacterBody(profile.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _service.deleteVoiceProfile(profile.id);
      await _refresh();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveSettings() async {
    if (_busy || !_dirty || _latestOptions?.valid == false) return;
    setState(() => _saving = true);
    try {
      await _service.saveSynthesisOptions(_draftOptions);
      if (!mounted) return;
      setState(() => _dirty = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(IrodoriReadAloudLabels.of(context).settingsSaved),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _preview() async {
    final l10n = AppLocalizations.of(context)!;
    final labels = IrodoriReadAloudLabels.of(context);
    final latest = _latestOptions;
    if (_busy || _selectedProfileId == null) return;
    if (_previewText.text.trim().isEmpty ||
        (latest != null && !latest.canSynthesize)) {
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _downloadPercent = 0;
    });
    try {
      await _player.stop();
      await _deletePreviewFile();
      final downloaded = await _service.isModelDownloaded(
        IrodoriTtsQuality.highQuality,
      );
      if (!downloaded) {
        if (!mounted) return;
        final accepted = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(labels.editorTitle),
            content: Text(labels.previewDownloadNotice),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(labels.continueLabel),
              ),
            ],
          ),
        );
        if (accepted != true) return;
      }

      await _service.load(
        quality: IrodoriTtsQuality.highQuality,
        onDownloadProgress: (received, total) {
          if (mounted) {
            setState(() {
              _downloadPercent = total <= 0
                  ? 0
                  : (received * 100 ~/ total).clamp(0, 100);
            });
          }
        },
      );
      final options = latest?.parameters ?? _draftOptions;
      final wav = await _service.synthesizeToFile(
        text: _previewText.text,
        speed: (options['speed'] as num?)?.toDouble() ?? 1.0,
        quality: IrodoriTtsQuality.highQuality,
        options: options,
        originalAudio: latest?.originalAudio,
      );
      _previewFile = wav;
      await _player.play(DeviceFileSource(wav.path));
      if (mounted) setState(() => _previewing = true);
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
      await _deletePreviewFile();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _downloadPercent = 0;
        });
      }
    }
  }

  Future<void> _stopPreview() async {
    await _player.stop();
    await _finishPreview();
  }

  Future<void> _finishPreview() async {
    await _deletePreviewFile();
    if (mounted) setState(() => _previewing = false);
  }

  Future<void> _deletePreviewFile() async {
    final file = _previewFile;
    _previewFile = null;
    if (file != null) {
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {
        // A temporary audition file is safe to leave for app cleanup.
      }
    }
  }

  Widget _characterActions(IrodoriVoiceProfile profile) {
    final labels = IrodoriReadAloudLabels.of(context);
    return PopupMenuButton<String>(
      tooltip: labels.moreActions,
      enabled: !_busy,
      onSelected: (value) {
        if (value == 'rename') {
          _renameCharacter(profile);
        } else if (value == 'delete') {
          _deleteCharacter(profile);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'rename',
          child: Text(labels.renameCharacter),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Text(labels.deleteCharacter),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final labels = IrodoriReadAloudLabels.of(context);
    final theme = Theme.of(context);
    final hasCharacter = _selectedProfileId != null &&
        _profiles.any((profile) => profile.id == _selectedProfileId);
    final canPreview = hasCharacter &&
        !_busy &&
        _previewText.text.trim().isNotEmpty &&
        (_latestOptions?.canSynthesize ?? true);

    return Scaffold(
      appBar: AppBar(
        title: FitOrHideTitle(labels.editorTitle),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                MenuCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(labels.editorIntro),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        labels.charactersTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      '${_profiles.length}/${IrodoriTtsService.maxVoiceProfiles}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                MenuCard(
                  child: Column(
                    children: [
                      if (_profiles.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(labels.characterEmpty),
                        )
                      else
                        // 選択状態と変更通知はRadioGroupがまとめて持つ
                        // （groupValue/onChangedはFlutter 3.32で非推奨）。
                        RadioGroup<String>(
                          groupValue: _selectedProfileId,
                          onChanged: (id) {
                            if (_busy || id == null) return;
                            for (final profile in _profiles) {
                              if (profile.id == id) {
                                _selectCharacter(profile);
                                break;
                              }
                            }
                          },
                          child: Column(
                            children: [
                              for (final profile in _profiles)
                                RadioListTile<String>(
                                  key: ValueKey(
                                    'irodoriCharacter_${profile.id}',
                                  ),
                                  value: profile.id,
                                  enabled: !_busy,
                                  title: Text(profile.name),
                                  subtitle: Text(
                                    profile.id == _selectedProfileId
                                        ? labels.characterActive
                                        : labels.characterInactive,
                                  ),
                                  secondary: _characterActions(profile),
                                ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FilledButton.tonalIcon(
                            key: const Key('irodoriAddCharacterButton'),
                            onPressed: _busy ||
                                    _profiles.length >=
                                        IrodoriTtsService.maxVoiceProfiles
                                ? null
                                : _addCharacter,
                            icon: const Icon(Icons.person_add_alt_1_outlined),
                            label: Text(labels.addCharacter),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  labels.speechOptionsTitle,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                IrodoriTtsOptionsPanel(
                  key: const Key('irodoriReadAloudEditorOptions'),
                  speechTextController: _previewText,
                  initialOptions: _draftOptions,
                  enabled: !_busy && !_saving,
                  onChanged: _onOptionsChanged,
                ),
                const SizedBox(height: 16),
                MenuCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          labels.previewTitle,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          key: const Key('irodoriPreviewText'),
                          controller: _previewText,
                          enabled: !_busy,
                          minLines: 2,
                          maxLines: 4,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: labels.previewTextLabel,
                            hintText: labels.previewTextHint,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                key: const Key('irodoriPreviewButton'),
                                onPressed: canPreview ? _preview : null,
                                icon: _busy
                                    ? const SizedBox.square(
                                        dimension: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.play_arrow),
                                label: Text(
                                  _busy
                                      ? labels.previewPreparing
                                      : labels.previewButton,
                                ),
                              ),
                            ),
                            if (_previewing) ...[
                              const SizedBox(width: 8),
                              IconButton(
                                tooltip: labels.previewStopButton,
                                onPressed: _stopPreview,
                                icon: const Icon(Icons.stop_circle_outlined),
                              ),
                            ],
                          ],
                        ),
                        if (_busy && _downloadPercent > 0) ...[
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: _downloadPercent / 100,
                          ),
                          const SizedBox(height: 4),
                          Text(l10n.irodoriModelDownloadProgress(_downloadPercent)),
                        ],
                        if (!hasCharacter) ...[
                          const SizedBox(height: 8),
                          Text(
                            labels.previewRequiresCharacter,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  MenuCard(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _error!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  key: const Key('irodoriSaveReadAloudSettings'),
                  onPressed: _dirty &&
                          !_saving &&
                          !_busy &&
                          (_latestOptions?.valid ?? true)
                      ? _saveSettings
                      : null,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(
                    _saving
                        ? labels.saving
                        : labels.saveSpeechOptions,
                  ),
                ),
              ],
            ),
    );
  }
}
