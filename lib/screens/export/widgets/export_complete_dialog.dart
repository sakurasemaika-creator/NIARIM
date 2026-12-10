import 'dart:io';

import 'package:flutter/material.dart';

import '../../../widgets/action_beside_or_below.dart';
import '../../../widgets/icon_notice.dart';
import '../../../l10n/app_localizations.dart';
import '../../../widgets/export_share_feedback.dart';

/// Where the export complete dialog leads. Null (the dialog's ×, Esc, the
/// back button): it closes and the export screen stays.
enum ExportDestination {
  works,
  projects,
  timeline,

  /// The export screen, back at its settings to export another one.
  again,

  /// Back to the Work Plaza post screen with this video.
  post,

  /// Open the Work Plaza post screen with this video already chosen
  /// (the normal export route, not opened from the post screen).
  postToPlaza,
}

class ExportCompleteDialog extends StatefulWidget {
  const ExportCompleteDialog({
    super.key,
    required this.file,
    required this.frames,
    this.soundsLeftOut = 0,
    this.videosLeftOut = 0,
    this.forPost = false,
  });

  final File file;
  final int frames;

  /// Sounds of the timeline that could not be put in the video.
  final int soundsLeftOut;

  /// Video materials whose frames could not be drawn in the export.
  final int videosLeftOut;

  /// Opened from the Work Plaza post screen: the main action takes this
  /// video back to it, and the actions that leave for the home screen or the
  /// timeline (which would drop the post being written) are not offered.
  final bool forPost;

  @override
  State<ExportCompleteDialog> createState() => _ExportCompleteDialogState();
}

class _ExportCompleteDialogState extends State<ExportCompleteDialog> {
  final _noticeKey = GlobalKey();
  bool _sharing = false;
  Object? _error;

  Future<void> _share(BuildContext origin) async {
    if (_sharing) return;
    setState(() {
      _sharing = true;
      _error = null;
    });
    final error = await shareExportedFileCatching(origin, widget.file);
    if (!mounted) return;
    setState(() {
      _sharing = false;
      _error = error;
    });
    if (error != null) revealExportShareNotice(_noticeKey);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      insetPadding: MediaQuery.sizeOf(context).height < 360
          ? const EdgeInsets.symmetric(horizontal: 24, vertical: 12)
          : null,
      // The × closes the dialog (the export screen stays). It is at the end
      // of the title row (AlertDialog.icon would centre the title); where a
      // word of the title would not fit beside it (Spanish at 320px with
      // twice the text size), it goes above the title instead of breaking
      // the word.
      title: ActionBesideOrBelow(
        gap: 4,
        spacing: 0,
        actionAboveAtEnd: true,
        text: Text(l10n.exportCompleteTitle),
        action: IconButton(
          key: const ValueKey('exportCompleteClose'),
          tooltip: l10n.commonClose,
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close),
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 書き出し完了の特別な瞬間：差し色の丸に白いチェックを、少し
          // 弾むように出す（新しい素材は使わず、既存の色とアイコンだけの
          // 変化）。OSの「動きを減らす」設定ではアニメーションせず、
          // 最終の大きさで出す。
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.7, end: 1.0),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 350),
              curve: Curves.easeOutBack,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Container(
                key: const ValueKey('exportCompleteCelebration'),
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check,
                  size: 40,
                  color: theme.colorScheme.onPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(l10n.exportCompleteFramesBody(widget.frames)),
          if (widget.soundsLeftOut > 0) ...[
            const SizedBox(height: 8),
            IconNotice.caution(
              l10n.exportSoundsLeftOut(widget.soundsLeftOut),
              icon: Icons.volume_off_outlined,
              liveRegion: true,
            ),
          ],
          if (widget.videosLeftOut > 0) ...[
            const SizedBox(height: 8),
            IconNotice(
              l10n.exportVideosLeftOut(widget.videosLeftOut),
              icon: Icons.videocam_off_outlined,
              liveRegion: true,
            ),
          ],
          const SizedBox(height: 12),
          // ファイル名はダイアログの面のまま細い線で囲む（以前は灰色の
          // 塗りの箱で、ダイアログの中にもう1段の面ができていた）。
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: .6),
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(
                    Icons.movie_outlined,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SelectableText(
                      widget.file.uri.pathSegments.last,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(l10n.exportSaveLocationHint, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          Builder(
            builder: (origin) => FilledButton.tonalIcon(
              onPressed: _sharing ? null : () => _share(origin),
              icon: const Icon(Icons.share_outlined),
              label: Text(l10n.commonShare),
            ),
          ),
          // 通常の書き出しからも、そのまま広場へ投稿できる（以前は作品一覧
          // か広場の投稿画面から選び直す必要があった）。GIF・静止画は
          // YouTubeに上げられないので出さない。
          if (!widget.forPost &&
              const {
                'mp4',
                'webm',
                'avi',
              }.contains(widget.file.path.split('.').last.toLowerCase())) ...[
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              key: const ValueKey('exportCompletePostToPlaza'),
              onPressed: () =>
                  Navigator.pop(context, ExportDestination.postToPlaza),
              icon: const Icon(Icons.send_outlined),
              label: Text(l10n.exportPostToPlaza, textAlign: TextAlign.center),
            ),
          ],
          if (_error case final error?) ...[
            const SizedBox(height: 8),
            ExportShareNotice(
              key: _noticeKey,
              message: exportShareFailureText(l10n, error),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              if (!widget.forPost) ...[
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.onSurfaceVariant,
                  ),
                  onPressed: () =>
                      Navigator.pop(context, ExportDestination.projects),
                  child: Text(l10n.exportBackToProjectsButton),
                ),
                // The export screen opens from the timeline.
                TextButton(
                  key: const ValueKey('exportCompleteTimeline'),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.onSurfaceVariant,
                  ),
                  onPressed: () =>
                      Navigator.pop(context, ExportDestination.timeline),
                  child: Text(l10n.exportBackToTimelineButton),
                ),
              ],
              TextButton(
                key: const ValueKey('exportCompleteAgain'),
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.onSurfaceVariant,
                ),
                onPressed: () =>
                    Navigator.pop(context, ExportDestination.again),
                child: Text(l10n.exportAnotherButton),
              ),
            ],
          ),
        ],
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      actions: [
        SizedBox(
          width: double.infinity,
          child: widget.forPost
              ? FilledButton.icon(
                  key: const ValueKey('exportCompleteUseForPost'),
                  onPressed: () =>
                      Navigator.pop(context, ExportDestination.post),
                  icon: const Icon(Icons.send_outlined),
                  label: Text(
                    l10n.exportUseForPost,
                    textAlign: TextAlign.center,
                  ),
                )
              : FilledButton.icon(
                  onPressed: () =>
                      Navigator.pop(context, ExportDestination.works),
                  icon: const Icon(Icons.video_library_outlined),
                  label: Text(
                    l10n.exportOpenWorks,
                    textAlign: TextAlign.center,
                  ),
                ),
        ),
      ],
    );
  }
}
