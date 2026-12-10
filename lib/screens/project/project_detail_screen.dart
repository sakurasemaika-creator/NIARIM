import '../home/widgets/work_folder_move_sheet.dart';

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' hide UndoManager;
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../engine/timeline_frame_renderer.dart';
import '../../engine/undo_manager.dart';
import '../../config/accent_text_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/camera_keyframe.dart';
import '../../models/project.dart';
import '../../services/autofill_preset_service.dart';
import '../../services/export_share_service.dart';
import '../../services/project_service.dart';
import '../../services/save_tree_service.dart';
import '../../services/theme_service.dart';
import '../../widgets/playback_controls.dart';
import '../../widgets/preview_view_mode.dart';
import '../../engine/camera_engine.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/autofill_preset_selection_sheet.dart';
import '../../widgets/dispose_on_unmount.dart';
import '../../widgets/drag_handle_bar.dart';
import '../../widgets/frame_preview_background.dart';
import '../../widgets/label_value_row.dart';
import '../../widgets/moved_to_trash_snack_bar.dart';
import '../../widgets/name_entry_dialog.dart';
import '../../widgets/project_not_found_view.dart';
import '../../widgets/project_autosave_notice.dart';
import '../../widgets/responsive.dart';
import '../../widgets/help_button.dart';
import '../../widgets/fallback_back_button.dart';
import '../../widgets/menu_action_label.dart';
import '../../widgets/project_duplicated_snack_bar.dart';
import '../../widgets/project_trash_dialog.dart';
import '../../utils/folder_persistence.dart';
import '../../utils/duplicate_name.dart';
import '../../utils/file_size_label.dart';
import '../../utils/folder_tree.dart';
import '../../utils/immersive_mode.dart';
import '../../utils/work_time_label.dart';
import '../../utils/making_strings.dart';
import '../../widgets/share_project_file_action.dart';
import '../home/widgets/project_list_widget.dart'
    show niashareKey, showCreateFolderNameDialog;
import '../../widgets/typing_dialog_inset.dart';
import '../../widgets/grouped_sheet.dart';

class ProjectDetailScreen extends StatefulWidget {
  final String projectId;
  const ProjectDetailScreen({super.key, required this.projectId});

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

/// シーンをまたいだ絶対フレーム位置（プレビュー再生用）。
typedef _FlatFrame = ({String sceneId, int frameIndex});

class _ProjectDetailScreenState extends State<ProjectDetailScreen> {
  int _frameIndex = 0;
  bool _isPlaying = false;
  bool _loopPlayback = false;
  bool _rendering = false;
  // 描いている間に別のフレームが選ばれた（早いシーク・再生）。描き終えてから
  // 最新のフレームを描き直す（そのまま捨てると、止めた所と違う絵が残った）。
  bool _renderAgain = false;
  // この画面が一番上に戻ってきたら（キャンバス・タイムライン等から）、
  // 編集された絵を描き直す。
  bool _wasCurrent = true;
  bool _movingToTrash = false;
  // 最後に描いた詳細の画面。自分でゴミ箱へ移して閉じる途中は、一覧から
  // 消えた作品を「見つかりません」と出さずにこの画面のまま閉じる。
  Widget? _lastPage;
  Timer? _timer;
  ui.Image? _previewImage;
  final TimelineFrameRenderer _renderer = TimelineFrameRenderer();
  // プレビュー全画面化：確認・仕上がりチェックに集中できるよう、
  // プレビューと再生コントロールのみを全画面表示する
  // （タイムラインモードのプレビュー全画面化と同等の機能）。
  bool _isPreviewFullscreen = false;
  bool _showFullscreenControls = false;
  final _fullscreenPreviewFocus = FocusNode();
  // プレビューの高さ（作品広場の作品詳細・TLモードと同じつまみで変える）。
  // nullのときは今までどおり内容の幅の16:9（開いたときの見た目は変えない）。
  // 下限は作品広場の200pxではなく120px：あちらの200はYouTubeの再生欄の
  // 下限で、ここの絵にはその下限がなく、枠の角の操作（フレーム数・全画面
  // ボタン）が収まる高さまで小さくできる。
  static const double _minPreviewHeight = 120;
  double? _previewHeight;
  // つまみのドラッグ：つかんだときの高さと、そこからの指の動き。つまみが
  // 指の下に残るよう、タッチスロップぶんを失わない。
  double _previewDragFrom = 0;
  double _previewDragBy = 0;

