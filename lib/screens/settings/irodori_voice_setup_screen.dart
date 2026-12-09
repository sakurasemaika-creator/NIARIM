import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../services/export_share_service.dart';
import '../../services/irodori_tts_service.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/icon_notice.dart';
import '../../widgets/menu_card.dart';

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

/// Debug-only owner workflow for creating NIARIM's one fixed Irodori voice.
/// This screen is intentionally absent from release settings.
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
  bool _busy = false;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _message;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    var supported = false;
    var ready = false;
    try {
      await _service.recoverInterruptedVoiceProvisioningArtifacts();
      supported = await _service.isRuntimeSupported();
      // Exporting an existing profile only reads a private GGUF file and
      // must remain possible even when the device is temporarily memory-tight.
      ready = await _service.hasStoredFixedVoiceProfile();
      if (supported && !ready) ready = await _service.hasFixedVoiceProfile();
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
    if (_busy || !kDebugMode) return;
    final l10n = AppLocalizations.of(context)!;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['wav'],
        allowMultiple: true,
        withData: false,
      );
      if (!mounted || result == null) return;

      if (result.files.length > _maxReferences) {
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
          throw StateError('選択したWAVファイルの実パスを取得できませんでした。');
        }
        final file = File(path);
        if (!await file.exists() || await file.length() <= 44) {
          throw FormatException('読み込めないWAVファイルです: ${selected.name}');
        }
        files.add(file);
      }
      final totalDuration = await IrodoriTtsService.validateReferenceWavs(
        files,
      );

      if (!mounted) return;
      setState(() {
        _references = files;
        _referenceDuration = totalDuration;
        _message = files.isEmpty
            ? l10n.irodoriNoReferenceSelected
            : l10n.irodoriReferencesSelected(files.length);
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
        : await IrodoriTtsService.validateReferenceWavs(remaining);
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

  Future<void> _createProfile() async {
    if (_busy || !_supported || _references.isEmpty || !kDebugMode) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _receivedBytes = 0;
      _totalBytes = 0;
      _message = l10n.irodoriCheckingModel;
      _messageIsError = false;
    });
    try {
      final profile = await _service.prepareFixedVoiceProfileFromReferences(
        _references,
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
      setState(() {
        _profileReady = true;
        _message = l10n.irodoriProfileCreated(
          (size / 1024 / 1024).toStringAsFixed(1),
        );
        _messageIsError = false;
      });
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

  Future<void> _exportProfile() async {
    if (_busy || !_profileReady || !kDebugMode) return;
    final l10n = AppLocalizations.of(context)!;
    File? bundle;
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
          final profile = await _service.selectedVoiceProfile();
          if (profile == null) return null;
          bundle = await _service.exportVoiceProfileBundle(profile.id);
          final length = await bundle!.length();
          await ExportShareService.share(bundle!);
          return length;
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
      if (bundle != null) {
        try { await bundle!.parent.delete(recursive: true); } catch (_) {}
      }
      if (mounted && _busy) setState(() => _busy = false);
    }
  }

  Future<void> _importProfile() async {
    if (_busy || !kDebugMode) return;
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
        _message = l10n.irodoriGeneratingProfile;
        _messageIsError = false;
      });
      final imported = await _service.importVoiceProfileBundle(File(path));
      if (!mounted) return;
      setState(() {
        _profileReady = true;
        _message = l10n.irodoriProfileReady + ' · ' + imported.name;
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
      : (_receivedBytes * 100 ~/ _totalBytes).clamp(0, 100).toInt();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (!kDebugMode) {
      return Scaffold(
        appBar: AppBar(title: const FitOrHideTitle('Irodori voice setup')),
        body: Center(child: Text(l10n.irodoriDevOnlyNotice)),
      );
    }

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
                  Text(l10n.irodoriIntroOwnerOnly),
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
            label: Text(l10n.commonAdd),
          ),
          if (_profileReady) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('irodoriProfileExportButton'),
              onPressed: _busy ? null : _exportProfile,
              icon: const Icon(Icons.share_outlined),
              label: Text(l10n.commonShare),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy || !_supported ? null : _pickReferences,
            icon: const Icon(Icons.audio_file_outlined),
            label: Text(l10n.irodoriPickReferencesButton),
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
            onPressed: _busy || !_supported || _references.isEmpty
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
    );
  }
}
