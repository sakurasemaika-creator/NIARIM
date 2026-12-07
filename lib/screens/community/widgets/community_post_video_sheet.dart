import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../engine/export_engine.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/project.dart';
import '../../../services/project_service.dart';
import '../../../utils/file_size_label.dart';
import '../../../widgets/drag_handle_bar.dart';
import '../../../widgets/keep_together_text.dart';
import '../../../widgets/scrollable_sheet_body.dart';
import '../../home/widgets/exported_work_thumbnail_dialog.dart';
import '../../home/widgets/folder_thumbnail.dart';

/// 作品広場へ投稿する動画をどこから持ってくるか（所有者の指摘、2026-12-04：
/// 投稿の画面は端末のファイル選択だけで、書き出した作品〔アプリの中の
/// 作品一覧〕を選べず、プロジェクトしか無い人は投稿の仕方が分からなかった）。
sealed class CommunityPostVideoChoice {
  const CommunityPostVideoChoice();
}

/// 作品一覧に書き出した動画。
final class ExportedPostVideo extends CommunityPostVideoChoice {
  const ExportedPostVideo(this.file);

  final File file;
}

/// プロジェクトをこれから動画に書き出す。
final class ExportProjectForPost extends CommunityPostVideoChoice {
  const ExportProjectForPost(this.projectId);

  final String projectId;
}

/// 端末のほかの動画（OSのファイル選択）。
final class DevicePostVideo extends CommunityPostVideoChoice {
  const DevicePostVideo();
}

/// YouTubeに上げられる、作品一覧の書き出した動画の形式（GIF・静止画は
/// 上げられない）。
const kCommunityPostVideoExtensions = {'mp4', 'webm', 'avi'};

bool isCommunityPostVideo(File file) => kCommunityPostVideoExtensions.contains(
  file.path.split('.').last.toLowerCase(),
);

/// 投稿する動画の選び方のシートを開く。作品一覧の動画（新しい順）、
/// プロジェクトを動画に書き出す、端末のほかの動画、の順に並べる。
Future<CommunityPostVideoChoice?> showCommunityPostVideoSheet(
  BuildContext context,
) async {
  final choice = await showModalBottomSheet<Object>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _PostVideoSheet(),
  );
  if (choice is CommunityPostVideoChoice) return choice;
  if (choice == _chooseProject && context.mounted) {
    final projectId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ProjectSheet(),
    );
    if (projectId != null) return ExportProjectForPost(projectId);
  }
  return null;
}

const _chooseProject = #chooseProject;

class _PostVideoSheet extends StatefulWidget {
  const _PostVideoSheet();

  @override
  State<_PostVideoSheet> createState() => _PostVideoSheetState();
}

