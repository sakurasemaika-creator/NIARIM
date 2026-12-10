import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

/// Values passed directly to the pinned Irodori-TTS synthesis API.
/// No audio effects or post-processors are implemented by NIARIM.
@immutable
class IrodoriTtsSynthesisOptions {
  const IrodoriTtsSynthesisOptions({
    required this.parameters,
    this.originalAudio,
    this.valid = true,
  });

  final Map<String, Object?> parameters;
  final File? originalAudio;
  final bool valid;

  bool get canSynthesize =>
      valid &&
      (originalAudio == null ||
          (parameters['original_text'] is String &&
              (parameters['original_text'] as String).trim().isNotEmpty));
}

/// Japanese-first, guided controls for every synthesis option supported by
/// the Irodori-TTS v5 model bundled with NIARIM's pinned speech.cpp version.
class IrodoriTtsOptionsPanel extends StatefulWidget {
  const IrodoriTtsOptionsPanel({
    super.key,
    required this.speechTextController,
    required this.onChanged,
    this.enabled = true,
    this.initialOptions = const <String, Object?>{},
  });

  final TextEditingController speechTextController;
  final ValueChanged<IrodoriTtsSynthesisOptions> onChanged;
  final bool enabled;
  final Map<String, Object?> initialOptions;

  @override
  State<IrodoriTtsOptionsPanel> createState() => _IrodoriTtsOptionsPanelState();
}

class _IrodoriTtsOptionsPanelState extends State<IrodoriTtsOptionsPanel> {
  final _instructions = TextEditingController();
  final _voiceCaption = TextEditingController();
  final _seed = TextEditingController();
  final _speed = TextEditingController(text: '1.0');
  final _steps = TextEditingController(text: '40');
  final _seconds = TextEditingController();
  final _durationScale = TextEditingController(text: '1.0');
  final _tailWindow = TextEditingController(text: '20');
  final _tailStd = TextEditingController(text: '0.05');
  final _tailMean = TextEditingController(text: '0.1');
  final _cfgText = TextEditingController(text: '3');
  final _cfgSpeaker = TextEditingController(text: '5');
  final _cfgInstructions = TextEditingController(text: '5');
  final _cfgVoiceCaption = TextEditingController(text: '3');
  final _cfgTag = TextEditingController(text: '5');
  final _cfgMin = TextEditingController(text: '0.5');
  final _cfgMax = TextEditingController(text: '1.0');
  final _cfgInstructionsMin = TextEditingController(text: '0.7');
  final _cfgVoiceCaptionMin = TextEditingController(text: '0.7');
  final _cfgTagMin = TextEditingController(text: '0.7');
  final _sway = TextEditingController(text: '0');
  final _truncation = TextEditingController();
  final _rescaleK = TextEditingController();
  final _rescaleSigma = TextEditingController();
  final _speakerKvScale = TextEditingController(text: '1.0');
  final _speakerKvMin = TextEditingController(text: '0.9');
  final _speakerKvLayers = TextEditingController(text: '12');
  final _originalText = TextEditingController();

  File? _originalAudio;
  String _voice = 'niarim_fixed_voice';
  String _guidanceMode = 'independent';
  String _speakerUncondMode = 'mask';
  bool _fixedSeconds = false;
  bool _keepTail = false;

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

  bool get _hasRescaleK => _rescaleK.text.trim().isNotEmpty;

  bool get _hasRescaleSigma => _rescaleSigma.text.trim().isNotEmpty;

  bool get _hasRescale => _hasRescaleK && _hasRescaleSigma;

