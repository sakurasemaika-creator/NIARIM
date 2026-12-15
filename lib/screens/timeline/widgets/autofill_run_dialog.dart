import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../config/font_fallback.dart';
import '../../../engine/autofill_engine.dart';
import '../../../l10n/app_localizations.dart';
import '../../../utils/line_break.dart' show japaneseKeepParts;
import '../../../widgets/autofill_choice_tile.dart';
import '../../../widgets/keep_together_text.dart';
import '../../../widgets/typing_dialog_inset.dart';

/// A part of a sentence in brackets that holds a number.
final RegExp _bracketed = RegExp(r'[（(][^（）()]*\d[^（）()]*[）)]');

/// Which frames the timeline's auto-fill runs on.
enum AutofillRunScope { currentFrame, currentScene, allScenes, frameRange }

/// How the timeline's auto-fill decides the areas: the classic per-part
/// line-art layers, or 「まとめて塗り分け」 from the combined line art.
enum AutofillRunMethod { traditional, smart }

/// What [AutofillRunDialog] was closed with: the frames, the way to fill,
/// and for [AutofillRunScope.frameRange] the first and last frame of the
/// current scene, numbered from 1 as the timeline shows them.
class AutofillRunChoice {
  const AutofillRunChoice({
    required this.scope,
    required this.mode,
    this.method = AutofillRunMethod.traditional,
    this.firstFrame = 1,
    this.lastFrame = 1,
  });

  final AutofillRunScope scope;
  final AutofillMode mode;
  final AutofillRunMethod method;
  final int firstFrame;
  final int lastFrame;
}

/// The timeline's 自動塗り実行 dialog: how to fill, and which frames. The
/// current frame is chosen first. A range of frames of the current scene is
/// chosen with two number fields, starting from
/// [rememberedRange] (fitted into the scene) or the whole scene.
class AutofillRunDialog extends StatefulWidget {
  const AutofillRunDialog({
    super.key,
    required this.frameCount,
    this.rememberedRange,
    this.initialMethod = AutofillRunMethod.traditional,
  });

  /// The frames the current scene has.
  final int frameCount;

  /// The range last chosen for this project (from 1), or null.
  final (int, int)? rememberedRange;

  /// The method last used for this project.
  final AutofillRunMethod initialMethod;

  @override
  State<AutofillRunDialog> createState() => _AutofillRunDialogState();
}

class _AutofillRunDialogState extends State<AutofillRunDialog> {
  AutofillMode _mode = AutofillMode.repaint;
  late AutofillRunMethod _method = widget.initialMethod;
  AutofillRunScope _scope = AutofillRunScope.currentFrame;
  late int _first;
  late int _last;
  final TextEditingController _firstField = TextEditingController();
  final TextEditingController _lastField = TextEditingController();
  final FocusNode _firstFocus = FocusNode();
  final FocusNode _lastFocus = FocusNode();

  int get _count => math.max(1, widget.frameCount);

  @override
  void initState() {
    super.initState();
    final (first, last) = widget.rememberedRange ?? (1, _count);
    _first = first.clamp(1, _count);
    _last = last.clamp(_first, _count);
    _showRange();
    // Leaving a field takes what was typed, fitted into the scene.
    _firstFocus.addListener(() {
      if (!_firstFocus.hasFocus) _commitFirst();
    });
    _lastFocus.addListener(() {
      if (!_lastFocus.hasFocus) _commitLast();
    });
  }

  @override
  void dispose() {
    _firstField.dispose();
    _lastField.dispose();
    _firstFocus.dispose();
    _lastFocus.dispose();
    super.dispose();
  }

  void _showRange() {
    _firstField.text = '$_first';
    _lastField.text = '$_last';
  }

  /// Takes the first frame typed (kept inside the scene; the last frame
  /// moves with it when it would come before it), and shows it in its field.
  /// The other field is rewritten only when its frame moved, so a number
  /// still being typed there is kept.
  void _commitFirst() {
    if (!mounted) return;
    final typed = int.tryParse(_firstField.text.trim());
    setState(() {
      if (typed != null) {
        _first = typed.clamp(1, _count);
        if (_last < _first) {
          _last = _first;
          _lastField.text = '$_last';
        }
      }
      _firstField.text = '$_first';
    });
  }

  void _commitLast() {
    if (!mounted) return;
    final typed = int.tryParse(_lastField.text.trim());
    setState(() {
      if (typed != null) {
        _last = typed.clamp(1, _count);
        if (_first > _last) {
          _first = _last;
          _firstField.text = '$_first';
        }
      }
      _lastField.text = '$_last';
    });
  }

