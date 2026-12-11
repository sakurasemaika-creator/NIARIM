import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/community_work_metadata_labels.dart';
import '../../../services/community_service.dart';

/// Reads one non-indexed NIARIM detail row when the work detail is opened.
///
/// The description is shown without a heading, YouTube-style: when it runs
/// past [_collapsedMaxLines] lines it starts folded, and the full text
/// appears only after tapping the read-more button. The production
/// credits are not part of the description; the detail screen shows them
/// in their own row above the tags, with the description below the tags.
class CommunityWorkDescription extends StatefulWidget {
  const CommunityWorkDescription({
    super.key,
    required this.workId,
    this.initiallyExpanded = false,
  });
  final String workId;

  /// 最初から全表示するか（作品詳細の3カラム表示）。単一カラムでは
  /// 従来どおり折りたたんで出す。
  final bool initiallyExpanded;

  /// Test seam: sample works have no backend to read a description from,
  /// so captures inject one here (same pattern as
  /// CommunityYoutubePlayer.debugPlayerBuilder). Null in production.
  static String? Function(String workId)? debugDescriptionBuilder;

  @override
  State<CommunityWorkDescription> createState() =>
      _CommunityWorkDescriptionState();
}

class _CommunityWorkDescriptionState extends State<CommunityWorkDescription> {
  /// Lines kept visible while the description is folded.
  static const _collapsedMaxLines = 3;

  String? _description;
  bool _failed = false;
  late bool _expanded = widget.initiallyExpanded;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant CommunityWorkDescription oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workId != widget.workId) {
      _description = null;
      _failed = false;
      _expanded = widget.initiallyExpanded;
      _load();
    } else if (widget.initiallyExpanded && !oldWidget.initiallyExpanded) {
      // 単一カラムから3カラムへ広がったら全表示にする。
      _expanded = true;
    }
  }

  Future<void> _load() async {
    final requestedId = widget.workId;
    final debugBuilder = CommunityWorkDescription.debugDescriptionBuilder;
    if (debugBuilder != null) {
      if (mounted) {
        setState(() => _description = debugBuilder(requestedId) ?? '');
      }
      return;
    }
    final service = context.read<CommunityService>();
    final api = service.api;
    if (api == null) {
      if (mounted) setState(() => _description = '');
      return;
    }
    try {
      final result = await api.workMetadata(
        requestedId,
        blockedAuthorView: service.opensBlockedAuthorWorkReadOnly(requestedId),
      );
      if (!mounted || widget.workId != requestedId) return;
      setState(() => _description = result['description'] as String? ?? '');
    } catch (_) {
      if (!mounted || widget.workId != requestedId) return;
      setState(() {
        _failed = true;
        _description = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = CommunityWorkMetadataLabels.of(context);
    if (_description == null) {
      return const SizedBox.shrink();
    }
    if (_failed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton(
            onPressed: () {
              setState(() {
                _description = null;
                _failed = false;
              });
              _load();
            },
            child: Text(labels.loadFailed),
          ),
        ],
      );
    }
    if (_description!.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final style = DefaultTextStyle.of(context).style;
          final painter = TextPainter(
            text: TextSpan(text: _description!, style: style),
            textDirection: Directionality.of(context),
            maxLines: _collapsedMaxLines,
          )..layout(maxWidth: constraints.maxWidth);
          final foldable = painter.didExceedMaxLines;
          final showFull = !foldable || _expanded;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showFull)
                SelectableText(_description!)
              else
                Text(
                  _description!,
                  maxLines: _collapsedMaxLines,
                  overflow: TextOverflow.ellipsis,
                ),
              if (foldable)
                TextButton.icon(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 18,
                  ),
                  label: Text(
                    _expanded
                        ? labels.descriptionShowLess
                        : labels.descriptionReadMore,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