  @override
  void initState() {
    super.initState();
    _restoreInitialOptions();
    widget.speechTextController.addListener(_onSpeechTextChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _emit();
    });
  }

  void _restoreInitialOptions() {
    final options = widget.initialOptions;

    void restoreText(TextEditingController controller, String key) {
      final value = options[key];
      if (value is num || value is String) {
        controller.text = value.toString();
      }
    }

    restoreText(_instructions, 'instructions');
    restoreText(_voiceCaption, 'voice_caption');
    restoreText(_seed, 'seed');
    restoreText(_speed, 'speed');
    restoreText(_steps, 'steps');
    restoreText(_seconds, 'seconds');
    restoreText(_durationScale, 'duration_scale');
    restoreText(_tailWindow, 'tail_window_size');
    restoreText(_tailStd, 'tail_std_threshold');
    restoreText(_tailMean, 'tail_mean_threshold');
    restoreText(_cfgText, 'cfg_scale_text');
    restoreText(_cfgSpeaker, 'cfg_scale_speaker');
    restoreText(_cfgInstructions, 'cfg_scale_instructions');
    restoreText(_cfgVoiceCaption, 'cfg_scale_voice_caption');
    restoreText(_cfgTag, 'cfg_scale_tag');
    restoreText(_cfgMin, 'cfg_min_t');
    restoreText(_cfgMax, 'cfg_max_t');
    restoreText(_cfgInstructionsMin, 'cfg_min_t_instructions');
    restoreText(_cfgVoiceCaptionMin, 'cfg_min_t_voice_caption');
    restoreText(_cfgTagMin, 'cfg_min_t_tag');
    restoreText(_sway, 'sway_coeff');
    restoreText(_truncation, 'truncation_factor');
    restoreText(_rescaleK, 'rescale_k');
    restoreText(_rescaleSigma, 'rescale_sigma');
    restoreText(_speakerKvScale, 'speaker_kv_scale');
    restoreText(_speakerKvMin, 'speaker_kv_min_t');
    restoreText(_speakerKvLayers, 'speaker_kv_max_layers');

    _voice = options['voice'] is String
        ? options['voice']! as String
        : 'niarim_fixed_voice';
    _guidanceMode = options['cfg_guidance_mode'] is String
        ? options['cfg_guidance_mode']! as String
        : 'independent';
    _speakerUncondMode = options['speaker_uncond_mode'] is String
        ? options['speaker_uncond_mode']! as String
        : 'mask';
    _fixedSeconds = options['seconds'] is num;
    _keepTail = options['keep_tail'] == true;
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

  void _onSpeechTextChanged() {
    if (mounted) setState(() {});
    _emit();
  }

  @override
  void dispose() {
    widget.speechTextController.removeListener(_onSpeechTextChanged);
    for (final controller in [
      _instructions,
      _voiceCaption,
      _seed,
      _speed,
      _steps,
      _seconds,
      _durationScale,
      _tailWindow,
      _tailStd,
      _tailMean,
      _cfgText,
      _cfgSpeaker,
      _cfgInstructions,
      _cfgVoiceCaption,
      _cfgTag,
      _cfgMin,
      _cfgMax,
      _cfgInstructionsMin,
      _cfgVoiceCaptionMin,
      _cfgTagMin,
      _sway,
      _truncation,
      _rescaleK,
      _rescaleSigma,
      _speakerKvScale,
      _speakerKvMin,
      _speakerKvLayers,
      _originalText,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  double? _number(TextEditingController controller) {
    final value = double.tryParse(controller.text.trim());
    return value != null && value.isFinite ? value : null;
  }

  int? _integer(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return null;
    return int.tryParse(text);
  }

  bool get _validInputs {
    final speed = _number(_speed);
    if (speed == null || speed < 0.25 || speed > 4.0) return false;

    final steps = _integer(_steps);
    if (steps == null || steps < 1 || steps > 2147483647) return false;

    if (_fixedSeconds) {
      final seconds = _number(_seconds);
      if (seconds == null || seconds < 0.5 || seconds > 60) return false;
    } else {
      final scale = _number(_durationScale);
      if (scale == null || scale <= 0) return false;
    }

    final seedText = _seed.text.trim();
    if (seedText.isNotEmpty) {
      final seed = int.tryParse(seedText);
      if (seed == null || seed < 0 || seed > 9007199254740991) return false;
    }

    final tailWindow = _integer(_tailWindow);
    if (tailWindow == null || tailWindow < 1) return false;

    final tailStd = _number(_tailStd);
    final tailMean = _number(_tailMean);
    if (tailStd == null || tailStd <= 0 || tailMean == null || tailMean <= 0) {
      return false;
    }

    final truncationText = _truncation.text.trim();
    if (truncationText.isNotEmpty) {
      final truncation = _number(_truncation);
      if (truncation == null || truncation <= 0) return false;
    }

    final speakerKvScale = _number(_speakerKvScale);
    if (speakerKvScale == null || speakerKvScale <= 0) return false;

    final numericFields = [
      (_tailWindow, 1.0, null),
      (_cfgText, 0.0, null),
      (_cfgSpeaker, 0.0, null),
      (_cfgMin, 0.0, 1.0),
      (_cfgMax, 0.0, 1.0),
      (_sway, null, null),
      (_speakerKvScale, 0.0, null),
      (_speakerKvMin, 0.0, 1.0),
      (_speakerKvLayers, 0.0, 12.0),
    ];
    for (final field in numericFields) {
      final value = _number(field.$1);
      if (value == null ||
          (field.$2 != null && value < field.$2!) ||
          (field.$3 != null && value > field.$3!)) {
        return false;
      }
    }

    if (_cfgInstructions.text.trim().isNotEmpty) {
      final value = _number(_cfgInstructions);
      if (value == null || value < 0) return false;
    }
    if (_cfgVoiceCaption.text.trim().isNotEmpty) {
      final value = _number(_cfgVoiceCaption);
      if (value == null || value < 0) return false;
    }
    if (_cfgTag.text.trim().isNotEmpty) {
      final value = _number(_cfgTag);
      if (value == null || value < 0) return false;
    }

    for (final controller in [
      if (_hasInstructions) _cfgInstructionsMin,
      if (_hasVoiceCaption) _cfgVoiceCaptionMin,
      if (_hasInlineTags) _cfgTagMin,
    ]) {
      final value = _number(controller);
      if (value == null || value < 0 || value > 1) return false;
    }

    if (_hasRescaleK != _hasRescaleSigma) return false;
    if (_hasRescale &&
        ((_number(_rescaleK) ?? 0) <= 0 ||
            (_number(_rescaleSigma) ?? 0) <= 0)) {
      return false;
    }

    final minT = _number(_cfgMin);
    final maxT = _number(_cfgMax);
    if (minT == null || maxT == null || minT > maxT) return false;
    for (final controller in [
      if (_hasInstructions) _cfgInstructionsMin,
      if (_hasVoiceCaption) _cfgVoiceCaptionMin,
      if (_hasInlineTags) _cfgTagMin,
    ]) {
      final value = _number(controller);
      if (value == null || value > maxT) return false;
    }

    final layers = _integer(_speakerKvLayers);
    if (layers == null || layers < 0 || layers > 12) return false;

    if (_originalAudio != null && _originalText.text.trim().isEmpty) {
      return false;
    }
    return true;
  }

  void _emit() {
    final options = <String, Object?>{
      'voice': _originalAudio == null ? _voice : 'none',
      // Irodori-TTS currently supports Japanese only. speech.cpp checks this
      // value but the model itself performs Japanese synthesis.
      'language': 'ja',
      'speed': _number(_speed) ?? 1.0,
      'steps': _integer(_steps) ?? 40,
      'keep_tail': _keepTail,
      'tail_window_size': _integer(_tailWindow) ?? 20,
      'tail_std_threshold': _number(_tailStd) ?? 0.05,
      'tail_mean_threshold': _number(_tailMean) ?? 0.1,
      'cfg_scale_text': _number(_cfgText) ?? 3.0,
      'cfg_scale_speaker': _number(_cfgSpeaker) ?? 5.0,
      'cfg_guidance_mode': _guidanceMode,
      'cfg_min_t': _number(_cfgMin) ?? 0.5,
      'cfg_max_t': _number(_cfgMax) ?? 1.0,
      'speaker_uncond_mode': _speakerUncondMode,
      'sway_coeff': _number(_sway) ?? 0.0,
      'speaker_kv_scale': _number(_speakerKvScale) ?? 1.0,
      'speaker_kv_min_t': _number(_speakerKvMin) ?? 0.9,
      'speaker_kv_max_layers': _integer(_speakerKvLayers) ?? 12,
    };

    if (_fixedSeconds) {
      final seconds = _number(_seconds);
      if (seconds != null) options['seconds'] = seconds;
    } else {
      final scale = _number(_durationScale);
      if (scale != null) options['duration_scale'] = scale;
    }

    final seedText = _seed.text.trim();
    final seed = seedText.isEmpty ? null : int.tryParse(seedText);
    if (seed != null) options['seed'] = seed;

    final instruction = _instructions.text.trim();
    if (instruction.isNotEmpty) {
      options['instructions'] = instruction;
      options['cfg_scale_instructions'] =
          _number(_cfgInstructions) ?? 5.0;
      options['cfg_min_t_instructions'] =
          _number(_cfgInstructionsMin) ?? 0.7;
    }

    final caption = _voiceCaption.text.trim();
    if (_voice == 'none' && _originalAudio == null && caption.isNotEmpty) {
      options['voice_caption'] = caption;
      options['cfg_scale_voice_caption'] =
          _number(_cfgVoiceCaption) ?? 3.0;
      options['cfg_min_t_voice_caption'] =
          _number(_cfgVoiceCaptionMin) ?? 0.7;
    }

    if (_hasInlineTags) {
      options['cfg_scale_tag'] = _number(_cfgTag) ?? 5.0;
      options['cfg_min_t_tag'] = _number(_cfgTagMin) ?? 0.7;
    }

    if (_hasRescale) {
      options['rescale_k'] = _number(_rescaleK);
      options['rescale_sigma'] = _number(_rescaleSigma);
    }
    final truncation = _truncation.text.trim();
    if (truncation.isNotEmpty) {
      final value = _number(_truncation);
      if (value != null && value > 0) {
        options['truncation_factor'] = value;
      }
    }

    if (_originalAudio != null && _originalText.text.trim().isNotEmpty) {
      options['original_text'] = _originalText.text.trim();
    }

    widget.onChanged(
      IrodoriTtsSynthesisOptions(
        parameters: Map<String, Object?>.unmodifiable(options),
        originalAudio: _originalAudio,
        valid: _validInputs,
      ),
    );
  }

  void _refresh() {
    final maxT = _number(_cfgMax);
    if (maxT != null && maxT >= 0 && maxT <= 1) {
      for (final controller in [
        _cfgMin,
        if (_hasInstructions) _cfgInstructionsMin,
        if (_hasVoiceCaption) _cfgVoiceCaptionMin,
        if (_hasInlineTags) _cfgTagMin,
      ]) {
        final value = _number(controller);
        if (value != null && value > maxT) {
          controller.text = maxT.toStringAsFixed(2);
        }
      }
    }
    if (mounted) setState(() {});
    _emit();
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
      // Cancelled file selection leaves the current options untouched.
    }
  }

  void _clearOriginalAudio() {
    setState(() {
      _originalAudio = null;
      _originalText.clear();
    });
    _emit();
  }

  String _format(double value, {bool integer = false}) =>
      integer ? value.round().toString() : value.toStringAsFixed(2);

  Widget _description(String text) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4, end: 6, top: 3),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          height: 1.35,
        ),
      ),
    );
  }

  Widget _section({
    required Key key,
    required String title,
    required String subtitle,
    required List<Widget> children,
    bool expanded = false,
  }) {
    return ExpansionTile(
      key: key,
      initiallyExpanded: expanded,
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsetsDirectional.only(bottom: 10),
      title: Text(title, style: Theme.of(context).textTheme.titleSmall),
      subtitle: Text(
        subtitle,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      children: children,
    );
  }

  Widget _numberSetting({
    String? id,
    required String title,
    required TextEditingController controller,
    required String description,
    required double step,
    required double? min,
    double? max,
    bool integer = false,
    bool minExclusive = false,
    String unit = '',
    bool enabled = true,
    bool optional = false,
    bool showDefault = true,
  }) {
    final parsed = _number(controller);
    final blank = controller.text.trim().isEmpty;
    final valid = optional && blank ||
        parsed != null &&
            (!integer || parsed == parsed.roundToDouble()) &&
            (min == null ||
                (minExclusive ? parsed > min : parsed >= min)) &&
            (max == null || parsed <= max);
    final canDecrease = parsed != null &&
        (min == null ||
            (minExclusive ? parsed - step > min : parsed - step >= min));
    final canIncrease = parsed != null && (max == null || parsed + step <= max);

    void changeBy(double amount) {
      final base = parsed ?? min ?? 0;
      var next = base + amount;
      if (min != null && (minExclusive ? next <= min : next < min)) {
        next = minExclusive ? min + step : min;
      }
      if (max != null && next > max) next = max;
      if (integer) next = next.roundToDouble();
      controller.text = _format(next, integer: integer);
      _refresh();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.bodyMedium),
          _description(description),
          const SizedBox(height: 5),
          Row(
            children: [
              IconButton(
                tooltip: _t('小さくする', 'Decrease'),
                onPressed: widget.enabled && enabled && canDecrease
                    ? () => changeBy(-step)
                    : null,
                icon: const Icon(Icons.remove_circle_outline),
                visualDensity: VisualDensity.compact,
              ),
              SizedBox(
                width: 112,
                child: TextField(
                  key: id == null ? null : ValueKey('irodoriNumber_$id'),
                  controller: controller,
                  enabled: widget.enabled && enabled,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: !integer,
                    signed: min == null || min < 0,
                  ),
                  onChanged: (_) => _refresh(),
                  decoration: InputDecoration(
                    isDense: true,
                    suffixText: unit.isEmpty ? null : unit,
                    errorText: valid ? null : _t('値を確認してください', 'Check this value'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              IconButton(
                tooltip: _t('大きくする', 'Increase'),
                onPressed: widget.enabled && enabled && canIncrease
                    ? () => changeBy(step)
                    : null,
                icon: const Icon(Icons.add_circle_outline),
                visualDensity: VisualDensity.compact,
              ),
              const Spacer(),
              if (!optional && showDefault && _defaultFor(title) != null)
                TextButton(
                  onPressed: widget.enabled
                      ? () {
                          final reset = _defaultFor(title);
                          if (reset != null) {
                            controller.text = reset;
                            _refresh();
                          }
                        }
                      : null,
                  child: Text(_t('初期値', 'Default')),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String? _defaultFor(String title) {
    final defaults = <String, String>{
      _t('話す速さ', 'Speaking speed'): '1.0',
      _t('推論ステップ数', 'Generation steps'): '40',
      _t('発話の長さの倍率', 'Speech length multiplier'): '1.0',
      _t('末尾の無音を調べる幅', 'Silence detection window'): '20',
      _t('波形のばらつきの基準', 'Waveform variation threshold'): '0.05',
      _t('平均音量の基準', 'Average amplitude threshold'): '0.1',
      _t('文章内容の反映強度', 'Text guidance strength'): '3',
      _t('声の特徴の反映強度', 'Speaker guidance strength'): '5',
      _t('話し方の反映強度', 'Delivery guidance strength'): '5',
      _t('声質説明の反映強度', 'Voice description strength'): '3',
      _t('演技タグの反映強度', 'Acting tag strength'): '5',
      _t('指示全体の適用開始', 'Overall guidance start'): '0.5',
      _t('指示全体の適用終了', 'Overall guidance end'): '1.0',
      _t('話し方の適用開始', 'Delivery guidance start'): '0.7',
      _t('声質説明の適用開始', 'Voice description start'): '0.7',
      _t('演技タグの適用開始', 'Acting tag start'): '0.7',
      _t('サンプリングの偏り', 'Sampling sway'): '0',
      _t('声の情報を反映する強さ', 'Speaker detail strength'): '1.0',
      _t('声の情報を使い始める位置', 'Speaker detail start'): '0.9',
      _t('声の情報を反映する層数', 'Speaker detail layers'): '12',
    };
    return defaults[title];
  }

  Widget _switchSetting({
    required String title,
    required String description,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        subtitle: Text(description),
        value: value,
        onChanged: widget.enabled ? onChanged : null,
      ),
    );
  }

  Widget _choice({
    String? id,
    required String title,
    required String description,
    required String value,
    required List<String> choices,
    required Map<String, String> labels,
    required ValueChanged<String> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.bodyMedium),
          _description(description),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            key: id == null ? null : ValueKey('irodoriChoice_$id'),
            initialValue: value,
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              for (final item in choices)
                DropdownMenuItem(
                  value: item,
                  child: Text(labels[item] ?? item),
                ),
            ],
            onChanged: widget.enabled
                ? (next) {
                    if (next != null) onChanged(next);
                  }
                : null,
          ),
        ],
      ),
    );
  }

  Widget _textField({
    required String title,
    required String description,
    required TextEditingController controller,
    String? hint,
    int maxLines = 1,
    bool enabled = true,
    ValueChanged<String>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.bodyMedium),
          _description(description),
          const SizedBox(height: 5),
          TextField(
            controller: controller,
            enabled: widget.enabled && enabled,
            maxLines: maxLines,
            onChanged: onChanged ?? (_) => _refresh(),
            decoration: InputDecoration(
              hintText: hint,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeAndStrengthControls() {
    return Column(
      children: [
        _numberSetting(
          title: _t('文章内容の反映強度', 'Text guidance strength'),
          controller: _cfgText,
          description: _t(
            '文章に書かれた内容を、音声にどれくらい強く反映するかを調整します。0にすると、この指示の影響を使いません。',
            'Controls how strongly the text content guides the generated speech. Set to 0 to turn this guidance off.',
          ),
          step: 0.5,
          min: 0,
        ),
        _numberSetting(
          title: _t('声の特徴の反映強度', 'Speaker guidance strength'),
          controller: _cfgSpeaker,
          description: _t(
            '登録した参照音声の声らしさを、生成音声にどれくらい反映するかを調整します。',
            'Controls how strongly the generated voice follows the registered reference voice.',
          ),
          step: 0.5,
          min: 0,
        ),
        _choice(
          id: 'cfg_guidance_mode',
          title: _t('指示の反映方法', 'How guidance is applied'),
          description: _t(
            '複数の指示をどの順番で生成に反映するかを選びます。「独立」は各指示を別々に反映し、「順番に」は指示を一つずつ交互に反映します。',
            'Choose how multiple guidance signals are applied. Independent handles each separately; Alternating applies them one at a time in turn.',
          ),
          value: _guidanceMode,
          choices: const ['independent', 'alternating'],
          labels: {
            'independent': _t('独立して反映（標準）', 'Independent (default)'),
            'alternating': _t('順番に反映', 'Alternating'),
          },
          onChanged: (value) {
            setState(() => _guidanceMode = value);
            _emit();
          },
        ),
        _numberSetting(
          id: 'cfg_min_t',
          title: _t('指示全体の適用開始', 'Overall guidance start'),
          controller: _cfgMin,
          description: _t(
            '生成のどの段階から指示を効かせ始めるかを指定します。0.0は最初から、1.0は最後の段階です。',
            'Sets when guidance begins during generation: 0.0 is the beginning and 1.0 is the final stage.',
          ),
          step: 0.05,
          min: 0,
          max: 1,
        ),
        _numberSetting(
          id: 'cfg_max_t',
          title: _t('指示全体の適用終了', 'Overall guidance end'),
          controller: _cfgMax,
          description: _t(
            '指示をどの段階まで効かせるかを指定します。開始位置より前にはできません。',
            'Sets when guidance stops. It cannot be earlier than its start position.',
          ),
          step: 0.05,
          min: 0,
          max: 1,
        ),
        if (_hasInstructions) ...[
          const Divider(height: 1),
          _numberSetting(
            title: _t('話し方の反映強度', 'Delivery guidance strength'),
            controller: _cfgInstructions,
            description: _t(
              '「話し方・演技の指示」に書いた内容の反映を強めたり弱めたりします。数値が大きいほど指示を強く反映します。',
              'Controls how strongly the delivery instructions are followed. Higher values make the model follow them more strongly.',
            ),
            step: 0.5,
            min: 0,
          ),
          _numberSetting(
            title: _t('話し方の適用開始', 'Delivery guidance start'),
            controller: _cfgInstructionsMin,
            description: _t(
              '話し方の指示を生成のどの段階から効かせるかを指定します。',
              'Sets the generation stage at which the delivery instructions begin to apply.',
            ),
            step: 0.05,
            min: 0,
            max: 1,
          ),
        ],
        if (_hasVoiceCaption) ...[
          const Divider(height: 1),
          _numberSetting(
            title: _t('声質説明の反映強度', 'Voice description strength'),
            controller: _cfgVoiceCaption,
            description: _t(
              '文章で指定した声の特徴をどれくらい強く反映するかを調整します。',
              'Controls how strongly the written voice description influences the generated voice.',
            ),
            step: 0.5,
            min: 0,
          ),
          _numberSetting(
            title: _t('声質説明の適用開始', 'Voice description start'),
            controller: _cfgVoiceCaptionMin,
            description: _t(
              '声質の説明を生成のどの段階から効かせるかを指定します。',
              'Sets when the written voice description begins to apply during generation.',
            ),
            step: 0.05,
            min: 0,
            max: 1,
          ),
        ],
        if (_hasInlineTags) ...[
          const Divider(height: 1),
          _numberSetting(
            title: _t('演技タグの反映強度', 'Acting tag strength'),
            controller: _cfgTag,
            description: _t(
              'セリフ内の「ささやき」「強調」などのタグをどれくらい強く反映するかを調整します。',
              'Controls how strongly inline tags such as whisper and emphasis affect the speech.',
            ),
            step: 0.5,
            min: 0,
          ),
          _numberSetting(
            title: _t('演技タグの適用開始', 'Acting tag start'),
            controller: _cfgTagMin,
            description: _t(
              '演技タグを生成のどの段階から効かせるかを指定します。',
              'Sets when inline acting tags begin to apply during generation.',
            ),
            step: 0.05,
            min: 0,
            max: 1,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = theme.colorScheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            _t(
              'ここにある設定は、Irodori-TTS v5の音声生成機能に直接反映されます。普段は上の基本設定だけで使え、細かな調整は各項目を開いて変更できます。',
              'These settings are passed directly to Irodori-TTS v5. Use the basic settings for everyday work and open the detailed sections when you need finer control.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: textColor),
          ),
        ),
        _section(
          key: const Key('irodoriActingOptions'),
          title: _t('声・演技・セリフ内の変化', 'Voice, acting and inline delivery'),
          subtitle: _t(
            '声の種類、話し方、感情表現を指定します。',
            'Choose the voice and describe how the character should speak.',
          ),
          expanded: true,
          children: [
            _choice(
              id: 'voice',
              title: _t('使う声', 'Voice source'),
              description: _t(
                '「登録した声」はNIARIMに登録した参照音声を使います。「モデルに選ばせる」は、下の声質説明から声を作ります。',
                'Use your registered reference voice, or let the model create a voice from the description below.',
              ),
              value: _voice,
              choices: const ['niarim_fixed_voice', 'none'],
              labels: {
                'niarim_fixed_voice': _t('登録した声を使う', 'Use registered voice'),
                'none': _t('モデルに声を選ばせる', 'Let the model choose'),
              },
              onChanged: (value) {
                setState(() => _voice = value);
                _emit();
              },
            ),
            if (_voice == 'none' && _originalAudio == null)
              _textField(
                title: _t('声の特徴を文章で指定', 'Describe the voice'),
                description: _t(
                  '声の高さ、年齢の印象、声質、雰囲気などを文章で指定します。例：「落ち着いた低めの声」「明るく透明感のある声」。',
                  'Describe qualities such as pitch, age impression, timbre and character. Example: “a calm, low-pitched voice” or “a bright, clear voice”.',
                ),
                controller: _voiceCaption,
                hint: _t('例：落ち着いた低めの、透明感のある声', 'e.g. a calm, low-pitched, clear voice'),
              ),
            _textField(
              title: _t('話し方・演技の指示', 'Delivery and acting direction'),
              description: _t(
                '声そのものではなく、どのように話すかを指定します。例：「不安そうに小さな声で」「明るく元気に、少し早口で」。',
                'Describe how to speak, rather than what the voice sounds like. Example: “quietly and nervously” or “brightly and energetically, slightly fast”.',
              ),
              controller: _instructions,
              hint: _t('例：感情を込めて、少し早口で話す', 'e.g. speak with emotion, a little quickly'),
              maxLines: 3,
            ),
            const SizedBox(height: 5),
            Text(
              _t('選択した文章に演技を付ける', 'Apply acting to selected text'),
              style: theme.textTheme.bodyMedium,
            ),
            _description(
              _t(
                'セリフ欄で文字を選択してから押すと、その部分だけ話し方を変えられます。何も選択していない場合は、タグの入力位置を作ります。',
                'Select part of the speech text first to apply the tag only there. With no selection, an empty tag pair is inserted at the cursor.',
              ),
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final tag in [
                  ('whisper', _t('ささやく', 'Whisper'), _t('声をひそめて話します。', 'Speak in a whisper.')),
                  ('emphasis', _t('強調する', 'Emphasize'), _t('選んだ言葉を目立たせます。', 'Emphasize the selected words.')),
                  ('soft', _t('やわらかく', 'Soft'), _t('柔らかく優しい話し方にします。', 'Use a soft, gentle delivery.')),
                  ('fast', _t('早口', 'Fast'), _t('テンポを速くします。', 'Speak faster.')),
                  ('slow', _t('ゆっくり', 'Slow'), _t('テンポを遅くします。', 'Speak more slowly.')),
                  ('stress', _t('アクセント', 'Stress'), _t('選んだ部分を強く際立たせます。', 'Give the selected part stronger stress.')),
                  ('forceful', _t('力強く', 'Forceful'), _t('勢いのある力強い話し方にします。', 'Use a forceful delivery.')),
                ])
                  Tooltip(
                    message: tag.$3,
                    child: ActionChip(
                      label: Text(tag.$2),
                      onPressed: widget.enabled
                          ? () => _wrapSelection(tag.$1)
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _description(
              _t(
                '自由な演技タグも入力できます。例：[calm, measured narration]、[soft breathy giggle]、[pause]。タグはセリフ欄の文章中に直接書き込んでください。',
                'You can also write free-form tags directly in the speech text, e.g. [calm, measured narration], [soft breathy giggle] or [pause].',
              ),
            ),
          ],
        ),
        const Divider(height: 1),
        _section(
          key: const Key('irodoriSamplingOptions'),
          title: _t('話す速さ・長さ・生成回数', 'Speed, length and generation'),
          subtitle: _t(
            '音声の長さと、生成にかける計算量を調整します。',
            'Control speech length and how much computation is used.',
          ),
          expanded: true,
          children: [
            _numberSetting(
              id: 'speed',
              title: _t('話す速さ', 'Speaking speed'),
              controller: _speed,
              description: _t(
                '読み上げる速さです。0.25〜4.0の範囲で調整でき、1.0が標準です。大きくすると速く、小さくするとゆっくり話します。',
                'Controls how quickly the model speaks. The supported range is 0.25–4.0; 1.0 is normal. Higher values speak faster and lower values speak more slowly.',
              ),
              step: 0.05,
              min: 0.25,
              max: 4,
              unit: '×',
            ),
            _numberSetting(
              id: 'steps',
              title: _t('推論ステップ数', 'Generation steps'),
              controller: _steps,
              description: _t(
                '音声を作る計算の反復回数です。標準は40回です。増やすと生成に時間がかかります。音質が必ず向上するわけではないため、まずは40から調整してください。',
                'The number of sampling iterations. The default is 40. More steps take longer and do not guarantee better audio; start with 40.',
              ),
              step: 1,
              min: 1,
              integer: true,
            ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(_t('長さを自動で決める', 'Automatic length')),
                  icon: const Icon(Icons.auto_awesome),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(_t('秒数を指定する', 'Set exact duration')),
                  icon: const Icon(Icons.timer_outlined),
                ),
              ],
              selected: {_fixedSeconds},
              onSelectionChanged: widget.enabled
                  ? (value) {
                      setState(() => _fixedSeconds = value.first);
                      _emit();
                    }
                  : null,
            ),
            if (_fixedSeconds)
              _numberSetting(
                title: _t('発話時間', 'Speech duration'),
                controller: _seconds,
                description: _t(
                  '音声全体の長さを秒で指定します。0.5〜60秒で設定できます。指定した秒数に収めるため、通常の自動予測とは異なる生成になります。',
                  'Set the target length of the complete speech. The supported range is 0.5–60 seconds. The model fits the speech to this duration instead of predicting it.',
                ),
                step: 0.5,
                min: 0.5,
                max: 60,
                unit: _t('秒', 's'),
              )
            else
              _numberSetting(
                title: _t('発話の長さの倍率', 'Speech length multiplier'),
                controller: _durationScale,
                description: _t(
                  'モデルが予測した長さに掛ける倍率です。1.0が標準で、1より大きくすると長め、1より小さくすると短めになります。',
                  'Multiplies the duration predicted by the model. 1.0 is normal; values above 1 make it longer and values below 1 make it shorter.',
                ),
                step: 0.1,
                min: 0,
                minExclusive: true,
                unit: '×',
              ),
            _numberSetting(
              title: _t('乱数シード', 'Random seed'),
              controller: _seed,
              description: _t(
                '空欄なら毎回ランダムです。数値を指定すると、同じ条件で生成結果を比較しやすくなります。指定できる範囲は0〜2⁵³−1です。',
                'Leave blank for a random seed. A fixed value makes it easier to compare generations with the same settings. Supported range: 0 to 2⁵³−1.',
              ),
              step: 1,
              min: 0,
              max: 9007199254740991,
              integer: true,
              optional: true,
            ),
          ],
        ),
        const Divider(height: 1),
        _section(
          key: const Key('irodoriTailOptions'),
          title: _t('音声の終わり方', 'How the speech ends'),
          subtitle: _t(
            '最後の無音を残すか、自動で音声の終わりを検出するかを調整します。',
            'Choose whether to keep the tail or let the model detect the end of speech.',
          ),
          children: [
            _switchSetting(
              title: _t('最後の無音部分も残す', 'Keep the full ending'),
              description: _t(
                'オンにすると、音声が静かになった後の末尾部分も含めて保存します。余韻や間を残したい場合に使います。',
                'Keeps the complete generated tail, including silence after the voice fades. Useful when you want to preserve pauses and atmosphere.',
              ),
              value: _keepTail,
              onChanged: (value) {
                setState(() {
                  _keepTail = value;
                  if (value) {
                    _tailWindow.text = '20';
                    _tailStd.text = '0.05';
                    _tailMean.text = '0.1';
                  }
                });
                _emit();
              },
            ),
            _numberSetting(
              title: _t('末尾の無音を調べる幅', 'Silence detection window'),
              controller: _tailWindow,
              description: _t(
                '音声の終わりを判定するために調べるフレーム数です。標準は20です。大きくすると、より長い範囲を見て終わりを判断します。',
                'Number of frames examined when detecting the end of speech. The default is 20; larger values examine a longer section.',
              ),
              step: 1,
              min: 1,
              integer: true,
              enabled: !_keepTail,
            ),
            _numberSetting(
              title: _t('波形のばらつきの基準', 'Waveform variation threshold'),
              controller: _tailStd,
              description: _t(
                '末尾の音声がどれくらい静かなら無音とみなすかの基準です。標準は0.05です。低くすると、より静かな状態になるまで音声を残します。',
                'Controls how little the waveform must vary before the tail is considered silent. The default is 0.05; lower values wait for quieter audio.',
              ),
              step: 0.01,
              min: 0,
              minExclusive: true,
              enabled: !_keepTail,
            ),
            _numberSetting(
              title: _t('平均音量の基準', 'Average amplitude threshold'),
              controller: _tailMean,
              description: _t(
                '末尾の平均的な音量で無音を判定します。標準は0.1です。波形のばらつきの基準と合わせて終わりを検出します。',
                'Uses the average amplitude at the end to detect silence. The default is 0.1 and it works together with the variation threshold.',
              ),
              step: 0.01,
              min: 0,
              minExclusive: true,
              enabled: !_keepTail,
            ),
          ],
        ),
        const Divider(height: 1),
        _section(
          key: const Key('irodoriGuidanceOptions'),
          title: _t('文章・演技指示の反映バランス', 'Balance text and acting guidance'),
          subtitle: _t(
            '文章、声質、話し方、演技タグの反映の強さとタイミングを細かく調整します。',
            'Fine-tune the strength and timing of text, voice, delivery and acting-tag guidance.',
          ),
          children: [_timeAndStrengthControls()],
        ),
        const Divider(height: 1),
        _section(
          key: const Key('irodoriSamplerOptions'),
          title: _t('声の再現・生成方法の詳細', 'Voice reproduction and sampling'),
          subtitle: _t(
            '参照音声の特徴や、音声の作られ方を調整します。通常は初期値のままで構いません。',
            'Fine-tune reference-voice influence and the sampling process. The defaults are suitable for most uses.',
          ),
          children: [
            _choice(
              id: 'speaker_uncond_mode',
              title: _t('声の情報を使わない部分の処理', 'How the unguided voice is handled'),
              description: _t(
                '参照音声の情報を反映しない側の計算方法です。「情報を隠す」は標準の方法、「ノイズに置き換える」は声の情報をノイズに置き換えて計算します。',
                'Chooses how the unguided branch handles speaker information. Mask hides it; Noise replaces it with noise.',
              ),
              value: _speakerUncondMode,
              choices: const ['mask', 'noise'],
              labels: {
                'mask': _t('情報を隠す（標準）', 'Mask (default)'),
                'noise': _t('ノイズに置き換える', 'Replace with noise'),
              },
              onChanged: (value) {
                setState(() => _speakerUncondMode = value);
                _emit();
              },
            ),
            _numberSetting(
              title: _t('サンプリングの偏り', 'Sampling sway'),
              controller: _sway,
              description: _t(
                '生成の各段階をどちらに寄せるかを調整します。0が標準です。マイナス側は生成開始時のノイズ寄り、プラス側は完成した音声寄りになります。',
                'Shifts the sampling steps. 0 is the standard. Negative values gather steps nearer the initial noise; positive values gather them nearer the resulting speech.',
              ),
              step: 0.1,
              min: null,
            ),
            _numberSetting(
              title: _t('最初のノイズ量', 'Initial noise amount'),
              controller: _truncation,
              description: _t(
                '生成開始時のノイズを倍率で調整します。空欄ならIrodori-TTSの標準動作です。特別な理由がない場合は空欄のままにしてください。',
                'Multiplies the noise at the start of generation. Leave blank to use the model default.',
              ),
              step: 0.1,
              min: 0,
              minExclusive: true,
              optional: true,
            ),
            _numberSetting(
              title: _t('時間方向の再調整・係数', 'Temporal rescaling factor'),
              controller: _rescaleK,
              description: _t(
                '時間方向のスコア再調整に使う1つ目の値です。使う場合は、次の「再調整の基準値」と両方を入力してください。',
                'First value for temporal score rescaling. Enter it together with the reference value below.',
              ),
              step: 0.1,
              min: 0,
              minExclusive: true,
              optional: true,
            ),
            _numberSetting(
              title: _t('時間方向の再調整・基準値', 'Temporal rescaling reference'),
              controller: _rescaleSigma,
              description: _t(
                '時間方向のスコア再調整に使う2つ目の値です。係数だけ、または基準値だけでは有効になりません。',
                'Second value for temporal score rescaling. It is only applied when both values are supplied.',
              ),
              step: 0.1,
              min: 0,
              minExclusive: true,
              optional: true,
            ),
            if (_hasRescaleK != _hasRescaleSigma)
              _description(
                _t(
                  '再調整を使う場合は、2つの値を両方入力してください。',
                  'Enter both temporal rescaling values, or leave both blank.',
                ),
              ),
            const Divider(height: 1),
            _numberSetting(
              title: _t('声の情報を反映する強さ', 'Speaker detail strength'),
              controller: _speakerKvScale,
              description: _t(
                '参照音声の細かな特徴をどれくらい強く残すかを調整します。1.0が標準で、大きくすると声の特徴をより強く反映します。',
                'Controls how strongly detailed reference-voice features are preserved. 1.0 is normal; larger values follow the reference more closely.',
              ),
              step: 0.1,
              min: 0,
              minExclusive: true,
              unit: '×',
            ),
            _numberSetting(
              title: _t('声の情報を使い始める位置', 'Speaker detail start'),
              controller: _speakerKvMin,
              description: _t(
                '生成のどの段階から参照音声の細かな情報を使い始めるかを指定します。0.0〜1.0の範囲です。',
                'Sets when detailed reference-voice information begins to be applied. Range: 0.0–1.0.',
              ),
              step: 0.05,
              min: 0,
              max: 1,
            ),
            _numberSetting(
              title: _t('声の情報を反映する層数', 'Speaker detail layers'),
              controller: _speakerKvLayers,
              description: _t(
                '参照音声の特徴を反映する処理層の数です。v5-Smallでは0〜12の範囲で設定できます。',
                'Number of model layers that use detailed reference-voice information. v5-Small supports 0–12.',
              ),
              step: 1,
              min: 0,
              max: 12,
              integer: true,
            ),
          ],
        ),
        const Divider(height: 1),
        _section(
          key: const Key('irodoriContinuationOptions'),
          title: _t('前の音声から続けて話す', 'Continue from an existing recording'),
          subtitle: _t(
            '既存のWAV音声と、その音声で話している文章を渡すと、同じ声・話し方で続きを生成できます。',
            'Provide a WAV recording and its exact transcript to generate the next speech in the same voice and delivery.',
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
                    label: Text(
                      _originalAudio == null
                          ? _t('続き元のWAVを選ぶ', 'Choose source WAV')
                          : _t('別のWAVに変更', 'Change WAV'),
                    ),
                  ),
                  if (_originalAudio != null)
                    IconButton(
                      tooltip: _t('音声を解除', 'Remove source audio'),
                      onPressed: widget.enabled ? _clearOriginalAudio : null,
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
            ),
            if (_originalAudio != null) ...[
              const SizedBox(height: 7),
              Text(
                _originalAudio!.uri.pathSegments.isEmpty
                    ? _originalAudio!.path
                    : _originalAudio!.uri.pathSegments.last,
                style: theme.textTheme.bodySmall,
              ),
              _textField(
                title: _t('選んだ音声の正確な文字起こし', 'Exact transcript of the source WAV'),
                description: _t(
                  'WAVに実際に録音されている言葉を入力してください。要約や言い換えではなく、音声と一致する文章が必要です。入力すると続きの生成が有効になります。',
                  'Enter exactly the words spoken in the WAV, not a summary or paraphrase. The transcript is required to enable continuation.',
                ),
                controller: _originalText,
                hint: _t('音声内で話している文章をそのまま入力', 'Type exactly what is spoken in the recording'),
                maxLines: 3,
              ),
              if (_originalText.text.trim().isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _t(
                      '文字起こしを入力するまで生成できません。',
                      'Enter the transcript before generating.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              _description(
                _t(
                  'この機能はIrodori-TTS v5の機能です。参照音声の最後の最大60秒と文字起こしを使って続きを生成します。',
                  'This is an Irodori-TTS v5 feature. The model uses up to the last 60 seconds of the source audio and its transcript.',
                ),
              ),
            ],
          ],
        ),
        if (!_validInputs)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _t(
                '入力内容を確認してください。数値の範囲、秒数、または再調整の2項目の組み合わせが正しくありません。',
                'Check the entered values. A number may be outside its range, the duration may be invalid, or both rescaling values may be required.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }
}
