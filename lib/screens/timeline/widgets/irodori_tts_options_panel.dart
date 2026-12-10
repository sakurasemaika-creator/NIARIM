import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

/// The controls are deliberately limited to options exposed by the pinned
/// Irodori-TTS v5 model in speech.cpp. No audio effects or post-processors are
/// added here.
@immutable
class IrodoriTtsSynthesisOptions {
  const IrodoriTtsSynthesisOptions({
    required this.parameters,
    this.originalAudio,
  });

  final Map<String, Object?> parameters;
  final File? originalAudio;

  bool get canSynthesize =>
      originalAudio == null ||
      (parameters['original_text'] is String &&
          (parameters['original_text'] as String).trim().isNotEmpty);
}

/// Full Irodori-TTS v5 request controls for the timeline read-aloud dialog.
class IrodoriTtsOptionsPanel extends StatefulWidget {
  const IrodoriTtsOptionsPanel({
    super.key,
    required this.speechTextController,
    required this.onChanged,
    this.enabled = true,
  });

  final TextEditingController speechTextController;
  final ValueChanged<IrodoriTtsSynthesisOptions> onChanged;
  final bool enabled;

  @override
  State<IrodoriTtsOptionsPanel> createState() => _IrodoriTtsOptionsPanelState();
}

class _IrodoriTtsOptionsPanelState extends State<IrodoriTtsOptionsPanel> {
  final _instructions = TextEditingController();
  final _voiceCaption = TextEditingController();
  final _seed = TextEditingController();
  final _seconds = TextEditingController();
  final _truncation = TextEditingController();
  final _rescaleK = TextEditingController();
  final _rescaleSigma = TextEditingController();
  final _originalText = TextEditingController();

  late final Map<String, Object?> _values;
  File? _originalAudio;
  String _voice = 'niarim_fixed_voice';

  bool get _japanese =>
      Localizations.localeOf(context).languageCode == 'ja';

  String _t(String ja, String en) => _japanese ? ja : en;

  bool get _hasInstructions => _instructions.text.trim().isNotEmpty;

  bool get _hasVoiceCaption =>
      _voice == 'none' &&
      _originalAudio == null &&
      _voiceCaption.text.trim().isNotEmpty;

  bool get _hasInlineTags => RegExp(
    r'\[[^\]]+\]|<(?:whisper|emphasis|soft|fast|slow|stress|forceful)>',
  ).hasMatch(widget.speechTextController.text);

