import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

Future<void> showIrodoriVoiceTutorialDialog(
  BuildContext context, {
  required VoidCallback onCopyScript,
  required VoidCallback onStartRecording,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _IrodoriVoiceTutorialDialog(
      onCopyScript: onCopyScript,
      onStartRecording: onStartRecording,
    ),
  );
}

class _IrodoriVoiceTutorialDialog extends StatefulWidget {
  const _IrodoriVoiceTutorialDialog({
    required this.onCopyScript,
    required this.onStartRecording,
  });

  final VoidCallback onCopyScript;
  final VoidCallback onStartRecording;

  @override
  State<_IrodoriVoiceTutorialDialog> createState() =>
      _IrodoriVoiceTutorialDialogState();
}

class _IrodoriVoiceTutorialDialogState
    extends State<_IrodoriVoiceTutorialDialog> {
  static const _icons = <IconData>[
    Icons.record_voice_over_outlined,
    Icons.volume_off_outlined,
    Icons.mic_none_outlined,
    Icons.subject_outlined,
    Icons.timer_outlined,
  ];

  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    if (page < 0 || page >= 5 || !_controller.hasClients) return;
    _controller.animateToPage(
      page,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final words = MaterialLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final screenSize = MediaQuery.sizeOf(context);
    final width = (screenSize.width - 24).clamp(0.0, 600.0).toDouble();
    final height = (screenSize.height - 64).clamp(320.0, 680.0).toDouble();
    final pages = <String>[
      ...l10n.irodoriTutorialBody.split('\n\n'),
      l10n.irodoriQualityGuide,
    ];

    Widget buildPage(int index) {
      final lines = pages[index].split('\n');
      final heading = lines.first;
      final description = lines.skip(1).join('\n');
      final isScript = index == 3;
      return SingleChildScrollView(
        key: ValueKey('irodoriTutorialPage-$index'),
        padding: const EdgeInsets.fromLTRB(20, 52, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                heading,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Icon(
                  _icons[index],
                  size: 40,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              description,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    height: 1.55,
                  ),
            ),
            if (isScript) ...[
              const SizedBox(height: 16),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: SelectableText(
                    l10n.irodoriReadingScript,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          height: 1.8,
                        ),
                  ),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: widget.onCopyScript,
                  icon: const Icon(Icons.copy_outlined),
                  label: Text(l10n.irodoriCopyScript),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
      constraints: BoxConstraints(maxHeight: height),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: pages.length,
                    onPageChanged: (page) => setState(() => _page = page),
                    itemBuilder: (_, index) => buildPage(index),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        key: const ValueKey('irodoriTutorialPrevious'),
                        tooltip: words.previousPageTooltip,
                        onPressed: _page == 0 ? null : () => _goTo(_page - 1),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      for (var index = 0; index < pages.length; index++)
                        Semantics(
                          selected: index == _page,
                          child: IconButton(
                            constraints: const BoxConstraints.tightFor(
                              width: 30,
                              height: 44,
                            ),
                            padding: EdgeInsets.zero,
                            tooltip: words.pageRowsInfoTitle(
                              index + 1,
                              index + 1,
                              pages.length,
                              false,
                            ),
                            onPressed: () => _goTo(index),
                            icon: Icon(
                              index == _page
                                  ? Icons.circle
                                  : Icons.circle_outlined,
                              size: 9,
                              color: index == _page
                                  ? scheme.primary
                                  : scheme.outline,
                            ),
                          ),
                        ),
                      IconButton(
                        key: const ValueKey('irodoriTutorialNext'),
                        tooltip: words.nextPageTooltip,
                        onPressed: _page == pages.length - 1
                            ? null
                            : () => _goTo(_page + 1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: _page == pages.length - 1
                        ? FilledButton.icon(
                            key: const ValueKey('irodoriTutorialStartRecording'),
                            onPressed: () {
                              Navigator.of(context).pop();
                              widget.onStartRecording();
                            },
                            icon: const Icon(Icons.mic_none),
                            label: Text(l10n.irodoriRecordStart),
                          )
                        : OutlinedButton(
                            onPressed: () => _goTo(_page + 1),
                            child: Text(words.nextPageTooltip),
                          ),
                  ),
                ),
              ],
            ),
            Positioned(
              right: 4,
              top: 4,
              child: IconButton(
                tooltip: words.closeButtonTooltip,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