  @override
  void initState() {
    super.initState();
    // Before anything reads the work (see readTilesNow).
    context.read<ProjectService>().readTilesNow(widget.projectId);
    // 共有ファイルの作成・共有は、この画面を離れても、ホームの一覧から始めても
    // 続く。自分の印ではなく、作品ごとの進行中の状態を見て「共有」を描く。
    ExportShareService.running.addListener(_onShareRunningChanged);
    previewShowsCameraView.addListener(_onPreviewViewChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        settleOpenedWork(
          context,
          widget.projectId,
          saveEntry: 'projectDetail',
          // 新しい自動保存で開いたら、プレビューもその絵で描き直す（以前は
          // 入れ替える前の古い絵のまま残った）。
          onRestored: () {
            if (!mounted) return;
            final ps = context.read<ProjectService>();
            _renderFrame(ps, _flatten(ps));
          },
        );
      }
    });
  }

  void _onShareRunningChanged() {
    if (mounted) setState(() {});
  }

  /// The whole canvas or the camera view was chosen (here or on the
  /// timeline): draw the frame again that way.
  void _onPreviewViewChanged() {
    if (!mounted) return;
    final ps = context.read<ProjectService>();
    setState(() {});
    _renderFrame(ps, _flatten(ps));
  }

  /// What the camera sees at the shown frame, against the whole canvas:
  /// whether it differs, and the camera there.
  ({bool differs, CameraKeyframe? camera}) _cameraViewAt(
    ProjectService ps,
    Project project,
  ) {
    final frames = _flatten(ps);
    final tm = ps.tileManagerOf(widget.projectId);
    if (frames.isEmpty) return (differs: false, camera: null);
    final entry = frames[_frameIndex.clamp(0, frames.length - 1)];
    final keyframes = ps.cameraKeyframesOf(widget.projectId, entry.sceneId);
    return (
      differs: cameraViewDiffers(
        drawingWidth: tm.canvasWidth,
        drawingHeight: tm.canvasHeight,
        outputWidth: project.exportWidth,
        outputHeight: project.exportHeight,
        cameraKeyframes: keyframes,
      ),
      camera: keyframes.isEmpty
          ? null
          : CameraEngine().valueAt(keyframes, entry.frameIndex),
    );
  }

  @override
  void dispose() {
    ExportShareService.running.removeListener(_onShareRunningChanged);
    previewShowsCameraView.removeListener(_onPreviewViewChanged);
    _timer?.cancel();
    if (_isPreviewFullscreen) ImmersiveMode.exitWorkspace();
    _fullscreenPreviewFocus.dispose();
    _previewImage?.dispose();
    super.dispose();
  }

  List<_FlatFrame> _flatten(ProjectService ps) {
    final result = <_FlatFrame>[];
    for (final scene in ps.scenesOf(widget.projectId)) {
      for (int i = 0; i < scene.frames.length; i++) {
        result.add((sceneId: scene.id, frameIndex: i));
      }
    }
    return result;
  }

  Future<void> _renderFrame(ProjectService ps, List<_FlatFrame> flat) async {
    if (flat.isEmpty) return;
    if (_rendering) {
      _renderAgain = true;
      return;
    }
    _rendering = true;
    try {
      do {
        _renderAgain = false;
        // 描いている間にフレームが足された・消された場合も、今の並びで描く。
        final frames = _flatten(ps);
        if (frames.isEmpty) return;
        final entry = frames[_frameIndex.clamp(0, frames.length - 1)];
        final tileManager = ps.tileManagerOf(widget.projectId);
        // 書き出し・タイムラインのプレビューと同じ重なり順とマスク。
        final stacked = ps.stackedLayersOf(
          widget.projectId,
          entry.sceneId,
          entry.frameIndex,
        );
        final project = ps.projects
            .where((p) => p.id == widget.projectId)
            .firstOrNull;
        // タイムラインのプレビューと書き出しと同じ描き方（カメラと演出
        // フィルターも。以前はレイヤーだけを重ね、書き出しと見え方が違った）。
        // 既定はキャンバス全体（書き出す範囲への切り抜きとカメラは無し）、
        // 右下のボタンでカメラの見え方。
        final whole = !previewShowsCameraView.value;
        final img = await _renderer.renderImage(
          TimelineFrameRequest(
            tileManager: tileManager,
            layers: stacked.layers,
            keyOf: (l) => ps.tileKeyFor(
              widget.projectId,
              entry.sceneId,
              entry.frameIndex,
              l.id,
            ),
            frameIndex: entry.frameIndex,
            drawingWidth: tileManager.canvasWidth,
            drawingHeight: tileManager.canvasHeight,
            outputWidth: whole
                ? tileManager.canvasWidth
                : project?.exportWidth ?? tileManager.canvasWidth,
            outputHeight: whole
                ? tileManager.canvasHeight
                : project?.exportHeight ?? tileManager.canvasHeight,
            backgroundColor: project?.backgroundColor ?? 0xFFFFFFFF,
            maskGroups: stacked.maskGroups,
            groups: ps.layerGroupsOf(widget.projectId, entry.sceneId),
            cameraKeyframes: whole
                ? const []
                : ps.cameraKeyframesOf(widget.projectId, entry.sceneId),
            effectFilters: ps.effectFiltersOf(widget.projectId, entry.sceneId),
          ),
        );
        if (!mounted) {
          img.dispose();
          return;
        }
        final old = _previewImage;
        setState(() => _previewImage = img);
        old?.dispose();
      } while (_renderAgain);
    } finally {
      _rendering = false;
    }
  }

  void _seekTo(ProjectService ps, List<_FlatFrame> flat, int index) {
    if (flat.isEmpty) return;
    setState(() => _frameIndex = index.clamp(0, flat.length - 1));
    _renderFrame(ps, flat);
  }

  void _showHistoryFrame(ProjectService projectService, HistoryFrame? target) {
    final flat = _flatten(projectService);
    if (target == null) {
      _seekTo(projectService, flat, _frameIndex);
      return;
    }
    final index = flat.indexOf(target);
    if (index < 0) {
      _seekTo(projectService, flat, _frameIndex);
      return;
    }
    _timer?.cancel();
    setState(() => _isPlaying = false);
    _seekTo(projectService, flat, index);
  }

  void _togglePlay(ProjectService ps, List<_FlatFrame> flat, int fps) {
    if (flat.isEmpty) return;
    if (_isPlaying) {
      _timer?.cancel();
      setState(() => _isPlaying = false);
      return;
    }
    // ループOFFで最終フレームから再生を押した場合は先頭から再開する。
    // 末尾の判定も押したときの並びではなく今の並びで見る（読み込みで
    // 増えた後に押すと、古い並びの末尾と見なして先頭へ戻ってしまった）。
    final current = _flatten(ps);
    if (!_loopPlayback &&
        current.isNotEmpty &&
        _frameIndex >= current.length - 1) {
      _seekTo(ps, current, 0);
    }
    setState(() => _isPlaying = true);
    final safeFps = fps > 0 ? fps : 24;
    final interval = Duration(
      milliseconds: (1000 / safeFps).round().clamp(16, 1000),
    );
    _timer = Timer.periodic(interval, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      // 上に別の画面（キャンバス・タイムライン・メイキング・保存）を開いたら
      // 止める。覆われて見えないプレビューのフレームを描き続け、その画面の
      // 描画と取り合っていた（ダイアログ・シートの下では見えるので止めない）。
      if (!TickerMode.valuesOf(context).enabled) {
        timer.cancel();
        setState(() => _isPlaying = false);
        return;
      }
      // フレーム数は再生開始時に固定しない。シーンの読み込みが遅れて
      // 押したときの並びより増えた場合、押したときの古い並び（61件）の
      // 末尾で止まり、表示の総数（120件）と食い違った。毎回読み直す。
      final frames = _flatten(ps);
      if (frames.isEmpty) {
        timer.cancel();
        setState(() => _isPlaying = false);
        return;
      }
      if (!_loopPlayback && _frameIndex >= frames.length - 1) {
        timer.cancel();
        setState(() => _isPlaying = false);
        return;
      }
      setState(() => _frameIndex = (_frameIndex + 1) % frames.length);
      _renderFrame(ps, frames);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final projectService = context.watch<ProjectService>();
    final project = projectService.projects
        .where((p) => p.id == widget.projectId)
        .firstOrNull;

    if (project == null) {
      final leaving = _movingToTrash ? _lastPage : null;
      if (leaving != null) return leaving;
      // ゴミ箱へ移した作品・古いリンクでも、一覧へ戻る道を出す。
      return const ProjectNotFoundView(
        homeButtonKey: Key('projectDetailNotFoundHome'),
      );
    }

    final history = context.watch<UndoManager?>();
    final canUndo = history?.canUndoFor(project.id) ?? false;
    final canRedo = history?.canRedoFor(project.id) ?? false;

    // この作品の共有ファイルを作成・共有している途中か（どの画面から始めても）。
    final sharing = ExportShareService.isRunning(niashareKey(project.id));
    final flat = _flatten(projectService);
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (isCurrent && !_wasCurrent) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _renderFrame(projectService, flat),
      );
    }
    _wasCurrent = isCurrent;
    if (_previewImage == null && !_rendering) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _renderFrame(projectService, flat),
      );
    }

    if (_isPreviewFullscreen) {
      return _buildFullscreenPreview(projectService, flat, project);
    }

    // プレビューの高さ：内容の幅（desktopCenteredと同じ上限）の16:9が
    // 既定で、つまみで変えた高さがあればそれを使う（最小〜最大に収める）。
    final screenWidth = MediaQuery.sizeOf(context).width;
    final contentWidth =
        math.min(screenWidth, screenWidth >= 1440 ? 880.0 : 720.0) - 32;
    final defaultPreviewHeight = contentWidth * 9 / 16;
    final maxPreviewHeight = _maxPreviewHeight(defaultPreviewHeight);
    final previewHeight = (_previewHeight ?? defaultPreviewHeight).clamp(
      _minPreviewHeight,
      maxPreviewHeight,
    );

    return _lastPage = Scaffold(
      appBar: AppBar(
        // 履歴が無いとき（直接開いたとき）はホームへ戻れるようにする。
        leading: const FallbackBackButton(fallbackPath: '/home'),
        // 長い作品名は「…」で切れるので、押すと全部の名前を出す。
        title: DataTitle(project.name),
        actions: [
          if (history != null && (canUndo || canRedo)) ...[
            IconButton(
              icon: const Icon(Icons.undo),
              tooltip: l10n.commonUndo,
              onPressed: canUndo
                  ? () => _showHistoryFrame(
                      projectService,
                      history.undo(projectId: project.id),
                    )
                  : null,
            ),
            IconButton(
              icon: const Icon(Icons.redo),
              tooltip: l10n.commonRedo,
              onPressed: canRedo
                  ? () => _showHistoryFrame(
                      projectService,
                      history.redo(projectId: project.id),
                    )
                  : null,
            ),
          ],
          const HelpButton(topic: 'プロジェクト詳細画面'),
          PopupMenuButton<String>(
            enabled: !_movingToTrash,
            icon: const Icon(Icons.more_vert),
            onSelected: (action) async {
              switch (action) {
                case 'export':
                  context.push('/export/${widget.projectId}');
                case 'rename':
                  _showRenameDialog(context, project.name);
                case 'duplicate':
                  // 画面の言語の「(コピー)」。複製先のフォルダに同じ名前の
                  // 複製があれば番号を付ける（ホームの複製・貼り付けと同じく、
                  // 数える作品はサービスが渡す）。名前は複製を一覧へ加える
                  // 直前の一覧で決める（素材を写している間にもう一度押しても
                  // 同じ名前にしない）。この画面に残るので、できた複製の名前を
                  // 知らせる（ホームの複製と同じ）。
                  await duplicateProjectWithNotice(
                    context,
                    projectService,
                    widget.projectId,
                    namer: (name, taken) => numberedCopyName(l10n, name, taken),
                  );
                case 'move':
                  _showMoveToFolderDialog(context, projectService);
                case 'materials':
                  context.push('/materials/${widget.projectId}');
                case 'delete':
                  // お気に入り登録中は削除できない。断りは前の断りだけを
                  // 取り下げて出す（続けて押しても積み重ならない。ホームの
                  // メニューと同じ）。
                  if (project.isFavorite) {
                    showTrashRefusedSnackBar(
                      ScaffoldMessenger.of(context),
                      l10n.commonFavoriteDeleteBlocked,
                    );
                  } else {
                    if (_movingToTrash) return;
                    setState(() => _movingToTrash = true);
                    // ホームの一覧と同じく、保存できたらその場で元に戻せる。
                    final messenger = ScaffoldMessenger.of(context);
                    final saved = await runProjectTrashAction(
                      context,
                      () => projectService.deleteProject(widget.projectId),
                    );
                    if (!mounted || !context.mounted) return;
                    if (saved) {
                      showMovedToTrashSnackBar(
                        messenger,
                        l10n,
                        projectService,
                        [widget.projectId],
                      );
                      context.pop();
                    } else {
                      setState(() => _movingToTrash = false);
                    }
                  }
              }
            },
            itemBuilder: (_) => [
              // タイムラインを開かなくても詳細から直接書き出せるようにする
              // （所有者の依頼、2026-12-10）。
              PopupMenuItem(
                value: 'export',
                child: Text(l10n.timelineExportMenuItem),
              ),
              PopupMenuItem(value: 'rename', child: Text(l10n.commonRename)),
              PopupMenuItem(
                value: 'duplicate',
                child: Text(l10n.themeDuplicateAction),
              ),
              PopupMenuItem(value: 'move', child: Text(l10n.folderMoveToTitle)),
              PopupMenuItem(
                value: 'materials',
                child: Text(l10n.materialListTitle),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'delete',
                // メニューの文字色のまま、印のアイコンと文で知らせる。
                child: MenuActionLabel(
                  icon: Icons.delete_outline,
                  label: l10n.projectDetailTrashMenuItem,
                ),
              ),
            ],
          ),
        ],
      ),
      body: desktopCentered(
        context,
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: previewHeight,
                width: double.infinity,
                child: _buildPreviewImage(project, totalFrames: flat.length),
              ),
              _withResizeHandle(
                l10n: l10n,
                previewHeight: previewHeight,
                maxPreviewHeight: maxPreviewHeight,
              ),
              _buildSeekBar(flat),
              // 再生の操作は絵のすぐ下の用紙の上に並べる。以前は帯も枠も無く、
              // 「編集開始」ボタンとの間の16pxの隙間が反応しない余白に
              // 見えたため、再生の操作だけを細い線の枠の容器に入れ、
              // 「編集開始」とは別の操作だと分かるようにする。面は増やさない
              // （灰色の帯を敷くと、絵・情報の面とは別の3つ目の面ができた）。
              // 中央の再生ボタンだけ差し色の円で強調する
              // （タイムライン・作品広場の詳細と同じ共通の部品）。
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).colorScheme.outlineVariant.withValues(alpha: .6),
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: _buildPlaybackBar(projectService, flat, project),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => context.push('/canvas/${widget.projectId}'),
                icon: const Icon(Icons.edit),
                label: Text(l10n.projectDetailStartEditButton),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
              const SizedBox(height: 12),
              // 書き出しの見える入口。以前はタイムラインからしか行けなかった
              // （所有者の依頼、2026-12-10）。
              OutlinedButton.icon(
                key: const Key('projectDetailExportButton'),
                onPressed: () => context.push('/export/${widget.projectId}'),
                icon: const Icon(Icons.movie_outlined),
                label: Text(l10n.timelineExportMenuItem),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
              const SizedBox(height: 16),
              // フォルダ・タグ・お気に入り・共有・ループのクイックアクセス
              _QuickActionsRow(
                key: const Key('projectDetailQuickActions'),
                children: [
                  _QuickAction(
                    icon: Icons.folder_outlined,
                    label: l10n.creativePanelFolderButton,
                    onTap: () =>
                        _showMoveToFolderDialog(context, projectService),
                  ),
                  _QuickAction(
                    icon: Icons.sell_outlined,
                    label: l10n.projectDetailTagsQuickAction,
                    onTap: () =>
                        _showTagsDialog(context, projectService, project),
                  ),
                  _QuickAction(
                    icon: projectService.isFavoriteSaving(project.id)
                        ? Icons.hourglass_empty
                        : project.isFavorite
                        ? Icons.star
                        : Icons.star_border,
                    label: projectService.isFavoriteSaving(project.id)
                        ? l10n.homeTrashWorking
                        : project.isFavorite
                        ? l10n.projectDetailFavoriteRegistered
                        : l10n.projectDetailFavoriteUnregistered,
                    iconColor:
                        projectService.isFavoriteSaving(project.id) ||
                            project.isFavorite
                        ? AccentTextTheme.of(context)
                        : null,
                    onTap: projectService.isFavoriteSaving(project.id)
                        ? null
                        : () async {
                            await runProjectAction(
                              context,
                              () => projectService.setFavorite(
                                project.id,
                                !project.isFavorite,
                              ),
                            );
                          },
                  ),
                  _QuickAction(
                    key: const Key('projectDetailShareAction'),
                    icon: Icons.ios_share,
                    // 作成・共有の途中は、ほかの操作の処理中と同じく
                    // 文言でも分かるようにする。
                    label: sharing
                        ? l10n.homeTrashWorking
                        : l10n.projectDetailShareQuickAction,
                    busy: sharing,
                    onTap: sharing
                        ? null
                        : () =>
                              _createNiashare(context, projectService, project),
                  ),
                  // Keep the loop control directly beside Share.
                  _loopQuickAction(),
                ],
              ),
              // タグも下の情報と同じく、見出しの付いた面に載せる（見出しの
              // 位置・字の大きさを画面の中でそろえる）。
              // すばやい操作の升は名前の下に押せる所の空き（10px）を持つので、
              // すぐ下のまとまりとの間はその分詰めて、見えている間をほかの
              // まとまりの間（24px）にそろえる（24pxのままでは約38px開いた）。
              if (project.tags.isNotEmpty) ...[
                const SizedBox(height: 14),
                GroupedSheet(
                  title: l10n.projectDetailTagsQuickAction,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: project.tags
                            .map(
                              (tag) => Chip(
                                avatar: const Icon(
                                  Icons.sell_outlined,
                                  size: 16,
                                ),
                                label: Text('#$tag'),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ],
                ),
              ],
              SizedBox(height: project.tags.isNotEmpty ? 24 : 14),
              // 保存と自動塗りは、この作品の設定へ進む行として1枚の面に
              // まとめる（以前は全幅の枠のボタンが2つ縦に並び、主な操作の
              // 「編集開始」と同じ重さに見えた）。ボタンの文言は、パフォー
              // マンス設定で選んでいるセーブ方式（セーブツリー／セーブスロット）
              // に合わせて切り替える（押した先の画面の題と食い違わないように）。
              Builder(
                builder: (context) {
                  final isTreeMode = context
                      .watch<SaveTreeService>()
                      .isTreeMode;
                  return GroupedSheet(
                    children: [
                      SheetRow(
                        key: const Key('projectDetailSaveRow'),
                        icon: isTreeMode
                            ? Icons.account_tree_outlined
                            : Icons.save_outlined,
                        title: isTreeMode
                            ? l10n.saveTreeScreenTitleTree
                            : l10n.saveTreeScreenTitleSlot,
                        onTap: () => context.push(
                          '/save-tree/${widget.projectId}?entry=projectDetail',
                        ),
                      ),
                      // このプロジェクトで使う自動塗りプリセットの選択。
                      // プリセットは増えていくため、プロジェクト設定内でも
                      // 選び直せるようにする。
                      SheetRow(
                        key: const Key('projectDetailAutofillRow'),
                        icon: Icons.auto_fix_high_outlined,
                        title: project.enabledAutofillPresetIds == null
                            ? l10n.autofillPresetSelectionButton
                            : l10n.autofillPresetSelectionCountLabel(
                                project.enabledAutofillPresetIds!.length,
                              ),
                        onTap: () => _showPresetSelection(
                          context,
                          projectService,
                          project,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              // メイキングは記録の入切と、その下に記録を再生する行（再生の画面
              // から書き出せる）。いつも使う操作ではないので、編集の操作より
              // 下に置く（所有者の指定、2026-11-27）。
              GroupedSheet(
                key: const Key('projectDetailMakingSheet'),
                title: MakingStrings.makingTitle(context),
                children: [
                  SheetSwitchRow(
                    tileKey: const Key('projectDetailMakingEnabled'),
                    title: MakingStrings.recordProject(context),
                    subtitle: MakingStrings.recordProjectHint(context),
                    value: project.makingEnabled,
                    onChanged: (value) =>
                        projectService.setMakingEnabled(project.id, value),
                  ),
                  // 記録を切っている間は押せない（所有者の指定、2026-11-27）。
                  SheetRow(
                    key: const Key('projectDetailPlayMaking'),
                    icon: Icons.play_circle_outline,
                    title: MakingStrings.playMaking(context),
                    enabled: project.makingEnabled,
                    onTap: () =>
                        context.push('/making/${widget.projectId}?play=1'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              // 作品の情報は項目ごとに細い線で区切った1枚の面に並べる。
              GroupedSheet(
                key: const Key('projectDetailInfoSheet'),
                title: l10n.projectDetailInfoSectionTitle,
                children: [
                  _infoRow('FPS', '${project.fps}'),
                  _infoRow(
                    l10n.projectDetailInfoExportSize,
                    '${project.exportWidth}×${project.exportHeight}',
                  ),
                  if (project.hasExtendedDrawingArea)
                    _infoRow(
                      l10n.projectDetailInfoDrawingArea,
                      l10n.projectDetailInfoDrawingAreaValue(
                        '${project.drawingWidth}×${project.drawingHeight}',
                        l10n.newProjectScaleValue(
                          project.drawingAreaScale.toStringAsFixed(1),
                        ),
                      ),
                    ),
                  // 実際のコマの数（全シーン）。Project.totalFramesは
                  // fps×秒（秒は切り上げ）で、コマの数と違った。
                  _infoRow(l10n.projectDetailInfoTotalFrames, '${flat.length}'),
                  _infoRow(
                    l10n.projectDetailInfoWorkTime,
                    workTimeLabel(l10n, project.totalWorkSeconds),
                  ),
                  _infoRow(
                    l10n.projectDetailInfoLastSaved,
                    _formatDateTime(l10n, project.updatedAt),
                    when: project.updatedAt,
                  ),
                  _infoRow(
                    l10n.projectDetailInfoSize,
                    _formatSize(project.sizeBytes),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _setPreviewFullscreen(bool fullscreen) {
    setState(() {
      _isPreviewFullscreen = fullscreen;
      _showFullscreenControls = false;
    });
    if (fullscreen) {
      ImmersiveMode.enterFullscreenPreview();
    } else {
      ImmersiveMode.exitWorkspace();
    }
  }

  void _toggleFullscreenControls() {
    setState(() => _showFullscreenControls = !_showFullscreenControls);
    if (!_showFullscreenControls) _fullscreenPreviewFocus.requestFocus();
  }

  Widget _buildFullscreenPreview(
    ProjectService projectService,
    List<_FlatFrame> flat,
    Project project,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final menuColor = theme.colorScheme.surface.withValues(alpha: .94);
    void exitFullscreen() => _setPreviewFullscreen(false);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) exitFullscreen();
      },
      child: Scaffold(
        body: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): exitFullscreen,
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 208;
              return Stack(
                fit: StackFit.expand,
                children: [
                  FocusableActionDetector(
                    focusNode: _fullscreenPreviewFocus,
                    autofocus: true,
                    actions: {
                      ActivateIntent: CallbackAction<ActivateIntent>(
                        onInvoke: (_) {
                          _toggleFullscreenControls();
                          return null;
                        },
                      ),
                    },
                    child: Semantics(
                      button: true,
                      label: _showFullscreenControls
                          ? l10n.projectDetailHidePlaybackControls
                          : l10n.projectDetailShowPlaybackControls,
                      child: GestureDetector(
                        key: const Key('projectDetailFullscreenImage'),
                        behavior: HitTestBehavior.opaque,
                        onTap: _toggleFullscreenControls,
                        child: _buildPreviewImage(
                          project,
                          totalFrames: flat.length,
                          fullscreen: true,
                        ),
                      ),
                    ),
                  ),
                  if (_showFullscreenControls) ...[
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: Material(
                        color: menuColor,
                        child: SafeArea(
                          bottom: false,
                          child: Row(
                            children: [
                              IconButton(
                                key: const Key('projectDetailFullscreenExit'),
                                icon: const Icon(Icons.fullscreen_exit),
                                tooltip:
                                    l10n.projectDetailFullscreenCloseTooltip,
                                onPressed: exitFullscreen,
                              ),
                              _buildFullscreenLoopButton(),
                              if (compact) ...[
                                const Spacer(),
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    end: 8,
                                  ),
                                  child: _buildFrameCounter(flat.length),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Material(
                        color: menuColor,
                        child: SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (!compact)
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                      start: 8,
                                      top: 6,
                                    ),
                                    child: Align(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: _buildFrameCounter(flat.length),
                                    ),
                                  ),
                                SizedBox(
                                  height: compact ? 32 : 40,
                                  child: _buildSeekBar(flat),
                                ),
                                SizedBox(
                                  key: const Key(
                                    'projectDetailFullscreenTransport',
                                  ),
                                  height: 48,
                                  child: _buildPlaybackBar(
                                    projectService,
                                    flat,
                                    project,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFrameCounter(int totalFrames) {
    final theme = context.watch<ThemeService>().current;
    final frame = totalFrames == 0
        ? 0
        : _frameIndex.clamp(0, totalFrames - 1) + 1;
    // 全画面の上下の帯に出すフレーム数。プレビューの左下のもの
    // （PreviewFrameCountBadge）と同じ丸い端の形。
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: theme.menuBgColor.withValues(alpha: .85),
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          '$frame/$totalFrames',
          key: const Key('projectDetailFrameCounter'),
          style: TextStyle(
            color: theme.menuTextColor,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  /// プレビューを伸ばせる高さ：今の16:9の高さか画面の高さの55%
  /// （500pxまで）の大きい方。55%は作品広場の作品詳細と同じ決め方。
  /// 16:9の高さの方が大きいとき（横画面など）はそれを上限にする
  /// （開いたときの見た目を変えない）。
  double _maxPreviewHeight(double defaultHeight) {
    final screen = MediaQuery.sizeOf(context);
    return math.max(
      defaultHeight,
      (screen.height * 0.55).clamp(_minPreviewHeight, 500.0),
    );
  }

  /// プレビューの下のつまみ（プレビューの高さを変える）。見た目の空きは
  /// 上下8px（アプリ共通の[DragHandleBar]）にし、つかめる所は下へ広げて
  /// 48px取る（作品広場の作品詳細と同じ）。つまみの下はシークバーで押す
  /// 所があるため、つまみの下の28pxは空きにして重ねない（作品広場では
  /// そこが押しても何も起きないタイトルだった）。
  Widget _withResizeHandle({
    required AppLocalizations l10n,
    required double previewHeight,
    required double maxPreviewHeight,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: DragHandleBar(gap: DragHandleBar.resizeGap),
            ),
            SizedBox(height: 28),
          ],
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 48,
          child: Semantics(
            label: l10n.communityFloatingPreviewResizeTooltip,
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeUpDown,
              child: Tooltip(
                message: l10n.communityFloatingPreviewResizeTooltip,
                child: GestureDetector(
                  key: const Key('projectDetailPreviewResizeHandle'),
                  behavior: HitTestBehavior.opaque,
                  // 指を置いた所から：ドラッグが最初のタッチスロップ（18px）
                  // を失わないようにする。
                  dragStartBehavior: DragStartBehavior.down,
                  onVerticalDragStart: (_) {
                    _previewDragFrom = previewHeight;
                    _previewDragBy = 0;
                  },
                  onVerticalDragUpdate: (d) {
                    _previewDragBy += d.delta.dy;
                    setState(() {
                      _previewHeight = (_previewDragFrom + _previewDragBy)
                          .clamp(_minPreviewHeight, maxPreviewHeight);
                    });
                  },
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The preview fits the original artwork ratio, including in fullscreen.
  Widget _buildPreviewImage(
    Project project, {
    required int totalFrames,
    bool fullscreen = false,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final theme = context.watch<ThemeService>().current;
    final ps = context.watch<ProjectService>();
    final tm = ps.tileManagerOf(widget.projectId);
    final whole = !previewShowsCameraView.value;
    final view = _cameraViewAt(ps, project);
    // キャンバス全体（既定）ならキャンバスの、カメラの見え方なら書き出しの
    // 縦横比。
    final aspect = whole && tm.canvasWidth > 0 && tm.canvasHeight > 0
        ? tm.canvasWidth / tm.canvasHeight
        : project.exportHeight > 0
        ? project.exportWidth / project.exportHeight
        : null;
    // 絵の縦横比のまま、絵の範囲にだけ作品の背景色（透明なら市松模様）を
    // 敷く（16:9の枠いっぱいに背景色を塗ると、縦長の絵の左右まで絵の一部に
    // 見え、透明の作品は何も見えなかった）。
    final image = ClipRRect(
      borderRadius: fullscreen ? BorderRadius.zero : BorderRadius.circular(8),
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: FramePreviewBackground(
          key: const Key('projectDetailPreviewArtwork'),
          backgroundColor: project.backgroundColor,
          aspectRatio: aspect,
          child: _previewImage != null
              ? RawImage(image: _previewImage, fit: BoxFit.contain)
              : Center(
                  child: Icon(
                    Icons.play_circle_outline,
                    size: 48,
                    color: theme.textColor.withValues(alpha: 0.38),
                  ),
                ),
        ),
      ),
    );
    return Stack(
      key: const Key('projectDetailPreviewArea'),
      children: [
        Positioned.fill(child: image),
        // On the whole canvas, a line around what the camera sees (what is
        // exported), when that is not the whole canvas.
        if (whole && view.differs && _previewImage != null)
          Positioned.fill(
            child: PreviewCameraFrame(
              key: const Key('projectDetailPreviewCameraFrame'),
              drawingWidth: tm.canvasWidth,
              drawingHeight: tm.canvasHeight,
              outputWidth: project.exportWidth,
              outputHeight: project.exportHeight,
              camera: view.camera,
            ),
          ),
        if (!fullscreen) ...[
          // フレーム数（左下）は角から同じだけ離す。全画面（右下）は
          // 見た目の円が小さく枠の右下に寄っているので、枠自体も角へ
          // 寄せる（共通の部品。タイムラインではフレーム数を再生の
          // 操作の列の一番左に出すので、ここだけ左下に残る）。
          Positioned(
            left: kPreviewCornerControlInset,
            bottom: kPreviewCornerControlInset,
            child: PreviewFrameCountBadge(
              text:
                  '${totalFrames == 0 ? 0 : _frameIndex.clamp(0, totalFrames - 1) + 1}/$totalFrames',
              textKey: const Key('projectDetailFrameCounter'),
            ),
          ),
          Positioned(
            right: kPreviewFullscreenInset,
            bottom: kPreviewFullscreenInset,
            child: PreviewFullscreenButton(
              key: const Key('projectDetailFullscreenButton'),
              tooltip: l10n.projectDetailFullscreenTooltip,
              onPressed: () => _setPreviewFullscreen(true),
            ),
          ),
          // Bottom right, left of the full-screen button: the whole
          // canvas (the default) or the camera view.
          if (view.differs)
            Positioned(
              right:
                  kPreviewFullscreenInset +
                  kPreviewCornerControlSize +
                  kPreviewCornerControlInset,
              bottom: kPreviewCornerControlInset,
              child: PreviewCameraViewButton(
                key: const Key('projectDetailCameraViewButton'),
                showsCameraView: !whole,
                showCameraTooltip: l10n.previewShowCameraView,
                showWholeTooltip: l10n.previewShowWholeCanvas,
                onPressed: () => previewShowsCameraView.value =
                    !previewShowsCameraView.value,
              ),
            ),
        ],
      ],
    );
  }

  /// The loop's colour: neutral when off, accent when on.
  Color _loopForeground() {
    final scheme = Theme.of(context).colorScheme;
    return _loopPlayback
        ? AccentTextTheme.of(context)
        : scheme.onSurfaceVariant;
  }

  /// The loop is the fifth quick action, directly beside Share.
  _QuickAction _loopQuickAction() {
    final l10n = AppLocalizations.of(context)!;
    return _QuickAction(
      key: const Key('projectDetailLoopButton'),
      icon: Icons.repeat,
      label: l10n.timelineLoopOffTooltip.split(RegExp(r'[:：]')).first.trim(),
      iconColor: _loopForeground(),
      toggled: _loopPlayback,
      onTap: () => setState(() => _loopPlayback = !_loopPlayback),
    );
  }

  /// The loop toggle above the fullscreen preview.
  Widget _buildFullscreenLoopButton() {
    final l10n = AppLocalizations.of(context)!;
    return IconButton(
      key: const Key('projectDetailFullscreenLoopButton'),
      tooltip: _loopPlayback
          ? l10n.timelineLoopOnTooltip
          : l10n.timelineLoopOffTooltip,
      onPressed: () => setState(() => _loopPlayback = !_loopPlayback),
      icon: Icon(Icons.repeat, color: _loopForeground(), size: 22),
    );
  }

  /// プレビューと再生バーの間のシークバー。ドラッグで任意のフレームへ
  /// 直接移動できる（タイムラインと同じ共通の部品）。線はプレビューの左右の
  /// 端と同じ所から同じ所まで。
  Widget _buildSeekBar(List<_FlatFrame> flat) {
    final maxFrame = (flat.length - 1).clamp(0, 1 << 30);
    return PlaybackSeekBar(
      key: const Key('projectDetailSeekBar'),
      value: _frameIndex.clamp(0, maxFrame).toDouble(),
      max: maxFrame.toDouble(),
      divisions: maxFrame > 0 ? maxFrame : null,
      onChanged: flat.isEmpty
          ? null
          : (v) {
              _timer?.cancel();
              setState(() => _isPlaying = false);
              _seekTo(context.read<ProjectService>(), flat, v.round());
            },
    );
  }

  Widget _buildPlaybackBar(
    ProjectService projectService,
    List<_FlatFrame> flat,
    Project project,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final fps = project.fps > 0 ? project.fps : 24;
    final currentSeconds = flat.isEmpty
        ? 0.0
        : _frameIndex.clamp(0, flat.length - 1) / fps;
    final timeStyle = PlaybackTransportBar.timeStyle(context);
    return PlaybackTransportBar(
      playing: _isPlaying,
      currentTime: Text(
        '${currentSeconds.toStringAsFixed(1)}s',
        key: const Key('projectDetailCurrentSeconds'),
        maxLines: 1,
        style: timeStyle,
      ),
      totalTime: Text(
        '${(flat.length / fps).toStringAsFixed(1)}s',
        key: const Key('projectDetailTotalSeconds'),
        maxLines: 1,
        style: timeStyle,
      ),
      startTooltip: l10n.projectDetailFirstFrameTooltip,
      backTooltip: l10n.projectDetailPrevFrameTooltip,
      playTooltip: l10n.projectDetailPlayTooltip,
      pauseTooltip: l10n.projectDetailPauseTooltip,
      forwardTooltip: l10n.projectDetailNextFrameTooltip,
      endTooltip: l10n.projectDetailLastFrameTooltip,
      onStart: flat.isEmpty ? null : () => _seekTo(projectService, flat, 0),
      onBack: flat.isEmpty
          ? null
          : () => _seekTo(projectService, flat, _frameIndex - 1),
      onPlayPause: flat.isEmpty
          ? null
          : () => _togglePlay(projectService, flat, project.fps),
      onForward: flat.isEmpty
          ? null
          : () => _seekTo(projectService, flat, _frameIndex + 1),
      onEnd: flat.isEmpty
          ? null
          : () => _seekTo(projectService, flat, flat.length - 1),
    );
  }

  Future<void> _showPresetSelection(
    BuildContext context,
    ProjectService projectService,
    Project project,
  ) async {
    final allPresets = context.read<AutofillPresetService>().presets;
    final result = await showAutofillPresetSelectionSheet(
      context,
      allPresets: allPresets,
      initiallyEnabledIds: project.enabledAutofillPresetIds?.toSet(),
    );
    if (result.cancelled) return;
    await projectService.setEnabledAutofillPresetIds(
      widget.projectId,
      result.ids,
    );
  }

  void _showMoveToFolderDialog(BuildContext context, ProjectService service) {
    // 階層どおり（親の下に子を名前順・字下げ）に並べる。作った順に平らに
    // 並べると、別の親の同じ名前のフォルダを見分けられなかった。
    final tree = folderTree(service.folders);
    final project = service.projects
        .where((p) => p.id == widget.projectId)
        .first;
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => WorkFolderMoveSheet(
        folders: [for (final entry in tree) entry.folder],
        depths: {for (final entry in tree) entry.folder.id: entry.depth},
        filename: project.name,
        // 今入っているフォルダに印を付け、フォルダが無くてもここで作れる（以前は
        // フォルダが無いと「フォルダなし」の1行だけの行き止まりだった）。
        markCurrent: true,
        currentFolderId: project.folderId,
        onMove: (id) => service.moveToFolder(widget.projectId, id),
        onCreate: () => showCreateFolderNameDialog(context, (name) async {
          final folder = await service.createFolder(name);
          try {
            await service.moveToFolder(widget.projectId, folder.id);
          } catch (error) {
            throw FolderSaveException(partiallySaved: true, cause: error);
          }
          if (!context.mounted) return;
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              persist: false,
              content: Text(
                AppLocalizations.of(
                  context,
                )!.folderMovedIntoSnackbar(folder.name),
              ),
            ),
          );
        }),
      ),
    );
  }

  void _showTagsDialog(
    BuildContext context,
    ProjectService service,
    Project project,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final tags = List<String>.from(project.tags);
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => DisposeOnUnmount(
        controller: controller,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            // 欄に打ったまま保存しても、打ったタグを捨てない。
            void addTyped() {
              final t = controller.text.trim();
              if (t.isNotEmpty && !tags.contains(t)) {
                setDialogState(() => tags.add(t));
              }
              controller.clear();
            }

            return AlertDialog(
              insetPadding: typingDialogInsetPadding(ctx),
              // タグが多くても、欄と保存のボタンがはみ出さない。
              scrollable: true,
              title: Text(l10n.projectDetailTagsQuickAction),
              content: SizedBox(
                width: 320,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: tags
                          .map(
                            (tag) => Chip(
                              label: Text(tag),
                              onDeleted: () =>
                                  setDialogState(() => tags.remove(tag)),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controller,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: l10n.projectDetailAddTagHint,
                        border: const OutlineInputBorder(),
                      ),
                      // Enterで足した後も欄から抜けず、続けて打てる。
                      onEditingComplete: () {},
                      onSubmitted: (_) => addTyped(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(
                  onPressed: () {
                    addTyped();
                    service.setProjectTags(widget.projectId, tags);
                    Navigator.pop(ctx);
                  },
                  child: Text(l10n.commonSave),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Export a persistent .niashare snapshot and then open the OS share sheet.
  ///
  Future<void> _createNiashare(
    BuildContext context,
    ProjectService service,
    Project project,
  ) => createAndShareProjectNiashare(context, service, project);

  /// [when]を渡すと、値（その日時を含む文）を日付・時刻の途中で折り返さない。
  /// 値の数（解像度・数と単位・大きさ）も途中で折り返さない。
  Widget _infoRow(String label, String value, {DateTime? when}) {
    final localeName = AppLocalizations.of(context)!.localeName;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: GroupedSheet.rowInset,
        vertical: 12,
      ),
      // 項目名を1行で置いた残りに値の数が入らなければ、値を項目名の下の行へ
      // 回す（半分ずつの列だと、字の広い書体・大きな文字で数の途中で切れた）。
      child: LabelValueRow(
        label: label,
        value: value,
        labelStyle: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        valueStyle: const TextStyle(fontWeight: FontWeight.w600),
        keep: [
          if (when != null) ...[
            DateFormat.yMd(localeName).format(when),
            DateFormat.jm(localeName).format(when),
          ],
        ],
      ),
    );
  }

  String _formatSize(int bytes) =>
      fileSizeLabel(AppLocalizations.of(context)!, bytes);

  /// 日時は表示言語の書き方（ホームの詳細表示と同じ日付`yMd`と時刻`jm`）。
  String _formatDateTime(AppLocalizations l10n, DateTime dt) =>
      DateFormat.yMd(l10n.localeName).add_jm().format(dt);

  void _showRenameDialog(BuildContext context, String currentName) {
    final l10n = AppLocalizations.of(context)!;
    final service = context.read<ProjectService>();
    // 空白だけの名前は確定できず、前後の空白は除き、Enterでも確定する。
    showDialog(
      context: context,
      builder: (_) => NameEntryDialog(
        title: l10n.commonRename,
        initialName: currentName,
        confirmLabel: l10n.commonChange,
        cancelLabel: l10n.commonCancel,
        onSubmit: (name) async {
          if (name != currentName) {
            await service.renameProject(widget.projectId, name);
          }
        },
      ),
    );
  }
}

/// 詳細画面の操作の1つ（フォルダ・タグ・お気に入り・共有・ループ）。
class _QuickAction {
  const _QuickAction({
    this.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
    this.toggled,
    this.busy = false,
  });

  final Key? key;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? iconColor;

  /// 入・切のある操作（ループ）の今の状態。
  final bool? toggled;

  /// 時間のかかる処理の途中は、アイコンと同じ大きさ・色の進行中の印に替える。
  final bool busy;
}

/// 詳細画面のフォルダ・タグ・お気に入り・共有・ループ。ふだんは1行に並べ、
/// 長い言葉（フランス語の「Étiquettes」、大きな文字の「ループ再生」等）が
/// 欄に収まらないときは、語の途中で折らずに3列・2列・1列にする。
class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({super.key, required this.children});

  final List<_QuickAction> children;

  static const _labelStyle = TextStyle(fontSize: 13, height: 1.25);

  // 空白・改行で区切った1つ1つを、折らずに1行に収める語として測る。漢字・
  // かなの語も同じ（字の間で折ると「ループ再/生」「フォル/ダ」になった）。
  // [label]は表示する文字のまま（語結合子を入れると、その分わずかに広がる）。
  double _longestWord(BuildContext context, String label) {
    var style = DefaultTextStyle.of(context).style.merge(_labelStyle);
    // Textと同じく、端末の「太字」の設定を当てて測る。
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    var widest = 0.0;
    for (final word in label.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.localeOf(context),
        maxLines: 1,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return widest;
  }

  // ハングル・漢字・かなは字の間でも折れる。空白で区切った語が同じ行に
  // 並ぶと（韓国語の「즐겨찾기 미등록」）、次の語の頭の字だけが前の行へ
  // 上がり「즐겨찾기 미/등록」になったので、その語の字を語結合子（U+2060）で
  // つなぎ、折るのは空白・改行の所だけにする。1行に語が1つの言葉（日本語・
  // 中国語）は、欄の幅を語に合わせてあるのでそのまま。
  static final _breaksBetweenCharacters = RegExp(
    r'[\u1100-\u11FF\u3040-\u30FF\u3130-\u318F\u3400-\u9FFF'
    r'\uAC00-\uD7AF\uF900-\uFAFF]',
  );

  static String _keepWordsWhole(String label) {
    if (!RegExp(r'[^\S\n]').hasMatch(label.trim())) return label;
    return label.splitMapJoin(
      RegExp(r'\s+'),
      onNonMatch: (word) => _breaksBetweenCharacters.hasMatch(word)
          ? word.characters.join('\u2060')
          : word,
    );
  }

  Widget _item(BuildContext context, _QuickAction action, double width) {
    final color =
        action.iconColor ?? Theme.of(context).colorScheme.onSurfaceVariant;
    final shown = _keepWordsWhole(action.label);
    return SizedBox(
      key: action.key,
      width: width,
      child: Semantics(
        button: true,
        enabled: action.onTap != null,
        toggled: action.toggled,
        child: InkWell(
          onTap: action.onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Column(
              children: [
                if (action.busy)
                  SizedBox.square(
                    dimension: 24,
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: color,
                      ),
                    ),
                  )
                else
                  Icon(action.icon, color: color),
                const SizedBox(height: 4),
                Text(
                  shown,
                  // 読み上げは語結合子を入れる前の言葉で。
                  semanticsLabel: shown == action.label ? null : action.label,
                  textAlign: TextAlign.center,
                  style: _labelStyle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final widest = children
          .map((a) => _longestWord(context, _keepWordsWhole(a.label)))
          .fold<double>(0, (a, b) => a > b ? a : b);
      // 1欄の幅は切り捨てた値で並べるので、文字に使える幅もその値から
      // 左右の余白ぶんを引いて比べる（切り捨てる前の幅と比べると、1px未満の
      // 差で語が折れた）。
      double columnWidth(int n) => (constraints.maxWidth / n).floorToDouble();
      final columns = [
        children.length,
        3,
        2,
        1,
      ].firstWhere((n) => widest <= columnWidth(n) - 8, orElse: () => 1);
      final width = columnWidth(columns);
      return Wrap(
        children: [
          for (final action in children) _item(context, action, width),
        ],
      );
    },
  );
}