  @override
  void initState() {
    super.initState();
    widget.speechTextController.addListener(_onSpeechTextChanged);
    _values = <String, Object?>{
      'steps': 40,
      'duration_scale': 1.0,
      'keep_tail': false,
      'tail_window_size': 20,
      'tail_std_threshold': 0.05,
      'tail_mean_threshold': 0.1,
      'cfg_scale_text': 3.0,
      'cfg_scale_speaker': 5.0,
      'cfg_guidance_mode': 'independent',
      'cfg_min_t': 0.5,
      'cfg_max_t': 1.0,
      'cfg_scale_instructions': 5.0,
      'cfg_min_t_instructions': 0.7,
      'cfg_scale_voice_caption': 3.0,
      'cfg_min_t_voice_caption': 0.7,
      'cfg_scale_tag': 5.0,
      'cfg_min_t_tag': 0.7,
      'speaker_uncond_mode': 'mask',
      'sway_coeff': 0.0,
      'speaker_kv_scale': 1.0,
      'speaker_kv_min_t': 0.9,
      'speaker_kv_max_layers': 12,
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _emit();
    });
  }

  @override
  void didUpdateWidget(covariant IrodoriTtsOptionsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.speechTextController != widget.speechTextController) {
      oldWidget.speechTextController.removeListener(_onSpeechTextChanged);
      widget.speechTextController.addListener(_onSpeechTextChanged);
      _emit();
    }
  }

  void _onSpeechTextChanged() => _emit();

  @override
  void dispose() {
    widget.speechTextController.removeListener(_onSpeechTextChanged);
    _instructions.dispose();
    _voiceCaption.dispose();
    _seed.dispose();
    _seconds.dispose();
    _truncation.dispose();
    _rescaleK.dispose();
    _rescaleSigma.dispose();
    _originalText.dispose();
    super.dispose();
  }

  void _emit() {
    final options = <String, Object?>{
      'voice': _voice,
      'language': 'ja',
      ..._values,
    };

    final instruction = _instructions.text.trim();
    if (instruction.isNotEmpty) {
      options['instructions'] = instruction;
    } else {
      options.remove('cfg_scale_instructions');
      options.remove('cfg_min_t_instructions');
    }

    if (_originalAudio != null) {
      // v5 continues the speaker and delivery from the supplied recording.
      options['voice'] = 'none';
    }
    final caption = _voiceCaption.text.trim();
    if (_hasVoiceCaption) {
      options['voice_caption'] = caption;
    } else {
      options.remove('voice_caption');
      options.remove('cfg_scale_voice_caption');
      options.remove('cfg_min_t_voice_caption');
    }

    if (_hasInlineTags) {
      options['cfg_scale_tag'] = _values['cfg_scale_tag'];
    } else {
      options.remove('cfg_scale_tag');
      options.remove('cfg_min_t_tag');
    }

    final cfgMaxT = (_values['cfg_max_t'] as num).toDouble();
    options['cfg_min_t'] =
        (_values['cfg_min_t'] as num).toDouble().clamp(0.0, cfgMaxT);
    if (_hasInstructions) {
      options['cfg_min_t_instructions'] =
          (_values['cfg_min_t_instructions'] as num)
              .toDouble()
              .clamp(0.0, cfgMaxT);
    }
    if (_hasInlineTags) {
      options['cfg_min_t_tag'] =
          (_values['cfg_min_t_tag'] as num).toDouble().clamp(0.0, cfgMaxT);
    }
    if (_hasVoiceCaption) {
      options['cfg_min_t_voice_caption'] =
          (_values['cfg_min_t_voice_caption'] as num)
              .toDouble()
              .clamp(0.0, cfgMaxT);
    }

    final seed = int.tryParse(_seed.text.trim());
    if (seed != null && seed >= 0 && seed <= 9007199254740991) {
      options['seed'] = seed;
    }

    final seconds = double.tryParse(_seconds.text.trim());
    if (seconds != null && seconds >= 0.5 && seconds <= 60) {
      options['seconds'] = seconds;
      options.remove('duration_scale');
    } else {
      options['duration_scale'] = _values['duration_scale'] as double;
    }

    final truncation = double.tryParse(_truncation.text.trim());
    if (truncation != null && truncation > 0) {
      options['truncation_factor'] = truncation;
    }

    final rescaleK = double.tryParse(_rescaleK.text.trim());
    final rescaleSigma = double.tryParse(_rescaleSigma.text.trim());
    if (rescaleK != null &&
        rescaleSigma != null &&
        rescaleK > 0 &&
        rescaleSigma > 0) {
      options['rescale_k'] = rescaleK;
      options['rescale_sigma'] = rescaleSigma;
    }

    if (_originalAudio != null && _originalText.text.trim().isNotEmpty) {
      options['original_text'] = _originalText.text.trim();
    }

    widget.onChanged(
      IrodoriTtsSynthesisOptions(
        parameters: Map<String, Object?>.unmodifiable(options),
        originalAudio: _originalAudio,
      ),
    );
  }

  void _set(String key, Object value) {
    setState(() => _values[key] = value);
    _emit();
  }

  Widget _slider({
    required String key,
    required String label,
    required double min,
    required double max,
    int? divisions,
    bool integer = false,
    String suffix = '',
  }) {
    final value = (_values[key] as num).toDouble().clamp(min, max).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
              Text(
                '${integer ? value.round() : value.toStringAsFixed(2)}$suffix',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
          Slider(
            key: ValueKey('irodoriSlider_$key'),
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: widget.enabled
                ? (next) => _set(key, integer ? next.round() : next)
                : null,
          ),
        ],
      ),
    );
  }

  Widget _textField({
    required String label,
    required TextEditingController controller,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        enabled: widget.enabled,
        maxLines: maxLines,
        keyboardType: keyboardType,
        onChanged: onChanged ?? (_) => _emit(),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  Widget _choice({
    required String label,
    required String key,
    required String value,
    required List<String> choices,
    required Map<String, String> labels,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DropdownButtonFormField<String>(
        key: ValueKey('irodoriChoice_$key'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        items: [
          for (final item in choices)
            DropdownMenuItem(value: item, child: Text(labels[item] ?? item)),
        ],
        onChanged: widget.enabled && !(key == 'voice' && _originalAudio != null)
            ? (next) {
                if (next != null) {
                  if (key == 'voice') {
                    setState(() => _voice = next);
                    _emit();
                  } else {
                    _set(key, next);
                  }
                }
              }
            : null,
      ),
    );
  }

  void _wrapSelection(String tag) {
    final controller = widget.speechTextController;
    final text = controller.text;
    final selection = controller.selection;
    final start = selection.isValid
        ? selection.start.clamp(0, text.length).toInt()
        : text.length;
    final end = selection.isValid
        ? selection.end.clamp(start, text.length).toInt()
        : text.length;
    final selected = text.substring(start, end);
    final opening = '<$tag>';
    final closing = '</$tag>';
    final replacement = '$opening$selected$closing';
    final next = text.replaceRange(start, end, replacement);
    final cursor = selected.isEmpty
        ? start + opening.length
        : start + replacement.length;
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }

  Future<void> _pickOriginalAudio() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['wav'],
        allowMultiple: false,
      );
      final path = result?.files.single.path;
      if (path == null || path.isEmpty) return;
      setState(() {
        _originalAudio = File(path);
        _originalText.clear();
        _voice = 'none';
        _voiceCaption.clear();
      });
      _emit();
    } catch (_) {
      // The file picker reports platform errors through the caller's normal
      // error channel; keep this optional field unchanged on cancellation.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = theme.colorScheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpansionTile(
          key: const Key('irodoriActingOptions'),
          initiallyExpanded: true,
          tilePadding: EdgeInsets.zero,
          title: Text(
            _t('演技・話し方', 'Acting & delivery'),
            style: theme.textTheme.titleSmall,
          ),
          subtitle: Text(
            _t('Irodori-TTS v5の指示文とテキストタグ', 'Irodori-TTS v5 instructions and inline tags'),
            style: theme.textTheme.bodySmall?.copyWith(color: textColor),
          ),
          children: [
            _choice(
              label: _t('声の指定方法', 'Voice source'),
              key: 'voice',
              value: _voice,
              choices: const ['niarim_fixed_voice', 'none'],
              labels: {
                'niarim_fixed_voice': _t('登録した参照音声を使う', 'Use registered reference voice'),
                'none': _t('モデルに声を選ばせる', 'Let the model choose a voice'),
              },
            ),
            if (_voice == 'none' && _originalAudio == null)
              _textField(
                label: _t('声質の説明（voice_caption）', 'Voice description (voice_caption)'),
                controller: _voiceCaption,
                hint: _t('例：透明感のある明るい若い女性の声', 'e.g. a bright, clear, youthful voice'),
                maxLines: 2,
              ),
            _textField(
              label: _t('話し方・演技の指示（instructions）', 'Delivery instructions'),
              controller: _instructions,
              hint: _t('例：感情を込めて、少し早口で話す', 'e.g. speak warmly with restrained excitement'),
              maxLines: 3,
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                _t('選択したセリフにタグを付ける', 'Apply a tag to the selected text'),
                style: theme.textTheme.labelLarge,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in const [
                  'whisper',
                  'emphasis',
                  'soft',
                  'fast',
                  'slow',
                  'stress',
                  'forceful',
                ])
                  ActionChip(
                    label: Text(tag),
                    onPressed: widget.enabled ? () => _wrapSelection(tag) : null,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _t(
                'タグはセリフ欄にも直接入力できます。例：[calm, measured narration]、[pause]、<whisper>ここだけ</whisper>',
                'You can also type tags directly in the speech text, e.g. [calm, measured narration], [pause], or <whisper>this part</whisper>.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(color: textColor),
            ),
          ],
        ),
        const Divider(height: 1),
        ExpansionTile(
          key: const Key('irodoriSamplingOptions'),
          tilePadding: EdgeInsets.zero,
          title: Text(_t('生成・長さ', 'Generation & duration'), style: theme.textTheme.titleSmall),
          children: [
            _slider(
              key: 'steps',
              label: _t('推論ステップ数', 'Inference steps'),
              min: 1,
              max: 1000,
              divisions: 999,
              integer: true,
            ),
            _textField(
              label: _t('固定する発話時間（秒・任意）', 'Fixed speech duration in seconds (optional)'),
              controller: _seconds,
              hint: '0.5–60',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            _slider(
              key: 'duration_scale',
              label: 'duration_scale',
              min: 0.01,
              max: 10,
              divisions: 999,
              suffix: '×',
            ),
            _textField(
              label: _t('Seed（空欄なら毎回ランダム）', 'Seed (blank = random)'),
              controller: _seed,
              hint: '0–9007199254740991',
              keyboardType: TextInputType.number,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('末尾の無音を含める（keep_tail）', 'Keep the generated tail (keep_tail)')),
              value: _values['keep_tail'] as bool,
              onChanged: widget.enabled ? (v) => _set('keep_tail', v) : null,
            ),
            _slider(
              key: 'tail_window_size',
              label: _t('無音検出ウィンドウ', 'Tail silence window'),
              min: 1,
              max: 1000,
              divisions: 999,
              integer: true,
            ),
            _slider(
              key: 'tail_std_threshold',
              label: 'tail_std_threshold',
              min: 0,
              max: 1,
              divisions: 100,
            ),
            _slider(
              key: 'tail_mean_threshold',
              label: 'tail_mean_threshold',
              min: 0,
              max: 1,
              divisions: 100,
            ),
          ],
        ),
        const Divider(height: 1),
        ExpansionTile(
          key: const Key('irodoriGuidanceOptions'),
          tilePadding: EdgeInsets.zero,
          title: Text(_t('CFG・演技指示の強さ', 'CFG & guidance strength'), style: theme.textTheme.titleSmall),
          children: [
            _slider(
              key: 'cfg_scale_text',
              label: 'cfg_scale_text',
              min: 0,
              max: 100,
              divisions: 1000,
            ),
            _slider(
              key: 'cfg_scale_speaker',
              label: 'cfg_scale_speaker',
              min: 0,
              max: 100,
              divisions: 1000,
            ),
            if (_hasInstructions) ...[
              _slider(
                key: 'cfg_scale_instructions',
                label: 'cfg_scale_instructions',
                min: 0,
                max: 100,
                divisions: 1000,
              ),
              _slider(
                key: 'cfg_min_t_instructions',
                label: 'cfg_min_t_instructions',
                min: 0,
                max: 1,
                divisions: 100,
              ),
            ],
            if (_hasInlineTags) ...[
              _slider(
                key: 'cfg_scale_tag',
                label: 'cfg_scale_tag',
                min: 0,
                max: 100,
                divisions: 1000,
              ),
              _slider(
                key: 'cfg_min_t_tag',
                label: 'cfg_min_t_tag',
                min: 0,
                max: 1,
                divisions: 100,
              ),
            ],
            if (_hasVoiceCaption) ...[
              _slider(
                key: 'cfg_scale_voice_caption',
                label: 'cfg_scale_voice_caption',
                min: 0,
                max: 100,
                divisions: 1000,
              ),
              _slider(
                key: 'cfg_min_t_voice_caption',
                label: 'cfg_min_t_voice_caption',
                min: 0,
                max: 1,
                divisions: 100,
              ),
            ],
            _choice(
              label: 'cfg_guidance_mode',
              key: 'cfg_guidance_mode',
              value: _values['cfg_guidance_mode'] as String,
              choices: const ['independent', 'alternating'],
              labels: const {
                'independent': 'independent',
                'alternating': 'alternating',
              },
            ),
            _slider(key: 'cfg_min_t', label: 'cfg_min_t', min: 0, max: 1, divisions: 100),
            _slider(key: 'cfg_max_t', label: 'cfg_max_t', min: 0, max: 1, divisions: 100),
          ],
        ),
        const Divider(height: 1),
        ExpansionTile(
          key: const Key('irodoriSamplerOptions'),
          tilePadding: EdgeInsets.zero,
          title: Text(_t('サンプラー・話者制御', 'Sampler & speaker controls'), style: theme.textTheme.titleSmall),
          children: [
            _choice(
              label: 'speaker_uncond_mode',
              key: 'speaker_uncond_mode',
              value: _values['speaker_uncond_mode'] as String,
              choices: const ['mask', 'noise'],
              labels: const {'mask': 'mask', 'noise': 'noise'},
            ),
            _slider(key: 'sway_coeff', label: 'sway_coeff', min: -10, max: 10, divisions: 200),
            _textField(
              label: 'truncation_factor (optional)',
              controller: _truncation,
              hint: _t('未入力ならモデル既定値', 'Leave blank for model default'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            _textField(
              label: 'rescale_k (optional)',
              controller: _rescaleK,
              hint: _t('rescale_sigmaと両方入力', 'Set together with rescale_sigma'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            _textField(
              label: 'rescale_sigma (optional)',
              controller: _rescaleSigma,
              hint: _t('rescale_kと両方入力', 'Set together with rescale_k'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            _slider(key: 'speaker_kv_scale', label: 'speaker_kv_scale', min: 0.01, max: 10, divisions: 999),
            _slider(key: 'speaker_kv_min_t', label: 'speaker_kv_min_t', min: 0, max: 1, divisions: 100),
            _slider(
              key: 'speaker_kv_max_layers',
              label: 'speaker_kv_max_layers',
              min: 0,
              max: 12,
              divisions: 12,
              integer: true,
            ),
          ],
        ),
        const Divider(height: 1),
        ExpansionTile(
          key: const Key('irodoriContinuationOptions'),
          tilePadding: EdgeInsets.zero,
          title: Text(_t('前の音声から続きを生成（v5）', 'Continue from existing audio (v5)'), style: theme.textTheme.titleSmall),
          subtitle: Text(
            _t('WAVと、その音声で話している文章を指定します', 'Provide a WAV and the exact transcript of that audio'),
            style: theme.textTheme.bodySmall?.copyWith(color: textColor),
          ),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: widget.enabled ? _pickOriginalAudio : null,
                    icon: const Icon(Icons.audio_file_outlined),
                    label: Text(_originalAudio == null
                        ? _t('参照WAVを選択', 'Choose reference WAV')
                        : _t('WAVを変更', 'Change WAV')),
                  ),
                  if (_originalAudio != null)
                    IconButton(
                      tooltip: _t('解除', 'Remove'),
                      onPressed: widget.enabled
                          ? () {
                              setState(() => _originalAudio = null);
                              _emit();
                            }
                          : null,
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
            ),
            if (_originalAudio != null) ...[
              if (_originalText.text.trim().isEmpty)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _t(
                        '続きの生成には、WAV内で話している内容の文字起こしが必要です。',
                        'A transcript matching the selected WAV is required to continue the speech.',
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  _originalAudio!.uri.pathSegments.isEmpty
                      ? _originalAudio!.path
                      : _originalAudio!.uri.pathSegments.last,
                  style: theme.textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 8),
              _textField(
                label: _t('参照WAVの正確な文字起こし（original_text）', 'Exact transcript of the WAV (original_text)'),
                controller: _originalText,
                hint: _t('音声と一致する文章を入力', 'Enter the words spoken in the audio'),
                maxLines: 3,
              ),
            ],
          ],
        ),
      ],
    );
  }
}
