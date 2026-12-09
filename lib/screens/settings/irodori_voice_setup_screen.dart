import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../../services/export_share_service.dart';
import '../../services/irodori_tts_service.dart';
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
  final _nameController = TextEditingController(text: 'My voice');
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
          throw StateError('選択したWAVファイルの実パスを取得できませんでした。');
        }
        final file = File(path);
        if (!await file.exists() || await file.length() <= 44) {
          throw FormatException('読み込めないWAVファイルです: ${selected.name}');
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

  String _localized(
    BuildContext context, {
    required String ja,
    required String en,
    required String es,
    required String fr,
    required String ko,
    required String zh,
  }) {
    switch (Localizations.localeOf(context).languageCode) {
      case 'ja':
        return ja;
      case 'es':
        return es;
      case 'fr':
        return fr;
      case 'ko':
        return ko;
      case 'zh':
        return zh;
      default:
        return en;
    }
  }

  String _readingScript(BuildContext context) => _localized(
    context,
    ja:
        'こんにちは。今日は、いつも使っている自分の声で、自然にお話しします。'
        '朝は窓を開けて、外の空気をゆっくり吸い込みました。'
        '机の上には本とノートがあり、これから今日の予定を書きます。'
        '急がず、言葉の一つひとつをはっきりと発音します。'
        '短い文のあとには少し間を置き、長い文も落ち着いて読みます。'
        '声の大きさや話す速さを、できるだけ普段どおりに保ちます。'
        'うれしいことがあったときは、少し明るい声になります。'
        '考えごとをするときは、静かで穏やかな話し方になります。'
        '数字は一、二、三、四、五と順番に数えます。'
        '今日は晴れていますが、夕方には雨が降るかもしれません。'
        'それでは、最後まで自然な調子で読み終えます。ありがとうございます。',
    en:
        'Hello. Today I am speaking in my usual, natural voice. '
        'This morning I opened the window and took a slow breath of fresh air. '
        'There is a book and a notebook on my desk, and I am writing down my plans. '
        'I will pronounce each word clearly without rushing. '
        'I will pause briefly after short sentences and read longer ones calmly. '
        'I will keep my volume and speaking speed close to the way I normally talk. '
        'When something makes me happy, my voice becomes a little brighter. '
        'When I am thinking, my voice becomes quieter and more relaxed. '
        'Now I will count from one to five. '
        'The sky is clear today, although it may rain this evening. '
        'I will finish reading in a natural tone. Thank you.',
    es:
        'Hola. Hoy hablo con mi voz habitual y de forma natural. '
        'Esta mañana abrí la ventana y respiré despacio el aire fresco. '
        'Hay un libro y un cuaderno sobre mi escritorio, y estoy anotando mis planes. '
        'Pronunciaré cada palabra con claridad y sin apresurarme. '
        'Haré una pequeña pausa después de las frases cortas y leeré con calma las largas. '
        'Mantendré el volumen y la velocidad que uso normalmente. '
        'Cuando algo me alegra, mi voz suena un poco más animada. '
        'Cuando pienso, hablo de manera más tranquila. '
        'Ahora contaré del uno al cinco. '
        'Hoy el cielo está despejado, aunque quizá llueva esta tarde. '
        'Terminaré la lectura con naturalidad. Gracias.',
    fr:
        'Bonjour. Aujourd’hui, je parle avec ma voix habituelle et naturelle. '
        'Ce matin, j’ai ouvert la fenêtre et respiré lentement l’air frais. '
        'Un livre et un carnet sont posés sur mon bureau, et je note mes projets. '
        'Je prononcerai chaque mot clairement, sans me presser. '
        'Je ferai une courte pause après les phrases brèves et lirai les longues avec calme. '
        'Je garderai le volume et le rythme que j’utilise habituellement. '
        'Quand quelque chose me réjouit, ma voix devient un peu plus vive. '
        'Quand je réfléchis, je parle plus doucement. '
        'Je vais maintenant compter de un à cinq. '
        'Le ciel est dégagé aujourd’hui, mais il pourrait pleuvoir ce soir. '
        'Je terminerai cette lecture naturellement. Merci.',
    ko:
        '안녕하세요. 오늘은 평소처럼 자연스러운 목소리로 이야기하겠습니다. '
        '아침에 창문을 열고 신선한 공기를 천천히 들이마셨습니다. '
        '책상 위에는 책과 노트가 있고, 오늘 할 일을 적고 있습니다. '
        '서두르지 않고 한 단어씩 또렷하게 발음하겠습니다. '
        '짧은 문장 뒤에는 잠시 쉬고 긴 문장도 차분하게 읽겠습니다. '
        '목소리 크기와 말하는 속도는 평소와 비슷하게 유지하겠습니다. '
        '기쁜 일이 있으면 목소리가 조금 밝아집니다. '
        '생각할 때는 조금 더 조용하고 차분하게 말합니다. '
        '이제 하나부터 다섯까지 세어 보겠습니다. '
        '오늘은 맑지만 저녁에는 비가 올 수도 있습니다. '
        '마지막까지 자연스럽게 읽겠습니다. 감사합니다.',
    zh:
        '你好。今天我会用平时自然的声音说话。'
        '早上我打开窗户，慢慢呼吸新鲜空气。'
        '桌上放着一本书和一个笔记本，我正在写下今天的计划。'
        '我会不急不慢，把每个词都说清楚。'
        '短句之后稍作停顿，长句也会平静地读完。'
        '我会尽量保持平常说话的音量和速度。'
        '遇到开心的事情时，我的声音会稍微明亮一些。'
        '思考的时候，我会说得更轻柔、更平静。'
        '现在我从一数到五。'
        '今天天气晴朗，不过傍晚可能会下雨。'
        '最后，我会用自然的语气读完。谢谢。',
  );

  Future<void> _copyReadingScript() async {
    await Clipboard.setData(ClipboardData(text: _readingScript(context)));
    if (!mounted) return;
    setState(() {
      _message = _localized(
        context,
        ja: '読み上げ用の文章をコピーしました。',
        en: 'The reading passage has been copied.',
        es: 'Se ha copiado el texto de lectura.',
        fr: 'Le texte de lecture a été copié.',
        ko: '읽기 문장을 복사했습니다.',
        zh: '已复制朗读文本。',
      );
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
        _message = '参照音声の合計は120秒までです。既存の録音を削除してから追加してください。';
        _messageIsError = true;
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = _localized(
        context,
        ja: 'マイクの使用許可を確認しています。',
        en: 'Requesting microphone access.',
        es: 'Solicitando acceso al micrófono.',
        fr: 'Demande d’accès au microphone.',
        ko: '마이크 권한을 요청하고 있습니다.',
        zh: '正在请求麦克风权限。',
      );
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
        _message = _localized(
          context,
          ja: '録音中です。静かな場所で、普段の声で自然に話してください。',
          en: 'Recording. Speak naturally in a quiet place.',
          es: 'Grabando. Habla con naturalidad en un lugar tranquilo.',
          fr: 'Enregistrement. Parlez naturellement dans un endroit calme.',
          ko: '녹음 중입니다. 조용한 곳에서 평소 목소리로 자연스럽게 말해 주세요.',
          zh: '正在录音。请在安静的环境中自然说话。',
        );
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
        _message = '録音を開始できませんでした: $error';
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
      _message = _localized(
        context,
        ja: '録音ファイルを検証しています。',
        en: 'Validating the recording.',
        es: 'Validando la grabación.',
        fr: 'Vérification de l’enregistrement.',
        ko: '녹음 파일을 검사하고 있습니다.',
        zh: '正在检查录音文件。',
      );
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
        _message = _localized(
          context,
          ja: '録音を追加しました。合計5秒以上、約30秒を目安にしてください。',
          en: 'Recording added. Use at least 5 seconds; about 30 seconds is recommended.',
          es: 'Grabación añadida. Usa al menos 5 segundos; se recomiendan unos 30.',
          fr: 'Enregistrement ajouté. Prévoyez au moins 5 secondes ; environ 30 sont recommandées.',
          ko: '녹음이 추가되었습니다. 최소 5초, 약 30초를 권장합니다.',
          zh: '已添加录音。至少需要5秒，建议约30秒。',
        );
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
        _message = '録音を追加できませんでした。形式・長さを確認してください: $error';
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
            _message = l10n.commonAdd;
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
          _localized(
            context,
            ja: 'ボイスモデルが完成しました',
            en: 'Voice model created',
            es: 'Modelo de voz creado',
            fr: 'Modèle vocal créé',
            ko: '음성 모델이 완성되었습니다',
            zh: '声音模型已完成',
          ),
        ),
        content: Text(
          _localized(
            context,
            ja: '元の録音音声も端末内に保持しています。今すぐ別ファイルとして保存しますか？後から設定画面の「元音源をダウンロード」からも保存できます。',
            en: 'The original recordings are retained on this device. Would you like to save a separate copy now? You can also do this later with “Download original audio”.',
            es: 'Las grabaciones originales se conservan en este dispositivo. ¿Quieres guardar una copia ahora? También puedes hacerlo más tarde con «Descargar audio original».',
            fr: 'Les enregistrements originaux sont conservés sur cet appareil. Voulez-vous en enregistrer une copie maintenant ? Vous pourrez aussi le faire plus tard avec « Télécharger les fichiers audio originaux ».',
            ko: '원본 녹음은 이 기기에 보관됩니다. 지금 별도 파일로 저장할까요? 나중에 “원본 오디오 다운로드”에서도 저장할 수 있습니다.',
            zh: '原始录音会保留在本设备中。现在要另存一份吗？之后也可以使用“下载原始音频”按钮保存。',
          ),
        ),
        actions: [
          TextButton(
            key: const Key('irodoriSourceAudioLaterButton'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              _localized(
                context,
                ja: '後で保存',
                en: 'Save later',
                es: 'Guardar más tarde',
                fr: 'Plus tard',
                ko: '나중에 저장',
                zh: '稍后保存',
              ),
            ),
          ),
          FilledButton.icon(
            key: const Key('irodoriSourceAudioSaveNowButton'),
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.download_outlined),
            label: Text(
              _localized(
                context,
                ja: '元音源を保存',
                en: 'Save original audio',
                es: 'Guardar audio original',
                fr: 'Enregistrer les originaux',
                ko: '원본 오디오 저장',
                zh: '保存原始音频',
              ),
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
      _message = _localized(
        context,
        ja: '元音源をまとめています。',
        en: 'Preparing original audio.',
        es: 'Preparando el audio original.',
        fr: 'Préparation des fichiers audio originaux.',
        ko: '원본 오디오를 준비하고 있습니다.',
        zh: '正在准备原始音频。',
      );
      _messageIsError = false;
    });
    try {
      archive = await _service.exportVoiceSourceAudio(profileId);
      await ExportShareService.share(archive);
      if (!mounted) return;
      setState(() {
        _message = _localized(
          context,
          ja: '元音源を共有・保存できます。',
          en: 'Original audio is ready to save or share.',
          es: 'El audio original está listo para guardar o compartir.',
          fr: 'Les fichiers audio originaux sont prêts à être enregistrés ou partagés.',
          ko: '원본 오디오를 저장하거나 공유할 수 있습니다.',
          zh: '原始音频已准备好，可保存或分享。',
        );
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
    try {
      final bytes = await runIrodoriProfileExportAfterConsent<int?>(
        context,
        exportProfile: () async {
          if (!mounted) return null;
          setState(() {
            _busy = true;
            _message = l10n.commonShare;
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
        _message = l10n.irodoriGeneratingProfile;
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
      : (_receivedBytes * 100 ~/ _totalBytes).clamp(0, 100).toInt();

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
                  Text(
                    _localized(
                      context,
                      ja: '端末内で音声を録音するか、対応する音声ファイルを読み込んで、自分の音声プロフィールを作成できます。',
                      en: 'Create a voice profile on this device by recording with your microphone or importing a supported audio file.',
                      es: 'Crea un perfil de voz en este dispositivo grabando con el micrófono o importando un archivo compatible.',
                      fr: 'Créez un profil vocal sur cet appareil en enregistrant avec le microphone ou en important un fichier compatible.',
                      ko: '이 기기에서 마이크로 녹음하거나 지원되는 오디오 파일을 가져와 음성 프로필을 만들 수 있습니다.',
                      zh: '可在此设备上通过麦克风录音或导入受支持的音频文件来创建声音配置。',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _localized(
                      context,
                      ja: '読み込める形式はWAV（RIFF/WAVE）のみです。16/24/32-bit PCMまたは32-bit float、8〜192kHz、モノラル/ステレオに対応します。合計5〜120秒、最大32ファイル、1ファイル256MB以下です。約30秒の、同じ話者による雑音やBGMの少ない音声をおすすめします。形式・ヘッダー・再生時間を検証し、不適合なファイルではモデルを作成しません。',
                      en: 'Supported input is WAV (RIFF/WAVE) only: 16/24/32-bit PCM or 32-bit float, 8–192 kHz, mono or stereo. Total duration must be 5–120 seconds across up to 32 files (max 256 MB each). About 30 seconds of clean speech from one speaker is recommended. Format, headers and duration are checked before model creation.',
                      es: 'Solo se admite WAV (RIFF/WAVE): PCM de 16/24/32 bits o float de 32 bits, 8–192 kHz, mono o estéreo. Duración total de 5 a 120 segundos, hasta 32 archivos (máximo 256 MB cada uno). Se recomiendan unos 30 segundos de voz clara de una sola persona. Se comprueban el formato, los encabezados y la duración antes de crear el modelo.',
                      fr: 'Seul le WAV (RIFF/WAVE) est accepté : PCM 16/24/32 bits ou float 32 bits, 8–192 kHz, mono ou stéréo. Durée totale de 5 à 120 secondes, jusqu’à 32 fichiers (256 Mo maximum chacun). Environ 30 secondes de voix claire d’une seule personne sont recommandées. Le format, les en-têtes et la durée sont vérifiés avant la création.',
                      ko: 'WAV(RIFF/WAVE)만 지원합니다. 16/24/32비트 PCM 또는 32비트 float, 8~192kHz, 모노/스테레오를 지원하며 최대 32개 파일, 파일당 256MB 이하, 총 5~120초여야 합니다. 한 사람의 깨끗한 음성 약 30초를 권장합니다. 모델 생성 전에 형식, 헤더, 길이를 검사합니다.',
                      zh: '仅支持WAV（RIFF/WAVE）：16/24/32位PCM或32位float、8–192kHz、单声道或立体声。最多32个文件，每个文件不超过256MB，总时长须为5–120秒。建议使用同一说话者约30秒的清晰语音。创建模型前会检查格式、文件头和时长。',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _localized(
                      context,
                      ja: '録音・元音声・生成モデル・プロフィールは端末内だけに保存します。NIARIMのサーバーやDBには送信・保存しません。',
                      en: 'Recordings, source audio, generated models and profiles stay on this device. Nothing is sent to or stored on NIARIM servers or databases.',
                      es: 'Las grabaciones, el audio original, los modelos y perfiles permanecen en este dispositivo. No se envían ni guardan en los servidores o bases de datos de NIARIM.',
                      fr: 'Les enregistrements, fichiers audio sources, modèles et profils restent sur cet appareil. Rien n’est envoyé ni stocké sur les serveurs ou bases de données de NIARIM.',
                      ko: '녹음, 원본 오디오, 생성 모델 및 프로필은 이 기기에만 저장됩니다. NIARIM 서버나 DB로 전송하거나 저장하지 않습니다.',
                      zh: '录音、源音频、生成模型和配置文件仅保存在本设备上，不会发送或存储到NIARIM服务器或数据库。',
                    ),
                  ),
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
                    _localized(
                      context,
                      ja: '録音用の読み上げ文章',
                      en: 'Reading passage for recording',
                      es: 'Texto para grabar',
                      fr: 'Texte à lire pour l’enregistrement',
                      ko: '녹음용 읽기 문장',
                      zh: '录音朗读文本',
                    ),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _localized(
                      context,
                      ja: '静かな場所で、マイクから15〜20cmほど離れ、普段の声と速さで読んでください。BGMや効果音を入れず、できるだけ一人で続けて録音すると安定しやすくなります。下の文章はコピーして使えます。',
                      en: 'Read in a quiet room, about 15–20 cm from the microphone, using your normal voice and pace. Avoid music and sound effects; one continuous recording by a single speaker is best. You can copy the passage below.',
                      es: 'Lee en un lugar silencioso, a unos 15–20 cm del micrófono, con tu voz y ritmo habituales. Evita la música y los efectos; es preferible una grabación continua de una sola persona. Puedes copiar el texto.',
                      fr: 'Lisez dans un endroit calme, à environ 15–20 cm du microphone, avec votre voix et votre rythme habituels. Évitez la musique et les effets sonores ; un enregistrement continu par une seule personne est préférable. Vous pouvez copier le texte ci-dessous.',
                      ko: '조용한 곳에서 마이크와 약 15~20cm 거리를 두고 평소 목소리와 속도로 읽어 주세요. 배경 음악이나 효과음은 피하고 한 사람이 이어서 녹음하는 것이 좋습니다. 아래 문장을 복사해 사용할 수 있습니다.',
                      zh: '请在安静的环境中，距离麦克风约15–20厘米，以平时的声音和语速朗读。避免背景音乐和音效，最好由同一人连续录制。可以复制下面的文本。',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SelectableText(_readingScript(context)),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      key: const ValueKey('irodoriCopyReadingScript'),
                      onPressed: _busy ? null : _copyReadingScript,
                      icon: const Icon(Icons.copy),
                      label: Text(
                        _localized(
                          context,
                          ja: '読み上げ文章をコピー',
                          en: 'Copy reading passage',
                          es: 'Copiar texto',
                          fr: 'Copier le texte',
                          ko: '읽기 문장 복사',
                          zh: '复制朗读文本',
                        ),
                      ),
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
              title: Text(
                _localized(
                  context,
                  ja: '音声プロフィール',
                  en: 'Voice profiles',
                  es: 'Perfiles de voz',
                  fr: 'Profils vocaux',
                  ko: '음성 프로필',
                  zh: '声音配置',
                ),
              ),
              subtitle: Text(
                _profileReady
                    ? _localized(
                        context,
                        ja: '端末内に保存済みです。読み上げ機能で使用できます。',
                        en: 'Saved on this device and ready for narration.',
                        es: 'Guardado en este dispositivo y listo para narrar.',
                        fr: 'Enregistré sur cet appareil et prêt pour la narration.',
                        ko: '이 기기에 저장되어 읽어주기에서 사용할 수 있습니다.',
                        zh: '已保存在此设备，可用于朗读。',
                      )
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
            if (_selectedProfileHasSourceAudio) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('irodoriSourceAudioExportButton'),
                onPressed: _busy ? null : _exportSourceAudio,
                icon: const Icon(Icons.audio_file_outlined),
                label: Text(
                  _localized(
                    context,
                    ja: '元音源をダウンロード',
                    en: 'Download original audio',
                    es: 'Descargar audio original',
                    fr: 'Télécharger les fichiers audio originaux',
                    ko: '원본 오디오 다운로드',
                    zh: '下载原始音频',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('irodoriProfileExportButton'),
              onPressed: _busy ? null : _exportProfile,
              icon: const Icon(Icons.share_outlined),
              label: Text(l10n.commonShare),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _nameController,
            maxLength: 40,
            enabled: !_busy && !_recording,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: _localized(
                context,
                ja: '音声プロフィール名',
                en: 'Voice profile name',
                es: 'Nombre del perfil de voz',
                fr: 'Nom du profil vocal',
                ko: '음성 프로필 이름',
                zh: '声音配置名称',
              ),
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
                  ? _localized(
                      context,
                      ja: '録音を停止',
                      en: 'Stop recording',
                      es: 'Detener grabación',
                      fr: 'Arrêter l’enregistrement',
                      ko: '녹음 중지',
                      zh: '停止录音',
                    )
                  : _localized(
                      context,
                      ja: 'マイクで録音する',
                      en: 'Record with microphone',
                      es: 'Grabar con el micrófono',
                      fr: 'Enregistrer au microphone',
                      ko: '마이크로 녹음',
                      zh: '使用麦克风录音',
                    ),
            ),
          ),
          if (_recording) ...[
            const SizedBox(height: 8),
            Text(
              _localized(
                context,
                ja: '録音中: $_recordingElapsedSeconds / $_recordingLimitSeconds 秒',
                en: 'Recording: $_recordingElapsedSeconds / $_recordingLimitSeconds s',
                es: 'Grabando: $_recordingElapsedSeconds / $_recordingLimitSeconds s',
                fr: 'Enregistrement : $_recordingElapsedSeconds / $_recordingLimitSeconds s',
                ko: '녹음 중: $_recordingElapsedSeconds / $_recordingLimitSeconds초',
                zh: '录音中：$_recordingElapsedSeconds / $_recordingLimitSeconds秒',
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
            label: Text(
              _localized(
                context,
                ja: '音声ファイル（WAV）を読み込む',
                en: 'Import audio file (WAV)',
                es: 'Importar archivo de audio (WAV)',
                fr: 'Importer un fichier audio (WAV)',
                ko: '오디오 파일(WAV) 가져오기',
                zh: '导入音频文件（WAV）',
              ),
            ),
          ),
          CheckboxListTile(
            key: const Key('irodoriSpeakerConsentCheckbox'),
            contentPadding: EdgeInsets.zero,
            value: _speakerConsent,
            onChanged: _busy || _recording
                ? null
                : (value) => setState(() => _speakerConsent = value == true),
            title: Text(
              _localized(
                context,
                ja: '自分の声、または話者本人から明示的な許可を得た音声です。',
                en: 'This is my voice or I have the speaker’s explicit permission.',
                es: 'Es mi voz o tengo el permiso explícito del hablante.',
                fr: 'Il s’agit de ma voix ou j’ai l’autorisation explicite du locuteur.',
                ko: '본인의 목소리이거나 화자의 명시적인 허가를 받았습니다.',
                zh: '这是我自己的声音，或我已获得说话者的明确授权。',
              ),
            ),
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
              _busy
                  ? l10n.irodoriCreatingButton
                  : _localized(
                      context,
                      ja: '音声モデルを作成',
                      en: 'Create voice profile',
                      es: 'Crear perfil de voz',
                      fr: 'Créer le profil vocal',
                      ko: '음성 프로필 만들기',
                      zh: '创建声音配置',
                    ),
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