  void _run() {
    _commitFirst();
    _commitLast();
    Navigator.of(context).pop(
      AutofillRunChoice(
        scope: _scope,
        mode: _mode,
        method: _method,
        firstFrame: _first,
        lastFrame: _last,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final note = TextStyle(
      fontSize: 11,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return AlertDialog(
      insetPadding: typingDialogInsetPadding(context),
      title: Text(l10n.layerPanelAutofillMethodTitle),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              wordKeptText(context, l10n.layerPanelAutofillNote1, style: note),
              const SizedBox(height: 4),
              wordKeptText(context, l10n.timelineAutofillNote2, style: note),
              const SizedBox(height: 12),
              RadioGroup<AutofillRunMethod>(
                groupValue: _method,
                onChanged: (v) => setState(() => _method = v!),
                child: Column(
                  children: [
                    AutofillChoiceTile<AutofillRunMethod>(
                      value: AutofillRunMethod.smart,
                      title: l10n.smartAutofillMethodTitle,
                      notes: [l10n.smartAutofillMethodHint],
                    ),
                    AutofillChoiceTile<AutofillRunMethod>(
                      value: AutofillRunMethod.traditional,
                      title: l10n.smartAutofillMethodTraditionalTitle,
                      notes: [l10n.smartAutofillMethodTraditionalHint],
                    ),
                  ],
                ),
              ),
              if (_method == AutofillRunMethod.traditional) ...[
                const Divider(),
                RadioGroup<AutofillMode>(
                  groupValue: _mode,
                  onChanged: (v) => setState(() => _mode = v!),
                  child: Column(
                    children: [
                      AutofillChoiceTile<AutofillMode>(
                        value: AutofillMode.repaint,
                        title: l10n.layerPanelAutofillRepaintTitle,
                        notes: [
                          l10n.layerPanelAutofillRepaintHint,
                          l10n.layerPanelAutofillRepaintNote,
                        ],
                      ),
                      AutofillChoiceTile<AutofillMode>(
                        value: AutofillMode.colorUpdate,
                        title: l10n.layerPanelAutofillColorUpdateTitle,
                        notes: [
                          l10n.layerPanelAutofillColorUpdateHint,
                          l10n.layerPanelAutofillColorUpdateNote,
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  l10n.timelineAutofillTargetLabel,
                  style: localizedHeadingStyle(
                    context,
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ),
              RadioGroup<AutofillRunScope>(
                groupValue: _scope,
                onChanged: (v) => setState(() => _scope = v!),
                child: Column(
                  children: [
                    AutofillChoiceTile<AutofillRunScope>(
                      value: AutofillRunScope.currentFrame,
                      title: l10n.timelineAutofillScopeCurrentFrame,
                    ),
                    AutofillChoiceTile<AutofillRunScope>(
                      value: AutofillRunScope.currentScene,
                      title: l10n.timelineAutofillScopeCurrentScene,
                    ),
                    AutofillChoiceTile<AutofillRunScope>(
                      value: AutofillRunScope.allScenes,
                      title: l10n.timelineAutofillScopeAllScenes,
                    ),
                    AutofillChoiceTile<AutofillRunScope>(
                      key: const ValueKey('autofillScopeFrameRange'),
                      value: AutofillRunScope.frameRange,
                      title: l10n.timelineAutofillScopeFrameRange,
                    ),
                  ],
                ),
              ),
              if (_scope == AutofillRunScope.frameRange) _rangeEditor(l10n),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _run,
          child: Text(l10n.layerPanelExecuteButton),
        ),
      ],
    );
  }

  Widget _rangeEditor(AppLocalizations l10n) {
    Widget field(
      String key,
      TextEditingController controller,
      FocusNode focus,
      String label,
      VoidCallback commit,
    ) => TextField(
      key: ValueKey(key),
      controller: controller,
      focusNode: focus,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      decoration: InputDecoration(labelText: label, isDense: true),
      onSubmitted: (_) => commit(),
      // Keep the focus in the field after Enter.
      onEditingComplete: () {},
    );

    final first = field(
      'autofillRangeFirst',
      _firstField,
      _firstFocus,
      l10n.timelineDurationStartLabel,
      _commitFirst,
    );
    final last = field(
      'autofillRangeLast',
      _lastField,
      _lastFocus,
      l10n.timelineDurationEndLabel,
      _commitLast,
    );
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final hint = l10n.timelineAutofillRangeHint(_count);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Side by side where both fields keep room for their names, one
          // above the other where they do not.
          LayoutBuilder(
            builder: (context, constraints) =>
                constraints.maxWidth >= 2 * 110 * scale + 16
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: first),
                      const SizedBox(width: 16),
                      Expanded(child: last),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [first, const SizedBox(height: 8), last],
                  ),
          ),
          const SizedBox(height: 8),
          // The range in brackets ("（1〜48）") is kept on one line.
          messageText(
            hint,
            key: const ValueKey('autofillRangeHint'),
            keep: [
              ?_bracketed.firstMatch(hint)?[0],
              if (Localizations.localeOf(context).languageCode == 'ja')
                ...japaneseKeepParts(hint),
            ],
            keepLineStarts: true,
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
