import 'dart:io';

import 'package:flutter/material.dart' hide MaterialType;
import 'package:provider/provider.dart';

import '../../config/signal_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/material_asset.dart';
import '../../services/material_service.dart';
import '../../services/project_service.dart';
import '../../utils/file_size_label.dart';
import '../../widgets/responsive.dart';
import '../../widgets/fallback_back_button.dart';
import '../../widgets/help_button.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/empty_state_placeholder.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/menu_card.dart';

/// 素材一覧画面。
/// サムネイル・種類アイコン・ファイル名・容量等を一覧表示し、
/// 使用中でない素材の個別削除・一括削除・不足素材の検出を行う。
class MaterialListScreen extends StatefulWidget {
  final String projectId;
  const MaterialListScreen({super.key, required this.projectId});

  @override
  State<MaterialListScreen> createState() => _MaterialListScreenState();
}

class _MaterialListScreenState extends State<MaterialListScreen> {
  List<MaterialAsset> _missing = const [];

  /// 素材IDごとの実ファイルパス解決結果。
  ///
  /// build()の中で`pathOf()`を呼ぶと、再ビルドのたびに新しいFutureが作られて
  /// FutureBuilderが待機状態へ戻るため、一覧をスクロールしたり他の状態を
  /// 更新したりするだけでサムネイルが消えて出直す（＋ディスクアクセスも
  /// その都度やり直す）。IDごとに1回だけ解決してこの表に持つ。
  final Map<String, Future<String?>> _pathFutures = {};
  bool _checkedMissing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_checkedMissing) {
      _checkedMissing = true;
      _detectMissing();
    }
  }

  Future<void> _detectMissing() async {
    final materials = context.read<MaterialService>();
    final projectId = widget.projectId;
    final missing = await materials.detectMissing(projectId);
    if (mounted) setState(() => _missing = missing);
    await materials.fillMissingMetadata(projectId);
  }

  bool _isUsed(String materialId) => context
      .read<ProjectService>()
      .isMaterialUsed(widget.projectId, materialId);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final materials = context.watch<MaterialService>().materialsOf(
      widget.projectId,
    );
    final scheme = Theme.of(context).colorScheme;
    final unusedCount = materials.where((m) => !_isUsed(m.id)).length;

    return Scaffold(
      appBar: AppBar(
        // 履歴が無いとき（直接開いたとき）はプロジェクトへ戻れるようにする。
        leading: FallbackBackButton(
          fallbackPath: '/project/${widget.projectId}',
        ),
        title: FitOrHideTitle(l10n.materialListTitle),
        actions: [
          const HelpButton(topic: '素材一覧'),
          if (unusedCount > 0)
            _removeUnusedAction(
              context,
              l10n.materialRemoveUnused(unusedCount),
            ),
        ],
      ),
      body: desktopCentered(
        context,
        materials.isEmpty
            ? EmptyStatePlaceholder(
                icon: Icons.perm_media_outlined,
                title: l10n.materialEmptyTitle,
                hint: l10n.materialEmptyHint,
              )
            : ListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: materials.length,
                itemBuilder: (context, index) {
                  final m = materials[index];
                  final used = _isUsed(m.id);
                  final isMissing = _missing.any((e) => e.id == m.id);
                  return MenuCard(
                    child: ListTile(
                      contentPadding: const EdgeInsetsDirectional.fromSTEB(
                        12,
                        0,
                        8,
                        0,
                      ),
                      horizontalTitleGap: 12,
                      leading: _thumbnail(m, scheme),
                      title: Text(
                        m.originalFileName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      // ファイルが見つからない素材には警告アイコンを添える
                      // （アプリ内では絵文字を使わず必ずアイコンで表す）。
                      subtitle: Row(
                        children: [
                          if (isMissing) ...[
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 13,
                              color: scheme.onSurface,
                            ),
                            const SizedBox(width: 3),
                          ],
                          Expanded(
                            child: Text(
                              [
                                m.id,
                                _formatSize(m.sizeBytes),
                                if (m.width != null && m.height != null)
                                  '${m.width}×${m.height}',
                                if (m.duration != null)
                                  _formatDuration(m.duration!),
                                _formatDate(m.addedAt),
                                used
                                    ? l10n.materialUsedLabel
                                    : l10n.materialUnusedLabel,
                                if (isMissing) l10n.materialMissingLabel,
                              ].join(l10n.commonMetaSeparator),
                              style: TextStyle(
                                fontSize: 11,
                                color: isMissing
                                    ? scheme.onSurface
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      trailing: IconButton(
                        icon: Icon(
                          used ? Icons.lock_outline : Icons.delete_outline,
                          color: used ? scheme.onSurfaceVariant : null,
                        ),
                        tooltip: used
                            ? l10n.materialDeleteTooltipUsed
                            : l10n.commonDelete,
                        onPressed: used
                            ? () => ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(l10n.materialDeleteTooltipUsed),
                                ),
                              )
                            : () => _confirmRemoveOne(m),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget _removeUnusedAction(BuildContext context, String label) {
    final media = MediaQuery.of(context);
    final theme = Theme.of(context);
    final text = TextPainter(
      text: TextSpan(
        text: label,
        style:
            theme.textButtonTheme.style?.textStyle?.resolve({}) ??
            theme.textTheme.labelLarge,
      ),
      textDirection: Directionality.of(context),
      textScaler: media.textScaler,
      locale: Localizations.localeOf(context),
      maxLines: 1,
    )..layout();
    // Leave room for the back button, Help, and the page title.
    final actionWidth =
        media.size.width -
        media.padding.horizontal -
        kToolbarHeight -
        kMinInteractiveDimension -
        112;
    final showLabel = text.width.ceil() + 32 <= actionWidth;
    text.dispose();

    return showLabel
        ? TextButton(onPressed: _confirmRemoveUnused, child: Text(label))
        : IconButton(
            tooltip: label,
            onPressed: _confirmRemoveUnused,
            icon: const Icon(Icons.delete_sweep_outlined),
          );
  }

  Widget _thumbnail(MaterialAsset m, ColorScheme scheme) {
    final future = _pathFutures.putIfAbsent(
      m.id,
      () => context.read<MaterialService>().pathOf(widget.projectId, m.id),
    );
    return FutureBuilder<String?>(
      future: future,
      builder: (context, snapshot) {
        // pathOf()は実ファイルが無ければnullを返すので、ここで
        // existsSync()を重ねて呼ぶ必要は無い（行ごとにUIスレッドで
        // ディスクを叩くことになる）。
        final path = snapshot.data;
        if (m.type == MaterialType.image && path != null) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              File(path),
              width: 48,
              height: 48,
              fit: BoxFit.cover,
              // 壊れた画像素材では例外の文（Exception: Invalid image
              // data）をそのまま出さず、種類のアイコンに替える。
              errorBuilder: (_, _, _) => _typeIcon(m.type, scheme),
              // 素材の元画像は原寸のまま保存されている。48px表示のために
              // 原寸でデコードして画像キャッシュへ載せない。
              cacheWidth: (48 * MediaQuery.devicePixelRatioOf(context)).round(),
            ),
          );
        }
        return _typeIcon(m.type, scheme);
      },
    );
  }

  Widget _typeIcon(MaterialType type, ColorScheme scheme) {
    final icon = switch (type) {
      MaterialType.image => Icons.image_outlined,
      MaterialType.video => Icons.videocam_outlined,
      MaterialType.audio => Icons.audiotrack_outlined,
    };
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, color: scheme.onSurfaceVariant),
    );
  }

  String _formatSize(int bytes) =>
      fileSizeLabel(AppLocalizations.of(context)!, bytes);

  String _formatDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  // 素材は追加後に編集する手段がないため、追加日時＝最終更新日時として
  // 表示する（「詳細表示」の「最終更新日時」欄に使用）。
  String _formatDate(DateTime d) =>
      '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';

  void _confirmRemoveOne(MaterialAsset m) {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(l10n.materialRemoveOneConfirmTitle),
        content: Text(m.originalFileName),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: warningFilledButtonStyle(ctx),
            onPressed: () async {
              await context.read<MaterialService>().removeMaterial(
                projectId: widget.projectId,
                materialId: m.id,
                isUsed: _isUsed,
              );
              _pathFutures.remove(m.id);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
  }

  void _confirmRemoveUnused() {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(l10n.materialRemoveUnusedConfirmTitle),
        content: messageText(l10n.materialRemoveUnusedConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: warningFilledButtonStyle(ctx),
            onPressed: () async {
              final removed = await context
                  .read<MaterialService>()
                  .removeUnused(projectId: widget.projectId, isUsed: _isUsed);
              _pathFutures.clear();
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(l10n.materialRemovedSnackbar(removed)),
                  ),
                );
              }
            },
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
  }
}
