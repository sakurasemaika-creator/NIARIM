import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../../utils/progress_display.dart';
import '../../services/irodori_tts_service.dart';
import '../../widgets/export_share_feedback.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/icon_notice.dart';
import '../../widgets/menu_card.dart';

/// Export a voice profile only after the user confirms the speaker-consent
/// warning. Returning null means the dialog was cancelled.
Future<T?> runIrodoriProfileExportAfterConsent<T>(
  BuildContext context, {
  required Future<T> Function() exportProfile,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('irodoriProfileExportWarningDialog'),
      title: Text(l10n.irodoriProfileExportTitle),
      content: SingleChildScrollView(
        child: Text(l10n.irodoriProfileExportBody),
      ),
      actions: [
        TextButton(
          key: const Key('irodoriProfileExportCancelButton'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('irodoriProfileExportConfirmButton'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.irodoriProfileExportConfirm),
        ),
      ],
    ),
  );
  if (confirmed != true) return null;
  return exportProfile();
}

/// On-device Irodori voice creation and portable voice-profile sharing.
class IrodoriVoiceSetupScreen extends StatefulWidget {
  const IrodoriVoiceSetupScreen({super.key});

  @override
  State<IrodoriVoiceSetupScreen> createState() =>
      _IrodoriVoiceSetupScreenState();
}

