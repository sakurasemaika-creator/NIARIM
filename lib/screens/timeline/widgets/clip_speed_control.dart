import 'package:flutter/material.dart';

import '../../../engine/clip_speed.dart';
import '../../../l10n/app_localizations.dart';
import '../../../widgets/icon_notice.dart';
import '../../../widgets/labeled_slider.dart';

/// The speed of a video, audio or read-aloud clip: a logarithmic slider for
/// the usual range (its −/+ step between round speeds), one-tap speeds, and
/// any speed from 0.01× to 100× typed by tapping the value, like every other
/// slider. The clip's end before and after is shown while a speed is chosen.
///
/// [onApply] changes the speed and returns null, or returns why it was not
/// changed (the clip would overlap another, pass the scene's end, or two
/// keyframes would land on one frame); nothing is changed then.
class ClipSpeedControl extends StatefulWidget {
  const ClipSpeedControl({
    super.key,
    required this.rate,
    required this.endFrameAt,
    required this.onApply,
    this.hasSound = false,
    this.onMute,
  });

  /// The clip's current speed.
  final double rate;

  /// The clip's last timeline frame (0-based) at a speed.
  final int Function(double rate) endFrameAt;
  final String? Function(double rate) onApply;

  /// Whether the clip plays sound (a note about high speeds is shown).
  final bool hasSound;

  /// Mutes the clip's sound (its volume to 0), offered with the note.
  final VoidCallback? onMute;

  @override
  State<ClipSpeedControl> createState() => _ClipSpeedControlState();
}

class _ClipSpeedControlState extends State<ClipSpeedControl> {
  /// The speed being dragged on the slider (applied when released).
  double? _dragging;
  String? _problem;

  /// The round speeds −/+ step between on the slider.
  static const List<double> _steps = [
    0.1, 0.25, 0.5, 0.75, 1, 1.25, 1.5, 2, 3, 4, 8, 16, //
  ];

  /// The round speed after [rate] towards slower ([minus]) or faster, or
  /// null at the slider's end. A typed speed beyond the slider steps back
  /// onto it.
  static double? _nextRate(double rate, {required bool minus}) {
    if (minus) {
      for (final step in _steps.reversed) {
        if (step < rate - 1e-9) return step;
      }
    } else {
      for (final step in _steps) {
        if (step > rate + 1e-9) return step;
      }
    }
    return null;
  }

  void _apply(double rate) {
    if (rate == widget.rate) {
      setState(() => _problem = null);
      return;
    }
    final problem = widget.onApply(rate);
    setState(() => _problem = problem);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final shown = _dragging ?? widget.rate;
    final before = widget.endFrameAt(widget.rate);
    final after = widget.endFrameAt(shown);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledSlider(
          key: const ValueKey('clipSpeedSlider'),
          label: l10n.timelineClipSpeedLabel,
          value: playbackRateToSlider(shown) * 1000,
          min: 0,
          max: 1000,
          valueText: formatPlaybackRate(shown),
          unit: 'x',
          isInt: false,
          // Typed as a speed (0.01×–100×), not as a slider position.
          typedValue: widget.rate,
          typedMin: minPlaybackRate,
          typedMax: maxPlaybackRate,
          onTyped: (rate) => _apply((rate * 100).round() / 100),
          stepFrom: (_, {required minus}) {
            final next = _nextRate(widget.rate, minus: minus);
            return next == null ? null : playbackRateToSlider(next) * 1000;
          },
          stepTooltip: ({required minus}) {
            final next = _nextRate(widget.rate, minus: minus);
            return next == null
                ? (minus ? '−' : '+')
                : formatPlaybackRate(next);
          },
          onChanged: (position) =>
              setState(() => _dragging = sliderToPlaybackRate(position / 1000)),
          onChangeEnd: (position) {
            final rate = sliderToPlaybackRate(position / 1000);
            setState(() => _dragging = null);
            _apply(rate);
          },
        ),
        if (after != before)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              l10n.timelineClipSpeedEndPreview(before + 1, after + 1),
              key: const ValueKey('clipSpeedEndPreview'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final rate in quickPlaybackRates)
              ChoiceChip(
                key: ValueKey('clipSpeedQuick$rate'),
                label: Text(formatPlaybackRate(rate)),
                selected: rate == widget.rate,
                showCheckmark: false,
                onSelected: (_) => _apply(rate),
              ),
          ],
        ),
        if (_problem != null) ...[
          const SizedBox(height: 8),
          IconNotice(
            _problem!,
            key: const ValueKey('clipSpeedProblem'),
            icon: Icons.info_outline,
            liveRegion: true,
          ),
        ],
        if (widget.hasSound && shown > 2) ...[
          const SizedBox(height: 8),
          IconNotice(
            l10n.timelineClipSpeedSoundNote,
            icon: Icons.volume_down_outlined,
          ),
          if (widget.onMute case final mute?)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const ValueKey('clipSpeedMute'),
                icon: const Icon(Icons.volume_off_outlined, size: 18),
                label: Text(l10n.timelineClipSpeedMute),
                onPressed: mute,
              ),
            ),
        ],
      ],
    );
  }
}