class _PostVideoSheetState extends State<_PostVideoSheet> {
  late final Future<ExportedFileListing> _listing =
      ExportEngine.listExportedFileMetadata();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return ScrollableSheetBody(
      child: Column(
        key: const Key('communityPostVideoSheet'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const DragHandleBar(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              l10n.communityPostChooseVideoTitle,
              style: theme.textTheme.titleMedium,
            ),
          ),
          _SheetHeading(l10n.communityPostExportedVideosHeading),
          FutureBuilder<ExportedFileListing>(
            future: _listing,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                // 一覧はすぐ読めるので、回る印は出さずに場所だけ取る。
                return const SizedBox(height: 72);
              }
              final listing = snapshot.data;
              final videos = [
                for (final file in listing?.files ?? const <File>[])
                  if (isCommunityPostVideo(file)) file,
              ];
              if (videos.isEmpty) {
                return Padding(
                  key: const Key('communityPostNoExportedVideos'),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: wordsText(
                    context,
                    l10n.communityPostNoExportedVideos,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final file in videos)
                    _ExportedVideoTile(file: file, stat: listing!.stats[file]),
                ],
              );
            },
          ),
          const Divider(height: 16),
          ListTile(
            key: const Key('communityPostExportProject'),
            leading: const _Thumb(child: Icon(Icons.movie_creation_outlined)),
            title: Text(l10n.communityPostExportProject),
            subtitle: Text(l10n.communityPostExportProjectDesc),
            onTap: () => Navigator.pop(context, _chooseProject),
          ),
          ListTile(
            key: const Key('communityPostDeviceVideo'),
            leading: const _Thumb(child: Icon(Icons.folder_open_outlined)),
            title: Text(l10n.communityPostDeviceVideo),
            subtitle: Text(l10n.communityPostDeviceVideoDesc),
            onTap: () => Navigator.pop(context, const DevicePostVideo()),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _SheetHeading extends StatelessWidget {
  const _SheetHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 4),
        child: Text(
          text,
          style: theme.textTheme.labelLarge?.copyWith(
            fontSize: 13,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

String _when(BuildContext context, DateTime time) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  return DateFormat.yMd(locale).add_Hm().format(time);
}

class _ExportedVideoTile extends StatelessWidget {
  const _ExportedVideoTile({required this.file, required this.stat});

  final File file;
  final FileStat? stat;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final name = file.uri.pathSegments.last;
    final stat = this.stat;
    return ListTile(
      key: ValueKey('communityPostExportedVideo:${file.path}'),
      leading: _Thumb(
        child: FutureBuilder<Map<String, dynamic>>(
          future: ExportedWorkCoverStore.read(file),
          builder: (context, cover) {
            final path = cover.data?['imagePath'];
            const placeholder = Icon(Icons.movie_outlined);
            if (path is String && path.isNotEmpty) {
              return Image.file(
                File(path),
                fit: BoxFit.contain,
                cacheWidth: _Thumb.decodeWidth(context),
                errorBuilder: (_, _, _) => placeholder,
              );
            }
            return FolderCoverMedia(
              path: file.path,
              cacheWidth: _Thumb.decodeWidth(context),
              placeholder: placeholder,
            );
          },
        ),
      ),
      title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: stat == null
          ? null
          : Text(
              '${_when(context, stat.modified)} · '
              '${fileSizeLabel(l10n, stat.size)}',
            ),
      onTap: () => Navigator.pop(context, ExportedPostVideo(file)),
    );
  }
}

/// 一覧の行の先頭の絵（絵の全体を枠の中に出す）。印だけの行も同じ幅にして、
/// 名前の書き始めをそろえる。
class _Thumb extends StatelessWidget {
  const _Thumb({required this.child});

  static const double extent = 56;

  static int decodeWidth(BuildContext context) =>
      (extent * MediaQuery.devicePixelRatioOf(context)).round();

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: extent,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Center(child: child),
    ),
  );
}

/// 書き出すプロジェクトを選ぶシート（更新の新しい順）。
class _ProjectSheet extends StatelessWidget {
  const _ProjectSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final projects = [...context.watch<ProjectService>().projects]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return ScrollableSheetBody(
      child: Column(
        key: const Key('communityPostProjectSheet'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const DragHandleBar(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              l10n.communityPostChooseProjectTitle,
              style: theme.textTheme.titleMedium,
            ),
          ),
          if (projects.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Text(
                l10n.communityPostNoProjects,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          for (final project in projects) _ProjectTile(project: project),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _ProjectTile extends StatelessWidget {
  const _ProjectTile({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context) {
    final thumbnail = project.thumbnailPath;
    const placeholder = Icon(Icons.movie_outlined);
    return ListTile(
      key: ValueKey('communityPostProject:${project.id}'),
      leading: _Thumb(
        child: thumbnail == null || thumbnail.isEmpty
            ? placeholder
            : Image.file(
                File(thumbnail),
                fit: BoxFit.contain,
                cacheWidth: _Thumb.decodeWidth(context),
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
      title: Text(project.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(_when(context, project.updatedAt)),
      onTap: () => Navigator.pop(context, project.id),
    );
  }
}
