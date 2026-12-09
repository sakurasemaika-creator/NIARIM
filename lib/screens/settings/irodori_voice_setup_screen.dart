import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../../services/irodori_tts_service.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/icon_notice.dart';
import '../../widgets/menu_card.dart';
import '../../widgets/irodori_voice_tutorial_dialog.dart';

/// Run a private voice-profile export only after the owner confirms the
/// public-distribution warning. Returning null means the dialog was cancelled.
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

/// Manage locally stored Irodori voice profiles created from consented reference WAVs.
class IrodoriVoiceSetupScreen extends StatefulWidget {
  const IrodoriVoiceSetupScreen({super.key});

  @override
  State<IrodoriVoiceSetupScreen> createState() =>
      _IrodoriVoiceSetupScreenState();
}

class _IrodoriVoiceSetupScreenState extends State<IrodoriVoiceSetupScreen> with WidgetsBindingObserver {
  static const _maxReferences = 32;
  final _service = IrodoriTtsService.instance;
  List<File> _references = const [];
  final TextEditingController _voiceNameController = TextEditingController();
  List<IrodoriVoiceProfile> _profiles = const [];
  String? _selectedProfileId;
  Duration _referenceDuration = Duration.zero;
  bool _supported = false;
  bool _profileReady = false;
  bool _busy = false;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _message;
  bool _messageIsError = false;
  bool _recording = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatus();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _recording) {
      _stopRecording();
    }
  }

  Future<void> _refreshStatus() async {
    var supported = false;
    var ready = false;
    var profiles = <IrodoriVoiceProfile>[];
    String? selectedId;
    var savedRecordings = <File>[];
    var savedRecordingDuration = Duration.zero;
    try {
      await _service.recoverInterruptedVoiceProvisioningArtifacts();
      supported = await _service.isRuntimeSupported();
      // Exporting an existing profile only reads a private GGUF file and
      // must remain possible even when the device is temporarily memory-tight.
      ready = await _service.hasStoredFixedVoiceProfile();
      if (supported && !ready) ready = await _service.hasFixedVoiceProfile();
      profiles = await _service.listVoiceProfiles();
      selectedId = (await _service.selectedVoiceProfile())?.id;
      try {
        savedRecordings = await _service.listVoiceReferenceRecordings();
        if (savedRecordings.isNotEmpty) {
          savedRecordingDuration =
              await IrodoriTtsService.validateReferenceWavs(savedRecordings);
        }
      } catch (_) {
        try {
          await _service.deleteAllVoiceReferenceRecordings();
        } catch (_) {}
        savedRecordings = [];
        savedRecordingDuration = Duration.zero;
      }
    } catch (_) {
      // Keep the developer page usable as a diagnostic even if native code
      // cannot be loaded; the status remains unavailable and setup is disabled.
    }
    if (!mounted) return;
    setState(() {
      _supported = supported;
      _profileReady = ready;
      _profiles = profiles;
      _selectedProfileId = selectedId;
      if (_references.isEmpty) {
        _references = savedRecordings;
        _referenceDuration = savedRecordingDuration;
      }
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
        setState(() { _message = l10n.irodoriTooManyReferences(_maxReferences); _messageIsError = true; });
        return;
      }
      final files = <File>[..._references];
      for (final selected in result.files) {
        final path = selected.path;
        if (path == null || path.isEmpty) throw StateError('Could not access the selected WAV file.');
        final file = File(path);
        if (!await file.exists() || await file.length() <= 44) throw FormatException('Invalid WAV file: ${selected.name}');
        files.add(file);
      }
      final totalDuration = await IrodoriTtsService.validateReferenceWavs(files);
      if (!mounted) return;
      setState(() {
        _references = files;
        _referenceDuration = totalDuration;
        _message = l10n.irodoriReferencesSelected(files.length);
        _messageIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { _message = l10n.irodoriPickFailed('$error'); _messageIsError = true; });
    }
  }

  Future<void> _startRecording() async {
    final l10n = AppLocalizations.of(context)!;
    if (_busy || _recording || !_supported || _references.length >= _maxReferences) return;
    if (120000 - _referenceDuration.inMilliseconds < 3000) {
      setState(() {
        _message = l10n.irodoriQualityGuide;
        _messageIsError = true;
      });
      return;
    }
    try {
      final output = await _service.newVoiceReferenceRecordingFile();
      await _service.startVoiceReferenceRecording(output);
      if (!mounted) {
        final abandoned = await _service.stopVoiceReferenceRecording();
        if (await abandoned.exists()) await abandoned.delete();
        return;
      }
      setState(() { _recording = true; _recordingSeconds = 0; });
      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_recording) return;
        final remainingSeconds =
            (120000 - _referenceDuration.inMilliseconds) ~/ 1000;
        if (_recordingSeconds >= remainingSeconds) {
          _stopRecording();
        } else {
          setState(() => _recordingSeconds++);
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { _message = l10n.irodoriCreateFailed('$error'); _messageIsError = true; });
    }
  }

  Future<void> _stopRecording() async {
    if (!_recording) return;
    _recordingTimer?.cancel();
    _recordingTimer = null;
    final l10n = AppLocalizations.of(context)!;
    File? recordedFile;
    try {
      final file = await _service.stopVoiceReferenceRecording();
      recordedFile = file;
      final next = [..._references, file];
      if (next.length > _maxReferences) {
        throw StateError('Too many reference recordings.');
      }
      final duration = await IrodoriTtsService.validateReferenceWavs(next);
      if (!mounted) return;
      setState(() {
        _recording = false;
        _references = next;
        _referenceDuration = duration;
        _message = l10n.irodoriRecordingAdded;
        _messageIsError = false;
      });
    } catch (error) {
      final file = recordedFile;
      if (file != null) {
        try {
          await _service.deleteVoiceReferenceRecording(file);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _recording = false;
        _message = l10n.irodoriCreateFailed('$error');
        _messageIsError = true;
      });
    }
  }

  Future<void> _copyReadingScript() async {
    final l10n = AppLocalizations.of(context)!;
    await Clipboard.setData(ClipboardData(text: l10n.irodoriReadingScript));
    if (!mounted) return;
    setState(() { _message = l10n.irodoriScriptCopied; _messageIsError = false; });
  }
  Future<void> _removeReference(File file) async {
    final remaining = _references
        .where((item) => item.path != file.path)
        .toList();
    final duration = remaining.isEmpty
        ? Duration.zero
        : await IrodoriTtsService.validateReferenceWavs(remaining);
    if (!mounted) return;
    try {
      await _service.deleteVoiceReferenceRecording(file);
    } on ArgumentError {
      // Imported WAVs belong to the user and are never deleted by NIARIM.
    }
    setState(() {
      _references = remaining;
      _referenceDuration = duration;
    });
  }

  String _formatDuration(AppLocalizations l10n, Duration duration) =>
      l10n.irodoriDurationSeconds(
        (duration.inMicroseconds / 1000000).toStringAsFixed(1),
      );

  Future<void> _createProfile() async {
    if (_busy || _recording || !_supported || _references.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    // Voice-profile extraction needs the selected model too. Ask for explicit
    // consent before creating a voice and disclose the large download only if
    // the standard model is not already stored on this device.
    final modelDownloaded = await _service.isModelDownloaded(
      IrodoriTtsQuality.standard,
    );
    if (!mounted) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.irodoriSetupTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.irodoriIntroOwnerOnly),
              if (!modelDownloaded) ...[
                const SizedBox(height: 12),
                Text(l10n.irodoriModelDownloadNotice),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.irodoriProfileExportConfirm),
          ),
        ],
      ),
    );
    if (!mounted || accepted != true) return;
    setState(() {
      _busy = true;
      _receivedBytes = 0;
      _totalBytes = 0;
      _message = l10n.irodoriCheckingModel;
      _messageIsError = false;
    });
    try {
      final profile = await _service.createVoiceProfile(
        name: _voiceNameController.text.trim(),
        referenceWavs: _references,
        quality: IrodoriTtsQuality.standard,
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
      for (final reference in _references) {
        try {
          await _service.deleteVoiceReferenceRecording(reference);
        } catch (_) {
          // Imported WAVs belong to the user and are never deleted by NIARIM.
        }
      }
      if (!mounted) return;
      setState(() {
        _references = [];
        _referenceDuration = Duration.zero;
        _profileReady = true;
        _message = l10n.irodoriProfileCreated(
          (size / 1024 / 1024).toStringAsFixed(1),
        );
        _messageIsError = false;
      });
      await _refreshStatus();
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

  Future<void> _selectProfile(IrodoriVoiceProfile profile) async {
    if (_busy || profile.id == _selectedProfileId) return;
    try {
      await _service.selectVoiceProfile(profile.id);
      await _refreshStatus();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = '$error';
        _messageIsError = true;
      });
    }
  }

  Future<void> _deleteProfile(IrodoriVoiceProfile profile) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.commonDelete),
        content: Text(profile.name),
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
    if (!mounted || confirmed != true) return;
    try {
      await _service.deleteVoiceProfile(profile.id);
      await _refreshStatus();
      if (!mounted) return;
      setState(() {
        _message = l10n.irodoriProfileNotReady;
        _messageIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = l10n.irodoriCreateFailed('$error');
        _messageIsError = true;
      });
    }
  }

  Future<void> _exportProfile() async {
    if (_busy || !_profileReady || !kDebugMode) return;
    final l10n = AppLocalizations.of(context)!;

    try {
      final bytes = await runIrodoriProfileExportAfterConsent<int?>(
        context,
        exportProfile: () async {
          if (!mounted) return null;
          setState(() {
            _busy = true;
            _message = l10n.irodoriChooseSaveDestination;
            _messageIsError = false;
          });
          return _service.exportFixedVoiceProfile();
        },
      );
      if (!mounted) return;
      setState(() {
        _message = bytes == null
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
      if (mounted && _busy) setState(() => _busy = false);
    }
  }

  int get _progressPercent => _totalBytes <= 0
      ? 0
      : (_receivedBytes * 100 ~/ _totalBytes).clamp(0, 100).toInt();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recordingTimer?.cancel();
    _voiceNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopScope(
      canPop: !_busy && !_recording,
      child: Scaffold(
      appBar: AppBar(
        title: FitOrHideTitle(l10n.irodoriSetupTitle),
        leading: BackButton(
          onPressed: _busy || _recording ? null : () => Navigator.maybePop(context),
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
                  Text(l10n.irodoriIntroOwnerOnly),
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
                    l10n.irodoriTutorialTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.irodoriTutorialBody
                        .split('\n\n')
                        .first
                        .split('\n')
                        .skip(1)
                        .join('\n'),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    key: const ValueKey('irodoriOpenRecordingTutorial'),
                    onPressed: _busy || _recording
                        ? null
                        : () => showIrodoriVoiceTutorialDialog(
                              context,
                              onCopyScript: _copyReadingScript,
                              onStartRecording: _startRecording,
                            ),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: Text(l10n.irodoriTutorialTitle),
                  ),
                  if (_recording) ...[
                    Text(l10n.irodoriRecordingActive),
                    Text(l10n.irodoriDurationSeconds(_recordingSeconds.toString())),
                    const LinearProgressIndicator(),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: _stopRecording,
                      icon: const Icon(Icons.stop_circle_outlined),
                      label: Text(l10n.irodoriRecordStop),
                    ),
                  ] else
                    FilledButton.icon(
                      onPressed: _busy ||
                              !_supported ||
                              _references.length >= _maxReferences ||
                              120000 - _referenceDuration.inMilliseconds < 3000
                          ? null
                          : _startRecording,
                      icon: const Icon(Icons.mic_none),
                      label: Text(l10n.irodoriRecordStart),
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
          if (_profiles.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final profile in _profiles)
              MenuCard(
                child: ListTile(
                  leading: Radio<String>(
                    value: profile.id,
                    groupValue: _selectedProfileId,
                    onChanged: _busy ? null : (_) => _selectProfile(profile),
                  ),
                  title: Text(profile.name),
                  subtitle: Text(
                    profile.id == _selectedProfileId
                        ? l10n.irodoriProfileReady
                        : l10n.irodoriProfileNotReady,
                  ),
                  trailing: IconButton(
                    tooltip: l10n.commonDelete,
                    onPressed: _busy ? null : () => _deleteProfile(profile),
                    icon: const Icon(Icons.delete_outline),
                  ),
                  onTap: _busy ? null : () => _selectProfile(profile),
                ),
              ),
          ],
          if (_profileReady && kDebugMode) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('irodoriProfileExportButton'),
              onPressed: _busy ? null : _exportProfile,
              icon: const Icon(Icons.save_alt_outlined),
              label: Text(l10n.irodoriExportButton),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _voiceNameController,
            enabled: !_busy,
            maxLength: 40,
            decoration: InputDecoration(
              labelText: l10n.makingVoice,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy || _recording || !_supported ? null : _pickReferences,
            icon: const Icon(Icons.audio_file_outlined),
            label: Text(l10n.irodoriImportWav),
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
            onPressed: _busy || _recording || !_supported || _references.isEmpty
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
            LinearProgressIndicator(value: _receivedBytes / _totalBytes),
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
      ),
    );
  }
}
