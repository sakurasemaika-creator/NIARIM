import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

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
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('irodoriProfileExportWarningDialog'),
      title: const Text('声プロファイルの公開範囲を確認'),
      content: const SingleChildScrollView(
        child: Text(
          'このファイルには、所有者本人の声を再現するための固定音声プロファイルが含まれます。'
          'ファイルを受け取った人は、対応するIrodori-TTSモデルと組み合わせて同じ声で音声を生成できます。'
          '\n\n'
          '公開版APK/AABに組み込むと、アプリの配布パッケージから抽出でき、すべての利用者へ配布したことになります。'
          '本人が公開配布を明示的に許可している場合に限り、公開版へ含めてください。'
          '個人利用のみにする場合はキャンセルし、公開版には組み込まないでください。'
          '\n\n'
          'モデルの利用指針に従い、本人の明示的な同意がない声のなりすまし、'
          '誤認を招くディープフェイクや偽情報の生成には使用しないでください。',
        ),
      ),
      actions: [
        TextButton(
          key: const Key('irodoriProfileExportCancelButton'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('キャンセル'),
        ),
        FilledButton(
          key: const Key('irodoriProfileExportConfirmButton'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('理解して続行'),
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
          _message = '一度に選べる参照音声は最大$_maxReferencesファイルです。';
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
            ? '参照音声が選択されていません。'
            : '${files.length}個のWAVを選択しました。';
        _messageIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = 'WAVを選択できませんでした: $error';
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

  String _formatDuration(Duration duration) =>
      '${(duration.inMicroseconds / 1000000).toStringAsFixed(1)}秒';

  Future<void> _createProfile() async {
    if (_busy || !_supported || _references.isEmpty || !kDebugMode) return;
    setState(() {
      _busy = true;
      _receivedBytes = 0;
      _totalBytes = 0;
      _message = '音声モデルを確認しています。';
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
            _message = '音声モデルをダウンロードしています。';
          });
        },
        onProfileGeneration: () {
          if (!mounted) return;
          setState(() {
            _receivedBytes = 0;
            _totalBytes = 0;
            _message = '固定音声プロファイルを生成しています。端末内で処理中です。';
          });
        },
      );
      final size = await profile.length();
      if (!mounted) return;
      setState(() {
        _profileReady = true;
        _message =
            '固定音声プロファイルを端末内に作成しました（${(size / 1024 / 1024).toStringAsFixed(1)} MB）。';
        _messageIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = '音声プロファイルを作成できませんでした: $error';
        _messageIsError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportProfile() async {
    if (_busy || !_profileReady || !kDebugMode) return;

    try {
      final bytes = await runIrodoriProfileExportAfterConsent<int?>(
        context,
        exportProfile: () async {
          if (!mounted) return null;
          setState(() {
            _busy = true;
            _message = '保存先を選択してください。';
            _messageIsError = false;
          });
          return _service.exportFixedVoiceProfile();
        },
      );
      if (!mounted) return;
      setState(() {
        _message = bytes == null
            ? '書き出しをキャンセルしました。'
            : '音声プロファイルを書き出しました（${(bytes / 1024 / 1024).toStringAsFixed(1)} MB）。リリース用ビルドに組み込むときに使用します。';
        _messageIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = '音声プロファイルを書き出せませんでした: $error';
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
    if (!kDebugMode) {
      return Scaffold(
        appBar: AppBar(title: const FitOrHideTitle('Irodori voice setup')),
        body: const Center(child: Text('この画面は開発者用ビルドでのみ利用できます。')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const FitOrHideTitle('Irodori音声設定（開発者用）'),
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
                  const Text(
                    'NIARIMで使う固定音声を、所有者本人の録音から作成します。一般ユーザー向けの音声登録機能ではありません。',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '同じ話者の、雑音・BGM・無音・音割れの少ないWAVを選んでください。16/24/32-bit PCMまたは32-bit floatの標準RIFF/WAVEに対応し、サンプルレートは問いません。まずは複数の短い録音を合計約30秒にするのがおすすめです。合計120秒以内、最大32ファイルです。形式・ヘッダー・再生時間はモデルのダウンロード前に検査し、不正なWAVは拒否します。文字起こしデータは不要です。',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '元のWAVは変更せず、アプリ内の非公開領域へ一時コピーして処理後に削除します。音声モデルとプロファイルは端末内に保存され、GitHubへ送信されません。',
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
              title: const Text('端末の対応状況'),
              subtitle: Text(
                _supported
                    ? 'ARM64・メモリ条件を満たしています。'
                    : 'この端末ではIrodoriのプロファイル作成を利用できません。',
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
              title: const Text('固定音声プロファイル'),
              subtitle: Text(
                _profileReady ? '作成済み。タイムラインの読み上げで利用できます。' : '未作成',
              ),
            ),
          ),
          if (_profileReady) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('irodoriProfileExportButton'),
              onPressed: _busy ? null : _exportProfile,
              icon: const Icon(Icons.save_alt_outlined),
              label: const Text('固定音声プロファイルを書き出す（リリース用）'),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy || !_supported ? null : _pickReferences,
            icon: const Icon(Icons.audio_file_outlined),
            label: const Text('参照WAVを選択'),
          ),
          const SizedBox(height: 8),
          if (_references.isNotEmpty) ...[
            Text(
              '選択中: ${_references.length}/$_maxReferences ファイル · 合計 ${_formatDuration(_referenceDuration)} / 120秒',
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
                  tooltip: '削除',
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
            label: Text(_busy ? 'プロファイルを作成中…' : '固定音声プロファイルを作成'),
          ),
          if (_busy && _totalBytes > 0) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(value: _receivedBytes / _totalBytes),
            const SizedBox(height: 4),
            Text('音声モデルのダウンロード: $_progressPercent%'),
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
            child: const Text('状態を再確認'),
          ),
        ],
      ),
    );
  }
}