class _IrodoriVoiceSetupScreenState extends State<IrodoriVoiceSetupScreen> {
  static const _maxReferences = 32;
  final _service = IrodoriTtsService.instance;
  List<File> _references = const [];
  Duration _referenceDuration = Duration.zero;
  bool _supported = false;
  bool _profileReady = false;
  String? _selectedProfileId;
  bool _selectedProfileHasSourceAudio = false;
  bool _busy = false;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _message;
  bool _messageIsError = false;
  final _nameController = TextEditingController();
  bool _nameInitialized = false;
  Timer? _recordingTimer;
  bool _recording = false;
  bool _speakerConsent = false;
  int _recordingElapsedSeconds = 0;
  int _recordingLimitSeconds = IrodoriTtsService.maxReferenceDurationSeconds;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_nameInitialized) {
      _nameInitialized = true;
      _nameController.text = AppLocalizations.of(
        context,
      )!.irodoriDefaultProfileName;
    }
  }

  Future<void> _refreshStatus() async {
    var supported = false;
    var ready = false;
    try {
      await _service.recoverInterruptedVoiceProvisioningArtifacts();
      supported = await _service.isRuntimeSupported();
      // Exporting an existing profile only reads a private GGUF file and
      // must remain possible even when the device is temporarily memory-tight.
      final profiles = await _service.listVoiceProfiles();
      ready = profiles.isNotEmpty;
      final selected = await _service.selectedVoiceProfile();
      final pending = await _service.listPendingReferenceWavs();
      final pendingDuration = pending.isEmpty
          ? Duration.zero
          : await IrodoriTtsService.validateReferenceWavs(
              pending,
              requireMinimumDuration: false,
            );
      if (mounted) {
        _references = pending;
        _referenceDuration = pendingDuration;
      }
      _selectedProfileId = selected?.id;
      _selectedProfileHasSourceAudio = selected == null
          ? false
          : await _service.hasVoiceSourceAudio(selected.id);
    } catch (_) {
      // Keep the developer page usable as a diagnostic even if native code
      // cannot be loaded; the status remains unavailable and setup is disabled.
    }
    if (!mounted) return;
    setState(() {
      _supported = supported;
      _profileReady = ready;
    });
  }

  Future<void> _pickReferences() async {
    if (_busy || _recording) return;
    final l10n = AppLocalizations.of(context)!;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['wav'],
        allowMultiple: true,
        withData: false,
      );
      if (!mounted || result == null) return;

      if (_references.length + result.files.length > _maxReferences) {
        setState(() {
          _message = l10n.irodoriTooManyReferences(_maxReferences);
          _messageIsError = true;
        });
        return;
      }

      final files = <File>[];
      for (final selected in result.files) {
        final path = selected.path;
        if (path == null || path.isEmpty) {
          throw StateError(l10n.irodoriPickedWavNoPath);
        }
        final file = File(path);
        if (!await file.exists() || await file.length() <= 44) {
          throw FormatException(l10n.irodoriPickedWavUnreadable(selected.name));
        }
        files.add(file);
      }
      final combined = [
        ..._references,
        ...files.where(
          (file) => !_references.any((item) => item.path == file.path),
        ),
      ];
      if (combined.length > _maxReferences) {
        throw FormatException(l10n.irodoriTooManyReferences(_maxReferences));
      }
      final totalDuration = combined.isEmpty
          ? Duration.zero
          : await IrodoriTtsService.validateReferenceWavs(
              combined,
              requireMinimumDuration: false,
            );
      final preserved = combined.isEmpty
          ? const <File>[]
          : await _service.preservePendingReferenceWavs(combined);

      if (!mounted) return;
      setState(() {
        _references = preserved;
        _referenceDuration = totalDuration;
        _message = combined.isEmpty
            ? l10n.irodoriNoReferenceSelected
            : l10n.irodoriReferencesSelected(combined.length);
        _messageIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = l10n.irodoriPickFailed('$error');
        _messageIsError = true;
      });
    }
  }

  Future<void> _removeReference(File file) async {
    final remaining = _references
        .where((item) => item.path != file.path)
        .toList();
    final duration = remaining.isEmpty
        ? Duration.zero
        : await IrodoriTtsService.validateReferenceWavs(
            remaining,
            requireMinimumDuration: false,
          );
    if (file.existsSync() && file.parent.path.contains('voice_references')) {
      try {
        await file.delete();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _references = remaining;
      _referenceDuration = duration;
    });
  }

  String _formatDuration(AppLocalizations l10n, Duration duration) =>
      l10n.irodoriDurationSeconds(
        (duration.inMicroseconds / 1000000).toStringAsFixed(1),
      );

  Future<void> _copyReadingScript() async {
    await Clipboard.setData(
      ClipboardData(text: AppLocalizations.of(context)!.irodoriReadingScript),
    );
    if (!mounted) return;
    setState(() {
      _message = AppLocalizations.of(context)!.irodoriReadingScriptCopied;
      _messageIsError = false;
    });
  }

  Future<void> _startRecording() async {
    if (_busy ||
        _recording ||
        !_supported ||
        _references.length >= _maxReferences) {
      return;
    }
    final currentSeconds = (_referenceDuration.inMilliseconds / 1000).ceil();
    final remainingSeconds =
        IrodoriTtsService.maxReferenceDurationSeconds - currentSeconds;
    if (remainingSeconds <= 0) {
      setState(() {
        _message = AppLocalizations.of(context)!.irodoriReferenceLimitReached(
          IrodoriTtsService.maxReferenceDurationSeconds,
        );
        _messageIsError = true;
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = AppLocalizations.of(context)!.irodoriRequestingMicrophone;
      _messageIsError = false;
    });
    try {
      await _service.startReferenceRecording();
      if (!mounted) {
        await _service.cancelReferenceRecording();
        return;
      }
      setState(() {
        _busy = false;
        _recording = true;
        _recordingElapsedSeconds = 0;
        _recordingLimitSeconds = remainingSeconds;
        _message = AppLocalizations.of(context)!.irodoriRecordingInProgress;
        _messageIsError = false;
      });
      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_recording) return;
        setState(() => _recordingElapsedSeconds++);
        if (_recordingElapsedSeconds >= _recordingLimitSeconds) {
          unawaited(_stopRecording());
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _recording = false;
        _message = AppLocalizations.of(
          context,
        )!.irodoriRecordingStartFailed('$error');
        _messageIsError = true;
      });
    }
  }

  Future<void> _stopRecording() async {
    if (!_recording || _busy) return;
    _recordingTimer?.cancel();
    _recordingTimer = null;
    setState(() {
      _recording = false;
      _busy = true;
      _message = AppLocalizations.of(context)!.irodoriValidatingRecording;
      _messageIsError = false;
    });
    File? recording;
    try {
      recording = await _service.stopReferenceRecording();
      final candidate = [..._references, recording];
      final duration = await IrodoriTtsService.validateReferenceWavs(
        candidate,
        requireMinimumDuration: false,
      );
      if (!mounted) {
        try {
          await recording.delete();
        } catch (_) {}
        return;
      }
      setState(() {
        _references = candidate;
        _referenceDuration = duration;
        _message = AppLocalizations.of(context)!.irodoriRecordingAdded;
        _messageIsError = false;
      });
    } catch (error) {
      try {
        await _service.cancelReferenceRecording();
      } catch (_) {}
      if (recording != null && await recording.exists()) {
        try {
          await recording.delete();
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _message = AppLocalizations.of(
          context,
        )!.irodoriRecordingAddFailed('$error');
        _messageIsError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    unawaited(_service.cancelReferenceRecording().catchError((_) {}));
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _createProfile() async {
    if (_busy ||
        _recording ||
        !_supported ||
        _references.isEmpty ||
        !_speakerConsent) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _receivedBytes = 0;
      _totalBytes = 0;
      _message = l10n.irodoriCheckingModel;
      _messageIsError = false;
    });
    try {
      final profile = await _service.createVoiceProfile(
        name: _nameController.text.trim(),
        referenceWavs: _references,
        onDownloadProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _receivedBytes = received;
            _totalBytes = total;
            _message = l10n.irodoriDownloadingModel;
          });
        },
        onProfileGeneration: () {
          if (!mounted) return;
          setState(() {
            _receivedBytes = 0;
            _totalBytes = 0;
            _message = l10n.irodoriGeneratingProfile;
          });
        },
      );
      final size = await profile.length();
      if (!mounted) return;
      final selected = await _service.selectedVoiceProfile();
      final hasSources = selected == null
          ? false
          : await _service.hasVoiceSourceAudio(selected.id);
      if (!mounted) return;
      setState(() {
        _profileReady = true;
        _selectedProfileId = selected?.id;
        _selectedProfileHasSourceAudio = hasSources;
        _busy = false;
        _references = const [];
        _referenceDuration = Duration.zero;
        _message = l10n.irodoriProfileCreated(
          (size / 1024 / 1024).toStringAsFixed(1),
        );
        _messageIsError = false;
      });
      if (hasSources && mounted) {
        await _showProfileCompletedDialog();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = l10n.irodoriCreateFailed('$error');
        _messageIsError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showProfileCompletedDialog() async {
    final saveNow = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        key: const Key('irodoriProfileCompletedDialog'),
        title: Text(
          AppLocalizations.of(context)!.irodoriVoiceModelCreatedTitle,
        ),
        content: Text(
          AppLocalizations.of(context)!.irodoriVoiceModelCreatedBody,
        ),
        actions: [
          TextButton(
            key: const Key('irodoriSourceAudioLaterButton'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              AppLocalizations.of(context)!.irodoriSaveSourceAudioLater,
            ),
          ),
          FilledButton.icon(
            key: const Key('irodoriSourceAudioSaveNowButton'),
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.download_outlined),
            label: Text(
              AppLocalizations.of(context)!.irodoriSaveSourceAudioNow,
            ),
          ),
        ],
      ),
    );
    if (saveNow == true && mounted) await _exportSourceAudio();
  }

  Future<void> _exportSourceAudio() async {
    final profileId = _selectedProfileId;
    if (_busy ||
        _recording ||
        !_selectedProfileHasSourceAudio ||
        profileId == null) {
      return;
    }
    File? archive;
    setState(() {
      _busy = true;
      _message = AppLocalizations.of(context)!.irodoriPreparingSourceAudio;
      _messageIsError = false;
    });
    try {
      archive = await _service.exportVoiceSourceAudio(profileId);
      if (!mounted) return;
      // 共有できなかったときは入口が画面下の通知で知らせるので、ここでは
      // 失敗を書き出しの失敗として重ねて出さない。
      final shared = await shareExportedFileWithNotice(context, archive);
      if (!mounted) return;
      setState(() {
        _message = shared == null
            ? null
            : AppLocalizations.of(context)!.irodoriSourceAudioReady;
        _messageIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = AppLocalizations.of(context)!.irodoriExportFailed('$error');
        _messageIsError = true;
      });
    } finally {
      if (archive != null) {
        try {
          await archive.parent.delete(recursive: true);
        } catch (_) {}
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportProfile() async {
    if (_busy || _recording || !_profileReady) return;
    final l10n = AppLocalizations.of(context)!;
    File? bundle;
    var shareFailed = false;
    try {
      final bytes = await runIrodoriProfileExportAfterConsent<int?>(
        context,
        exportProfile: () async {
          if (!mounted) return null;
          setState(() {
            _busy = true;
            _message = l10n.irodoriPreparingProfileExport;
            _messageIsError = false;
          });
          final profile = await _service.selectedVoiceProfile();
          if (profile == null) return null;
          bundle = await _service.exportVoiceProfileBundle(profile.id);
          final length = await bundle!.length();
          if (!mounted) return null;
          // 共有できなかったときは入口が画面下の通知で知らせる。
          final shared = await shareExportedFileWithNotice(context, bundle!);
          if (shared == null) {
            shareFailed = true;
            return null;
          }
          return length;
        },
      );
      if (!mounted) return;
      setState(() {
        _message = shareFailed
            ? null
            : bytes == null
            ? l10n.irodoriExportCancelled
            : l10n.irodoriProfileExported(
                (bytes / 1024 / 1024).toStringAsFixed(1),
              );
        _messageIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = l10n.irodoriExportFailed('$error');
        _messageIsError = true;
      });
    } finally {
      if (bundle != null) {
        try {
          await bundle!.parent.delete(recursive: true);
        } catch (_) {}
      }
      if (mounted && _busy) setState(() => _busy = false);
    }
  }

  Future<void> _importProfile() async {
    if (_busy || _recording) return;
    final l10n = AppLocalizations.of(context)!;
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['niavoice'],
        allowMultiple: false,
        withData: false,
      );
      final path = picked?.files.single.path;
      if (path == null) return;
      setState(() {
        _busy = true;
        _message = l10n.irodoriImportingProfile;
        _messageIsError = false;
      });
      final imported = await _service.importVoiceProfileBundle(File(path));
      final importedHasSources = await _service.hasVoiceSourceAudio(
        imported.id,
      );
      if (!mounted) return;
      setState(() {
        _profileReady = true;
        _selectedProfileId = imported.id;
        _selectedProfileHasSourceAudio = importedHasSources;
        _message = '${l10n.irodoriProfileReady} · ${imported.name}';
        _messageIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = l10n.irodoriCreateFailed('$error');
        _messageIsError = true;
      });
    } finally {
      if (mounted && _busy) setState(() => _busy = false);
    }
  }

  int get _progressPercent => _totalBytes <= 0
      ? 0
      : displayPercentValue(_receivedBytes * 100 ~/ _totalBytes);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: FitOrHideTitle(l10n.irodoriSetupTitle),
        leading: BackButton(
          onPressed: _busy ? null : () => Navigator.maybePop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          MenuCard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.irodoriIntro),
                  const SizedBox(height: 8),
                  Text(l10n.irodoriIntroWavSpec),
                  const SizedBox(height: 8),
                  Text(l10n.irodoriIntroPrivacy),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          MenuCard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.irodoriReadingScriptTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.irodoriReadingScriptGuidance),
                  const SizedBox(height: 8),
                  SelectableText(l10n.irodoriReadingScript),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      key: const ValueKey('irodoriCopyReadingScript'),
                      onPressed: _busy ? null : _copyReadingScript,
                      icon: const Icon(Icons.copy),
                      label: Text(l10n.irodoriCopyReadingScriptButton),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          MenuCard(
            child: ListTile(
              leading: Icon(
                _supported
                    ? Icons.check_circle_outline
                    : Icons.warning_amber_outlined,
              ),
              title: Text(l10n.irodoriDeviceStatusTitle),
              subtitle: Text(
                _supported
                    ? l10n.irodoriDeviceSupported
                    : l10n.irodoriDeviceUnsupported,
              ),
            ),
          ),
          MenuCard(
            child: ListTile(
              leading: Icon(
                _profileReady
                    ? Icons.record_voice_over
                    : Icons.record_voice_over_outlined,
              ),
              title: Text(l10n.irodoriProfileTitle),
              subtitle: Text(
                _profileReady
                    ? l10n.irodoriProfileReady
                    : l10n.irodoriProfileNotReady,
              ),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('irodoriProfileImportButton'),
            onPressed: _busy ? null : _importProfile,
            icon: const Icon(Icons.file_open_outlined),
            label: Text(l10n.irodoriImportProfileButton),
          ),
          if (_profileReady) ...[
            if (_selectedProfileHasSourceAudio) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('irodoriSourceAudioExportButton'),
                onPressed: _busy ? null : _exportSourceAudio,
                icon: const Icon(Icons.audio_file_outlined),
                label: Text(l10n.irodoriDownloadSourceAudioButton),
              ),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('irodoriProfileExportButton'),
              onPressed: _busy ? null : _exportProfile,
              icon: const Icon(Icons.share_outlined),
              label: Text(l10n.irodoriExportButton),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _nameController,
            maxLength: 40,
            enabled: !_busy && !_recording,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l10n.irodoriProfileNameLabel,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('irodoriRecordReferenceButton'),
            onPressed:
                _busy ||
                    !_supported ||
                    (!_recording && _references.length >= _maxReferences)
                ? null
                : (_recording ? _stopRecording : _startRecording),
            icon: Icon(
              _recording ? Icons.stop_circle_outlined : Icons.mic_none,
            ),
            label: Text(
              _recording
                  ? l10n.irodoriStopRecordingButton
                  : l10n.irodoriRecordWithMicrophoneButton,
            ),
          ),
          if (_recording) ...[
            const SizedBox(height: 8),
            Text(
              l10n.irodoriRecordingProgress(
                _recordingElapsedSeconds,
                _recordingLimitSeconds,
              ),
            ),
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: _recordingElapsedSeconds / _recordingLimitSeconds,
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('irodoriImportReferenceWavButton'),
            onPressed: _busy || _recording || !_supported
                ? null
                : _pickReferences,
            icon: const Icon(Icons.audio_file_outlined),
            label: Text(l10n.irodoriPickReferencesButton),
          ),
          CheckboxListTile(
            key: const Key('irodoriSpeakerConsentCheckbox'),
            contentPadding: EdgeInsets.zero,
            value: _speakerConsent,
            onChanged: _busy || _recording
                ? null
                : (value) => setState(() => _speakerConsent = value == true),
            title: Text(l10n.irodoriSpeakerConsentLabel),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          const SizedBox(height: 8),
          if (_references.isNotEmpty) ...[
            Text(
              l10n.irodoriSelectedSummary(
                _references.length,
                _maxReferences,
                _formatDuration(l10n, _referenceDuration),
                120,
              ),
            ),
            const SizedBox(height: 4),
            for (final file in _references)
              ListTile(
                dense: true,
                leading: const Icon(Icons.audiotrack_outlined),
                title: Text(
                  file.uri.pathSegments.isEmpty
                      ? file.path
                      : file.uri.pathSegments.last,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${(file.lengthSync() / 1024).toStringAsFixed(0)} KB',
                ),
                trailing: IconButton(
                  tooltip: l10n.commonDelete,
                  onPressed: _busy ? null : () => _removeReference(file),
                  icon: const Icon(Icons.close),
                ),
              ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed:
                _busy ||
                    _recording ||
                    !_supported ||
                    _references.isEmpty ||
                    _referenceDuration <
                        const Duration(
                          seconds:
                              IrodoriTtsService.minReferenceDurationSeconds,
                        ) ||
                    _nameController.text.trim().isEmpty ||
                    !_speakerConsent
                ? null
                : _createProfile,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.build_circle_outlined),
            label: Text(
              _busy ? l10n.irodoriCreatingButton : l10n.irodoriCreateButton,
            ),
          ),
          if (_busy && _totalBytes > 0) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: displayProgressValue(_receivedBytes / _totalBytes),
            ),
            const SizedBox(height: 4),
            Text(l10n.irodoriDownloadProgress(_progressPercent)),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            // 失敗の知らせはやり直せるものなので、注意色の印の部品で出す
            // （素の error 色の字だけでは知らせだと分からない）。
            if (_messageIsError)
              IconNotice.caution(_message!)
            else
              MenuCard(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: SelectableText(_message!),
                ),
              ),
          ],
          const SizedBox(height: 12),
          TextButton(
            onPressed: _busy ? null : _refreshStatus,
            child: Text(l10n.irodoriRefreshStatus),
          ),
        ],
      ),
    );
  }
}
