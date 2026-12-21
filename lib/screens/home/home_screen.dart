import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show FlutterError, setEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show KeepAliveParentDataMixin, ScrollDirection;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/semantics.dart' show SemanticsBinding;
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import '../../engine/export_engine.dart';
import '../../engine/niapro_serializer.dart';
import '../../l10n/app_localizations.dart';
import '../../models/home_list_filters.dart';
import '../../models/project.dart';
import '../../services/export_share_service.dart';
import '../../services/export_storage.dart';
import '../../services/project_service.dart';
import '../../services/local_file_trash_service.dart';
import '../../services/outgoing_share_library.dart';
import '../../services/settings_service.dart';
import '../../services/share_intent_service.dart';
import '../../services/shortcut_service.dart';
import '../../services/storage_info_service.dart';
import '../../services/work_folder_service.dart';
import '../../models/shortcut_binding.dart';
import '../../widgets/app_tutorial.dart';
import '../../widgets/menu_surface.dart';
import '../../widgets/export_share_feedback.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../widgets/ad_banner_mock_widget.dart';
import '../../widgets/app_toast_messenger.dart';
import '../../widgets/empty_state_placeholder.dart';
import '../../widgets/date_line_text.dart';
import '../../widgets/korean_words_text.dart';
import '../../widgets/sort_mode_control.dart';
import '../../widgets/project_trash_dialog.dart';
import '../../widgets/received_work_import.dart';
import '../../widgets/collection_action_controls.dart';
import '../../widgets/collection_card_keys.dart';
import '../../widgets/collection_tile_layout.dart';
import '../../widgets/home_collection_selection_scope.dart';
import '../../widgets/secondary_click_menu.dart';
import '../../widgets/share_project_file_action.dart';
import '../../widgets/moved_to_trash_snack_bar.dart';
import '../../widgets/name_entry_dialog.dart';
import '../../widgets/copy_name_text.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/project_duplicated_snack_bar.dart';
import '../../widgets/typing_aware_shortcuts.dart';
import '../../widgets/whole_picture.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/pc_layout.dart';
import '../../widgets/frame_preview_background.dart';
import '../../widgets/menu_action_label.dart';
import 'widgets/project_list_widget.dart';
import 'widgets/shared_direction_switch.dart';
import 'widgets/folder_thumbnail.dart';
import 'widgets/project_thumbnail_dialog.dart';
import 'widgets/home_selection_toolbar.dart';
import 'widgets/home_drawer.dart';
import '../rewards/login_bonus_sign_in_banner.dart';
import '../rewards/login_bonus_sign_in_prompt.dart';
import '../community/google_account_connect.dart';
import '../community/community_post_screen.dart';
import '../community/widgets/community_post_video_sheet.dart'
    show isCommunityPostVideo;
import 'widgets/chip_focus_ring.dart';
import 'widgets/exported_work_card.dart';
import 'widgets/exported_work_thumbnail_dialog.dart';
import 'widgets/exported_work_preview_layout.dart';
import 'widgets/work_folder_move_sheet.dart';
import 'home_clipboard_policy.dart';
import '../../config/accent_text_theme.dart';
import '../../config/font_fallback.dart';
import '../../utils/work_length_label.dart';
import '../../utils/line_break.dart';
import '../../utils/name_collation.dart';
import '../../utils/saved_list_reader.dart';
import '../../widgets/projects_load_failure_notice.dart';
import '../../widgets/scrollable_sheet_body.dart';
import '../../widgets/sheet_list_segment.dart';
import '../../utils/app_error_reporter.dart';
import '../../utils/duplicate_name.dart';
import '../../utils/file_size_label.dart';
import '../../utils/folder_persistence.dart';
import '../../utils/responsive_tile_defaults.dart';
import '../../utils/tolerant_preferences.dart';

/// 共有ファイルの名前を、すでにある共有ファイルと同じ名前に変えようとした。
class _ShareNameTaken implements Exception {
  const _ShareNameTaken();
}

class _ClipboardSourceMissing implements Exception {
  const _ClipboardSourceMissing();
}

/// ホームのコピー・切り取り・貼り付けの知らせの印（取り下げるときに、他の
/// 機能の知らせと見分ける）。知らせごとに別のキーになる。
/// [describesClipboard]はクリップボードの中身を伝える知らせ（コピー・
/// 切り取り。クリップボードを空にしたら閉じる）。
class _ClipboardNoticeKey extends UniqueKey {
  _ClipboardNoticeKey({required this.describesClipboard});

  final bool describesClipboard;

  /// 操作ボタン（「元に戻す」）が押されたか。押された知らせは知らせの側で
  /// 閉じるので、取り下げない（取り下げると、読み上げを使っているときは
  /// すぐ取り除かれ、続く知らせの側の「閉じる」が後ろで待っていた別の
  /// 知らせを閉じる）。
  final _PressedFlag actionPressed = _PressedFlag();
}

class _PressedFlag {
  bool value = false;
}

/// [messenger]に出ている・順番を待っているホームのコピー・切り取り・
/// 貼り付けの知らせを取り下げる（[describingOnly]ならクリップボードの中身を
/// 伝える知らせだけ）。他の機能の知らせには触れない。
void _withdrawClipboardNotices(
  ScaffoldMessengerState messenger, {
  bool describingOnly = false,
}) {
  if (messenger is! AppToastMessengerState) return;
  messenger.withdrawSnackBars((snackBar) {
    final key = snackBar.key;
    return key is _ClipboardNoticeKey &&
        !key.actionPressed.value &&
        (!describingOnly || key.describesClipboard);
  });
}

/// コピー・切り取り・貼り付けの知らせの文。貼り付けの結果は理由ごとに行が
/// 増える。知らせの上の空いている所（[ceiling]＝上のバー・貼り付けの欄の
/// 下端まで）に入る文はそのまま全部出し、入らないときだけ空いている所
/// いっぱいまでにして中でスクロールする（上のバーと貼り付けの欄は覆わない）。
/// 決まった高さで切ると、大きな文字では、空いている所があるのに件数の行が
/// 5秒で消える知らせの見えない所に隠れた。空き領域は表示後に測り、画面サイズ・
/// IME・親から渡される測定条件が更新されたときに測り直す。
/// 韓国語は語の途中で折り返さない。
class _ClipboardNoticeText extends StatefulWidget {
  const _ClipboardNoticeText(this.message, {this.ceiling});

  final String message;

  /// 知らせを広げてよい上端（画面の座標）。分からないとき（ホームが別の
  /// 画面の下にある等）はnull。
  final double? Function()? ceiling;

  @override
  State<_ClipboardNoticeText> createState() => _ClipboardNoticeTextState();
}

class _ClipboardNoticeTextState extends State<_ClipboardNoticeText> {
  /// 知らせの上端と[_ClipboardNoticeText.ceiling]の間に空ける幅。
  static const double _gap = 8;

  /// 文の高さの上限（空いている所から決めたもの。まだ測っていなければnull）。
  double? _maxHeight;

  // 上限を測ったときの画面の大きさ・キーボード等で隠れる所。
  Size? _screen;
  EdgeInsets? _insets;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final screen = MediaQuery.sizeOf(context);
    final insets = MediaQuery.viewInsetsOf(context);
    if (screen != _screen || insets != _insets) {
      // 画面が変わったら、前の画面で測った上限を使わない（大きすぎる上限の
      // まま描くと、知らせが画面の上へはみ出す）。描いた後で測り直す。
      _screen = screen;
      _insets = insets;
      _maxHeight = null;
      _measureAfterFrame();
    }
  }

  @override
  void didUpdateWidget(covariant _ClipboardNoticeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ceiling != oldWidget.ceiling) _measureAfterFrame();
  }

  // レイアウト確定後に一度だけ空き領域を測る。毎フレーム測定を続けると、
  // SnackBarが表示されている間ずっと不要なフレーム処理が発生する。
  // 画面サイズ・IME・親から渡される測定条件が変わったときだけ再測定する。
  void _measureAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measure();
    });
  }

  void _measure() {
    final box = context.findRenderObject();
    final ceiling = widget.ceiling?.call();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    double? next;
    if (ceiling != null) {
      // 知らせは下端をそろえて置かれるので、文の下端は文の高さが変わっても
      // 動かない。文の上の余白（知らせの面の上端から文まで）も知らせに入る。
      final top = box.localToGlobal(Offset.zero).dy;
      final surfaceTop = _surface()?.localToGlobal(Offset.zero).dy ?? top;
      final room = top + box.size.height - ceiling - _gap - (top - surfaceTop);
      final line = _lineHeight;
      next = room > line ? room : line;
    }
    final current = _maxHeight;
    if (next == current) return;
    if (next != null && current != null && (next - current).abs() < 0.5) {
      return;
    }
    setState(() => _maxHeight = next);
  }

  /// 知らせの面（文を囲むSnackBarのMaterial）。
  RenderBox? _surface() {
    RenderBox? surface;
    context.visitAncestorElements((element) {
      if (element.widget is! Material) return true;
      final box = element.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) surface = box;
      return false;
    });
    return surface;
  }

  /// 1行の高さ（空いている所がこれより狭くても、1行は見せる）。描くときの
  /// 書式・文字の大きさで測る。
  double _lineHeight = 0;

  void _measureLine(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: 'Ag', style: DefaultTextStyle.of(context).style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    _lineHeight = painter.height;
    painter.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _measureLine(context);
    final shown = keepKoreanWordsTogether(widget.message);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: _maxHeight ?? MediaQuery.sizeOf(context).height / 4,
      ),
      child: SingleChildScrollView(
        child: Text(shown, semanticsLabel: plainSemanticsLabel(shown)),
      ),
    );
  }
}

/// 1件の貼り付けの結果。
enum _PasteOutcome {
  pasted,

  /// 元の作品・フォルダが無い（ゴミ箱へ移した・消した）。クリップボードから
  /// 外す。
  missing,

  /// 切り取ったフォルダを自分自身やその中へは移せない。切り取ったまま残す。
  intoSelf,

  /// お気に入りの作品（またはそれを含むフォルダ）はゴミ箱へ移さない。
  favorite,

  /// 一部の変更だけが保存された（フォルダの中身を移している途中で保存
  /// できなかった等）。クリップボードに残す。
  partial,

  /// 保存できなかった等。クリップボードに残し、もう一度貼り付けられる。
  failed,
}

/// 最後の貼り付けで変えたもの（ホームのCtrl+Zで取り消す。所有者の依頼、
/// 2026-12-02「貼り付けもコントロールゼットで戻せるようにしてください」）。
/// コピーを貼り付けたときは作った複製、切り取りを貼り付けたときは移す前の
/// 場所。切り取ったものを同じタブへ貼り付けた（何も動かない）ときは
/// 何も覚えない。
class _PasteUndo {
  final List<String> copiedProjectIds = [];
  final List<String> copiedFolderIds = [];

  /// 移した作品 → 移す前のフォルダ（nullは一番上）。
  final Map<String, String?> movedProjects = {};

  /// 移したフォルダ → 移す前の親のフォルダ（nullは一番上）。
  final Map<String, String?> movedFolders = {};

  /// 上の4つで表せない貼り付け（作品一覧・共有・ゴミ箱の貼り付け、ゴミ箱への
  /// 貼り付け、ほかのタブへの空のフォルダの貼り付け）を取り消す手順。1つ
  /// ずつ、取り消せたらtrue、もう無いもの・戻す先の無いものは飛ばして
  /// falseを返す。後の手順から取り消す。
  final List<Future<bool> Function()> steps = [];

  /// [steps]が、貼り付けで作った複製をゴミ箱へ移すものか（知らせの文を
  /// 選ぶ。そうでなければ、移したもの・ゴミ箱から戻したもの・ゴミ箱へ
  /// 移したものを元の場所へ戻すもの）。
  bool stepsTrashCopies = false;

  /// 貼り付けた順番（[nextHomeUndoSerial]）。ゴミ箱へ移したものとの新しさを
  /// 比べる。
  int serial = 0;

  bool get isEmpty =>
      copiedProjectIds.isEmpty &&
      copiedFolderIds.isEmpty &&
      movedProjects.isEmpty &&
      movedFolders.isEmpty &&
      steps.isEmpty;

  /// 取り消しが、作った複製をゴミ箱へ移すものか（1回の貼り付けは、
  /// コピーか、移す・戻すのどちらか）。
  bool get trashesCopies =>
      copiedProjectIds.isNotEmpty ||
      copiedFolderIds.isNotEmpty ||
      stepsTrashCopies;
}

/// 貼り付けで[area]（プロジェクト・作品一覧・共有）に作ったフォルダ[id]
/// （[_PasteUndo]で取り消す）。
class _PastedFolder {
  const _PastedFolder(this.area, this.id);

  final HomePasteArea area;
  final String id;

  bool _exists(ProjectService ps, WorkFolderService ws) => switch (area) {
    HomePasteArea.works => ws.folders.any((f) => f.id == id),
    HomePasteArea.received => ps.sharedFolders.any((f) => f.id == id),
    _ => ps.folders.any((f) => f.id == id),
  };

  /// コピーの貼り付けの取り消し：中身ごとゴミ箱へ移す（消さずにゴミ箱から
  /// 戻せるようにする）。お気に入りのままではゴミ箱へ移せないので、
  /// プロジェクト・共有のフォルダと中の作品のお気に入りは外す（作品一覧の
  /// フォルダはお気に入りのままゴミ箱へ移せる）。もう無ければfalse。
  Future<bool> moveToTrash(ProjectService ps, WorkFolderService ws) async {
    if (!_exists(ps, ws)) return false;
    switch (area) {
      case HomePasteArea.works:
        final folder = ws.folders.firstWhere((f) => f.id == id);
        final exports = await ExportEngine.listExportedFiles(
          forceRefresh: true,
        );
        await LocalFileTrashService.moveWorkFolder(
          folderName: folder.name,
          files: [
            for (final file in exports)
              if (ws.folderIdOf(file.uri.pathSegments.last) == id) file,
          ],
          saveFolderRemoval: () => ws.deleteFolder(id),
          folder: folder,
        );
        StorageInfoService().invalidate();
        return true;
      case HomePasteArea.received:
        if (ps.sharedFolders.firstWhere((f) => f.id == id).isFavorite) {
          await ps.toggleSharedFolderFavorite(id);
        }
        for (final project in ps.shared.toList()) {
          if (project.isFavorite && project.sharedFolderId == id) {
            await ps.setFavorite(project.id, false);
          }
        }
        return await ps.moveFolderToTrash(id, shared: true) != null;
      default:
        final subtree = ps.folderSubtreeIds(id);
        for (final folder in ps.folders.toList()) {
          if (subtree.contains(folder.id) && folder.isFavorite) {
            await ps.toggleFolderFavorite(folder.id);
          }
        }
        for (final project in ps.projects.toList()) {
          if (project.isFavorite && subtree.contains(project.folderId)) {
            await ps.setFavorite(project.id, false);
          }
        }
        return await ps.moveFolderToTrash(id) != null;
    }
  }

  /// 切り取った空のフォルダをほかのタブへ貼り付けたときの取り消し：元の
  /// フォルダを[restoreSource]で戻し（消せなかったときはそのまま）、作った
  /// フォルダを消す（後から入れたものは、そのタブの一番上へ出る）。作った
  /// フォルダがもう無ければ（移したものが無いので）何もせずfalse。
  Future<bool> moveBack(
    ProjectService ps,
    WorkFolderService ws, {
    required Future<void> Function() restoreSource,
  }) async {
    if (!_exists(ps, ws)) return false;
    await restoreSource();
    switch (area) {
      case HomePasteArea.works:
        await ws.deleteFolder(id);
      case HomePasteArea.received:
        await ps.deleteSharedFolder(id);
      default:
        await ps.deleteFolder(id);
    }
    return true;
  }
}

/// 貼り付けでゴミ箱へ移したフォルダ[id]を、中身ごと元の場所へ戻す。もう
/// ゴミ箱に無ければfalse。
Future<bool> _bringBackTrashedFolder(ProjectService ps, String id) async {
  if (!ps.trashedFolders.any((t) => t.folder.id == id)) return false;
  await ps.restoreTrashedFolder(id);
  return true;
}

/// 貼り付けでゴミ箱へ移した作品[id]を元の場所へ戻す。もうゴミ箱に無ければ
/// false。
Future<bool> _bringBackTrashedProject(ProjectService ps, String id) async {
  if (!ps.looseTrash.any((p) => p.id == id)) return false;
  await ps.restoreProject(id);
  return true;
}

/// 貼り付けでゴミ箱へ移した書き出したファイル・そのフォルダ・作成した共有
/// ファイル[entry]を、元の場所へ戻す（ゴミ箱のタブの「復元」と同じ）。
/// ゴミ箱にもう無ければ（戻した・完全に削除した）false。
Future<bool> _bringBackTrashedFile(
  LocalTrashedFile entry,
  ProjectService ps,
  WorkFolderService ws,
) async {
  final archived = entry.isFolder
      ? await Directory(entry.archivedPath).exists()
      : await File(entry.archivedPath).exists();
  if (!archived) return false;
  if (entry.isFolder) {
    await LocalFileTrashService.restoreWorkFolder(entry, ws);
  } else {
    await LocalFileTrashService.restore(entry);
  }
  StorageInfoService().invalidate();
  if (entry.kind == LocalTrashKind.outgoingShare) {
    await ps.refreshOutgoingShares();
  }
  return true;
}

/// 貼り付けで作ったファイルの複製[copy]をゴミ箱へ移す（コピーの貼り付けの
/// 取り消し）。もう無ければ（名前を変えた・ゴミ箱へ移した）false。
Future<bool> _trashPastedFile(
  File copy,
  LocalTrashKind kind,
  ProjectService ps,
) async {
  if (!await copy.exists()) return false;
  await LocalFileTrashService.move(copy, kind);
  StorageInfoService().invalidate();
  if (kind == LocalTrashKind.outgoingShare) await ps.refreshOutgoingShares();
  return true;
}

/// 貼り付けた件数と、貼り付けられなかった理由ごとの件数（所有者の判断6：
/// 件数の内訳を出し、正しく貼り付けられたかが分かるようにする）。
class _PasteTally {
  final Map<_PasteOutcome, int> _counts = {};

  int operator [](_PasteOutcome outcome) => _counts[outcome] ?? 0;

  void add(_PasteOutcome outcome) => _counts[outcome] = this[outcome] + 1;

  /// 1件を貼り付ける。[paste]は貼り付けたらtrue、元の作品・フォルダが
  /// 見つからなければfalseを返す。貼り付けられなくても止めずに数える。
  Future<_PasteOutcome> run(Future<bool> Function() paste) async {
    _PasteOutcome outcome;
    try {
      outcome = await paste() ? _PasteOutcome.pasted : _PasteOutcome.missing;
    } on _ClipboardSourceMissing {
      outcome = _PasteOutcome.missing;
    } on FavoriteProjectDeleteException {
      outcome = _PasteOutcome.favorite;
    } catch (error, stackTrace) {
      AppErrorReporter.record(error, stackTrace);
      outcome = failureOf(error);
    }
    add(outcome);
    return outcome;
  }

  /// 貼り付けられなかった[error]の理由（一部だけ保存できた・保存できない）。
  static _PasteOutcome failureOf(Object error) =>
      error is FolderSaveException && error.partiallySaved
      ? _PasteOutcome.partial
      : _PasteOutcome.failed;

  /// 結果の文：貼り付けた件数と、貼り付けられなかった理由ごとの件数を1行
  /// ずつ。1件も貼り付けられなかったときは、理由の行だけ。
  String message(AppLocalizations l10n) {
    final skipped = [
      if (this[_PasteOutcome.missing] > 0)
        l10n.homePasteSkippedMissing(this[_PasteOutcome.missing]),
      if (this[_PasteOutcome.intoSelf] > 0)
        l10n.homePasteSkippedIntoSelf(this[_PasteOutcome.intoSelf]),
      if (this[_PasteOutcome.favorite] > 0)
        l10n.homePasteSkippedFavorite(this[_PasteOutcome.favorite]),
      if (this[_PasteOutcome.partial] > 0)
        l10n.homePasteSkippedPartial(this[_PasteOutcome.partial]),
      if (this[_PasteOutcome.failed] > 0)
        l10n.homePasteSkippedFailed(this[_PasteOutcome.failed]),
    ];
    return [
      if (this[_PasteOutcome.pasted] > 0 || skipped.isEmpty)
        l10n.homePastedSnackbar(this[_PasteOutcome.pasted]),
      ...skipped,
    ].join('\n');
  }
}

/// 複製・貼り付けで作る作品・フォルダの名前を、画面の言語の「(コピー)」と
/// 番号で付ける。
CopyNamer _copyNamer(BuildContext context) {
  final l10n = AppLocalizations.of(context)!;
  return (name, taken) => numberedCopyName(l10n, name, taken);
}

/// [source]の複製を置くファイル：同じフォルダに、画面の言語の「(コピー)」と
/// 番号を付けた、まだ無い名前（拡張子はそのまま）。
Future<File> _copyFileDestination(AppLocalizations l10n, File source) async {
  final fileName = source.uri.pathSegments.last;
  final dot = fileName.lastIndexOf('.');
  final stem = dot > 0 ? fileName.substring(0, dot) : fileName;
  final extension = dot > 0 ? fileName.substring(dot) : '';
  final taken = <String>{};
  while (true) {
    final name = numberedCopyName(l10n, stem, taken);
    final destination = File('${source.parent.path}/$name$extension');
    if (!await destination.exists()) return destination;
    taken.add(name);
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.openWorks = false});

  final bool openWorks;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // The menu opens from the right; the launch-screen back arrow sits at the
  // left of the fixed AppBar. The page-level project list has its own scroll.
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _missionDrawerRefreshToken = 0;

  final _projectScrollController = ScrollController();
  late _HomeTabController _tabController;

  // プロジェクトの一覧を一番上から送ってあるか（左下の「↑」は、上へ戻せる
  // ときだけ出す。以前は一番上でも、スクロールできない短いフォルダでも出て、
  // 左下のカードの名前を隠した）。変わったときは「↑」だけを組み立て直す
  // （画面ごと組み立て直すと、一覧を一番上から送り出すたびに全部のカードを
  // 作り直していた）。
  final _projectsCanGoUp = ValueNotifier<bool>(false);

  // 一覧を下へ送っている間は浮かぶボタンをminiにして、カードを覆う面積を
  // 減らす（押せる所はpaddedで48pxのまま）。上へ送る・一番上へ戻ると
  // 通常の大きさに戻る。
  final _fabMini = ValueNotifier<bool>(false);
  double? _floatingActionsClearance;

  bool _onHomeScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification is UserScrollNotification) {
      if (notification.direction == ScrollDirection.reverse) {
        _fabMini.value = true;
      } else if (notification.direction == ScrollDirection.forward) {
        _fabMini.value = false;
      }
    } else if (notification is ScrollUpdateNotification &&
        notification.metrics.pixels <=
            notification.metrics.minScrollExtent + 0.5) {
      _fabMini.value = false;
    }
    return false;
  }

  /// 一覧を送ったとき（コントローラーの知らせ）と、ホームを組み立て直した
  /// 後（フォルダを替えた・絞り込んだ・窓の大きさを変えた：一覧が作り
  /// 直され、送った位置が知らせなしに変わる）に、[_projectsCanGoUp]を
  /// 合わせる。
  void _syncProjectsCanGoUp() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      // 組み立て・並べている途中の知らせは、そのフレームの後で合わせる。
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _syncProjectsCanGoUp(),
      );
      return;
    }
    final canGoUp = _projectScrollController.positions.any(
      (p) =>
          p.hasPixels &&
          p.hasContentDimensions &&
          p.pixels > p.minScrollExtent + 0.5,
    );
    _projectsCanGoUp.value = canGoUp;
  }

  double _homeSwipeDistance = 0;

  void _finishHomeSwipe(DragEndDetails details) {
    final distance = _homeSwipeDistance;
    final speed = details.primaryVelocity ?? 0;
    final scaffold = _scaffoldKey.currentState;
    if (scaffold == null || _endDrawerReleased) return;
    final swipeLeft = distance < -48 || (distance < 0 && speed < -400);
    final swipeRight = distance > 48 || (distance > 0 && speed > 400);
    if (scaffold.isEndDrawerOpen) {
      if (swipeRight) scaffold.closeEndDrawer();
    } else if (swipeLeft) {
      scaffold.openEndDrawer();
    } else if (swipeRight && _currentTabIndex > 0) {
      _tabController.animateTo(_currentTabIndex - 1);
    }
  }

  // 引き出し（画面の外へ出たかを見る）と、閉じた引き出しを1フレームだけ
  // 外している間（[_releaseClosedEndDrawer]）。
  final _endDrawerKey = GlobalKey(debugLabel: 'homeEndDrawer');
  bool _endDrawerReleased = false;

  /// 動きを減らす設定（端末の「アニメーションを削除」）で引き出しを閉じると、
  /// DrawerControllerは閉じる動き（AnimationController.fling）を速さ200倍の
  /// ばねで動かす。引き出しは1〜2フレームで画面の外へ出るが、ばねが落ち
  /// 着くまでの約0.4秒（24フレーム）は「閉じている途中」のままで、ホームの
  /// 上に透明な幕（閉じるためのGestureDetector・BlockSemantics）を残し、
  /// タブを押しても届かなかった。引き出しが画面の外へ出たフレームの後、
  /// 引き出しを1フレームだけ外してDrawerControllerを作り直す（閉じた状態で
  /// 作られ、幕を持たない）。指で引いている間は、画面の外へ出るまで待つ
  /// （途中で消さない）。設定がオフなら何もしない（閉じる動きの終わりで
  /// 幕も消える）。
  void _releaseClosedEndDrawer() {
    if (!SemanticsBinding.instance.disableAnimations) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _endDrawerReleased) return;
      if (_scaffoldKey.currentState?.isEndDrawerOpen ?? true) return;
      final drawer = _endDrawerKey.currentContext?.findRenderObject();
      // 閉じ終えたDrawerControllerは引き出しを作らない（幕も無い）。
      if (drawer is! RenderBox || !drawer.attached || !drawer.hasSize) return;
      final shown = (drawer.localToGlobal(Offset.zero) & drawer.size).intersect(
        Offset.zero & MediaQuery.sizeOf(context),
      );
      if (shown.width > 0.5 && shown.height > 0.5) {
        _releaseClosedEndDrawer();
        return;
      }
      setState(() => _endDrawerReleased = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _endDrawerReleased = false);
      });
    });
  }

  static const _projectViewModeKey = homeProjectViewModeKey;
  static const _worksViewModeKey = 'home.worksViewMode.v1';
  ProjectViewMode? _userViewMode;
  // Preserve the existing full-height list cover until a view size is chosen.
  ProjectViewMode? _worksViewMode;
  ProjectViewMode? _sharedViewMode;
  static const _sharedViewModeKey = 'home.sharedViewMode.v1';

  ProjectViewMode _defaultCollectionViewMode(BuildContext context) =>
      switch (tileScreenClassForWidth(MediaQuery.sizeOf(context).width)) {
        TileScreenClass.phone => ProjectViewMode.small,
        TileScreenClass.tablet => ProjectViewMode.medium,
        TileScreenClass.desktop => ProjectViewMode.large,
      };
  ProjectViewMode _effectiveWorksViewMode(BuildContext context) =>
      _worksViewMode ?? _defaultCollectionViewMode(context);
  ProjectViewMode _effectiveSharedViewMode(BuildContext context) =>
      _sharedViewMode ?? _defaultCollectionViewMode(context);

  Future<void> _selectSharedViewMode(ProjectViewMode mode) async {
    setState(() => _sharedViewMode = mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sharedViewModeKey, mode.name);
    } catch (error) {
      debugPrint('Shared tile preference could not be saved: $error');
    }
  }

  Future<void> _loadSharedViewMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.readString(_sharedViewModeKey);
      if (!mounted || stored == null) return;
      for (final mode in ProjectViewMode.values) {
        if (mode.name == stored) {
          setState(() => _sharedViewMode = mode);
          return;
        }
      }
    } catch (error) {
      debugPrint('Shared tile preference could not be restored: $error');
    }
  }

  Future<void> _selectWorksViewMode(ProjectViewMode mode) async {
    setState(() => _worksViewMode = mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_worksViewModeKey, mode.name);
    } catch (error) {
      debugPrint('Works tile preference could not be saved: $error');
    }
  }

  Future<void> _loadWorksViewMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.readString(_worksViewModeKey);
      if (!mounted || stored == null) return;
      for (final mode in ProjectViewMode.values) {
        if (mode.name == stored) {
          setState(() => _worksViewMode = mode);
          return;
        }
      }
    } catch (error) {
      debugPrint('Works tile preference could not be restored: $error');
    }
  }

  ProjectViewMode _effectiveViewMode(BuildContext context) =>
      _userViewMode ??
      switch (tileScreenClassForWidth(MediaQuery.sizeOf(context).width)) {
        TileScreenClass.phone => ProjectViewMode.small,
        TileScreenClass.tablet => ProjectViewMode.medium,
        TileScreenClass.desktop => ProjectViewMode.large,
      };

  // 一覧のスクロール位置を覚える区分に使う表示サイズ。表示サイズを選んで
  // いない間は、最初に決まったもののままにする：窓の幅が境（600px・1000px）を
  // またいで表示サイズが変わるたびに区分まで変えると、一覧が先頭へ戻る。
  ProjectViewMode? _autoViewModeAtOpen;

  ProjectViewMode _scrollMemoryViewMode(BuildContext context) =>
      _userViewMode ?? (_autoViewModeAtOpen ??= _effectiveViewMode(context));

  Future<void> _loadProjectViewMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.readString(_projectViewModeKey);
      if (!mounted || saved == null) return;
      for (final mode in ProjectViewMode.values) {
        if (mode.name == saved) {
          setState(() => _userViewMode = mode);
          return;
        }
      }
    } catch (error) {
      debugPrint('Project tile preference could not be restored: $error');
    }
  }

  Future<void> _selectProjectViewMode(ProjectViewMode mode) async {
    // いま出ている表示サイズを、開いたときの表示サイズの区分で覚えている
    // とき（窓の幅が境をまたいだ後）は、区分をその表示サイズへ替え、読んで
    // いた所を新しい区分へ引き継ぐ。並びは変わらないので一覧を動かさない。
    final positions = _projectScrollController.positions;
    final handOver =
        mode == _effectiveViewMode(context) &&
            mode != _scrollMemoryViewMode(context) &&
            positions.length == 1 &&
            positions.single.hasPixels
        ? positions.single.pixels
        : null;
    setState(() => _userViewMode = mode);
    if (handOver != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final positions = _projectScrollController.positions;
        if (!mounted || positions.length != 1) return;
        final position = positions.single;
        position.jumpTo(
          handOver.clamp(position.minScrollExtent, position.maxScrollExtent),
        );
      });
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_projectViewModeKey, mode.name);
    } catch (error) {
      debugPrint('Project tile preference could not be saved: $error');
    }
  }

  // 選んだ並び順と「お気に入りのみ」は起動し直しても引き継ぐ（作品一覧・
  // 共有・ゴミ箱と同じく設定に残す。設定の引き継ぎにも入る）。initState で
  // 設定から同期で戻すので、最初のフレームから選んだ並びで出る。
  ProjectSortMode _sortMode = ProjectSortMode.updatedDesc;
  SettingsService? _listFilterSettings;

  void _restoreProjectFilters() {
    final saved = _listFilterSettings!.homeListFilters(HomeList.projects);
    _sortMode = _savedSortMode(saved.sort);
    _showFavoritesOnly = saved.favoritesOnly;
  }

  // 設定の引き継ぎで読み込んだ並び順・絞り込みを、開いている一覧にも当てる
  // （絞り込みが変わったら、手で切り替えたときと同じく選ぶのを終える）。
  void _onListFiltersReloaded() {
    if (!mounted) return;
    final favouritesBefore = _showFavoritesOnly;
    setState(() {
      _restoreProjectFilters();
      if (_showFavoritesOnly != favouritesBefore) {
        _selectedIds.clear();
        _isSelectionMode = false;
      }
    });
  }

  void _rememberProjectSort() {
    _listFilterSettings?.updateHomeListFilters(
      HomeList.projects,
      sort: _sortMode.name,
    );
  }

  bool _isSelectionMode = false;
  final Set<String> _selectedIds = {};
  Set<String> _visibleLibraryIds = const {};
  // 複数選択モードの切り取り・コピー・貼り付け。フォルダ間の移動を手軽に
  // するための内部クリップボード（アプリを離れると保持しない、
  // セッション内のみのUI状態）。_clipboardIsCutがtrueなら切り取り（貼り付け
  // で移動し1回でクリップボードを空にする）、falseならコピー（貼り付けは
  // 複製し、繰り返し貼り付け可能）。フォルダは複製の実装を持たないため、
  // コピー時は選択にプロジェクトのみを含める（フォルダが混在していれば
  // コピー操作自体を無効化する）。
  final Set<String> _clipboardProjectIds = {};
  final Set<String> _clipboardFolderIds = {};
  HomePasteArea _clipboardSourceArea = HomePasteArea.projects;
  HomeClipboardEntry? _otherClipboard;
  bool _sharedOutgoing = false;
  bool _clipboardIsCut = false;
  bool _showFavoritesOnly = false;
  bool _isSearching = false;
  // false: project/folder name keyword search, true: project tag search.
  // The search bar toggle swaps these modes like a play/pause control.
  bool _searchByTag = false;
  String _searchQuery = '';
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  // 画面全体のショートカット（全選択・コピー等）を受けるフォーカス。
  // 検索欄から抜けたら（Enter・閉じる・タブの切り替え）ここへ戻す。
  // Tabでは止まらない（以前は＋の浮かぶボタンと戻る矢印の間に、何も
  // 光らない止まり先が1つあった）。
  final _homeFocus = FocusNode(debugLabel: 'Home', skipTraversal: true);
  StreamSubscription<String>? _sharedFileSub;
  // 現在開いているフォルダ（フォルダは複数階層に対応・
  // パンくずリストで現在位置を表示）。nullはルート直下。
  String? _currentFolderId;
  // 新規追加系のFAB（＋ボタン）はプロジェクトタブ・作品一覧タブでのみ
  // 表示する（ブクマ済みタブに新規作成の導線があるのは不自然なため）。
  int _currentTabIndex = 0;

  /// 読めない保存項目を、この起動でもう知らせたか。
  static bool _unreadableSavedItemsAnnounced = false;

  /// 保存の中の読めない項目（元のデータは一覧に残してあり、起動のたびに
  /// 読み直す）を知らせ、「エラーの記録」を開けるようにする。
  void _announceUnreadableSavedItems() {
    if (!mounted || _unreadableSavedItemsAnnounced) return;
    final count = SavedListCarryOver.total;
    if (count == 0) return;
    _unreadableSavedItemsAnnounced = true;
    final l10n = AppLocalizations.of(context)!;
    // ホームを離れた後に押されても開けるように、移る先は先に取っておく。
    final router = GoRouter.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: const Key('homeUnreadableSavedItemsNotice'),
        persist: false,
        content: Text(l10n.savedListUnreadableNotice(count)),
        action: SnackBarAction(
          label: l10n.settingsErrorLogTitle,
          onPressed: () => router.push('/settings/error-log'),
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.openWorks != oldWidget.openWorks) {
      // ほかの画面から「作品一覧を開く」で戻った：上の画面は閉じる途中で、
      // フォーカスはまだその画面の（もう使えない）要素にある。一覧にフォーカスは
      // 無いので調べない（調べると、閉じる途中の要素の祖先をたどって例外に
      // なった。書き出しの連番の知らせの「作品一覧を開く」）。
      _tabChangedByRoute = true;
      try {
        _tabController.index = widget.openWorks ? 1 : 0;
      } finally {
        _tabChangedByRoute = false;
      }
    }
  }

  /// [didUpdateWidget]が画面の移りでタブを替えている間。
  bool _tabChangedByRoute = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentTabIndex = widget.openWorks ? 1 : 0;
    // キャンバス・タイムラインから家のボタンで戻ったときも、開いていたフォルダを
    // 開いたまま（以前は一番上へ戻り、作品のあるフォルダを開き直す必要があった）。
    final projects = context.read<ProjectService>();
    final rememberedFolder = projects.homeProjectFolderId;
    if (rememberedFolder != null &&
        projects.folders.any((folder) => folder.id == rememberedFolder)) {
      _currentFolderId = rememberedFolder;
    }
    _tabController = _HomeTabController(
      length: 4,
      vsync: this,
      initialIndex: _currentTabIndex,
    );
    _projectScrollController.addListener(_syncProjectsCanGoUp);
    // 保存の中に読めない項目があれば、起動ごとに1回だけ知らせる。
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _announceUnreadableSavedItems(),
    );
    _tabController.addListener(() {
      if (_tabController.index != _currentTabIndex) {
        final wasSearching = _isSearching;
        final focusInPage = _focusIsInListArea();
        setState(() {
          _currentTabIndex = _tabController.index;
          _selectedIds.clear();
          _visibleLibraryIds = const {};
          _isSelectionMode = false;
          _resetProjectSearch();
        });
        if (wasSearching && _currentTabIndex != 0) {
          _homeFocus.requestFocus();
        } else if (focusInPage) {
          _focusSelectedTab();
        }
      }
    });
    _loadProjectViewMode();
    _listFilterSettings = context.read<SettingsService>()
      ..homeListFiltersReloaded.addListener(_onListFiltersReloaded);
    _restoreProjectFilters();
    _loadWorksViewMode();
    _loadSharedViewMode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduleFirstLaunchCheck();
      _initShareIntentHandling();
    });
  }

  // 知らせの出し先（破棄の中では探せないので覚えておく）。
  ScaffoldMessengerState? _messenger;

  // ホームの上に別の画面を積むと動き出す、ホームの画面の後ろの動き。
  Animation<double>? _coveredBy;

  // タブの一覧（上のバー・貼り付けの欄・選択中の操作バーの下）。
  final GlobalKey _listAreaKey = GlobalKey();

  // タブの見出し（タブを替えたとき、前のタブの中身にあったフォーカスを移す先）。
  final GlobalKey _tabBarKey = GlobalKey(debugLabel: 'homeTabBar');

  /// キーボードのフォーカスがタブの中身（一覧・その見出し）にあるか。
  bool _focusIsInListArea() {
    if (_tabChangedByRoute) return false;
    final area = _listAreaKey.currentContext;
    final focused = FocusManager.instance.primaryFocus?.context;
    if (area == null || focused == null) return false;
    var found = false;
    focused.visitAncestorElements((element) {
      found = identical(element, area);
      return !found;
    });
    return found;
  }

  /// 選んだタブ（見出し）へフォーカスを移す。マウス・指でタブを替えると、
  /// フォーカスは前のタブの中身に残り（隠れたページは、フォーカスがある間
  /// 破棄されない）、次のTabで前のタブへスクロールして戻った。キーボードで
  /// タブを選んだときと同じく、次のTabで新しいタブの中身へ進む。
  void _focusSelectedTab() {
    final tabs = _tabBarKey.currentContext;
    if (tabs == null) return;
    final key = ValueKey('home_tab_${_tabController.index}');
    Element? tab;
    void visit(Element element) {
      if (tab != null) return;
      if (element.widget.key == key) {
        tab = element;
        return;
      }
      element.visitChildElements(visit);
    }

    tabs.visitChildElements(visit);
    final node = tab == null
        ? null
        : Focus.maybeOf(tab!, createDependency: false);
    (node ?? _homeFocus).requestFocus();
  }

  // 一覧の下に浮かぶボタンの並び（Tabで進んだ部品をこの上まで送り出す）。
  // GlobalKeyにすると、Scaffoldが退場アニメーションの間だけ古いボタンを
  // 木に残すため、幅の切り替えですぐ戻ったときに同じキーが2つになって
  // 落ちた。値キーにして、要るときに木から探す。
  static const _floatingActionsKey = ValueKey('homeFloatingActions');

  Element? _floatingActionsElement() {
    if (!mounted) return null;
    Element? found;
    void visit(Element element) {
      if (element.widget.key == _floatingActionsKey) found = element;
      element.visitChildElements(visit);
    }

    (context as Element).visitChildElements(visit);
    return found;
  }

  void _syncFloatingActionsClearance() {
    if (!mounted || _usesProjectFooter(context)) return;
    final view = _listAreaKey.currentContext?.findRenderObject();
    final actions = _floatingActionsElement()?.findRenderObject();
    if (view is! RenderBox ||
        actions is! RenderBox ||
        !view.hasSize ||
        !actions.hasSize) {
      return;
    }
    final listEnd = view.localToGlobal(Offset(0, view.size.height)).dy;
    final actionsTop = actions.localToGlobal(Offset.zero).dy;
    final clearance = (listEnd - actionsTop + _homeFloatingActionsGap).clamp(
      0.0,
      view.size.height,
    );
    if (_floatingActionsClearance != clearance) {
      setState(() => _floatingActionsClearance = clearance);
    }
  }

  bool _usesProjectFooter(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return _currentTabIndex == 0 &&
        ((size.height <= 400 && !_isSelectionMode && !_hasClipboard) ||
            (size.width >= 1000 && size.height <= 600));
  }

  // プロジェクトの一覧の見出し（お気に入りの絞り込み・並び順・パンくず）。
  // 一覧は見る範囲（お気に入りだけ・フォルダ・検索）ごとに作り直してスクロール
  // 位置を覚えるが、見出しはこのキーで作り直さずに移す。作り直すと、
  // キーボードで押した「お気に入り」の絞り込みからフォーカスが外れて画面の
  // 根へ戻り、もう一度押して戻すのにTabを何度も押し直すことになった。
  final GlobalKey _projectListHeaderKey = GlobalKey(
    debugLabel: 'homeProjectListHeader',
  );

  // コピー・切り取り・貼り付けの知らせを広げてよい上端（画面の座標）：
  // タブの一覧の上端（上のバー・貼り付けの欄は覆わない）。ホームの上に別の
  // 画面を積んでいる間は、知らせはその画面に出るので分からない（null）。
  double? _noticeCeiling() {
    final covered = _coveredBy;
    if (!mounted || (covered != null && !covered.isDismissed)) return null;
    final box = _listAreaKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
    final route = ModalRoute.of(context);
    final covered = route?.secondaryAnimation;
    if (!identical(covered, _coveredBy)) {
      _coveredBy?.removeStatusListener(_onCoveredChanged);
      _enteringBy?.removeStatusListener(_onEnteringChanged);
      _coveredBy = covered?..addStatusListener(_onCoveredChanged);
    }
    final entering = route?.animation;
    if (!identical(entering, _enteringBy)) {
      _enteringBy?.removeStatusListener(_onEnteringChanged);
      _enteringBy = entering?..addStatusListener(_onEnteringChanged);
    }
    _scheduleFirstLaunchCheck();
  }

  // この画面へ入る動き。終わったところで初回の案内を出す。
  Animation<double>? _enteringBy;

  void _onEnteringChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _scheduleFirstLaunchCheck();
    }
  }

  // 別の画面（ヘルプ・キャンバス等）を上に積んだら、「貼り付けを押して
  // ください」というコピー・切り取りの知らせを閉じる（その画面には貼り付けが
  // 無い）。コピー・切り取りそのものは残り、戻れば貼り付けられる。メニュー・
  // ダイアログは画面の後ろの動きを動かさないので閉じない。
  void _onCoveredChanged(AnimationStatus status) {
    if (status == AnimationStatus.forward ||
        status == AnimationStatus.completed) {
      _closeClipboardNotice();
    }
    // 上の画面が閉じてホームへ戻ったところでも、初回の案内がまだなら出す。
    if (status == AnimationStatus.dismissed) {
      _scheduleFirstLaunchCheck();
    }
  }

  @override
  void dispose() {
    // 履歴ごと置き換えてホームを離れたときも、コピー・切り取りの知らせを
    // 次の画面に残さない（クリップボードはホームと一緒に無くなる）。
    _coveredBy?.removeStatusListener(_onCoveredChanged);
    _closeClipboardNotice();
    WidgetsBinding.instance.removeObserver(this);
    _listFilterSettings?.homeListFiltersReloaded.removeListener(
      _onListFiltersReloaded,
    );
    _tabController.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    _homeFocus.dispose();
    _projectScrollController.dispose();
    _projectsCanGoUp.dispose();
    _fabMini.dispose();
    _pasteTapGuard?.cancel();
    _sharedFileSub?.cancel();
    super.dispose();
  }

  /// .niashare受信フロー：OSから共有ファイルを開いた場合の処理。
  void _initShareIntentHandling() {
    final service = context.read<ShareIntentService>();
    final initialUri = service.pendingInitialUri;
    if (initialUri != null) {
      service.pendingInitialUri = null;
      _handleSharedUri(initialUri);
    }
    _sharedFileSub = service.onFileReceived.listen(_handleSharedUri);
  }

  Future<void> _handleSharedUri(String uri) async {
    if (!mounted) return;
    File? copy;
    try {
      final String localPath;
      final source = Uri.parse(uri);
      if (source.scheme == 'file') {
        final file = File.fromUri(source);
        final stat = await file.stat();
        if (stat.type != FileSystemEntityType.file || stat.size == 0) {
          throw const SharedFileReadException(SharedFileReadFailure.unreadable);
        }
        final limit = maxShareIntentBytes();
        if (stat.size > limit) {
          throw SharedFileReadException(
            SharedFileReadFailure.tooLarge,
            bytes: limit,
          );
        }
        localPath = file.path;
      } else {
        // Copied to the cache a chunk at a time: the file is never held in
        // memory before the work is read from it.
        copy = await context.read<ShareIntentService>().copyUriToCache(uri);
        if (!mounted) return;
        localPath = copy.path;
      }
      final data = await NiaproSerializer.loadShare(localPath);
      if (mounted) await _confirmSharedFileImport(data);
    } catch (error, stack) {
      if (error is! SharedFileReadException) {
        AppErrorReporter.record(error, stack);
      }
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        final message = switch (error) {
          SharedFileReadException(
            failure: SharedFileReadFailure.tooLarge,
            :final bytes,
          ) =>
            l10n.homeSharedFileTooLarge(
              fileSizeLabel(l10n, bytes ?? maxShareIntentBytes()),
            ),
          SharedFileReadException(
            failure: SharedFileReadFailure.noSpace,
            :final bytes?,
          ) =>
            l10n.homeSharedFileNoSpace(fileSizeLabel(l10n, bytes)),
          _ => l10n.homeSharedFileUnreadable,
        };
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (copy != null) await ShareIntentService.discardCopy(copy);
    }
  }

  /// 受け取った作品を取り込み、取り込めたら入った所（共有の「受け取った
  /// もの」）を出す。以前は知らせが「プロジェクトタブへ追加しました」と言い、
  /// 作品はプロジェクトのタブに無く、どこへ入ったか分からなかった。
  Future<void> _confirmSharedFileImport(NiaproData data) async {
    final imported = await importReceivedWork(context, data);
    if (!imported || !mounted) return;
    setState(() {
      _sharedOutgoing = false;
      _selectedIds.clear();
      _visibleLibraryIds = const {};
      _isSelectionMode = false;
    });
    _tabController.animateTo(2);
  }

  // 初回の案内を出している間・出し終わった後。同じホームで二重に出さない。
  bool _firstLaunchGuideOpen = false;
  bool _firstLaunchGuideDone = false;
  bool _firstLaunchCheckQueued = false;

  /// 初回の案内を、ホームが前面に出て遷移が終わったところで出す。
  ///
  /// 以前はinitState直後の1回だけ調べていた。その時点でホームがまだ
  /// 前面でない・遷移の途中だと案内が出ず、次にホームが作り直される
  /// （PCのレールで設定へ行って戻る等）まで出なかった。前面に戻るたび・
  /// 遷移が終わるたびに調べ直し、前面で遷移が終わっているときだけ出す。
  void _scheduleFirstLaunchCheck() {
    if (_firstLaunchGuideOpen || _firstLaunchGuideDone) return;
    if (_firstLaunchCheckQueued) return;
    _firstLaunchCheckQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _firstLaunchCheckQueued = false;
      if (!mounted || _firstLaunchGuideOpen || _firstLaunchGuideDone) return;
      final route = ModalRoute.of(context);
      // Routerの外（部品だけを載せたtest）では今までどおりすぐ出す。
      if (route != null) {
        if (!route.isCurrent) return;
        final animation = route.animation;
        if (animation != null &&
            animation.status != AnimationStatus.completed &&
            animation.status != AnimationStatus.dismissed) {
          // 遷移の途中。終わったところで _onEnteringChanged が調べ直す。
          return;
        }
        final covered = route.secondaryAnimation;
        if (covered != null && covered.status != AnimationStatus.dismissed) {
          // 上に別の画面がいる。閉じたところで _onCoveredChanged が調べ直す。
          return;
        }
      }
      _checkFirstLaunch();
    });
  }

  void _checkFirstLaunch() {
    final settings = context.read<SettingsService>();
    if (!settings.isFirstLaunch) {
      _firstLaunchGuideDone = true;
      return;
    }
    _firstLaunchGuideOpen = true;
    // 初回起動は図つきの使い方（6ページ）。「スキップ」「はじめる」は見たことを
    // 保存できてから閉じる。使い方のあとに1度だけ、ログインボーナスの
    // ログインのお誘いを出す（初回起動に規約同意の画面は無いため、初回起動の
    // 流れの終わりである使い方のあとを合図にする）。
    unawaited(
      AppTutorial.show(context, onFinish: settings.markFirstLaunchDone).then((
        _,
      ) {
        _firstLaunchGuideOpen = false;
        // 見たことが保存できていれば二度と出さない。保存できずに閉じた
        // （画面の置き換え等）ときは、次に前面へ戻ったところでまた出す。
        _firstLaunchGuideDone = !settings.isFirstLaunch;
        if (mounted && _firstLaunchGuideDone) {
          unawaited(maybeShowFirstLaunchLoginBonusInvite(context));
        }
      }),
    );
  }

  // 現在の並び替えが名前基準かどうか（項目自体はProjectSortMode
  // ［名前昇順/降順・更新日時昇順/降順］の4値のままだが、UI上は
  // 「項目（名前／更新日時）」と「昇順/降順」を別々の操作にする）。
  bool get _sortByName =>
      _sortMode == ProjectSortMode.nameAsc ||
      _sortMode == ProjectSortMode.nameDesc;
  bool get _sortAscending =>
      _sortMode == ProjectSortMode.nameAsc ||
      _sortMode == ProjectSortMode.updatedAsc;

  void _setSortByName(bool byName) {
    if (byName == _sortByName) return;
    setState(() {
      _sortMode = byName
          ? ProjectSortMode.nameAsc
          : ProjectSortMode.updatedDesc;
    });
    _rememberProjectSort();
  }

  void _toggleSortDirection() {
    setState(() {
      _sortMode = switch (_sortMode) {
        ProjectSortMode.nameAsc => ProjectSortMode.nameDesc,
        ProjectSortMode.nameDesc => ProjectSortMode.nameAsc,
        ProjectSortMode.updatedAsc => ProjectSortMode.updatedDesc,
        ProjectSortMode.updatedDesc => ProjectSortMode.updatedAsc,
      };
    });
    _rememberProjectSort();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // タブの項目名をアイコンの横に並べられる幅ならタブの高さは 48px、
    // 並べられない幅（390pxなど）では項目名をアイコンの下に出す縦並びに
    // して 56px にする。11px の名前も入らない狭い幅ではアイコンのみで
    // 48px に戻る（1px単位の改善提案、2026-12-03）。PCは検索欄
    // （48px＋余白）が同じ段に入るので常に 56px（_homeTabBarHeight）。
    final tabLabels = [
      l10n.homeTabProjects,
      l10n.homeTabWorks,
      l10n.homeTabShared,
      l10n.homeTabTrash,
    ];
    final screenSize = MediaQuery.sizeOf(context);
    final pc = isPcLayout(context);
    // 横向きで高さが足りない画面では、ヘッダー（題の段＋タブの段＋案内）が
    // 画面の半分近くを占めていたので、段を薄くし案内は出さない
    // （LoginBonusSignInBanner側でも同じ条件で隠す）。
    final shortLandscape =
        screenSize.width > screenSize.height && screenSize.height < 500;
    final tabBarHeight = _homeTabBarHeight(
      context,
      tabLabels,
      // PCでは左レール・検索欄・追加ボタンの分だけタブの幅が狭いので、
      // 実際にタブへ残る幅で名前の出し方（高さ）を決める。
      pc
          ? screenSize.width -
                (pcNavRailWidth(context) + 1) -
                _pcSearchFieldWidth(context, l10n) -
                (_currentTabIndex == 0 ? 48 : 0) -
                _pcHeaderAddReserve(context, l10n)
          : screenSize.width,
    );
    // On very short viewports the floating add button can cover most of the
    // trailing card's menu. Reserve a footer so their hit areas stay separate.
    final useProjectFooter = _usesProjectFooter(context);
    final contextualToolbar = _buildContextualToolbar(l10n);
    _tabController.reduceMotion = MediaQuery.disableAnimationsOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncProjectsCanGoUp();
      _syncFloatingActionsClearance();
    });

    // マウス/キーボード入力・左手デバイス：設定画面「ショートカット設定」
    // で割り当てたキーで、全選択・コピー・切り取り・貼り付けを
    // 行えるようにする。
    // 入力欄にフォーカスがある間は画面のショートカットを止める
    // （TypingAwareShortcuts）。入力を終えたら画面のフォーカスへ戻す。
    final content = TypingAwareShortcuts(
      bindings: _buildShortcutBindings(context),
      screenFocus: _homeFocus,
      child: Focus(
        focusNode: _homeFocus,
        autofocus: true,
        child: Scaffold(
          key: _scaffoldKey,
          appBar: AppBar(
            toolbarHeight: shortLandscape ? 50 : null,
            // PCでは右端を下段（検索欄・追加ボタン、右余白12px）と
            // そろえる（☰だけ画面端に浮いて見えた）。
            actionsPadding: pc
                ? const EdgeInsets.only(right: 12)
                : EdgeInsets.zero,
            automaticallyImplyLeading: false,
            // 小画面のProjectsタブだけ12px、検索欄を持つ他タブは16pxの左余白を保つ。
            // 幅400px未満では題の左の余白を詰める（左上の矢印・表示サイズ・
            // 検索・メニューのボタンで幅が残らず、題が出せなかった）。検索中は
            // 検索の種類のボタン・入力欄が矢印に近づきすぎるので詰めない。
            titleSpacing:
                !_isSearching && MediaQuery.sizeOf(context).width < 400
                ? 0
                : MediaQuery.sizeOf(context).width < 600 &&
                      _currentTabIndex == 0
                ? 12
                : 16,
            // 起動画面へ戻る矢印は上のバーの左上（どのタブでも同じ場所、
            // 所有者の指定 2026-11-22。11-17に左下の浮かぶボタンへ移したのを
            // 戻した）。左下は一覧の一番上へ戻る「↑」。
            leading: IconButton(
              key: const Key('homeBackToSplashButton'),
              icon: const Icon(Icons.arrow_back),
              tooltip: l10n.homeBackToSplashTooltip,
              onPressed: () => context.go('/'),
            ).tooltipsBelowTabs(),
            title: _isSearching && !pc
                ? Row(
                    children: [
                      if (_currentTabIndex == 0)
                        IconButton(
                          key: const Key('homeSearchTagToggle'),
                          icon: Icon(
                            _searchByTag ? Icons.search : Icons.sell_outlined,
                            color: Theme.of(
                              context,
                            ).appBarTheme.foregroundColor,
                          ),
                          // 上部バー（メニューの面）の印。題・下段の中の
                          // ボタンにはAppBarの前景色が届かず、本文の文字色に
                          // なって面と同色で見えなかった。
                          color: Theme.of(context).appBarTheme.foregroundColor,
                          // 押すとどちらで探すようになるか（印も同じ）。
                          tooltip: _searchByTag
                              ? l10n.homeSearchHint
                              : l10n.creativePanelTagSearchHint,
                          onPressed: () {
                            _changeProjectScope(
                              () => _searchByTag = !_searchByTag,
                            );
                            _searchFocus.requestFocus();
                          },
                        ),
                      Expanded(
                        child: CallbackShortcuts(
                          bindings: {_escapeOnce: _escapeInSearch},
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final hint = _searchHint(l10n);
                              final themeHint = Theme.of(
                                context,
                              ).inputDecorationTheme.hintStyle;
                              // 塗った入力欄は、左右の余白にさらに4pxずつ
                              // 空ける（Materialの入力欄の決まり）。
                              final showsText = _searchHintFits(
                                context,
                                hint,
                                constraints.maxWidth - 8,
                              );
                              return TextField(
                                key: const Key('homeSearchInput'),
                                controller: _searchController,
                                focusNode: _searchFocus,
                                // 入力の行もヒントと同じ行の高さにする（打った
                                // 字とヒントの縦の位置をそろえる）。
                                style: const TextStyle(
                                  height: _searchHintLineHeight,
                                ),
                                textAlignVertical: TextAlignVertical.center,
                                decoration: InputDecoration(
                                  // ヒントの字はいつもの大きさで1行に入るときだけ
                                  // 出す。入らない幅では字を縮めず・「…」で切らず、
                                  // 探す物の印だけにする（所有者の判断、
                                  // 2026-11-16。読み上げはヒントの文）。
                                  hintText: showsText ? hint : null,
                                  hint: showsText
                                      ? null
                                      : Icon(
                                          _currentTabIndex == 0 && _searchByTag
                                              ? Icons.sell_outlined
                                              : Icons.search,
                                          semanticLabel: hint,
                                          color:
                                              WidgetStateProperty.resolveAs(
                                                themeHint,
                                                const <WidgetState>{},
                                              )?.color ??
                                              Theme.of(context).hintColor,
                                        ),
                                  hintMaxLines: 1,
                                  // 渡したヒントの書式はテーマのもの（メニューの
                                  // 文字色）に置き換わるので、テーマの書式に
                                  // 行の高さだけを足す（大きさは変えない）。
                                  hintStyle: WidgetStateTextStyle.resolveWith(
                                    (states) =>
                                        (WidgetStateProperty.resolveAs(
                                                  themeHint,
                                                  states,
                                                ) ??
                                                const TextStyle())
                                            .copyWith(
                                              height: _searchHintLineHeight,
                                            ),
                                  ),
                                  // 打ち始めたら、ヒントの高さを残さない（打った
                                  // 字の行を隣のボタンと縦にそろえる）。
                                  maintainHintSize: false,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                  border: InputBorder.none,
                                ),
                                onChanged: (v) =>
                                    _changeProjectScope(() => _searchQuery = v),
                                onEditingComplete: _homeFocus.requestFocus,
                                onTapOutside: (event) {
                                  if (event.kind != PointerDeviceKind.touch &&
                                      _searchFocus.hasFocus) {
                                    _homeFocus.requestFocus();
                                  }
                                },
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ).tooltipsBelowTabs()
                // 入らない幅では題を出さない（省略記号で切らない）。
                : FitOrHideTitle(switch (_currentTabIndex) {
                    1 => l10n.homeTabWorks,
                    2 => l10n.homeTabShared,
                    3 => l10n.homeTabTrash,
                    _ => l10n.homeTabProjects,
                  }),
            actions: [
              if (_isSearching && !pc)
                IconButton(
                  key: const Key('homeSearchCloseButton'),
                  icon: const Icon(Icons.close),
                  tooltip: l10n.commonClose,
                  onPressed: _closeProjectSearch,
                ).tooltipsBelowTabs()
              else ...[
                if (_currentTabIndex <= 2 &&
                    pc &&
                    MediaQuery.textScalerOf(context).scale(1) <= 1.3)
                  // PCでは表示切替を開閉メニューではなく常設のセグメントで
                  // （文字が大きいときはセグメントが上部バーに収まらず
                  // 押せなくなるので、スマホと同じ開閉メニューにする）
                  // 出す（タイル大・中・小と詳細を1回押して切り替える。
                  // 詳細の大きさは詳細を選んだあとも同じセグメントの大・中・
                  // 小で変えられるよう、詳細中は大きさの印を詳細側へ寄せる）。
                  _HomeViewModeSegment(
                    key: const Key('homeViewModeSegment'),
                    value: switch (_currentTabIndex) {
                      1 => _effectiveWorksViewMode(context),
                      2 => _effectiveSharedViewMode(context),
                      _ => _effectiveViewMode(context),
                    },
                    onChanged: (mode) {
                      switch (_currentTabIndex) {
                        case 0:
                          _selectProjectViewMode(mode);
                        case 1:
                          _selectWorksViewMode(mode);
                        case 2:
                          _selectSharedViewMode(mode);
                      }
                    },
                  ).tooltipsBelowTabs()
                else if (_currentTabIndex <= 2)
                  // 開いているタブの今の表示サイズに印を付ける。
                  ProjectViewModeMenu(
                    key: const Key('homeCollectionViewModeMenu'),
                    value: switch (_currentTabIndex) {
                      1 => _effectiveWorksViewMode(context),
                      2 => _effectiveSharedViewMode(context),
                      _ => _effectiveViewMode(context),
                    },
                    onChanged: (mode) {
                      switch (_currentTabIndex) {
                        case 0:
                          _selectProjectViewMode(mode);
                        case 1:
                          _selectWorksViewMode(mode);
                        case 2:
                          _selectSharedViewMode(mode);
                      }
                    },
                  ).tooltipsBelowTabs(),
                if (!pc)
                  IconButton(
                    key: const Key('homeSearchButton'),
                    icon: const Icon(Icons.search),
                    tooltip: l10n.commonSearch,
                    onPressed: _openProjectSearch,
                  ).tooltipsBelowTabs(),
              ],
              IconButton(
                key: const Key('homeMenuButton'),
                icon: const Icon(Icons.menu),
                tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
                onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
              ).tooltipsBelowTabs(),
            ],
            // 標準のTabBarは項目名の文字数に関わらず均等4分割になるため、
            // 「プロジェクト」のように長い項目名が「共有」等の短い項目名と
            // 同じ幅しか確保できず、文字が見切れてしまっていた。各項目名の
            // 実際の描画幅を計測し、その比率でタブ幅を配分する独自実装へ
            // 差し替える（TabControllerはTabBarViewと共通）。
            bottom: PreferredSize(
              preferredSize: Size.fromHeight(tabBarHeight),
              child: KeyedSubtree(
                key: _tabBarKey,
                child: pc
                    ? Row(
                        children: [
                          Expanded(
                            child: _HomeTabBar(
                              controller: _tabController,
                              currentIndex: _currentTabIndex,
                              labels: tabLabels,
                            ),
                          ),
                          // 検索欄はPCでは常設（タブと同じ段）。打つと検索中
                          // になり、消すと元のフォルダ表示へ戻る。
                          SizedBox(
                            width: _pcSearchFieldWidth(context, l10n),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              child: TextField(
                                key: const Key('homeSearchInput'),
                                controller: _searchController,
                                focusNode: _searchFocus,
                                textAlignVertical: TextAlignVertical.center,
                                decoration: InputDecoration(
                                  // ヒントが欄の幅に入らないときは字を切らず、
                                  // 印だけにする（スマホの検索欄と同じ決まり）。
                                  hintText:
                                      _searchHintWidth(
                                                context,
                                                _searchHint(l10n),
                                              ) +
                                              88 <=
                                          _pcSearchFieldWidth(context, l10n)
                                      ? _searchHint(l10n)
                                      : null,
                                  prefixIcon: Icon(
                                    Icons.search,
                                    semanticLabel: _searchHint(l10n),
                                  ),
                                  suffixIcon: _searchQuery.isEmpty
                                      ? null
                                      : IconButton(
                                          key: const Key(
                                            'homeSearchCloseButton',
                                          ),
                                          icon: const Icon(Icons.close),
                                          tooltip: l10n.commonClose,
                                          onPressed: _closeProjectSearch,
                                        ).tooltipsBelowTabs(inTabRow: true),
                                  isDense: true,
                                  // 押せる大きさ48px以上にする（40pxでは
                                  // 検索欄も中の閉じるボタンも48×48の
                                  // 決まりに足りなかった）。タブの段は
                                  // PCでは56pxにして、上下4pxずつの
                                  // 余白を保つ（[_homeTabBarHeight]）。
                                  // 高さを決めないと欄が52px＋余白8pxで
                                  // 段を60pxに押し広げ、上部バーが44pxに
                                  // 潰れて表示切替セグメントの下が切れた。
                                  constraints: const BoxConstraints(
                                    minHeight: 48,
                                    maxHeight: 48,
                                  ),
                                  contentPadding: EdgeInsets.zero,
                                  border: const OutlineInputBorder(
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(24),
                                    ),
                                  ),
                                ),
                                onChanged: (v) => _changeProjectScope(() {
                                  _searchQuery = v;
                                  _isSearching = v.isNotEmpty;
                                }),
                                onEditingComplete: _homeFocus.requestFocus,
                              ),
                            ),
                          ),
                          if (_currentTabIndex == 0)
                            IconButton(
                              key: const Key('homeSearchTagToggle'),
                              icon: Icon(
                                _searchByTag
                                    ? Icons.search
                                    : Icons.sell_outlined,
                                color: Theme.of(
                                  context,
                                ).appBarTheme.foregroundColor,
                              ),
                              // 上部バー（メニューの面）の印（題の中の
                              // 同じボタンと同じ理由で前景色を渡す）。
                              color: Theme.of(
                                context,
                              ).appBarTheme.foregroundColor,
                              tooltip: _searchByTag
                                  ? l10n.homeSearchHint
                                  : l10n.creativePanelTagSearchHint,
                              onPressed: () => _changeProjectScope(
                                () => _searchByTag = !_searchByTag,
                              ),
                            ).tooltipsBelowTabs(inTabRow: true),
                          // 追加は浮かぶボタンではなくヘッダーの段に置く
                          // （カードの操作を覆わない）。ゴミ箱タブでは出さない。
                          if (_currentTabIndex != 3 &&
                              !_isSelectionMode &&
                              !(_currentTabIndex == 2 && _sharedOutgoing))
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                end: 12,
                              ),
                              // PC密度テーマの最小高28pxがstyleの
                              // minimumSizeより優先されるため、枠で高さを
                              // 確保する（スマホ版はテーマ既定の48px）。
                              child: SizedBox(
                                height: pc ? 36 : null,
                                child: FilledButton.icon(
                                  key: const Key('homeAddButton'),
                                  // 検索欄（48px）と並ぶ段なので、PC密度の
                                  // 28pxより少し高く36pxにする（20px級に
                                  // 潰れて小さく見えた）。
                                  // スマホ版はテーマ既定の48pxのまま。
                                  style: pc
                                      ? FilledButton.styleFrom(
                                          minimumSize: const Size(0, 36),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 6,
                                          ),
                                        )
                                      : null,
                                  onPressed: () => switch (_currentTabIndex) {
                                    0 => _showAddChoiceSheet(context),
                                    2 => showCreateFolderNameDialog(
                                      context,
                                      (name) => context
                                          .read<ProjectService>()
                                          .createSharedFolder(name),
                                    ),
                                    _ => _createWorkFolderFromHeader(context),
                                  },
                                  icon: const Icon(Icons.add),
                                  label: Text(l10n.commonAdd),
                                ),
                              ),
                            ),
                        ],
                      )
                    : _HomeTabBar(
                        controller: _tabController,
                        currentIndex: _currentTabIndex,
                        labels: tabLabels,
                      ),
              ),
            ),
          ),
          endDrawer: _endDrawerReleased
              ? null
              : HomeDrawer(
                  key: _endDrawerKey,
                  refreshToken: _missionDrawerRefreshToken,
                  // 引き出しの「ログインボーナス」は、引き出しが閉じたあとも
                  // 使えるホーム画面の context で誘いとログインを進める。
                  onLoginBonusTap: () async {
                    final accepted = await showLoginBonusSignInInvite(context);
                    if (!context.mounted) return;
                    if (accepted) {
                      await connectGoogleAccount(context);
                    }
                  },
                ),
          // 引き出しの開閉で画面のショートカットを組み替える
          // （_buildShortcutBindings）。
          drawerBarrierDismissible: true,
          onEndDrawerChanged: (open) {
            if (!mounted) return;
            setState(() {
              if (open) _missionDrawerRefreshToken++;
            });
            if (!open) _releaseClosedEndDrawer();
          },
          body: NotificationListener<ScrollNotification>(
            onNotification: _onHomeScrollNotification,
            child: Column(
              children: [
                const LoginBonusSignInBanner(),
                Expanded(
                  child: HomeCollectionSelectionScope(
                    key: _listAreaKey,
                    active: _isSelectionMode,
                    selectedIds: Set<String>.of(_selectedIds),
                    onLongPress: _longPressLibraryEntry,
                    onToggle: _toggleLibraryEntry,
                    onVisibleIds: (prefix, ids) {
                      // TabBarView may prebuild adjacent off-screen tabs. Only
                      // the active collection can supply the Select All set.
                      final activePrefix = switch (_currentTabIndex) {
                        1 => 'work',
                        2 => _sharedOutgoing ? 'outgoing' : 'shared',
                        3 => 'trash',
                        _ => '',
                      };
                      if (prefix == activePrefix) _visibleLibraryIds = ids;
                    },
                    child: TabBarView(
                      controller: _tabController,
                      // The home gesture handles left swipes for the menu.
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        ProjectListWidget(
                          scrollController: _projectScrollController,
                          bottomClearance: useProjectFooter
                              ? 0
                              : _floatingActionsClearance,
                          header: Column(
                            key: _projectListHeaderKey,
                            children: [
                              // 保存先を読めなかったときは、空の一覧に見えて
                              // 作品が消えたと思わないよう知らせ、読み直せる
                              // ようにする。
                              if (context
                                  .watch<ProjectService>()
                                  .projectsLoadFailed)
                                ProjectsLoadFailureNotice(
                                  key: const Key('homeProjectsLoadFailed'),
                                  onRetry: () => context
                                      .read<ProjectService>()
                                      .retryLoadProjects(),
                                  screenFocus: _homeFocus,
                                ),
                              _HomeCollectionSortHeader(
                                leading: ChipFocusRing(
                                  builder: (context, focusSide) => FilterChip(
                                    side: focusSide,
                                    label: Text(
                                      l10n.homeFavoritesOnly,
                                      style: localizedHeadingStyle(
                                        context,
                                        TextStyle(
                                          color: _showFavoritesOnly
                                              ? Theme.of(
                                                  context,
                                                ).colorScheme.onPrimary
                                              : null,
                                        ),
                                      ),
                                    ),
                                    selectedColor: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                    checkmarkColor: Theme.of(
                                      context,
                                    ).colorScheme.onPrimary,
                                    selected: _showFavoritesOnly,
                                    onSelected: (v) => _changeProjectScope(
                                      () => _showFavoritesOnly = v,
                                    ),
                                  ),
                                ),
                                sortByName: _sortByName,
                                sortAscending: _sortAscending,
                                onSortByNameChanged: _setSortByName,
                                onToggleDirection: _toggleSortDirection,
                              ),
                              // フォルダ内移動時のパンくずリスト。言葉を入れて
                              // 探している間は全体から探すため出さない（検索を
                              // 開いただけで入力が空の間は、フォルダの中身を
                              // 出しているので残す）。
                              if (!_isSearching ||
                                  !ProjectListWidget.searchesEverywhere(
                                    _searchQuery,
                                    searchByTag: _searchByTag,
                                  ))
                                _buildBreadcrumb(),
                            ],
                          ),
                          // 読み込めなかった間は、上の知らせだけを出す（「プロ
                          // ジェクトがありません」とも、作成の案内とも言わない）。
                          hideEmptyState: context
                              .watch<ProjectService>()
                              .projectsLoadFailed,
                          // Keep bounded browsing scopes rather than every typed query.
                          key: PageStorageKey((
                            'home-projects',
                            _scrollMemoryViewMode(context),
                            _currentFolderId,
                            _showFavoritesOnly,
                            _isSearching,
                            _searchByTag,
                          )),
                          // 「共有」タブ（.niashareインポート由来）は別枠の
                          // 一覧のため、プロジェクトタブには表示しない。
                          projects: context
                              .watch<ProjectService>()
                              .projects
                              .where((p) => !p.isSharedImport)
                              .toList(),
                          viewMode: _effectiveViewMode(context),
                          sortMode: _sortMode,
                          isSelectionMode: _isSelectionMode,
                          selectedIds: _selectedIds,
                          cutIds: _clipboardIsCut
                              ? {
                                  ..._clipboardProjectIds,
                                  ..._clipboardFolderIds,
                                }
                              : const {},
                          // 長押しモードへ入ると同時に、長押しした項目自体も
                          // 選択状態にする（複数選択モードに入っただけで
                          // 何も選ばれていない状態を避ける）。
                          onLongPress: (id) => setState(() {
                            _isSelectionMode = true;
                            _selectedIds.add(id);
                          }),
                          onSelectionChanged: (id) => setState(() {
                            if (_selectedIds.contains(id)) {
                              _selectedIds.remove(id);
                            } else {
                              _selectedIds.add(id);
                            }
                            // 手動でのタップ操作によって選択が0件になった場合も、
                            // 「全解除」ボタンを押した時と同様に複数選択モードを
                            // 自動終了する。
                            if (_selectedIds.isEmpty) {
                              _isSelectionMode = false;
                            }
                          }),
                          showFavoritesOnly: _showFavoritesOnly,
                          searchQuery: _searchQuery,
                          searchByTag: _searchByTag,
                          currentFolderId: _currentFolderId,
                          onOpenFolder: _openProjectFolder,
                          onCreateProject: _pushNewProject,
                          onClearSearch: _closeProjectSearch,
                          onShowAll: () => _changeProjectScope(
                            () => _showFavoritesOnly = false,
                          ),
                        ),
                        _WorksTab(
                          bottomClearance: pc ? 0 : _floatingActionsClearance,
                          key: const PageStorageKey('home-works'),
                          viewMode: _effectiveWorksViewMode(context),
                          active: _currentTabIndex == 1,
                          onViewModeChanged: _selectWorksViewMode,
                          searchQuery: _currentTabIndex == 1 && _isSearching
                              ? _searchQuery
                              : '',
                          onClearSearch: _closeProjectSearch,
                          onCopyEntry: _copyLibraryEntry,
                          onFileRenamed: (oldPath, newPath) =>
                              _followRenamedFile(
                                HomePasteArea.works,
                                oldPath,
                                newPath,
                                File(newPath).uri.pathSegments.last,
                              ),
                        ),
                        SharedScreen(
                          bottomClearance: pc ? 0 : _floatingActionsClearance,
                          key: const PageStorageKey('home-shared'),
                          embedded: true,
                          screenFocus: _homeFocus,
                          initialOutgoing: _sharedOutgoing,
                          viewMode: _effectiveSharedViewMode(context),
                          onViewModeChanged: _selectSharedViewMode,
                          searchQuery: _currentTabIndex == 2 && _isSearching
                              ? _searchQuery
                              : '',
                          onClearSearch: _closeProjectSearch,
                          onDirectionChanged: (outgoing) => setState(() {
                            _sharedOutgoing = outgoing;
                            _selectedIds.clear();
                            _visibleLibraryIds = const {};
                            _isSelectionMode = false;
                          }),
                          onCopyEntry: _copyLibraryEntry,
                          onOutgoingRenamed: _followRenamedShare,
                        ),
                        TrashScreen(
                          key: const PageStorageKey('home-trash'),
                          embedded: true,
                          searchQuery: _currentTabIndex == 3 && _isSearching
                              ? _searchQuery
                              : '',
                          onClearSearch: _closeProjectSearch,
                          screenFocus: _homeFocus,
                          onCopyEntry: _copyLibraryEntry,
                        ),
                      ],
                    ),
                  ).insideSideSafeArea(),
                ),
              ],
            ),
          ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerFloat,
          // PCでも「一番上へ」は左下に残す（追加はヘッダーの段にあるので
          // 右下の＋は出さない）。
          floatingActionButton: useProjectFooter
              ? null
              : _buildHomeActions(context, l10n),
          // The contextual controls change the viewport at its trailing edge,
          // so entering selection keeps the row under the pointer in place.
          bottomNavigationBar: useProjectFooter || contextualToolbar != null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (useProjectFooter)
                      HeroMode(
                        enabled: false,
                        child: _buildHomeActions(context, l10n, inFooter: true),
                      ),
                    if (contextualToolbar != null)
                      SafeArea(
                        top: false,
                        bottom: !useProjectFooter,
                        left: false,
                        right: false,
                        child: contextualToolbar.insideSideSafeArea(band: true),
                      ),
                  ],
                )
              : null,
        ),
      ),
    );
    // 戻る操作は常にここで受ける（canPop: false）。キャンバス・書き出しから
    // go('/home')で来たホームは履歴が1枚だけで、受けないとAndroid 16以降の
    // 予測型「戻る」ではOSが戻る操作をアプリへ渡さずにアプリを閉じる
    // （BackButtonListenerも呼ばれない）。ホームは作り直されないので、
    // canPopを組み立てたときの履歴から決めると古い値のまま残る。
    return BackButtonListener(
      onBackButtonPressed: () async => _handleLocalBack(),
      child: PopScope<Object?>(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop || _handleLocalBack()) return;
          // 何も開いていない、ほかの画面から積まれたホーム：前の画面へ戻る。
          if (mounted &&
              (ModalRoute.of(context)?.isCurrent ?? false) &&
              context.canPop()) {
            context.pop();
          }
        },
        child: FocusTraversalGroup(
          policy: _homeTraversal,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            supportedDevices: const {
              PointerDeviceKind.touch,
              PointerDeviceKind.stylus,
              PointerDeviceKind.invertedStylus,
              PointerDeviceKind.trackpad,
            },
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragStart: (_) => _homeSwipeDistance = 0,
            onHorizontalDragUpdate: (details) =>
                _homeSwipeDistance += details.primaryDelta ?? 0,
            onHorizontalDragEnd: _finishHomeSwipe,
            child: PcRailShell(current: PcDestination.home, child: content),
          ),
        ),
      ),
    );
  }

  Widget? _buildContextualToolbar(AppLocalizations l10n) {
    if (_isSelectionMode) {
      return HomeSelectionToolbar(
        selectedCount: _selectedIds.length,
        onSelectAll: _currentTabIndex == 0
            ? _selectAllInCurrentFolder
            : _selectAllLibrary,
        onDeselectAll: _endProjectSelection,
        onCut: _selectedIds.isEmpty
            ? null
            : (_currentTabIndex == 0
                  ? _cutSelected
                  : _currentTabIndex == 3 || _selectedIds.length != 1
                  ? null
                  : _cutSelectedLibrary),
        onCopy: _selectedIds.isEmpty
            ? null
            : (_currentTabIndex == 0
                  ? _copySelected
                  : _selectedIds.length != 1
                  ? null
                  : _currentTabIndex == 3
                  ? _copySelectedTrash
                  : _copySelectedLibrary),
        onTrash: _selectedIds.isEmpty
            ? null
            : (_currentTabIndex == 0
                  ? _deleteSelected
                  : _currentTabIndex == 3
                  ? _restoreSelectedTrash
                  : _trashSelectedLibrary),
        primaryActionLabel: _currentTabIndex == 3 ? l10n.commonRestore : null,
        primaryActionIcon: _currentTabIndex == 3 ? Icons.restore : Icons.delete,
        // 作品一覧・共有・ゴミ箱は1件ずつ切り取り・コピーする。2件
        // 以上選んだときは、押せない理由を伝える。ゴミ箱からは
        // 切り取れないので、切り取りはいつも理由（戻すときは
        // 「復元」）を伝える（以前は説明なしに押せなかった）。
        cutUnavailableReason: _currentTabIndex == 3
            ? l10n.homeTrashCutUnavailable(l10n.commonRestore)
            : (_currentTabIndex == 1 || _currentTabIndex == 2) &&
                  _selectedIds.length > 1
            ? l10n.homeSelectionOneAtATime
            : null,
        copyUnavailableReason: _currentTabIndex != 0 && _selectedIds.length > 1
            ? (_currentTabIndex == 3
                  ? l10n.homeTrashCopyOneAtATime
                  : l10n.homeSelectionOneAtATime)
            : null,
      );
    }
    if (!_hasClipboard) return null;
    final copiedFromTrash =
        _currentTabIndex == 3 && _otherClipboard?.source == HomePasteArea.trash;
    return HomeClipboardToolbar(
      itemCount:
          _clipboardProjectIds.length +
          _clipboardFolderIds.length +
          (_otherClipboard == null ? 0 : 1),
      isCut: _clipboardIsCut,
      isPasting: _pasting,
      onPaste: copiedFromTrash ? null : _pasteClipboard,
      pasteUnavailableStatus: copiedFromTrash
          ? l10n.homeTrashPasteElsewhere
          : null,
      onClear: _clearHomeClipboard,
    );
  }

  /// 検索欄のヒント：開いているタブで何を探すか（以前は作品一覧・共有・
  /// ゴミ箱のタブでも「プロジェクト名で検索」と出た）。
  String _searchHint(AppLocalizations l10n) => switch (_currentTabIndex) {
    // 「タグ」の一語ではなく、何をするかを書く（名前のときと同じ形）。
    0 when _searchByTag => l10n.creativePanelTagSearchHint,
    1 => l10n.homeSearchHintWorks,
    2 => l10n.homeSearchHintShared,
    3 => l10n.homeSearchHintTrash,
    _ => l10n.homeSearchHint,
  };

  // 検索欄の打った字とヒントの行の高さ。
  static const double _searchHintLineHeight = 1.2;

  /// 検索欄のヒント[hint]が、テーマのいつもの大きさのまま幅[width]の1行に
  /// 入るか。入らなければヒントの字は出さず印だけにする（字を縮めない・
  /// 「…」で切らない。所有者の判断、2026-11-16）。
  bool _searchHintFits(BuildContext context, String hint, double width) =>
      _searchHintWidth(context, hint) <= width;

  double _searchHintWidth(BuildContext context, String hint) {
    final theme = Theme.of(context);
    final style = (theme.textTheme.bodyLarge ?? const TextStyle())
        .merge(
          WidgetStateProperty.resolveAs(
            theme.inputDecorationTheme.hintStyle,
            const <WidgetState>{},
          ),
        )
        .copyWith(height: _searchHintLineHeight);
    final painter = TextPainter(
      text: TextSpan(text: hint, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.localeOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// PCのヘッダーの「追加」ボタン（右の余白12px込み）が占める幅の見込み。
  /// ラベルを実際にボタンへ当たる書式（filledButtonThemeの太字の見出し書式）
  /// で測り、印24px・間8px・左右の余白40px・右の余白12pxと、測り違いの
  /// 余裕8pxを足す。labelLargeのまま測ると太字の実幅より狭く出て、1024px・
  /// 文字2倍・frでは余裕8pxを使い切ってもなお4px足りず、タブが47pxに
  /// 潰れた（全テスト#1656）。
  double _pcHeaderAddReserve(BuildContext context, AppLocalizations l10n) {
    final showsAdd =
        _currentTabIndex != 3 &&
        !_isSelectionMode &&
        !(_currentTabIndex == 2 && _sharedOutgoing);
    if (!showsAdd) return 0;
    final theme = Theme.of(context);
    var style =
        theme.filledButtonTheme.style?.textStyle?.resolve(const {}) ??
        theme.textTheme.labelLarge ??
        const TextStyle(fontSize: 14);
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final painter = TextPainter(
      text: TextSpan(text: l10n.commonAdd, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.localeOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width + 92;
  }

  /// PCの常設検索欄の幅。ヒントが1行に全部入る幅にする（300px固定では
  /// es・frの共有・ゴミ箱のヒントが「…」で切れた）。印と左右の余白の分を
  /// 足し、タブを潰さないよう上限を付ける。
  ///
  /// 上限は420pxだけでなく、タブ4つが48pxずつ押せる幅も守る。PC幅の
  /// 下限1024px・文字2倍では左レールが192pxに広がり、frのプロジェクト
  /// タブでは検索欄420px＋タグ切替48px＋「Ajouter」の追加ボタンでタブが
  /// 47pxに潰れた。足りない分は検索欄が譲る（この大きさではヒントは
  /// 元々入らず出ていないので、譲っても表示は変わらない）。
  double _pcSearchFieldWidth(BuildContext context, AppLocalizations l10n) {
    final desired = (_searchHintWidth(context, _searchHint(l10n)) + 88).clamp(
      300.0,
      420.0,
    );
    final room =
        MediaQuery.sizeOf(context).width -
        (pcNavRailWidth(context) + 1) -
        4 * kMinInteractiveDimension -
        (_currentTabIndex == 0 ? kMinInteractiveDimension : 0) -
        _pcHeaderAddReserve(context, l10n);
    return room >= desired ? desired : room.clamp(160.0, desired);
  }

  late final _homeTraversal = _HomeTraversalPolicy(
    _listAreaKey,
    floatingActions: _floatingActionsElement,
  );

  // 選んでいる間は、どのタブでも「戻る」で選ぶのを終える（作品一覧・共有・
  // ゴミ箱でも長押しで選べる。以前はプロジェクトのタブだけを見ていて、ほかの
  // タブでは選んだまま起動画面へ戻った）。フォルダを上がるのはプロジェクトの
  // タブだけ。
  bool get _hasLocalBackScope =>
      _isSearching ||
      _isSelectionMode ||
      (_currentTabIndex == 0 && _currentFolderId != null);

  bool _handleLocalBack() {
    // A dialog or pushed page owns Back until it closes.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return false;
    final scaffold = _scaffoldKey.currentState;
    if (scaffold?.isEndDrawerOpen ?? false) {
      scaffold!.closeEndDrawer();
      return true;
    }
    if (!_hasLocalBackScope) {
      // go('/home')で来たホーム（キャンバス・書き出しの後など）は履歴が
      // 1枚だけで、go_routerは戻れる画面が無いとアプリを閉じる。
      // 起動画面へ戻す。
      if (context.canPop()) return false;
      context.go('/');
      return true;
    }
    if (_isSelectionMode) {
      _endProjectSelection();
    } else if (_isSearching) {
      _closeProjectSearch();
    } else {
      final parent = context
          .read<ProjectService>()
          .folders
          .where((folder) => folder.id == _currentFolderId)
          .firstOrNull
          ?.parentFolderId;
      _changeProjectScope(() => _currentFolderId = parent);
    }
    return true;
  }

  void _longPressLibraryEntry(String id) => setState(() {
    _isSelectionMode = true;
    _selectedIds.add(id);
  });

  void _toggleLibraryEntry(String id) => setState(() {
    if (!_selectedIds.add(id)) _selectedIds.remove(id);
    _isSelectionMode = _selectedIds.isNotEmpty;
  });

  void _selectAllLibrary() => setState(() {
    _selectedIds.addAll(_visibleLibraryIds);
    _isSelectionMode = _selectedIds.isNotEmpty;
  });

  HomeClipboardEntry? _singleLibrarySelection({bool cut = false}) {
    if (_selectedIds.length != 1) return null;
    return _libraryEntry(_selectedIds.first, cut: cut);
  }

  /// 作品一覧・共有の選択のID[id]の項目（名前・元の場所）。無ければnull。
  HomeClipboardEntry? _libraryEntry(String id, {bool cut = false}) {
    final ps = context.read<ProjectService>();
    final ws = context.read<WorkFolderService>();
    if (id.startsWith('work_file:')) {
      final path = id.substring('work_file:'.length);
      return HomeClipboardEntry(
        source: HomePasteArea.works,
        id: path,
        name: File(path).uri.pathSegments.last,
        isCut: cut,
      );
    }
    if (id.startsWith('work_folder:')) {
      final folderId = id.substring('work_folder:'.length);
      final folder = ws.folders.where((f) => f.id == folderId).firstOrNull;
      if (folder == null) return null;
      return HomeClipboardEntry(
        source: HomePasteArea.works,
        id: folderId,
        name: folder.name,
        isFolder: true,
        isCut: cut,
      );
    }
    if (id.startsWith('shared_file:')) {
      final projectId = id.substring('shared_file:'.length);
      final project = ps.shared.where((p) => p.id == projectId).firstOrNull;
      if (project == null) return null;
      return HomeClipboardEntry(
        source: HomePasteArea.received,
        id: projectId,
        name: project.name,
        isCut: cut,
      );
    }
    if (id.startsWith('shared_folder:')) {
      final folderId = id.substring('shared_folder:'.length);
      final folder = ps.sharedFolders
          .where((f) => f.id == folderId)
          .firstOrNull;
      if (folder == null) return null;
      return HomeClipboardEntry(
        source: HomePasteArea.received,
        id: folderId,
        name: folder.name,
        isFolder: true,
        isCut: cut,
      );
    }
    if (id.startsWith('outgoing_file:')) {
      final path = id.substring('outgoing_file:'.length);
      final entry = ps.outgoingShares.where((e) => e.path == path).firstOrNull;
      if (entry == null) return null;
      return HomeClipboardEntry(
        source: HomePasteArea.outgoing,
        id: path,
        name: entry.name,
        isCut: cut,
      );
    }
    return null;
  }

  void _copySelectedLibrary() {
    final entry = _singleLibrarySelection();
    if (entry == null) return;
    _copyLibraryEntry(entry);
    _endProjectSelection();
  }

  Future<void> _copySelectedTrash() async {
    if (_selectedIds.length != 1) return;
    final id = _selectedIds.first;
    final ps = context.read<ProjectService>();
    HomeClipboardEntry? entry;
    if (id.startsWith('trash_project:')) {
      final projectId = id.substring('trash_project:'.length);
      final project = ps.trash.where((p) => p.id == projectId).firstOrNull;
      if (project != null) {
        entry = HomeClipboardEntry(
          source: HomePasteArea.trash,
          id: projectId,
          name: project.name,
          originalArea: project.isSharedImport
              ? HomePasteArea.received
              : HomePasteArea.projects,
        );
      }
    } else if (id.startsWith('trash_folder:')) {
      final folderId = id.substring('trash_folder:'.length);
      final folder = ps.trashedFolders
          .where((f) => f.folder.id == folderId)
          .firstOrNull;
      if (folder != null) {
        entry = HomeClipboardEntry(
          source: HomePasteArea.trash,
          id: folderId,
          name: folder.folder.name,
          isFolder: true,
          originalArea: folder.isShared
              ? HomePasteArea.received
              : HomePasteArea.projects,
        );
      }
    } else if (id.startsWith('trash_local:')) {
      final localId = id.substring('trash_local:'.length);
      final items = await LocalFileTrashService.list();
      final local = items.where((e) => e.id == localId).firstOrNull;
      if (local != null) {
        entry = HomeClipboardEntry(
          source: HomePasteArea.trash,
          id: local.id,
          name: local.fileName,
          isFolder: local.isFolder,
          originalArea: local.kind == LocalTrashKind.outgoingShare
              ? HomePasteArea.outgoing
              : HomePasteArea.works,
        );
      }
    }
    if (entry == null || !mounted) return;
    _copyLibraryEntry(entry);
    _endProjectSelection();
  }

  void _cutSelectedLibrary() {
    final entry = _singleLibrarySelection(cut: true);
    if (entry == null) return;
    _copyLibraryEntry(entry);
    _endProjectSelection();
  }

  Future<void> _trashSelectedLibrary() async {
    if (_selectedIds.isEmpty) return;
    final selected = _selectedIds.toList(growable: false);
    final l10n = AppLocalizations.of(context)!;
    final ps = context.read<ProjectService>();
    final ws = context.read<WorkFolderService>();
    // 受け取ったもののお気に入り（とそれを含むフォルダ）はゴミ箱へ移さない。
    // プロジェクトのタブの選択と同じく、黙って飛ばさずに理由を出す（以前は
    // 確認で数に入れたまま、お気に入りだけ黙って残していた）。
    bool favouriteFile(String id) =>
        id.startsWith('shared_file:') &&
        ps.shared.any(
          (p) => p.id == id.substring('shared_file:'.length) && p.isFavorite,
        );
    bool favouriteFolder(String id) =>
        id.startsWith('shared_folder:') &&
        ps.sharedFolders.any(
          (f) => f.id == id.substring('shared_folder:'.length) && f.isFavorite,
        );
    bool holdsFavourite(String id) =>
        id.startsWith('shared_folder:') &&
        ps.shared.any(
          (p) =>
              p.isFavorite &&
              p.sharedFolderId == id.substring('shared_folder:'.length),
        );
    if (selected.any((id) => favouriteFile(id) || favouriteFolder(id))) {
      showTrashRefusedSnackBar(
        ScaffoldMessenger.of(context),
        l10n.commonFavoriteDeleteBlocked,
      );
      return;
    }
    if (selected.any(holdsFavourite)) {
      showTrashRefusedSnackBar(
        ScaffoldMessenger.of(context),
        l10n.homeTrashFolderHoldsFavorite,
      );
      return;
    }
    // 作品・フォルダ・書き出したファイルを1件ずつ移す確認と同じ形（移す
    // ものの名前を出し、移せなかったときは中に理由を出して開いたまま）。
    final names = [
      for (final id in selected)
        if (_libraryEntry(id) case final entry?) entry.name,
    ];
    final messenger = ScaffoldMessenger.of(context);
    await showDialog<bool>(
      context: context,
      builder: (_) => ProjectTrashDialog(
        title: l10n.homeMoveToTrash,
        message: l10n.homeMoveToTrashConfirm(selected.length),
        confirmLabel: l10n.homeMoveToTrash,
        itemNames: names,
        onApply: () async {
          // 移したものは、途中で失敗しても作品と同じく知らせて戻せる。
          final moved = (
            projects: <String>[],
            folders: <String>[],
            files: <LocalTrashedFile>[],
          );
          try {
            await _moveLibraryToTrash(selected, ps, ws, moved);
          } catch (error, stackTrace) {
            AppErrorReporter.record(error, stackTrace);
            rethrow;
          } finally {
            StorageInfoService().invalidate();
            showMovedToTrashSnackBar(
              messenger,
              l10n,
              ps,
              moved.projects,
              folderIds: moved.folders,
              files: moved.files,
              workFolders: ws,
            );
          }
          if (mounted) _endProjectSelection();
        },
      ),
    );
  }

  /// 選んだ作品一覧・共有の項目（[selected]の選択のID）をゴミ箱へ移し、
  /// 移したものを[moved]に足す。
  Future<void> _moveLibraryToTrash(
    List<String> selected,
    ProjectService ps,
    WorkFolderService ws,
    ({
      List<String> projects,
      List<String> folders,
      List<LocalTrashedFile> files,
    })
    moved,
  ) async {
    for (final id in selected) {
      if (id.startsWith('work_file:')) {
        final path = id.substring('work_file:'.length);
        moved.files.add(
          await LocalFileTrashService.move(
            File(path),
            LocalTrashKind.exportedWork,
          ),
        );
      } else if (id.startsWith('work_folder:')) {
        final folderId = id.substring('work_folder:'.length);
        final folder = ws.folders.where((f) => f.id == folderId).firstOrNull;
        if (folder == null) continue;
        final exports = await ExportEngine.listExportedFiles(
          forceRefresh: true,
        );
        final files = exports
            .where(
              (file) => ws.folderIdOf(file.uri.pathSegments.last) == folderId,
            )
            .toList();
        moved.files.add(
          await LocalFileTrashService.moveWorkFolder(
            folderName: folder.name,
            files: files,
            saveFolderRemoval: () => ws.deleteFolder(folderId),
            folder: folder,
          ),
        );
      } else if (id.startsWith('shared_file:')) {
        final projectId = id.substring('shared_file:'.length);
        if (ps.shared.any((p) => p.id == projectId)) {
          await ps.deleteProject(projectId);
          moved.projects.add(projectId);
        }
      } else if (id.startsWith('shared_folder:')) {
        final folderId = id.substring('shared_folder:'.length);
        if (ps.sharedFolders.any((f) => f.id == folderId) &&
            await ps.moveFolderToTrash(folderId, shared: true) != null) {
          moved.folders.add(folderId);
        }
      } else if (id.startsWith('outgoing_file:')) {
        moved.files.add(
          await LocalFileTrashService.move(
            File(id.substring('outgoing_file:'.length)),
            LocalTrashKind.outgoingShare,
          ),
        );
        await ps.refreshOutgoingShares();
      }
    }
  }

  // ゴミ箱から戻すときは確かめない（所有者の判断、2026-11-30。ゴミ箱へ移す
  // ときと同じく、戻した後の知らせの「元に戻す」でゴミ箱へ戻せる）。
  Future<void> _restoreSelectedTrash() async {
    if (_selectedIds.isEmpty) return;
    final selected = _selectedIds.toList(growable: false);
    final l10n = AppLocalizations.of(context)!;
    final ps = context.read<ProjectService>();
    final ws = context.read<WorkFolderService>();
    final restored = <_RestoredFromTrash>[];
    try {
      final local = await LocalFileTrashService.list();
      for (final id in selected) {
        if (id.startsWith('trash_project:')) {
          final projectId = id.substring('trash_project:'.length);
          await ps.restoreProject(projectId);
          restored.add(_RestoredFromTrash.project(projectId));
        } else if (id.startsWith('trash_folder:')) {
          final folderId = id.substring('trash_folder:'.length);
          final shared =
              ps.trashedFolders
                  .where((t) => t.folder.id == folderId)
                  .firstOrNull
                  ?.isShared ??
              false;
          await ps.restoreTrashedFolder(folderId);
          restored.add(_RestoredFromTrash.folder(folderId, shared: shared));
        } else if (id.startsWith('trash_local:')) {
          final key = id.substring('trash_local:'.length);
          final entry = local.where((e) => e.id == key).firstOrNull;
          if (entry == null) continue;
          if (entry.isFolder) {
            await LocalFileTrashService.restoreWorkFolder(entry, ws);
          } else {
            await LocalFileTrashService.restore(entry);
          }
          restored.add(_RestoredFromTrash.local(entry));
        }
      }
      StorageInfoService().invalidate();
      if (mounted) _endProjectSelection();
    } catch (error, stackTrace) {
      AppErrorReporter.record(error, stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.homeTrashOperationFailed)));
      }
    }
    if (restored.isNotEmpty && mounted) {
      _announceRestoredFromTrash(
        context,
        restored,
        restored.length == 1
            ? null
            : l10n.homeRestoredFromTrashCount(restored.length),
      );
    }
  }

  void _endProjectSelection() => setState(() {
    _selectedIds.clear();
    _isSelectionMode = false;
  });

  Widget _buildHomeAction({
    Key? key,
    required String heroTag,
    required String tooltip,
    required bool compact,
    required VoidCallback onPressed,
    required IconData icon,
  }) {
    return _HomeFloatingAction(
      fabKey: key,
      heroTag: heroTag,
      tooltip: tooltip,
      compact: compact,
      onPressed: onPressed,
      icon: icon,
    );
  }

  Widget _buildCreateWorkFolderAction(
    BuildContext context,
    AppLocalizations l10n, {
    required bool compact,
  }) => _buildHomeAction(
    heroTag: 'home-add-work-folder',
    tooltip: l10n.homeAddSheetNewFolder,
    compact: compact,
    onPressed: () => showCreateFolderNameDialog(
      context,
      (name) => context.read<WorkFolderService>().createFolder(name),
    ),
    icon: Icons.create_new_folder_outlined,
  );

  void _createWorkFolderFromHeader(BuildContext context) {
    showCreateFolderNameDialog(
      context,
      (name) => context.read<WorkFolderService>().createFolder(name),
    );
  }

  Widget _buildHomeActions(
    BuildContext context,
    AppLocalizations l10n, {
    bool inFooter = false,
  }) {
    final compact = MediaQuery.sizeOf(context).height < 400;
    // 安全な領域はここ（Scaffoldの外）で読む。浮かぶボタンの所では
    // Scaffoldが左右の安全な領域を外すので、中で読むと0になり、横向きの
    // 3ボタンの帯・切り欠きの下にボタンが描かれた。
    final sides = MediaQuery.paddingOf(context);
    if (inFooter) {
      return _buildHomeActionsRow(
        context,
        l10n,
        inFooter: true,
        compact: compact,
        shortScreen: compact,
        sides: sides,
      );
    }
    return ValueListenableBuilder<bool>(
      valueListenable: _fabMini,
      builder: (context, mini, _) => _buildHomeActionsRow(
        context,
        l10n,
        inFooter: false,
        compact: compact || mini,
        shortScreen: compact,
        sides: sides,
      ),
    );
  }

  Widget _buildHomeActionsRow(
    BuildContext context,
    AppLocalizations l10n, {
    required bool inFooter,
    required bool compact,
    required bool shortScreen,
    required EdgeInsets sides,
  }) {
    final creates =
        !_isSelectionMode &&
        _currentTabIndex != 3 &&
        !(_currentTabIndex == 2 && _sharedOutgoing);
    final projects = _currentTabIndex == 0;
    final shared = _currentTabIndex == 2;
    // 左下は一覧の一番上へ戻る「↑」（所有者の指定 2026-11-22）。一覧が空
    // （空の表示・読み込めなかった知らせだけ）のときは、送る先が無いので
    // 出さない（押しても何も起きず、空の表示の案内に重なった）。一覧の一番
    // 上にいるとき・スクロールできない短い一覧でも出さない（上へ戻る先が
    // 無い）。
    final Widget leading = creates && projects
        ? ValueListenableBuilder<bool>(
            valueListenable: _projectsCanGoUp,
            builder: (context, canGoUp, _) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _syncFloatingActionsClearance();
              });
              return canGoUp &&
                      _visibleProjectIds(
                        context.watch<ProjectService>(),
                      ).isNotEmpty
                  ? _buildHomeAction(
                      compact: compact,
                      key: const Key('homeScrollToTopFab'),
                      heroTag: 'home-scroll-to-top',
                      tooltip: l10n.communityScrollToTop,
                      onPressed: () {
                        if (!_projectScrollController.hasClients) return;
                        if (MediaQuery.disableAnimationsOf(context)) {
                          _projectScrollController.jumpTo(0);
                          return;
                        }
                        _projectScrollController.animateTo(
                          0,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                        );
                      },
                      icon: Icons.arrow_upward,
                    )
                  : const SizedBox.shrink();
            },
          )
        : const SizedBox.shrink();
    final Widget trailing;
    if (!creates || isPcLayout(context)) {
      trailing = const SizedBox.shrink();
    } else if (projects) {
      trailing = _buildHomeAction(
        compact: compact,
        heroTag: 'home-add-project',
        tooltip: l10n.commonAdd,
        onPressed: () => _showAddChoiceSheet(context),
        icon: Icons.add,
      );
    } else if (shared) {
      trailing = _buildHomeAction(
        compact: compact,
        heroTag: 'shared-add-folder',
        tooltip: l10n.homeAddSheetNewFolder,
        onPressed: () => showCreateFolderNameDialog(
          context,
          (name) => context.read<ProjectService>().createSharedFolder(name),
        ),
        icon: Icons.create_new_folder_outlined,
      );
    } else {
      trailing = _buildCreateWorkFolderAction(context, l10n, compact: compact);
    }
    // 浮かぶ並びの高さは、ボタンの出入り（PCの「↑」だけのとき）や
    // mini化で変えない。高さが変わると一覧の末尾の余白を測り直して
    // ホームごと組み立て直し、一番下まで送った直後に余白が延びて
    // 最後の行が「↑」の下に入った。ボタンは下端にそろえる。
    // 低い画面でも高さは48px以上にする。miniの見た目（40px）に合わせて
    // 40pxにすると、paddedで48pxに広がるはずの当たり判定が縦だけ
    // 40pxに潰れた（横向きの作品・共有タブの「新規フォルダ」）。
    final row = Row(
      key: inFooter ? null : _floatingActionsKey,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [leading, trailing],
    );
    return SafeArea(
      top: false,
      minimum: EdgeInsets.fromLTRB(
        16 + sides.left,
        0,
        16 + sides.right,
        shortScreen ? 8 : 16,
      ),
      child: inFooter
          ? row
          : SizedBox(height: shortScreen ? 48 : 56, child: row),
    );
  }

  /// FABタップ時：新規プロジェクトか新規フォルダかを選ばせる（
  /// フォルダとプロジェクトを同一一覧内で扱う設計のため、どちらも一覧の
  /// ＋ボタンから作成できる必要がある）。
  void _showAddChoiceSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ScrollableSheetBody(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                Icons.note_add_outlined,
                color: Theme.of(ctx).colorScheme.onSurfaceVariant,
              ),
              title: Text(l10n.homeAddSheetNewProject),
              onTap: () {
                Navigator.pop(ctx);
                _pushNewProject();
              },
            ),
            ListTile(
              leading: Icon(
                Icons.create_new_folder_outlined,
                color: Theme.of(ctx).colorScheme.onSurfaceVariant,
              ),
              title: Text(l10n.homeAddSheetNewFolder),
              onTap: () {
                Navigator.pop(ctx);
                // 現在開いているフォルダの直下に作成する（ルートに固定しない）。
                showCreateFolderNameDialog(context, (name) async {
                  await context.read<ProjectService>().createFolder(
                    name,
                    parentFolderId: _currentFolderId,
                  );
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  void _deleteSelected() {
    final l10n = AppLocalizations.of(context)!;
    final service = context.read<ProjectService>();
    final visibleIds = _visibleProjectIds(service);
    final folderIds = service.folders
        .where((f) => visibleIds.contains(f.id) && _selectedIds.contains(f.id))
        .map((f) => f.id)
        .toSet();
    // Selecting a parent and child must not move the same subtree twice.
    final rootFolderIds = folderIds
        .where(
          (id) => !folderIds.any(
            (ancestor) =>
                id != ancestor && service.isFolderDescendantOf(id, ancestor),
          ),
        )
        .toList();
    final coveredFolderIds = <String>{
      for (final id in rootFolderIds) ...service.folderSubtreeIds(id),
    };
    final directProjectIds = service.projects
        .where(
          (p) =>
              !p.isSharedImport &&
              visibleIds.contains(p.id) &&
              _selectedIds.contains(p.id) &&
              !coveredFolderIds.contains(p.folderId),
        )
        .map((p) => p.id)
        .toList();
    final count = rootFolderIds.length + directProjectIds.length;
    if (count == 0) return;
    // 選んだフォルダの下の階層のお気に入りのフォルダも見る。
    bool includesFavorite() =>
        service.folders.any(
          (f) => coveredFolderIds.contains(f.id) && f.isFavorite,
        ) ||
        service.projects.any(
          (p) =>
              p.isFavorite &&
              (directProjectIds.contains(p.id) ||
                  coveredFolderIds.contains(p.folderId)),
        );
    if (includesFavorite()) {
      // 選んだもの自身がお気に入りならその断り、選んだフォルダの中の作品
      // だけがお気に入りなら、中のお気に入りが理由だと言う（出ている知らせは
      // アプリの出し先がこの知らせへすぐ入れ替える）。
      final selectedFavorite =
          service.folders.any(
            (f) => rootFolderIds.contains(f.id) && f.isFavorite,
          ) ||
          service.projects.any(
            (p) => p.isFavorite && directProjectIds.contains(p.id),
          );
      showTrashRefusedSnackBar(
        ScaffoldMessenger.of(context),
        selectedFavorite
            ? l10n.commonFavoriteDeleteBlocked
            : l10n.homeTrashFolderHoldsFavorite,
      );
      return;
    }
    final projectCountInFolders = rootFolderIds.fold<int>(
      0,
      (count, id) => count + service.folderContentCounts(id).projects,
    );
    final subfolderCount = rootFolderIds.fold<int>(
      0,
      (count, id) => count + service.folderContentCounts(id).folders,
    );
    final names = [
      for (final id in directProjectIds)
        ...service.projects.where((p) => p.id == id).map((p) => p.name),
      for (final id in rootFolderIds)
        ...service.folders.where((f) => f.id == id).map((f) => f.name),
    ];
    final descendantText = projectCountInFolders + subfolderCount == 0
        ? ''
        : '\n${l10n.homeMoveToTrashFolderContents(l10n.homeFolderContents(projectCountInFolders, subfolderCount))}';
    // 読めていない作品は、どのフォルダの作品か分からず数えられない。
    // ゴミ箱の外にあるものは選んだフォルダの作品かもしれないので、読めた
    // ときにゴミ箱のフォルダへ入ることを伝える（ゴミ箱の中の作品だけが
    // 読めないときは、選んだフォルダとは関係が無いので何も足さない）。
    final unreadText =
        rootFolderIds.isNotEmpty && service.mayHoldUnreadWorksOutsideTrash
        ? '\n${l10n.homeMoveToTrashUnreadNote}'
        : '';
    showDialog<void>(
      context: context,
      builder: (_) => ProjectTrashDialog(
        title: l10n.homeMoveToTrash,
        message:
            l10n.homeMoveToTrashConfirm(count) + descendantText + unreadText,
        confirmLabel: l10n.homeMoveToTrash,
        itemNames: names,
        onApply: () async {
          // Recheck protection before changing anything, not just on dialog open.
          if (includesFavorite()) throw const FavoriteProjectDeleteException();
          for (final id in rootFolderIds) {
            await service.moveFolderToTrash(id);
          }
          for (final id in directProjectIds) {
            await service.deleteProject(id);
          }
          if (!mounted) return;
          setState(() {
            _selectedIds.removeAll({...rootFolderIds, ...directProjectIds});
            _isSelectionMode = _selectedIds.isNotEmpty;
          });
          // 作品のメニューから移したときと同じ知らせ（続けて移したときは
          // 前に移したものもまとめて戻せる。他の機能の知らせは閉じない）。
          showMovedToTrashSnackBar(
            ScaffoldMessenger.of(context),
            l10n,
            service,
            directProjectIds,
            folderIds: rootFolderIds,
          );
        },
      ),
    );
  }

  void _changeProjectScope(VoidCallback change) {
    setState(() {
      change();
      _selectedIds.clear();
      _isSelectionMode = false;
    });
    context.read<ProjectService>().homeProjectFolderId = _currentFolderId;
    _listFilterSettings?.updateHomeListFilters(
      HomeList.projects,
      favoritesOnly: _showFavoritesOnly,
    );
  }

  void _resetProjectSearch() {
    _isSearching = false;
    _searchByTag = false;
    _searchQuery = '';
    _searchController.clear();
  }

  void _openProjectSearch() {
    _changeProjectScope(() => _isSearching = true);
    _searchFocus.requestFocus();
  }

  void _closeProjectSearch() {
    _homeFocus.requestFocus();
    _changeProjectScope(_resetProjectSearch);
  }

  // 検索中のEsc。検索の結果を選んでいる間は、まず選ぶのを終える（「戻る」と
  // 同じ順。以前は1回のEscで検索語・結果・選んだものがまとめて消えた）。
  void _escapeInSearch() =>
      _isSelectionMode ? _endProjectSelection() : _closeProjectSearch();

  // 新しい作品は、プロジェクトのタブで開いているフォルダに作る（以前はどこで
  // 押しても一番上にでき、フォルダの空の表示の「＋ボタンから新規作成」で作った
  // 作品がフォルダに入らなかった）。
  void _pushNewProject() {
    final folder = _currentTabIndex == 0 ? _currentFolderId : null;
    context.push(
      folder == null
          ? '/new-project'
          : Uri(
              path: '/new-project',
              queryParameters: {'folder': folder},
            ).toString(),
    );
  }

  void _openProjectFolder(String id) {
    if (_isSearching) _homeFocus.requestFocus();
    _changeProjectScope(() {
      _currentFolderId = id;
      // A search is global; close it to display the selected folder's contents.
      if (_isSearching) _resetProjectSearch();
    });
  }

  Set<String> _visibleProjectIds(ProjectService service) =>
      ProjectListWidget.visibleIds(
        source: service.projects.where((p) => !p.isSharedImport).toList(),
        allFolders: service.folders,
        currentFolderId: _currentFolderId,
        showFavoritesOnly: _showFavoritesOnly,
        searchQuery: _searchQuery,
        searchByTag: _searchByTag,
      );

  /// Select exactly the current list, including its query and favorite filter.
  /// Shared imports belong to their separate list. Ctrl+A uses the same scope.
  void _selectAllInCurrentFolder() {
    final ids = _visibleProjectIds(context.read<ProjectService>());
    setState(() {
      _isSelectionMode = ids.isNotEmpty;
      _selectedIds
        ..clear()
        ..addAll(ids);
    });
  }

  /// 検索・引き出しを閉じるEsc。押し続けたときの繰り返しには反応しない
  /// （引き出しを閉じた後の繰り返しで、検索まで閉じて検索語を消さない）。
  static const _escapeOnce = SingleActivator(
    LogicalKeyboardKey.escape,
    includeRepeats: false,
  );

  /// 設定画面「ショートカット設定」の割り当て一覧から、ホーム画面で
  /// 有効なキー割り当てのマップを組み立てる。ツール選択の割り当ては
  /// キャンバスモード専用の概念のためここでは無視する。
  Map<ShortcutActivator, VoidCallback> _buildShortcutBindings(
    BuildContext context,
  ) {
    final bindings = context.watch<ShortcutService>().bindings;
    // 引き出しが開いている間は、その後ろの一覧（押せない）を全選択・
    // 貼り付け等で操作しない。Escは引き出しだけを閉じる。
    if (_scaffoldKey.currentState?.isEndDrawerOpen ?? false) {
      return {_escapeOnce: () => _scaffoldKey.currentState?.closeEndDrawer()};
    }
    // 取り消し（Ctrl+Z等）は、最後にゴミ箱へ移したもの（知らせが消えた後も。
    // 所有者の判断、2026-11-22）と最後の貼り付けの、新しい方を元に戻す。
    // どのタブでも、検索中も効く（入力欄にフォーカスがある間は入力欄の
    // 取り消し）。
    final undo = <ShortcutActivator, VoidCallback>{
      for (final b in bindings)
        if (!b.isToolAction && b.command == ShortcutCommand.undo)
          b.activator: _undoLastChange,
    };
    // 検索中は全選択・コピー等を効かせない（検索で隠れた作品を操作しない）。
    // Escは検索を閉じる（Enterで入力を終えた後も）。
    if (_isSearching) return {...undo, _escapeOnce: _escapeInSearch};
    // 作品一覧・共有・ゴミ箱のタブでは全選択・コピー等を効かせない。Escは
    // どのタブでも選ぶのを終える（以前はこれらのタブでEscが何もしなかった）。
    const find = SingleActivator(LogicalKeyboardKey.keyF, control: true);
    final result = <ShortcutActivator, VoidCallback>{
      ...undo,
      find: _openProjectSearch,
    };
    if (_currentTabIndex != 0) {
      if (_isSelectionMode) result[_escapeOnce] = _endProjectSelection;
      return result;
    }
    if (_isSelectionMode && _selectedIds.isNotEmpty) {
      result[const SingleActivator(
            LogicalKeyboardKey.delete,
            includeRepeats: false,
          )] =
          _deleteSelected;
    }
    for (final b in bindings) {
      if (b.isToolAction) continue;
      switch (b.command) {
        case ShortcutCommand.selectAll:
          result[b.activator] = _selectAllInCurrentFolder;
        case ShortcutCommand.copy:
          result[b.activator] = () {
            if (_selectedIds.isNotEmpty) _copySelected();
          };
        case ShortcutCommand.cut:
          result[b.activator] = () {
            if (_selectedIds.isNotEmpty) _cutSelected();
          };
        case ShortcutCommand.paste:
          result[b.activator] = () {
            if (_hasClipboard) _pasteClipboard();
          };
        case ShortcutCommand.undo:
          // 上で割り当てた（どのタブでも効く）。
          break;
        case ShortcutCommand.redo:
        case ShortcutCommand.toggleLayerPanel:
        case ShortcutCommand.playPause:
        case ShortcutCommand.previousFrame:
        case ShortcutCommand.nextFrame:
        case ShortcutCommand.canvasFit:
        case ShortcutCommand.canvasActualPixels:
        case ShortcutCommand.canvasZoomIn:
        case ShortcutCommand.canvasZoomOut:
        case ShortcutCommand.canvasRotateLeft:
        case ShortcutCommand.canvasRotateRight:
        case ShortcutCommand.canvasResetRotation:
        case ShortcutCommand.canvasFlipHorizontal:
        case ShortcutCommand.canvasFlipVertical:
        case null:
          // キャンバス・タイムライン専用の操作、または未割り当て。
          break;
      }
    }
    if (_isSelectionMode) {
      result[_escapeOnce] = _endProjectSelection;
    } else if (_clipboardIsCut) {
      result[_escapeOnce] = _cancelCutClipboard;
    }
    return result;
  }

  /// 最後にゴミ箱へ移したもの（まだゴミ箱にあるもの）と最後の貼り付けの、
  /// 新しい方を元に戻す（以前は貼り付けた直後のCtrl+Zが何もしなかった）。
  /// ゴミ箱へ移したものがもう戻せない（ゴミ箱のタブから戻した等）ときは、
  /// 貼り付けを取り消す。
  void _undoLastChange() {
    final messenger = _messenger;
    if (messenger == null || !mounted || _pasting) return;
    final paste = _lastPaste;
    final trashMove = lastTrashMoveSerial(messenger);
    if (paste != null && (trashMove == null || paste.serial > trashMove)) {
      _undoPaste(paste);
      return;
    }
    final restored = undoLastTrashMove(
      messenger,
      AppLocalizations.of(context)!,
      context.read<ProjectService>(),
    );
    if (!restored && paste != null) _undoPaste(paste);
  }

  /// 最後の貼り付け（Ctrl+Zで取り消す。取り消したらnull）。
  _PasteUndo? _lastPaste;

  /// 貼り付けを取り消す。コピーを貼り付けたときは、作った複製をゴミ箱へ
  /// 移す（消さずにゴミ箱から戻せるようにする。お気に入りのままでは移せない
  /// ので、複製のお気に入りは外す）。切り取りを貼り付けたときは、移す前の
  /// 場所へ戻す。ゴミ箱から戻したものはゴミ箱へ、ゴミ箱へ移したものは元の
  /// 場所へ戻す（[_PasteUndo.steps]）。もう無いもの・戻す先が無いものは
  /// 飛ばす。結果は貼り付けの知らせと同じ所に出す。
  Future<void> _undoPaste(_PasteUndo paste) async {
    _lastPaste = null;
    final messenger = _messenger;
    final service = context.read<ProjectService>();
    final workFolders = context.read<WorkFolderService>();
    final l10n = AppLocalizations.of(context)!;
    // 1回の貼り付けは、コピーか切り取りのどちらか。
    final copied = paste.trashesCopies;
    var undone = 0;
    Object? failure;
    Future<void> attempt(Future<bool> Function() undo) async {
      try {
        if (await undo()) undone++;
      } catch (error, stackTrace) {
        AppErrorReporter.record(error, stackTrace);
        failure ??= error;
      }
    }

    setState(() => _pasting = true);
    try {
      for (final id in paste.copiedFolderIds) {
        await attempt(
          () => _PastedFolder(
            HomePasteArea.projects,
            id,
          ).moveToTrash(service, workFolders),
        );
      }
      for (final id in paste.copiedProjectIds) {
        await attempt(() async {
          final project = service.projects.where((p) => p.id == id).firstOrNull;
          if (project == null) return false;
          if (project.isFavorite) await service.setFavorite(id, false);
          await service.deleteProject(id);
          return true;
        });
      }
      for (final MapEntry(key: id, value: parent)
          in paste.movedFolders.entries) {
        await attempt(() async {
          if (!service.folders.any((f) => f.id == id) ||
              (parent != null && !service.folders.any((f) => f.id == parent))) {
            return false;
          }
          await service.moveFolderTo(id, parent);
          return true;
        });
      }
      for (final MapEntry(key: id, value: folder)
          in paste.movedProjects.entries) {
        await attempt(() async {
          if (!service.projects.any((p) => p.id == id) ||
              (folder != null && !service.folders.any((f) => f.id == folder))) {
            return false;
          }
          await service.moveToFolder(id, folder);
          return true;
        });
      }
      for (final step in paste.steps.reversed) {
        await attempt(step);
      }
    } finally {
      if (mounted) setState(() => _pasting = false);
    }
    if (!mounted) return;
    final error = failure;
    if (error != null) {
      if (messenger != null) showProjectActionFailure(messenger, l10n, error);
    } else if (undone > 0) {
      _showClipboardFeedback(
        copied
            ? l10n.homePasteUndoneToTrash(undone)
            : l10n.homePasteUndoneMovedBack(undone),
      );
    }
  }

  /// Clear the in-memory clipboard, including items copied from other tabs.
  /// The toolbar disappears on the same rebuild.
  void _clearHomeClipboard() {
    if (!mounted || _pasting) return;
    setState(() {
      _clipboardProjectIds.clear();
      _clipboardFolderIds.clear();
      _otherClipboard = null;
      _clipboardSourceArea = HomePasteArea.projects;
      _clipboardIsCut = false;
    });
    _closeClipboardNotice();
  }

  // 出ているコピー・切り取りの知らせ（閉じたら、閉じ始めたらnull）。
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _clipboardNotice;

  // クリップボードを空にした回数。順番を待っている間に空にされたコピー・
  // 切り取りの知らせは、出た所で自分を閉じる。
  int _clipboardClears = 0;

  // 空にしたクリップボードを伝えていたコピー・切り取りの知らせだけを閉じる。
  // 出ている知らせを種類を見ずに閉じると、後から出た別の知らせ（ゴミ箱へ
  // 移した知らせとその「元に戻す」等）や、後ろで待っていた知らせを閉じる。
  // ScaffoldFeatureController.closeは出ている知らせにしか使えない（どれで
  // 呼んでも出ている知らせを閉じる）ので、待っている知らせは出た所で閉じる。
  void _closeClipboardNotice() {
    _clipboardClears++;
    final notice = _clipboardNotice;
    _clipboardNotice = null;
    final messenger = _messenger;
    if (messenger is AppToastMessengerState) {
      // 出ている知らせも順番を待っている知らせも、印で見分けて自分の物だけを
      // 下げる。close()は使わない：読み上げ・「動きを減らす」の設定では、
      // 入れ替えで取り下げた知らせはその場で取り除かれ、閉じたことが
      // [_clipboardNotice]へ届く前にここへ来る（貼り付けの終わり）。その
      // close()は、次に出ていた別の知らせ（貼り付けの結果・他の機能の
      // 知らせ）を閉じた。
      if (messenger.mounted) {
        _withdrawClipboardNotices(messenger, describingOnly: true);
      }
    } else {
      notice?.close();
    }
  }

  void _cancelCutClipboard() {
    if (!_clipboardIsCut) return;
    _clearHomeClipboard();
  }

  /// [describesClipboard]（切り取りは常に）の知らせは、クリップボードを
  /// 空にしたら閉じる（[_closeClipboardNotice]）。貼り付けの結果は閉じない。
  void _showClipboardFeedback(
    String message, {
    bool allowUndoCut = false,
    bool describesClipboard = false,
  }) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    // 前のコピー・切り取り・貼り付けの知らせだけを取り下げて入れ替える。
    // 出ている他の機能の知らせ（ゴミ箱へ移した知らせとその「元に戻す」・
    // 保存の失敗の知らせ等）は、アプリの出し先がこの知らせへすぐ入れ替える
    // （所有者の判断、2026-12-02。切り取りをやめたときは、印で自分の知らせ
    // だけを閉じる）。
    _withdrawClipboardNotices(messenger);
    final tracked = describesClipboard || allowUndoCut;
    final noticeKey = _ClipboardNoticeKey(describesClipboard: tracked);
    final clears = _clipboardClears;
    // 閉じた、または閉じ始めた（二度閉じると、次に出た別の知らせを閉じる）。
    var closing = false;
    late final ScaffoldFeatureController<SnackBar, SnackBarClosedReason> notice;
    notice = messenger.showSnackBar(
      SnackBar(
        key: noticeKey,
        content: _ClipboardNoticeText(message, ceiling: _noticeCeiling),
        // 操作ボタンの付いたSnackBarは、既定では時間で消えず次の画面まで
        // 付いてくる。切り取りは貼り付けるまで続くが、知らせは5秒で消す。
        persist: false,
        duration: Duration(seconds: allowUndoCut ? 5 : 4),
        onVisible: !tracked
            ? null
            : () {
                if (closing) return;
                if (clears != _clipboardClears) {
                  // 順番を待っている間にクリップボードが空になった。
                  closing = true;
                  notice.close();
                } else {
                  _clipboardNotice = notice;
                }
              },
        action: allowUndoCut
            ? SnackBarAction(
                label: AppLocalizations.of(context)!.homeUndoAction,
                // 押された知らせは知らせの側で閉じる。ここでも閉じると、
                // 読み上げ（TalkBack）を使っているときは閉じた知らせがすぐ
                // 取り除かれるので、後ろで待っている別の知らせまで閉じる。
                onPressed: () {
                  closing = true;
                  noticeKey.actionPressed.value = true;
                  if (identical(_clipboardNotice, notice)) {
                    _clipboardNotice = null;
                  }
                  _cancelCutClipboard();
                },
              )
            : null,
      ),
    );
    if (tracked) {
      notice.closed.whenComplete(() {
        closing = true;
        if (identical(_clipboardNotice, notice)) _clipboardNotice = null;
      });
    }
  }

  /// 選択中のプロジェクト・フォルダを切り取り、内部クリップボードへ保持する。
  /// 貼り付け時は[moveToFolder]/[moveFolderTo]で移動し、1回貼り付けると
  /// クリップボードは空になる。
  void _cutSelected() {
    final service = context.read<ProjectService>();
    final visibleIds = _visibleProjectIds(service);
    final projectIds = service.projects.map((p) => p.id).toSet();
    final folderIds = service.folders.map((f) => f.id).toSet();
    setState(() {
      _clipboardProjectIds
        ..clear()
        ..addAll(
          _selectedIds.where(
            (id) => projectIds.contains(id) && visibleIds.contains(id),
          ),
        );
      _clipboardFolderIds
        ..clear()
        ..addAll(
          _selectedIds.where(
            (id) => folderIds.contains(id) && visibleIds.contains(id),
          ),
        );
      _clipboardSourceArea = HomePasteArea.projects;
      _otherClipboard = null;
      _clipboardIsCut = true;
      _selectedIds.clear();
      _isSelectionMode = false;
    });
    final count = _clipboardProjectIds.length + _clipboardFolderIds.length;
    if (count > 0 && mounted) {
      _showClipboardFeedback(
        AppLocalizations.of(context)!.homeCutSnackbar(count),
        allowUndoCut: true,
      );
    }
  }

  /// Project and folder copies preserve source references for repeated paste.
  void _copySelected() {
    final service = context.read<ProjectService>();
    final visibleIds = _visibleProjectIds(service);
    final projectIds = service.projects.map((p) => p.id).toSet();
    final folderIds = service.folders.map((f) => f.id).toSet();
    setState(() {
      _clipboardProjectIds
        ..clear()
        ..addAll(
          _selectedIds.where(
            (id) => projectIds.contains(id) && visibleIds.contains(id),
          ),
        );
      _clipboardFolderIds
        ..clear()
        ..addAll(
          _selectedIds.where(
            (id) => folderIds.contains(id) && visibleIds.contains(id),
          ),
        );
      _clipboardSourceArea = HomePasteArea.projects;
      _otherClipboard = null;
      _clipboardIsCut = false;
      _selectedIds.clear();
      _isSelectionMode = false;
    });
    final count = _clipboardProjectIds.length + _clipboardFolderIds.length;
    if (count > 0 && mounted) {
      _showClipboardFeedback(
        AppLocalizations.of(context)!.homeCopiedSnackbar(count),
        describesClipboard: true,
      );
    }
  }

  bool get _hasClipboard =>
      _clipboardProjectIds.isNotEmpty ||
      _clipboardFolderIds.isNotEmpty ||
      _otherClipboard != null;

  /// 作成した共有ファイルの名前を変えたら、コピーしたもの（クリップボード）
  /// も新しい名前のファイルにする（前の場所のままだと、貼り付けで「元が
  /// 見つからない」になった）。
  void _followRenamedShare(String oldPath, String newPath, String newName) =>
      _followRenamedFile(HomePasteArea.outgoing, oldPath, newPath, newName);

  /// 作品一覧・作成した共有ファイルの名前を変えたら、コピー・切り取りした
  /// もの（クリップボード）も新しい名前のファイルにする（[source]はその
  /// ファイルの一覧）。作品一覧のファイルは以前これをしておらず、コピーして
  /// から名前を変えると、貼り付けが「元が見つからない」になった。
  void _followRenamedFile(
    HomePasteArea source,
    String oldPath,
    String newPath,
    String newName,
  ) {
    final entry = _otherClipboard;
    if (entry == null ||
        entry.source != source ||
        entry.isFolder ||
        entry.id != oldPath ||
        !mounted) {
      return;
    }
    setState(() {
      _otherClipboard = HomeClipboardEntry(
        source: entry.source,
        id: newPath,
        name: newName,
        isFolder: entry.isFolder,
        isCut: entry.isCut,
        originalArea: entry.originalArea,
      );
    });
  }

  void _copyLibraryEntry(HomeClipboardEntry entry) {
    setState(() {
      _clipboardProjectIds.clear();
      _clipboardFolderIds.clear();
      _clipboardSourceArea = entry.source;
      _clipboardIsCut = entry.isCut;
      _otherClipboard = entry;
    });
    if (entry.source == HomePasteArea.trash) {
      _closeClipboardNotice();
    } else {
      _showClipboardFeedback(
        AppLocalizations.of(context)!.homeCopiedSnackbar(1),
        describesClipboard: true,
      );
    }
  }

  HomePasteArea get _pasteDestination => switch (_currentTabIndex) {
    0 => HomePasteArea.projects,
    1 => HomePasteArea.works,
    2 => _sharedOutgoing ? HomePasteArea.outgoing : HomePasteArea.received,
    _ => HomePasteArea.trash,
  };

  Future<void> _explainPasteRestriction(
    String Function(AppLocalizations l10n) message,
  ) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('homePasteRestrictionDialog'),
        title: Text(l10n.homePasteRestrictionTitle),
        content: Text(message(l10n)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonClose),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmPasteToTrash(
    List<String> names, {
    List<String> kept = const [],
  }) async {
    final days = context.read<SettingsService>().trashAutoDeleteDays;
    final l10n = AppLocalizations.of(context)!;
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            key: const Key('homePasteToTrashDialog'),
            title: Text(l10n.homeMoveToTrash),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 韓国語の語は、1行に入れば途中で折らない（ほかのゴミ箱へ
                  // 移す確認と同じ）。
                  messageText(l10n.homePasteToTrashQuestion),
                  for (final name in names)
                    copyNameText(l10n.commonBulletItem(name), name: name),
                  if (kept.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    messageText(l10n.homePasteToTrashKeepsFavorites),
                    for (final name in kept)
                      copyNameText(l10n.commonBulletItem(name), name: name),
                  ],
                  const SizedBox(height: 12),
                  countText(
                    days > 0
                        ? l10n.homeTrashAutoDeleteNotice(days)
                        : l10n.homeTrashAutoDeleteOffNotice,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                key: const Key('homePasteTrashConfirmButton'),
                onPressed: () => Navigator.pop(ctx, true),
                // ほかのゴミ箱へ移す確認と同じ、見出しと同じ動詞（以前は
                // 「移動」で、仏語は見出しが「Mettre à la corbeille」なのに
                // ボタンは「Déplacer」だった）。
                child: trashConfirmLabelText(l10n.homeMoveToTrash),
              ),
            ],
          ),
        ) ??
        false;
  }

  bool _pasting = false;

  // 貼り付けを押してから終わるまで（確認のダイアログ・書き出したファイルの
  // 読み込みを待っている間も）。_pastingは貼り付けを始めてから立つので、
  // その前にもう一度押すと2回貼り付けた（書き出したファイルのフォルダが
  // 2つできた）。
  bool _pasteRequested = false;
  Timer? _pasteTapGuard;

  Future<void> _pasteClipboard() async {
    if (_pasting ||
        _pasteRequested ||
        (_pasteTapGuard?.isActive ?? false) ||
        !_hasClipboard) {
      return;
    }
    // Small copies can finish before the second click of a double-click.
    _pasteTapGuard = Timer(kDoubleTapTimeout, () {});
    _pasteRequested = true;
    try {
      await _pasteClipboardNow();
    } finally {
      _pasteRequested = false;
      // 貼り付けでクリップボードが空になったら（切り取りを貼り終えた・
      // ゴミ箱へ移した）、切り取りの印（Esc）と中身を伝える知らせも消す。
      if (mounted && !_hasClipboard) _clearHomeClipboard();
    }
  }

  Future<void> _pasteClipboardNow() async {
    if (_pasting || !_hasClipboard) return;
    if (_otherClipboard != null) {
      await _pasteLibraryEntry();
      return;
    }
    final service = context.read<ProjectService>();
    final folderIds = _clipboardFolderIds.toList();
    final projectIds = _clipboardProjectIds.toList();
    final target = _pasteDestination;
    final emptyFolders = folderIds.every(
      (id) => service.folderContentCounts(id).projects == 0,
    );
    final decision = HomePastePolicy.check(
      source: _clipboardSourceArea,
      destination: target,
      containsFiles: projectIds.isNotEmpty || !emptyFolders,
      containsFolders: folderIds.isNotEmpty,
    );
    if (decision != HomePasteDecision.allowed) {
      await _explainPasteRestriction((l) => l.homePasteCrossFormatBody);
      return;
    }
    if (target == HomePasteArea.outgoing) {
      await _explainPasteRestriction((l) => l.homePasteOutgoingNoFolders);
      return;
    }
    if (target != HomePasteArea.projects &&
        target != HomePasteArea.trash &&
        folderIds.any((id) => service.folderContentCounts(id).folders > 0)) {
      await _explainPasteRestriction((l) => l.homePasteNestedFolders);
      return;
    }
    if (target == HomePasteArea.trash) {
      // お気に入りの作品と、それを含むフォルダはゴミ箱へ移さない（貼り付けの
      // 結果で断る）。確かめるときに分けて出し、移すものが無ければ確かめない
      // （以前は後で断るお気に入りも、移すものと同じ並びに出していた）。
      // お気に入りのフォルダ自身も（メニュー・選んで移すときと同じく）移さない。
      // 下の階層のお気に入りのフォルダも（中身として移さない）。
      bool holdsFavorite(String folderId) {
        final subtree = service.folderSubtreeIds(folderId);
        return service.folders.any(
              (f) => subtree.contains(f.id) && f.isFavorite,
            ) ||
            service.projects.any(
              (p) => p.isFavorite && subtree.contains(p.folderId),
            );
      }

      final names = <String>[];
      final kept = <String>[];
      for (final id in projectIds) {
        for (final p in service.projects.where((p) => p.id == id)) {
          (p.isFavorite ? kept : names).add(p.name);
        }
      }
      for (final id in folderIds) {
        for (final f in service.folders.where((f) => f.id == id)) {
          (holdsFavorite(f.id) ? kept : names).add(f.name);
        }
      }
      // 移す物もお気に入りも無い（元がもうゴミ箱にある・消えた）ときも、
      // 黙って終えずに貼り付けの結果（見つからない件数）を知らせる。
      if (names.isNotEmpty &&
          (!await _confirmPasteToTrash(names, kept: kept) || !mounted)) {
        return;
      }
    }
    final l10n = AppLocalizations.of(context)!;
    final namer = _copyNamer(context);
    final workFolders = context.read<WorkFolderService>();
    final cut = _clipboardIsCut;
    // 貼り付けられない物があっても止めずに残りを貼り付け、件数を数える。
    // 元が無くなった物はクリップボードから外し（もう一度押しても同じ失敗を
    // 繰り返さない）、保存できなかった物・お気に入り・自分の中へ移せない
    // フォルダは残す（直してからもう一度貼り付けられる）。
    final tally = _PasteTally();
    bool leavesClipboard(_PasteOutcome outcome) =>
        outcome == _PasteOutcome.missing ||
        (outcome == _PasteOutcome.pasted &&
            (cut || target == HomePasteArea.trash));
    final undo = _PasteUndo();
    setState(() => _pasting = true);
    try {
      if (target == HomePasteArea.trash) {
        // Duplicate descendants can appear in the selection. Moving a
        // parent folder takes its descendants; rows that were there when the
        // paste began and are gone now went to the Trash with their folder.
        final present = {
          for (final p in service.projects) p.id,
          for (final f in service.folders) f.id,
        };
        // 取り消すときは、このとき移したものだけを元の場所へ戻す（親の
        // フォルダと一緒に移った中身は、そのフォルダと一緒に戻る）。
        for (final id in folderIds) {
          final outcome = await tally.run(() async {
            if (await service.moveFolderToTrash(id) != null) {
              undo.steps.add(() => _bringBackTrashedFolder(service, id));
              return true;
            }
            return present.contains(id);
          });
          if (leavesClipboard(outcome)) _clipboardFolderIds.remove(id);
        }
        for (final id in projectIds) {
          final outcome = await tally.run(() async {
            if (!service.projects.any((p) => p.id == id)) {
              return present.contains(id);
            }
            await service.deleteProject(id);
            undo.steps.add(() => _bringBackTrashedProject(service, id));
            return true;
          });
          if (leavesClipboard(outcome)) _clipboardProjectIds.remove(id);
        }
      } else if (target == HomePasteArea.projects) {
        for (final id in projectIds) {
          final outcome = await tally.run(() async {
            if (cut) {
              final project = service.projects
                  .where((p) => p.id == id)
                  .firstOrNull;
              if (project == null) return false;
              await service.moveToFolder(id, _currentFolderId);
              undo.movedProjects[id] = project.folderId;
              return true;
            }
            final before = {for (final p in service.projects) p.id};
            final copied = await service.duplicateProject(
              id,
              targetFolderId: _currentFolderId,
              useTargetFolder: true,
              namer: namer,
            );
            undo.copiedProjectIds.addAll([
              for (final p in service.projects)
                if (!before.contains(p.id)) p.id,
            ]);
            return copied;
          });
          if (leavesClipboard(outcome)) _clipboardProjectIds.remove(id);
        }
        for (final id in folderIds) {
          if (cut &&
              (id == _currentFolderId ||
                  service.isFolderDescendantOf(_currentFolderId ?? '', id))) {
            tally.add(_PasteOutcome.intoSelf);
            continue;
          }
          final outcome = await tally.run(() async {
            final source = service.folders.where((f) => f.id == id).firstOrNull;
            if (source == null) return false;
            if (cut) {
              await service.moveFolderTo(id, _currentFolderId);
              undo.movedFolders[id] = source.parentFolderId;
              return true;
            }
            final result = await service.duplicateFolder(
              id,
              targetParentId: _currentFolderId,
              name: duplicateFolderName(
                l10n,
                source.name,
                parentId: _currentFolderId,
                folders: service.folders,
              ),
            );
            if (result != null) undo.copiedFolderIds.add(result.id);
            return result != null;
          });
          if (leavesClipboard(outcome)) _clipboardFolderIds.remove(id);
        }
      } else {
        // A format-neutral empty folder is created in the destination
        // collection. Removing a cut source occurs ONLY after that succeeds.
        for (final id in folderIds) {
          final outcome = await tally.run(() async {
            final folder = service.folders.where((f) => f.id == id).firstOrNull;
            if (folder == null) return false;
            final made = target == HomePasteArea.works
                ? await workFolders.createFolder(folder.name)
                : await service.createSharedFolder(folder.name);
            final pasted = _PastedFolder(target, made.id);
            if (cut) {
              // 取り消すときは、元のフォルダを戻して（消せなかったときは
              // そのまま）作ったフォルダを消す。
              undo.steps.add(
                () => pasted.moveBack(
                  service,
                  workFolders,
                  restoreSource: () async {
                    if (service.folders.any((f) => f.id == id)) return;
                    await service.restoreRemovedFolder(folder);
                  },
                ),
              );
              await service.deleteFolder(id);
            } else {
              undo.stepsTrashCopies = true;
              undo.steps.add(() => pasted.moveToTrash(service, workFolders));
            }
            return true;
          });
          if (leavesClipboard(outcome)) _clipboardFolderIds.remove(id);
        }
      }
    } catch (error, stackTrace) {
      AppErrorReporter.record(error, stackTrace);
      tally.add(_PasteOutcome.failed);
    } finally {
      // 何か貼り付けたら、Ctrl+Zで取り消せるように覚える（前の貼り付けは
      // もう取り消さない）。
      if (!undo.isEmpty) _lastPaste = undo..serial = nextHomeUndoSerial();
      if (mounted) {
        setState(() => _pasting = false);
        _showClipboardFeedback(tally.message(l10n));
      }
    }
  }

  /// An exported-work folder owns real video/image files, not project rows.
  /// Copy the bytes and only then write each new file's membership.
  /// [onCreated] gets the new folder as soon as it exists (a paste undone
  /// with Ctrl+Z moves it to the Trash, with what was copied into it before a
  /// failure).
  Future<void> _copyWorkFolderWithContents(
    String sourceId,
    String sourceName,
    WorkFolderService workFolders,
    AppLocalizations l10n, {
    ValueChanged<ProjectFolder>? onCreated,
  }) async {
    if (!workFolders.folders.any((folder) => folder.id == sourceId)) {
      throw const _ClipboardSourceMissing();
    }
    final exported = await ExportEngine.listExportedFiles(forceRefresh: true);
    final members = exported
        .where(
          (file) =>
              workFolders.folderIdOf(file.uri.pathSegments.last) == sourceId,
        )
        .toList();
    final copiedFolder = await workFolders.createFolder(
      numberedCopyName(l10n, sourceName, {
        for (final folder in workFolders.folders) folder.name,
      }),
    );
    onCreated?.call(copiedFolder);
    final copies = <File>[];
    try {
      for (final source in members) {
        final destination = await _copyFileDestination(l10n, source);
        final saved = await source.copy(destination.path);
        copies.add(saved);
        if (await saved.length() != await source.length()) {
          throw FileSystemException('Incomplete folder copy', source.path);
        }
        await workFolders.moveFileToFolder(
          saved.uri.pathSegments.last,
          copiedFolder.id,
        );
      }
      LocalFileTrashService.changes.value++;
      StorageInfoService().invalidate();
    } catch (_) {
      // If copying fails, preserve any completed files and folder so no
      // persistent metadata points at deleted data.
      LocalFileTrashService.changes.value++;
      rethrow;
    }
  }

  Future<void> _pasteLibraryEntry() async {
    final copied = _otherClipboard;
    if (copied == null || _pasting) return;
    final ps = context.read<ProjectService>();
    final ws = context.read<WorkFolderService>();
    // 今の名前で貼り付ける（コピーした後にフォルダ・受け取った作品の名前を
    // 変えると、以前は確かめの文・複製・作ったフォルダ・ゴミ箱の行が前の
    // 名前のままだった）。
    final entry = _withCurrentName(copied, ps, ws);
    final dest = _pasteDestination;
    if (entry.source == HomePasteArea.trash && dest == HomePasteArea.trash) {
      await _explainPasteRestriction((l) => l.homeTrashPasteElsewhere);
      return;
    }
    // Persisted folder memberships can outlive an exported file that was
    // removed. The empty-folder exception is based on files that actually
    // exist in the Works list, not stale preference records.
    var workFolderHasFiles = false;
    if (entry.isFolder && entry.source == HomePasteArea.works) {
      try {
        final exports = await ExportEngine.listExportedFiles(
          forceRefresh: true,
        );
        workFolderHasFiles = exports.any(
          (file) => ws.folderIdOf(file.uri.pathSegments.last) == entry.id,
        );
      } catch (error, stackTrace) {
        AppErrorReporter.record(error, stackTrace);
        await _explainPasteRestriction((l) => l.homePasteFolderUnreadable);
        return;
      }
      if (!mounted) return;
    }
    final containsFiles =
        !entry.isFolder ||
        (entry.source == HomePasteArea.works && workFolderHasFiles) ||
        (entry.source == HomePasteArea.received &&
            ps.shared.any((p) => p.sharedFolderId == entry.id));
    final decision = HomePastePolicy.check(
      source: entry.source,
      destination: dest,
      originalArea: entry.originalArea,
      containsFiles: containsFiles,
      containsFolders: entry.isFolder,
    );
    if (decision != HomePasteDecision.allowed) {
      await _explainPasteRestriction((l) => l.homePasteCrossFormatBody);
      return;
    }
    if (entry.isFolder && dest == HomePasteArea.outgoing) {
      await _explainPasteRestriction((l) => l.homePasteOutgoingNoFolders);
      return;
    }
    if (dest == HomePasteArea.trash) {
      if (entry.isFolder &&
          entry.source != HomePasteArea.works &&
          entry.source != HomePasteArea.received) {
        await _explainPasteRestriction((l) => l.homePasteFolderNotTrashable);
        return;
      }
      if (!await _confirmPasteToTrash([entry.name]) || !mounted) return;
    }
    if (entry.source == HomePasteArea.trash) {
      final l10n = AppLocalizations.of(context)!;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const Key('homePasteRestoreDialog'),
          title: Text(l10n.homeRestoreFromTrashTitle),
          content: copyNameText(
            '${l10n.homePasteRestoreOriginalQuestion}\n'
            '${l10n.commonBulletItem(entry.name)}',
            name: entry.name,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const Key('homePasteRestoreConfirmButton'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.commonRestore),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    final l10n = AppLocalizations.of(context)!;
    final namer = _copyNamer(context);
    // 変えたものを覚え、Ctrl+Zで取り消せるようにする（切り取ったものを同じ
    // タブへ貼り付けたときは何も動かないので覚えない）。
    final undo = _PasteUndo();
    setState(() => _pasting = true);
    try {
      if (entry.source == HomePasteArea.trash) {
        // ゴミ箱から戻したものは、取り消すとまたゴミ箱へ移す（ゴミ箱の
        // 「復元」の知らせの「元に戻す」と同じ）。
        final _RestoredFromTrash restored;
        if (entry.isFolder) {
          if (entry.originalArea == HomePasteArea.works) {
            final files = await LocalFileTrashService.list();
            final folder = files
                .where((f) => f.id == entry.id && f.isFolder)
                .firstOrNull;
            if (folder == null) throw const _ClipboardSourceMissing();
            final before = {for (final f in ws.folders) f.id};
            await LocalFileTrashService.restoreWorkFolder(folder, ws);
            StorageInfoService().invalidate();
            // 戻ったフォルダ（空のフォルダは、中のファイルからは分からない）。
            restored = _RestoredFromTrash.local(
              folder,
              folderId: ws.folders
                  .where((f) => !before.contains(f.id))
                  .firstOrNull
                  ?.id,
            );
          } else {
            // 戻すフォルダが無い（ゴミ箱から消した）ときは何も起きない。
            final record = ps.trashedFolders
                .where((t) => t.folder.id == entry.id)
                .firstOrNull;
            if (record == null) throw const _ClipboardSourceMissing();
            await ps.restoreTrashedFolder(entry.id);
            restored = _RestoredFromTrash.folder(
              entry.id,
              shared: record.isShared,
            );
          }
        } else if (entry.originalArea == HomePasteArea.projects ||
            entry.originalArea == HomePasteArea.received) {
          // 戻す作品が無い（ゴミ箱から消した）ときは何も起きない。
          if (!ps.trash.any((p) => p.id == entry.id)) {
            throw const _ClipboardSourceMissing();
          }
          await ps.restoreProject(entry.id);
          restored = _RestoredFromTrash.project(entry.id);
        } else {
          final files = await LocalFileTrashService.list();
          final file = files.where((f) => f.id == entry.id).firstOrNull;
          if (file == null) throw const _ClipboardSourceMissing();
          await LocalFileTrashService.restore(file);
          StorageInfoService().invalidate();
          if (entry.originalArea == HomePasteArea.outgoing) {
            await ps.refreshOutgoingShares();
          }
          restored = _RestoredFromTrash.local(file);
        }
        undo.steps.add(() => _returnRestoredToTrash(restored, ps, ws));
        _otherClipboard = null;
      } else if (dest == HomePasteArea.trash) {
        // ゴミ箱へ移したものは、取り消すと元の場所へ戻す。
        if (entry.isFolder && entry.source == HomePasteArea.received) {
          final moved = await ps.moveFolderToTrash(entry.id, shared: true);
          if (moved == null) throw const _ClipboardSourceMissing();
          undo.steps.add(() => _bringBackTrashedFolder(ps, entry.id));
        } else if (entry.isFolder && entry.source == HomePasteArea.works) {
          if (!ws.folders.any((folder) => folder.id == entry.id)) {
            throw const _ClipboardSourceMissing();
          }
          final files = await ExportEngine.listExportedFiles(
            forceRefresh: true,
          );
          final members = files
              .where(
                (file) => ws.folderIdOf(file.uri.pathSegments.last) == entry.id,
              )
              .toList();
          final trashed = await LocalFileTrashService.moveWorkFolder(
            folderName: entry.name,
            files: members,
            saveFolderRemoval: () => ws.deleteFolder(entry.id),
            folder: ws.folders.where((f) => f.id == entry.id).firstOrNull,
          );
          StorageInfoService().invalidate();
          undo.steps.add(() => _bringBackTrashedFile(trashed, ps, ws));
        } else if (entry.source == HomePasteArea.received) {
          // 受け取った作品が無い（もうゴミ箱へ移した・消した）ときは何も
          // 起きない。
          if (!ps.shared.any((p) => p.id == entry.id)) {
            throw const _ClipboardSourceMissing();
          }
          await ps.deleteProject(entry.id);
          undo.steps.add(() => _bringBackTrashedProject(ps, entry.id));
        } else {
          if (!await File(entry.id).exists()) {
            throw const _ClipboardSourceMissing();
          }
          final trashed = await LocalFileTrashService.move(
            File(entry.id),
            entry.source == HomePasteArea.works
                ? LocalTrashKind.exportedWork
                : LocalTrashKind.outgoingShare,
          );
          StorageInfoService().invalidate();
          undo.steps.add(() => _bringBackTrashedFile(trashed, ps, ws));
          if (entry.source == HomePasteArea.outgoing) {
            await ps.refreshOutgoingShares();
          }
        }
        _otherClipboard = null;
      } else if (entry.isCut && entry.source == dest) {
        // 切り取ったものを同じタブへ貼り付けた。作品一覧・共有の一覧で選べる
        // のはフォルダの外（一番上）の物だけなので、切り取った所と同じ場所で、
        // 動かす物は無い（プロジェクトのタブで同じフォルダへ貼り付けたときと
        // 同じく、貼り付けたと数えて切り取りを終える）。以前は複製を作って
        // 元も残し、フォルダは中身を写してから元のフォルダを消したので、元の
        // 中身が一番上へ出て同じファイル・作品が2つずつになった。何も変えない
        // ので、Ctrl+Zで取り消すものも無い。
        final exists = switch (entry.source) {
          HomePasteArea.works when entry.isFolder => ws.folders.any(
            (f) => f.id == entry.id,
          ),
          HomePasteArea.received when entry.isFolder => ps.sharedFolders.any(
            (f) => f.id == entry.id,
          ),
          HomePasteArea.received => ps.shared.any((p) => p.id == entry.id),
          _ => await File(entry.id).exists(),
        };
        if (!exists) throw const _ClipboardSourceMissing();
        _otherClipboard = null;
      } else if (entry.isFolder) {
        // 元のフォルダが無い（消した・ゴミ箱へ移した）ときは、同じ名前の
        // フォルダを作らない。
        final source = switch (entry.source) {
          HomePasteArea.works =>
            ws.folders.where((f) => f.id == entry.id).firstOrNull,
          HomePasteArea.received =>
            ps.sharedFolders.where((f) => f.id == entry.id).firstOrNull,
          _ => null,
        };
        if (source == null) throw const _ClipboardSourceMissing();
        // 作ったフォルダを、作った所で覚える（中身を写している途中で失敗
        // しても、作った分を取り消せる）。コピーの取り消しは作ったフォルダを
        // 中身ごとゴミ箱へ移し、切り取りの取り消しは元のフォルダを戻して
        // （消せなかったときはそのまま）作ったフォルダを消す。
        void made(ProjectFolder folder) {
          final pasted = _PastedFolder(dest, folder.id);
          if (entry.isCut) {
            undo.steps.add(
              () => pasted.moveBack(
                ps,
                ws,
                restoreSource: () async {
                  if (entry.source == HomePasteArea.works) {
                    if (ws.folders.any((f) => f.id == source.id)) return;
                    await ws.restoreFolder(source);
                  } else if (!ps.sharedFolders.any((f) => f.id == source.id)) {
                    await ps.restoreRemovedFolder(source, shared: true);
                  }
                },
              ),
            );
          } else {
            undo.stepsTrashCopies = true;
            undo.steps.add(() => pasted.moveToTrash(ps, ws));
          }
        }

        if (dest == HomePasteArea.projects) {
          made(
            await ps.createFolder(entry.name, parentFolderId: _currentFolderId),
          );
        } else if (dest == HomePasteArea.works) {
          if (entry.source == HomePasteArea.works) {
            await _copyWorkFolderWithContents(
              entry.id,
              entry.name,
              ws,
              l10n,
              onCreated: made,
            );
          } else {
            made(await ws.createFolder(entry.name));
          }
        } else if (dest == HomePasteArea.received) {
          if (entry.source == HomePasteArea.received) {
            final before = {for (final f in ps.sharedFolders) f.id};
            try {
              await ps.duplicateSharedFolderWithContents(
                entry.id,
                namer: namer,
              );
            } finally {
              final copy = ps.sharedFolders
                  .where((f) => !before.contains(f.id))
                  .firstOrNull;
              if (copy != null) made(copy);
            }
          } else {
            made(await ps.createSharedFolder(entry.name));
          }
        }
        if (entry.isCut) {
          if (entry.source == HomePasteArea.works) {
            await ws.deleteFolder(entry.id);
          } else if (entry.source == HomePasteArea.received) {
            await ps.deleteSharedFolder(entry.id);
          }
          _otherClipboard = null;
        }
      } else if (entry.source == HomePasteArea.received) {
        final before = {for (final p in ps.projects) p.id};
        if (!await ps.duplicateProject(entry.id, namer: namer)) {
          throw const _ClipboardSourceMissing();
        }
        undo.copiedProjectIds.addAll([
          for (final p in ps.projects)
            if (!before.contains(p.id)) p.id,
        ]);
      } else {
        final original = File(entry.id);
        if (!await original.exists()) throw const _ClipboardSourceMissing();
        final fileName = original.uri.pathSegments.last;
        final destFile = await _copyFileDestination(l10n, original);
        await original.copy(destFile.path);
        undo.stepsTrashCopies = true;
        undo.steps.add(
          () => _trashPastedFile(
            destFile,
            entry.source == HomePasteArea.outgoing
                ? LocalTrashKind.outgoingShare
                : LocalTrashKind.exportedWork,
            ps,
          ),
        );
        if (entry.source == HomePasteArea.outgoing) {
          await ps.refreshOutgoingShares();
        } else {
          final folder = ws.folderIdOf(fileName);
          if (folder != null) {
            await ws.moveFileToFolder(destFile.uri.pathSegments.last, folder);
          }
          LocalFileTrashService.changes.value++;
        }
      }
      if (mounted) {
        setState(() {});
        _showClipboardFeedback(
          entry.source == HomePasteArea.trash
              ? l10n.homePasteRestoredOriginalCollection
              : l10n.homePastedSnackbar(1),
        );
      }
    } catch (error, stackTrace) {
      AppErrorReporter.record(error, stackTrace);
      // 元が無くなった物はクリップボードから外す（もう一度押しても同じ
      // 失敗を繰り返さない）。
      if (error is _ClipboardSourceMissing) _otherClipboard = null;
      if (mounted) {
        _showClipboardFeedback(
          (_PasteTally()..add(
                error is _ClipboardSourceMissing
                    ? _PasteOutcome.missing
                    : error is FavoriteProjectDeleteException
                    ? _PasteOutcome.favorite
                    : _PasteTally.failureOf(error),
              ))
              .message(l10n),
        );
      }
    } finally {
      // 何か変えたら（途中で失敗しても、変えた分は）、Ctrl+Zで取り消せる
      // ように覚える（前の貼り付けはもう取り消さない）。
      if (!undo.isEmpty) _lastPaste = undo..serial = nextHomeUndoSerial();
      if (mounted) setState(() => _pasting = false);
    }
  }

  /// [entry]を、元のフォルダ・受け取った作品の今の名前にしたもの（元が
  /// 無ければそのまま）。ファイルの名前は名前を変えたときに付いていく
  /// （[_followRenamedFile]）。
  static HomeClipboardEntry _withCurrentName(
    HomeClipboardEntry entry,
    ProjectService ps,
    WorkFolderService ws,
  ) {
    final name = switch (entry.source) {
      HomePasteArea.works when entry.isFolder =>
        ws.folders.where((f) => f.id == entry.id).firstOrNull?.name,
      HomePasteArea.received when entry.isFolder =>
        ps.sharedFolders.where((f) => f.id == entry.id).firstOrNull?.name,
      HomePasteArea.received =>
        ps.shared.where((p) => p.id == entry.id).firstOrNull?.name,
      _ => null,
    };
    if (name == null || name == entry.name) return entry;
    return HomeClipboardEntry(
      source: entry.source,
      id: entry.id,
      name: name,
      isFolder: entry.isFolder,
      isCut: entry.isCut,
      originalArea: entry.originalArea,
    );
  }

  /// フォルダ階層のパンくずリスト。フォルダ内移動時に現在位置を表示する。
  /// ホームアイコンでルートへ、各フォルダ名でその階層へ移動。
  Widget _buildBreadcrumb() {
    if (_currentFolderId == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final foreground = Theme.of(context).colorScheme.onSurface;
    final folders = context.watch<ProjectService>().folders;
    final chain = <ProjectFolder>[];
    String? current = _currentFolderId;
    while (current != null) {
      final folder = folders.where((f) => f.id == current).firstOrNull;
      if (folder == null) break;
      chain.insert(0, folder);
      current = folder.parentFolderId;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: SingleChildScrollView(
        key: ValueKey('homeBreadcrumb'),
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: Row(
          children: [
            IconButton(
              tooltip: l10n.projectListFolderRootOption,
              onPressed: () =>
                  _changeProjectScope(() => _currentFolderId = null),
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              visualDensity: VisualDensity.standard,
              icon: const Icon(Icons.home, size: 18),
            ),
            for (final folder in chain) ...[
              const Icon(Icons.chevron_right, size: 16),
              TextButton(
                onPressed: () =>
                    _changeProjectScope(() => _currentFolderId = folder.id),
                style: TextButton.styleFrom(
                  foregroundColor: foreground,
                  minimumSize: const Size(48, 48),
                  visualDensity: VisualDensity.standard,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Text(
                  folder.name,
                  style: localizedHeadingStyle(
                    context,
                    const TextStyle(fontSize: 13),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 作ったまま残すタブのページを、見えている間だけフォーカスを持てるようにする。
extension _HiddenPageFocus on Widget {
  Widget focusableOnlyWhen(bool shown) =>
      ExcludeFocus(excluding: !shown, child: this);
}

/// Tab・Shift+Tabの1回の移動の、移る前の所と向き（[_HomeTraversalPolicy]）。
class _TraversalStep {
  _HomeTraversalPolicy? policy;
  FocusNode? from;
  bool forward = true;

  /// このTab・Shift+Tabで[_HomeTraversalPolicy._moveTo]を通ったか。
  bool moved = false;
}

/// ホームの上部バーのボタン（戻る・表示サイズ・検索・メニュー・検索中の
/// 切り替えと閉じる）の吹き出しは、すぐ下のタブの列の下に出す。吹き出しの
/// 既定の位置（ボタンの真ん中から24px下）はタブの列の上で、検索を閉じる
/// ボタンの「閉じる」がゴミ箱のタブのアイコンを隠した。
extension _HomeTopBarTooltips on Widget {
  /// [inTabRow]はPCの常設検索欄・タグ切替のようにタブの列そのものの中に
  /// あるボタン用（上部バーの分を足すと吹き出しが下へ離れすぎる）。
  Widget tooltipsBelowTabs({bool inTabRow = false}) =>
      _TooltipsBelowTabs(inTabRow: inTabRow, child: this);
}

class _TooltipsBelowTabs extends StatelessWidget {
  const _TooltipsBelowTabs({required this.child, this.inTabRow = false});

  final Widget child;
  final bool inTabRow;

  @override
  Widget build(BuildContext context) {
    // タブの列の高さに合わせる（横並び・アイコンのみは 48px、
    // 縦並びとPCは 56px）。ボタンは上部バーの縦の真ん中にあり、
    // その下にタブの列が続く。
    final l10n = AppLocalizations.of(context)!;
    final tabLabels = [
      l10n.homeTabProjects,
      l10n.homeTabWorks,
      l10n.homeTabShared,
      l10n.homeTabTrash,
    ];
    final tabBarHeight = _homeTabBarHeight(
      context,
      tabLabels,
      MediaQuery.sizeOf(context).width,
    );
    return TooltipTheme(
      data: TooltipTheme.of(context).copyWith(
        preferBelow: true,
        // ボタンは上部バーの縦の真ん中にあり、その下にタブの列が続く。
        // タブの列の中のボタンは、列の下端のすぐ下に出す。
        verticalOffset: inTabRow
            ? tabBarHeight / 2 + 8
            : kToolbarHeight / 2 + tabBarHeight + 8,
      ),
      child: child,
    );
  }
}

/// 横向きで左右にカメラの切り欠き・3ボタンの帯がある端末でも、ホームの本文
/// （タブの中身と、上部バーの続きの帯）を左右の安全な領域に置く（上部バー・
/// 引き出しと同じ。以前は本文が帯と切り欠きの下に描かれた）。左右の帯が無い
/// 縦向きでは何も足さない（見た目は変わらない）。
extension _HomeSideSafeArea on Widget {
  /// [band]は上部バーの続きの帯（貼り付け・選択中の操作）：帯の色は上部バーと
  /// 同じく端まで塗り、中身（ボタン・文字）だけを安全な領域に置く。
  Widget insideSideSafeArea({bool band = false}) =>
      _SideSafeArea(band: band, child: this);
}

class _SideSafeArea extends StatelessWidget {
  const _SideSafeArea({required this.band, required this.child});

  final bool band;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sides = MediaQuery.paddingOf(context);
    if (sides.left == 0 && sides.right == 0) return child;
    final inside = SafeArea(top: false, bottom: false, child: child);
    if (!band) return inside;
    final theme = Theme.of(context);
    return CustomPaint(
      painter: _SideStripsPainter(
        // 帯（HomeClipboardToolbar・HomeSelectionToolbar）と同じ色。
        color: theme.appBarTheme.backgroundColor ?? theme.colorScheme.surface,
        left: sides.left,
        right: sides.right,
      ),
      child: inside,
    );
  }
}

/// 左右の安全な領域の外（[left]・[right]の幅）だけを塗る（帯の中は帯自身が
/// 塗るので、透明度のある色を二重に重ねない）。
class _SideStripsPainter extends CustomPainter {
  const _SideStripsPainter({
    required this.color,
    required this.left,
    required this.right,
  });

  final Color color;
  final double left;
  final double right;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    if (left > 0) {
      canvas.drawRect(Rect.fromLTWH(0, 0, left, size.height), paint);
    }
    if (right > 0) {
      canvas.drawRect(
        Rect.fromLTWH(size.width - right, 0, right, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SideStripsPainter old) =>
      old.color != color || old.left != left || old.right != right;
}

/// ホームのタブ。動きを減らす設定（端末の「アニメーションを削除」）では、
/// タブを替えると本文がその場で次のタブになる（TabBarViewは
/// [animationDuration]が0なら横に滑らせずにページを替え、TabBarは選んだ
/// タブを[animateTo]で選ぶ）。以前は設定を見ずに約300ms横に滑った。設定が
/// オフなら既定のまま。
class _HomeTabController extends TabController {
  _HomeTabController({
    required super.length,
    required super.vsync,
    required super.initialIndex,
  });

  /// 動きを減らす設定（組み立てのたびにホームが合わせる）。
  bool reduceMotion = false;

  @override
  Duration get animationDuration =>
      reduceMotion ? Duration.zero : super.animationDuration;

  @override
  void animateTo(int value, {Duration? duration, Curve curve = Curves.ease}) {
    super.animateTo(
      value,
      duration: duration ?? animationDuration,
      curve: curve,
    );
  }
}

/// ホームの浮かぶボタン（「一番上へ」・＋・新しいフォルダ）。キーボードで
/// フォーカスしている間は、ボタンの外側に輪を描いて示す（フォーカスの
/// 見える化、WCAG 2.4.7）。テーマのフォーカスの印は塗りが少し暗くなる
/// だけ（既定の差し色で約1.15:1）で、どのボタンにいるか分からなかった。
/// 輪の色は、絞り込みのチップの輪（[ChipFocusRing]）と同じ地の上の文字の
/// 色で、ボタンの塗りとも地とも分かれる。マウス・指で操作しているとき
/// （[FocusHighlightMode.touch]）は出さない。
class _HomeFloatingAction extends StatefulWidget {
  const _HomeFloatingAction({
    this.fabKey,
    required this.heroTag,
    required this.tooltip,
    required this.compact,
    required this.onPressed,
    required this.icon,
  });

  /// 浮かぶボタン（[FloatingActionButton]）そのものに付けるキー。
  final Key? fabKey;
  final String heroTag;
  final String tooltip;
  final bool compact;
  final VoidCallback onPressed;
  final IconData icon;

  @override
  State<_HomeFloatingAction> createState() => _HomeFloatingActionState();
}

class _HomeFloatingActionState extends State<_HomeFloatingAction> {
  final _focusNode = FocusNode(debugLabel: 'homeFloatingAction');

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_changed);
    FocusManager.instance.addHighlightModeListener(_highlightModeChanged);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_highlightModeChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _highlightModeChanged(FocusHighlightMode mode) => _changed();

  @override
  Widget build(BuildContext context) {
    final ring =
        _focusNode.hasPrimaryFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return FloatingActionButton(
      key: widget.fabKey,
      focusNode: _focusNode,
      heroTag: widget.heroTag,
      mini: widget.compact,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      tooltip: widget.tooltip,
      // ThemeService provides the common shape, colors and zero shadow.
      // 輪は縁の外側に描く（内側に描くと塗りとアイコンが縁の分だけ狭まる）。
      shape: ring
          ? CircleBorder(
              side: BorderSide(
                color: Theme.of(context).colorScheme.onSurface,
                width: 3,
                strokeAlign: BorderSide.strokeAlignOutside,
              ),
            )
          : null,
      onPressed: widget.onPressed,
      child: Icon(widget.icon),
    );
  }
}

// Space between the visible end of the list and the floating controls.
const double _homeFloatingActionsGap = 16;

/// Responsive four-tab navigation: icons on compact phones and centered
/// icon/label pairs once every translated label fits (same as Works Plaza).
/// ホームのTabの順番：上部バー（戻る・表示・検索・メニュー・タブ）→一覧
/// （先頭の絞り込み・並び順から行の順）→浮かぶボタン。
///
/// 読む順（ReadingOrderTraversalPolicy）は画面の位置だけで並べるので、一覧を
/// スクロールして上部バーの裏へ隠れた行がタブと同じ高さに並び、タブの間に
/// 見えない行が挟まった。一覧（[listArea]の中）の物はまとめて、一覧の上端の
/// 位置に置く。移った先は、上下どちらへ隠れていても一覧の見える所へ送り出す
/// （既定のTabは前へ進むとき下に隠れた物しか送り出さず、上へ隠れた行・並び順
/// の見出しへ進むと、上部バーの裏の何も見えない所が光った）。下へ送り出す
/// ときは、一覧の下に浮かぶボタン（[floatingActions]）の上まで送る（一覧の
/// 下端までしか送らないと、一番下の行の右の︙が＋の下に隠れた）。
class _HomeTraversalPolicy extends ReadingOrderTraversalPolicy {
  _HomeTraversalPolicy(
    GlobalKey listArea, {
    required BuildContext? Function() floatingActions,
  }) : this._(listArea, floatingActions, _TraversalStep());

  _HomeTraversalPolicy._(this.listArea, this.floatingActions, this._step)
    : super(
        requestFocusCallback:
            (node, {alignmentPolicy, alignment, duration, curve}) =>
                _step.policy!._moveTo(node),
      ) {
    _step.policy = this;
  }

  final GlobalKey listArea;
  final BuildContext? Function() floatingActions;

  /// 今のTab・Shift+Tabがどこから・どちら向きか（[next]・[previous]の間だけ）。
  final _TraversalStep _step;

  @override
  bool next(FocusNode currentNode) =>
      _stepFrom(currentNode, forward: true, () => super.next(currentNode));

  @override
  bool previous(FocusNode currentNode) =>
      _stepFrom(currentNode, forward: false, () => super.previous(currentNode));

  bool _stepFrom(
    FocusNode from,
    bool Function() step, {
    required bool forward,
  }) {
    _step
      ..from = from
      ..forward = forward
      ..moved = false;
    try {
      final result = step();
      if (!_step.moved) {
        // 一番最初（ロゴ）からShift+Tab・一番最後からTabで反対の端へ
        // 回るときは、Flutterが親の範囲の既定の送り出しで移すため
        // [_moveTo]を通らず、一覧の一番下のカードの︙が画面の下に
        // 隠れたまま光った。フォーカスの移り変わりはこの時点ではまだ
        // 反映されていないので、次のフレームで移った先を見て送り出す。
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final node = FocusManager.instance.primaryFocus;
          if (node == null ||
              node == from ||
              node.context == null ||
              !node.context!.mounted ||
              !_insideHome(node.context)) {
            return;
          }
          _step
            ..from = from
            ..forward = forward;
          try {
            _moveTo(node);
          } finally {
            _step.from = null;
          }
        });
        SchedulerBinding.instance.scheduleFrame();
      }
      return result;
    } finally {
      _step.from = null;
    }
  }

  /// Tabで[node]へ移る。一覧の外から一覧（タブの中のスクロールする所）へ入る
  /// ときは、進むなら一覧の一番上、戻るなら一番下まで送ってから、その端の
  /// 止まり先へ移す。一覧の行は見える所の近くだけを作るので、送らずに移すと、
  /// 一番上からShift+Tabで戻ったとき浮かぶボタンの次が作ってある一番下の行に
  /// なり、まだ作っていない下の行（ko 360・24件で「Work 0〜2」）には後ろ向き
  /// では行けなかった。
  static bool _insideHome(BuildContext? context) {
    var found = false;
    context?.visitAncestorElements((element) {
      found = element.widget is HomeScreen;
      return !found;
    });
    return found;
  }

  void _moveTo(FocusNode node) {
    _step.moved = true;
    final from = _step.from;
    final list = _listScrollableOf(node.context);
    if (from != null && list != null && !_inside(from.context, list)) {
      // 既に端にいても、端の止まり先へ入り直す。送らずに移すと、見える所の
      // 下（キャッシュの範囲）に作ってあるだけの行が止まり先になり、
      // 画面の外で光って、まだ作っていない下の行へは行けなかった
      // （PC 1280・60件でShift+Tabが「Work 44」で止まった）。
      _enterAtEnd(list, node, forward: _step.forward);
      return;
    }
    _revealTraversedFocus(node, listArea, floatingActions);
  }

  /// [context]を囲む、タブの一覧（[listArea]）の中の縦のスクロール。
  ScrollableState? _listScrollableOf(BuildContext? context) {
    if (context == null) return null;
    final list = Scrollable.maybeOf(context, axis: Axis.vertical);
    final area = listArea.currentContext;
    if (list == null || area == null) return null;
    return _inside(list.context, area) ? list : null;
  }

  static bool _inside(BuildContext? context, Object ancestor) {
    final target = ancestor is ScrollableState ? ancestor.context : ancestor;
    if (context == null) return false;
    if (identical(context, target)) return true;
    var found = false;
    context.visitAncestorElements((element) {
      found = identical(element, target);
      return !found;
    });
    return found;
  }

  /// 一覧[list]を端まで送り、作った行のうち端の止まり先へ移す（一覧の長さが
  /// 見積もりで、送った後に延びたら、もう一度送る）。止まり先が無ければ
  /// [fallback]へ。
  void _enterAtEnd(
    ScrollableState list,
    FocusNode fallback, {
    required bool forward,
    int tries = 12,
  }) {
    final scope = fallback.nearestScope;
    final position = list.position;
    position.jumpTo(
      forward ? position.minScrollExtent : position.maxScrollExtent,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!list.mounted) return;
      final now = list.position;
      final end = forward ? now.minScrollExtent : now.maxScrollExtent;
      if ((now.pixels - end).abs() > 0.5 && tries > 0) {
        _enterAtEnd(list, fallback, forward: forward, tries: tries - 1);
        return;
      }
      // 端まで送る前にフォーカスが来ていた行（キャッシュの範囲に作って
      // あっただけの行）は、送った後もフォーカスのために作ったまま残り
      // （並べていないので位置はNaN）、止まり先の候補に入れると並びの
      // 最後に来て、そこへ入り直してしまう（PC 1280・60件でShift+Tabが
      // 「Work 44」の︙に止まり、後で本当の順番でもう一度止まった）。
      // 今並べてある行だけを候補にする。
      final nodes = [
        for (final candidate in scope?.traversalDescendants ?? <FocusNode>[])
          if (_inside(candidate.context, list) &&
              _laidOutInScrollables(candidate.context?.findRenderObject()))
            candidate,
      ];
      if (nodes.isEmpty) {
        if (fallback.context != null) {
          _revealTraversedFocus(fallback, listArea, floatingActions);
        }
        return;
      }
      final sorted = sortDescendants(nodes, nodes.first).toList();
      _revealTraversedFocus(
        forward ? sorted.first : sorted.last,
        listArea,
        floatingActions,
      );
    });
    SchedulerBinding.instance.scheduleFrame();
  }

  @override
  Iterable<FocusNode> sortDescendants(
    Iterable<FocusNode> descendants,
    FocusNode currentNode,
  ) {
    final area = listArea.currentContext;
    final box = area?.findRenderObject();
    if (area == null || box is! RenderBox || !box.attached || !box.hasSize) {
      return super.sortDescendants(descendants, currentNode);
    }
    final inside = <FocusNode>[];
    final others = <FocusNode>[];
    for (final node in descendants) {
      var found = false;
      node.context?.visitAncestorElements((element) {
        found = identical(element, area);
        return !found;
      });
      (found ? inside : others).add(node);
    }
    // 一覧が読み込み中などで中身が空でも、下のレール優先の並べ替えは
    // 効かせる（素の読む順だとレールが上部バーと混ざり、ロゴが最後に
    // 来た。作品一覧の読み込み中・PC幅で起きた）。
    // 一覧の物は一覧の物だけで、それ以外はそれ以外だけで読む順に並べる。
    // まとめて並べると、一覧の上に浮かぶボタン（「一番上へ」・＋）が同じ
    // 高さの行の並びに混ざり、その高さに入った行の︙だけが同じ行の星より先に
    // 並んだ。Tabで進んで一覧がスクロールするたびに並びが変わり、同じ︙に
    // 2回止まる・星を飛ばすことがあった。
    final list = _sortListCards(inside, currentNode);
    // PCの左レールは画面の左端に縦に並ぶので、位置だけで並べると上部バー・
    // バナー・一覧の間に割れ込み、ロゴが最後に来た。レール（ロゴ→行き先）
    // を最初にまとめ、その後に上部バー・一覧と進む。
    bool inRail(FocusNode node) {
      var found = false;
      node.context?.visitAncestorElements((element) {
        found = element.widget.key == const Key('pcNavRail');
        return !found;
      });
      return found;
    }

    final rail = _sortByBands(others.where(inRail), currentNode);
    final rest = _sortByBands(
      others.where((node) => !inRail(node)),
      currentNode,
    );
    final top = box.localToGlobal(Offset.zero).dy;
    // 上端が一覧より上の物（上部バー・タブ・操作バー、画面を包むノード）は
    // 一覧の前、浮かぶボタンは後。
    bool above(FocusNode node) => node.rect.top < top;
    return [
      ...rail,
      ...rest.where(above),
      ...list,
      ...rest.where((node) => !above(node)),
    ];
  }

  /// 一覧の外（左レール・上部バー・浮かぶボタン）を段ごとに並べる。
  /// 読む順の既定の並べ方（重なりで比べる）は、背の高い部品や画面の外の
  /// 引き出しの部品が混ざると比べ方が推移的でなくなり、上部バーの表示
  /// 切替（上の段）がタブ（下の段）の後へ回った（PC・文字1.3倍）。
  /// 縦の真ん中が近い物を同じ段として、段は上から、段の中は左から並べる。
  List<FocusNode> _sortByBands(
    Iterable<FocusNode> nodes,
    FocusNode currentNode,
  ) {
    final rtl =
        currentNode.context != null &&
        Directionality.maybeOf(currentNode.context!) == TextDirection.rtl;
    final sorted = nodes.toList()
      ..sort((a, b) {
        final dy = a.rect.center.dy.compareTo(b.rect.center.dy);
        if (dy != 0) return dy;
        return rtl
            ? b.rect.center.dx.compareTo(a.rect.center.dx)
            : a.rect.center.dx.compareTo(b.rect.center.dx);
      });
    final out = <FocusNode>[];
    var band = <FocusNode>[];
    double? bandCenter;
    void flush() {
      band.sort(
        (a, b) => rtl
            ? b.rect.left.compareTo(a.rect.left)
            : a.rect.left.compareTo(b.rect.left),
      );
      out.addAll(band);
      band = <FocusNode>[];
      bandCenter = null;
    }

    for (final node in sorted) {
      final center = node.rect.center.dy;
      if (bandCenter != null && (center - bandCenter!).abs() > 28) {
        flush();
      }
      bandCenter ??= center;
      band.add(node);
    }
    flush();
    return out;
  }

  Iterable<FocusNode> _sortListCards(
    List<FocusNode> nodes,
    FocusNode currentNode,
  ) {
    final cards = <Element, List<FocusNode>>{};
    final standalone = <FocusNode>[];
    for (final node in nodes) {
      Element? card;
      node.context?.visitAncestorElements((element) {
        if (element.widget is CollectionCardFocus ||
            element.widget is CollectionCardKeyboard) {
          card = element;
          return false;
        }
        return true;
      });
      if (card case final Element owner) {
        (cards[owner] ??= []).add(node);
      } else {
        standalone.add(node);
      }
    }
    // Sort cards by their body so a lower button cannot split one card's
    // stops with the body of a neighbouring card in the same grid row.
    final stopsByBody = <FocusNode, List<FocusNode>>{};
    for (final stops in cards.values) {
      final ordered = super.sortDescendants(stops, currentNode).toList();
      final body = ordered.reduce((a, b) {
        final aRect = a.rect;
        final bRect = b.rect;
        return aRect.width * aRect.height >= bRect.width * bRect.height ? a : b;
      });
      stopsByBody[body] = [body, ...ordered.where((node) => node != body)];
    }
    final anchors = super.sortDescendants([
      ...standalone,
      ...stopsByBody.keys,
    ], currentNode);
    return anchors.expand((node) => stopsByBody[node] ?? [node]);
  }

  static void _revealTraversedFocus(
    FocusNode node,
    GlobalKey listArea,
    BuildContext? Function() floatingActions,
  ) {
    node.requestFocus();
    final context = node.context;
    if (context == null) return;
    // 作ったまま残している見えないページ・行（並べていない所）は送り出せない
    // （送り出そうとすると、並べていない所の位置を求めて例外になった）。
    // ただし一覧のキャッシュの範囲に作ってある行は、画面のすぐ下（上）に
    // 並べてあるので送り出せる。送り出さないと画面の外で光ったままになる
    // （PC 1280で一番下の行の︙が画面の下に残った）。
    if (!_laidOutInScrollables(context.findRenderObject())) {
      final rect = node.rect;
      final size = MediaQuery.maybeSizeOf(context);
      final screen = size == null ? Rect.zero : Offset.zero & size;
      final nearScreen =
          rect.right > screen.left &&
          rect.left < screen.right &&
          rect.bottom > screen.top - 400 &&
          rect.top < screen.bottom + 400;
      if (!nearScreen) return;
    }
    try {
      for (final policy in const [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        Scrollable.ensureVisible(context, alignmentPolicy: policy);
      }
    } on FlutterError {
      // 並べていない所の位置を求められなかったら、フォーカスだけ移す。
      return;
    }
    // The first scroll can make the return-to-top button appear. Use the
    // resulting layout to reveal the focused item above the buttons.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted && node.hasPrimaryFocus) {
        _keepAboveFloatingActions(context, listArea, floatingActions);
      }
    });
    SchedulerBinding.instance.scheduleFrame();
  }

  /// [target]が、スクロールする所の中で今並べてある所にあるか（作ったまま
  /// 残しているだけの見えないページ・行〔AutomaticKeepAlive〕の中ではないか）。
  static bool _laidOutInScrollables(RenderObject? target) {
    if (target == null || !target.attached) return false;
    for (RenderObject? node = target; node != null; node = node.parent) {
      final data = node.parentData;
      if (data is KeepAliveParentDataMixin && data.keptAlive) return false;
    }
    return true;
  }

  /// タブの一覧（[listArea]）の中の部品を、一覧の見える所のうち浮かぶ
  /// ボタンより上へ送り出す（入らないほど高い部品は上端をそろえる）。浮かぶ
  /// ボタンが無い（ゴミ箱のタブ・選んでいる間）ときは一覧の下端まで。
  /// 一覧の外（引き出し等）は浮かぶボタンの下に入らないので送らない。
  static void _keepAboveFloatingActions(
    BuildContext context,
    GlobalKey listArea,
    BuildContext? Function() floatingActions,
  ) {
    final area = listArea.currentContext;
    var inList = false;
    context.visitAncestorElements((element) {
      inList = identical(element, area);
      return !inList;
    });
    if (!inList) return;
    final target = context.findRenderObject();
    final scrollable = Scrollable.maybeOf(context, axis: Axis.vertical);
    final view = scrollable?.context.findRenderObject();
    if (target is! RenderBox ||
        !target.attached ||
        !target.hasSize ||
        view is! RenderBox ||
        !view.attached ||
        !view.hasSize ||
        scrollable!.position.axisDirection != AxisDirection.down) {
      return;
    }
    final shown = view.localToGlobal(Offset.zero) & view.size;
    var bottom = shown.bottom;
    final actions = floatingActions()?.findRenderObject();
    if (actions is RenderBox && actions.attached && actions.hasSize) {
      final top = actions.localToGlobal(Offset.zero).dy;
      if (top < bottom) bottom = top - _homeFloatingActionsGap;
    }
    final rect = target.localToGlobal(Offset.zero) & target.size;
    var delta = 0.0;
    if (rect.bottom > bottom) delta = rect.bottom - bottom;
    if (rect.top - delta < shown.top) delta = rect.top - shown.top;
    if (delta.abs() < 0.5) return;
    final position = scrollable.position;
    position.jumpTo(
      (position.pixels + delta).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
    );
  }
}

/// 縦並びのタブの名前の行の高さ（字の大きさに対する倍率）。上部バーの中の
/// 文は上部バーの文の書式（bodyMedium、20/14）の行の高さを受け継ぐので、
/// 同じ値を描く書式と測る書式の両方に書く（測る所は上部バーの外にあり、
/// 受け継がない。測った名前の行が描いた行より低く、文字2倍でタブの下が
/// 3pxはみ出した）。
const double _homeTabStackedLabelHeight = 20 / 14;

/// ホームのタブの項目名の出し方。
enum _HomeTabLabelLayout {
  /// アイコンの横に 14px の項目名を出す。
  horizontal,

  /// アイコンの下に 11px の項目名を出す縦並び。
  stacked,

  /// アイコンのみ（項目名を出さない）。
  iconOnly,
}

/// タブの項目名の出し方を決める。横並び（アイコン24＋間8＋名前14px＋
/// 余白16）がタブの幅に入れば横並び、入らなければ縦並び（アイコンの下に
/// 11px）を試し、11px の名前もタブの幅に入らなければアイコンのみにする
/// （1px単位の改善提案、2026-12-03：390px のタブはアイコンのみ 44px →
/// アイコン24px＋ラベル11px、タブの高さ56px。狭すぎて 11px の名前も
/// 切れる幅では、切れた名前を出すよりアイコンのみにする）。
_HomeTabLabelLayout _homeTabLabelLayout(
  BuildContext context,
  List<String> labels,
  double width,
) {
  final textScale = MediaQuery.textScalerOf(context);
  final cellWidth = width / labels.length;
  const iconWidth = 24.0;
  const gap = 8.0;
  const breathingRoom = 16.0;
  // TabBarが足す字間（1字0.1px）も入れて測る。TabBarはテーマの
  // titleSmall（字間0.1）を土台に名前を描くので、字間を入れないと
  // 測った幅が描いた幅より 0.1px/字だけ狭くなる。
  const letterSpacing = 0.1;
  // 横並び：アイコン＋間＋名前（14px）＋余白がタブの幅に入るか。
  final horizontalStyle = localizedHeadingStyle(
    context,
    const TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      letterSpacing: letterSpacing,
    ),
  );
  final horizontalFits = labels.every((label) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: horizontalStyle),
      textDirection: Directionality.of(context),
      textScaler: textScale,
      locale: Localizations.localeOf(context),
      maxLines: 1,
    )..layout();
    final fits = iconWidth + gap + painter.width + breathingRoom <= cellWidth;
    painter.dispose();
    return fits;
  });
  if (horizontalFits) return _HomeTabLabelLayout.horizontal;
  // 縦並び：11px の名前がタブの幅に入るか（左右に 1px ずつの余白を残す）。
  final stackedStyle = localizedHeadingStyle(
    context,
    const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: letterSpacing,
      height: _homeTabStackedLabelHeight,
    ),
  );
  const stackedBreathingRoom = 2.0;
  final stackedFits = labels.every((label) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: stackedStyle),
      textDirection: Directionality.of(context),
      textScaler: textScale,
      locale: Localizations.localeOf(context),
      maxLines: 1,
    )..layout();
    // 高さも見る：アイコン24＋間2＋名前が縦並びのタブ（54px）に入るか。
    // 大きな文字（2倍など）では名前の行が高くなり、タブの下が3pxはみ出した。
    final fits =
        painter.width + stackedBreathingRoom <= cellWidth &&
        iconWidth + 2 + painter.height <= 54;
    painter.dispose();
    return fits;
  });
  if (stackedFits) return _HomeTabLabelLayout.stacked;
  return _HomeTabLabelLayout.iconOnly;
}

/// [_homeTabLabelLayout]のときのタブの列の高さ（AppBar の bottom）。
/// 縦並びは 56px、横並びとアイコンのみは 48px。PCでは常設の検索欄
/// （押せる大きさ48px＋上下の余白4pxずつ）が同じ段に入るので、
/// 横並び・アイコンのみでも 56px にする。
double _homeTabBarHeight(
  BuildContext context,
  List<String> labels,
  double width,
) =>
    _homeTabLabelLayout(context, labels, width) ==
            _HomeTabLabelLayout.stacked ||
        isPcLayout(context)
    ? 56.0
    : 48.0;

/// PCの表示切替：形式（タイル／詳細）と大きさ（大・中・小）を常設の
/// セグメントで出す（開閉メニューを開かなくても1回で切り替えられる）。
class _HomeViewModeSegment extends StatelessWidget {
  const _HomeViewModeSegment({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final ProjectViewMode value;
  final ValueChanged<ProjectViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // PC密度の高さ28px（上部バー34pxに収まる。48pxのままだと
    // バーの切り取りで下が切れた）。SegmentedButtonは中のボタンへ
    // minimumSizeを渡さないので、高さはTextButtonの既定の最小40pxに
    // visualDensityの調整が付いて決まる。compact（縦-2＝-8px）では
    // 32pxになり28pxの枠で下が切れたため、縦だけ-3（-12px）にして
    // 28pxに合わせる。
    const style = ButtonStyle(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity(horizontal: -2, vertical: -3),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 8, vertical: 0),
      ),
    );
    // SegmentedButtonはminimumSizeを受け取らず、文字2倍では並びの高さが
    // 潰れてボタンの中心が当たり判定の外に出た。高さ28pxを確保する。
    return SizedBox(
      height: 28,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SegmentedButton<bool>(
            key: const Key('homeViewLayoutSegment'),
            showSelectedIcon: false,
            style: style,
            segments: [
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.grid_view, size: 16),
                label: Text(l10n.homeViewLayoutTiles),
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.view_list, size: 16),
                label: Text(l10n.homeViewModeDetail),
              ),
            ],
            selected: {value.isDetail},
            onSelectionChanged: (selection) => onChanged(
              ProjectViewMode.of(detail: selection.first, size: value.size),
            ),
          ),
          const SizedBox(width: 8),
          SegmentedButton<CollectionViewSize>(
            key: const Key('homeViewSizeSegment'),
            showSelectedIcon: false,
            style: style,
            segments: [
              for (final size in CollectionViewSize.values)
                ButtonSegment(
                  value: size,
                  label: Text(switch (size) {
                    CollectionViewSize.large => l10n.homeViewModeLarge,
                    CollectionViewSize.medium => l10n.homeViewModeMedium,
                    CollectionViewSize.small => l10n.homeViewModeSmall,
                  }),
                ),
            ],
            selected: {value.size},
            onSelectionChanged: (selection) => onChanged(
              ProjectViewMode.of(detail: value.isDetail, size: selection.first),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _HomeTabBar extends StatelessWidget {
  const _HomeTabBar({
    required this.controller,
    required this.currentIndex,
    required this.labels,
  });

  final TabController controller;
  final int currentIndex;
  final List<String> labels;

  static const _icons = <IconData>[
    Icons.movie_creation_outlined,
    Icons.video_library_outlined,
    Icons.share_outlined,
    Icons.delete_outline,
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final labelStyle = localizedHeadingStyle(
      context,
      const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );
    // 縦並びのときの項目名の書式（アイコンの下に 11px で出す）。
    final stackedLabelStyle = localizedHeadingStyle(
      context,
      const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: _homeTabStackedLabelHeight,
      ),
    );
    const iconWidth = 24.0;
    const gap = 8.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        // 項目名の出し方：横並び・縦並び・アイコンのみの3通り。
        // 横並びは今までどおり（アイコン＋14pxの名前、タブ48px）。
        // 横に並べられない幅（390pxなど）では、アイコンの下に 11px の
        // 項目名を出す縦並びにし、タブの高さを 56px にする。アイコンの
        // だけにしない（1px単位の改善提案、2026-12-03）。
        // 11px の名前もタブの幅に入らない狭い幅では、切れた名前を出すより
        // アイコンのみにする（タブ48px）。
        // TabBar の高さはタブの高さ＋下線 2px なので、縦並びのタブは 54px
        // にして全体で 56px にする。
        final layout = _homeTabLabelLayout(
          context,
          labels,
          constraints.maxWidth,
        );
        // 横向きの短い画面でもタブは48px（40pxだと押せる大きさに
        // 足りなかった）。PCでは段が56px（検索欄48px＋余白）なので、
        // 下線2pxを引いた54pxにして下線を段の下端にそろえる。
        final tabHeight =
            layout == _HomeTabLabelLayout.stacked || isPcLayout(context)
            ? 54.0
            : 48.0;
        return TabBar(
          controller: controller,
          isScrollable: false,
          labelPadding: EdgeInsets.zero,
          // The selected tab's name and icon are text on the bar: the accent
          // text colour. The underline is a fill: the accent itself.
          labelColor: AccentTextTheme.of(context),
          // タブはアプリバー（メニュー背景色）の上に描くので、選んでいない
          // タブはメニュー文字色から作る（本文の文字色から作ると、メニューが
          // 暗く本文の文字も暗いテーマで見えなくなる）。
          unselectedLabelColor:
              (Theme.of(context).appBarTheme.foregroundColor ??
                      scheme.onSurface)
                  .withValues(alpha: 0.7),
          labelStyle: labelStyle,
          unselectedLabelStyle: labelStyle,
          indicatorColor: scheme.primary,
          tabs: [
            for (var i = 0; i < labels.length; i++)
              Tab(
                height: tabHeight,
                child: Semantics(
                  key: ValueKey('home_tab_$i'),
                  button: true,
                  selected: currentIndex == i,
                  label: labels[i],
                  child: Tooltip(
                    message: labels[i],
                    child: Center(
                      child: switch (layout) {
                        _HomeTabLabelLayout.horizontal => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(_icons[i], size: iconWidth),
                            const SizedBox(width: gap),
                            Flexible(
                              child: Text(
                                labels[i],
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.clip,
                              ),
                            ),
                          ],
                        ),
                        _HomeTabLabelLayout.stacked => Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(_icons[i], size: iconWidth),
                            const SizedBox(height: 2),
                            Text(
                              labels[i],
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.clip,
                              style: stackedLabelStyle,
                            ),
                          ],
                        ),
                        _HomeTabLabelLayout.iconOnly => Icon(
                          _icons[i],
                          size: iconWidth,
                        ),
                      },
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 作品一覧・共有・ゴミ箱の並び順・絞り込みを、タブを切り替えて戻っても、
/// アプリを起動し直しても覚えておく（所有者の判断：プロジェクトと同じく
/// 起動し直しても残す。設定の引き継ぎにも入る）。TabBarView は見えない
/// タブの中身を破棄するので、作るときに設定（[SettingsService]）から戻し、
/// 変わったらすぐ設定へ書く（破棄のときに書くと、アプリを閉じる・落ちる
/// ときに残らない）。並び順（名前／更新日時と向き）を変える操作もここに
/// まとめる。
mixin _RememberedListFilters<T extends StatefulWidget> on State<T> {
  /// 設定の中でこの一覧の並び順・絞り込みを覚える区分。
  HomeList get filtersList;

  /// 今の並び順・絞り込み（後から変えても影響しない写し）。
  HomeListFilters get filters;

  /// 覚えていた並び順・絞り込みを戻す（読めない・知らない名前は既定のまま）。
  void restoreFilters(HomeListFilters saved);

  /// この一覧の並び順（[ProjectSortMode]の4つ）。
  ProjectSortMode get _sortMode;
  set _sortMode(ProjectSortMode mode);

  SettingsService? _filterSettings;
  late HomeListFilters _rememberedFilters;

  @override
  void initState() {
    super.initState();
    _filterSettings = context.read<SettingsService?>();
    final saved = _filterSettings?.homeListFilters(filtersList);
    if (saved != null) restoreFilters(saved);
    _rememberedFilters = filters;
    _filterSettings?.homeListFiltersReloaded.addListener(_reloadFilters);
  }

  @override
  void dispose() {
    _filterSettings?.homeListFiltersReloaded.removeListener(_reloadFilters);
    super.dispose();
  }

  // 設定の引き継ぎで読み込んだ並び順・絞り込みを、開いている一覧にも当てる
  // （読み込んだ値なので書き戻さない）。
  void _reloadFilters() {
    final saved = _filterSettings?.homeListFilters(filtersList);
    if (saved == null || !mounted) return;
    restoreFilters(saved);
    _rememberedFilters = filters;
    super.setState(() {});
  }

  // 並び順・絞り込みを変える操作はどれも setState を通るので、ここで見て、
  // 変わった項目だけを設定へ書く。
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    final before = _rememberedFilters;
    final now = filters;
    if (now == before) return;
    _rememberedFilters = now;
    _filterSettings?.updateHomeListFilters(
      filtersList,
      sort: now.sort == before.sort ? null : now.sort,
      favoritesOnly: now.favoritesOnly == before.favoritesOnly
          ? null
          : now.favoritesOnly,
      hiddenKinds: setEquals(now.hiddenKinds, before.hiddenKinds)
          ? null
          : now.hiddenKinds,
    );
  }

  // 現在の並び替えが名前基準かどうか（項目自体は4値のままだが、UI上は
  // 「項目（名前／更新日時）」と「昇順/降順」を別々の操作にする）。
  bool get _sortByName =>
      _sortMode == ProjectSortMode.nameAsc ||
      _sortMode == ProjectSortMode.nameDesc;
  bool get _sortAscending =>
      _sortMode == ProjectSortMode.nameAsc ||
      _sortMode == ProjectSortMode.updatedAsc;

  void _setSortByName(bool byName) => _chooseSort(
    byName
        ? (_sortAscending ? ProjectSortMode.nameAsc : ProjectSortMode.nameDesc)
        : (_sortAscending
              ? ProjectSortMode.updatedAsc
              : ProjectSortMode.updatedDesc),
  );

  void _toggleSortDirection() => _chooseSort(switch (_sortMode) {
    ProjectSortMode.nameAsc => ProjectSortMode.nameDesc,
    ProjectSortMode.nameDesc => ProjectSortMode.nameAsc,
    ProjectSortMode.updatedAsc => ProjectSortMode.updatedDesc,
    ProjectSortMode.updatedDesc => ProjectSortMode.updatedAsc,
  });

  /// [mode]をこの一覧の並び順にする。この一覧から開いたフォルダの中で
  /// 選んだときも（プロジェクトのフォルダと同じく、フォルダの中と外で同じ
  /// 並び順。戻ったときもその並びで出し、起動し直しても残る）。
  void _chooseSort(ProjectSortMode mode) {
    if (mounted) {
      setState(() => _sortMode = mode);
    } else {
      _filterSettings?.updateHomeListFilters(filtersList, sort: mode.name);
    }
  }
}

/// 保存した並び順の名前（[ProjectSortMode]）。読めない・知らない名前は
/// 既定の「更新日時」の新しい順。
ProjectSortMode _savedSortMode(String? name) =>
    ProjectSortMode.values.asNameMap()[name] ?? ProjectSortMode.updatedDesc;

/// 共有一覧。ホームタブと'/shared'直リンクで共用する。
class SharedScreen extends StatefulWidget {
  const SharedScreen({
    super.key,
    this.embedded = false,
    this.bottomClearance,
    this.onDirectionChanged,
    this.onCopyEntry,
    this.onOutgoingRenamed,
    this.screenFocus,
    this.viewMode,
    this.onViewModeChanged,
    this.searchQuery = '',
    this.onClearSearch,
    this.initialOutgoing = false,
  });

  final bool embedded;
  final double? bottomClearance;

  /// 開いたときに「作成したもの」を出すか。ホームのタブは離れると作り
  /// 直されるので、ホームが覚えている選択を渡す（渡さないと、戻るたびに
  /// 「受け取ったもの」になり、ホームの覚えている貼り付け先と食い違う）。
  final bool initialOutgoing;
  final ProjectViewMode? viewMode;
  final ValueChanged<ProjectViewMode>? onViewModeChanged;
  final String searchQuery;

  /// 検索に当たるものが無いときの「検索をやめる」（ホームの検索を閉じる）。
  final VoidCallback? onClearSearch;
  final ValueChanged<bool>? onDirectionChanged;
  final ValueChanged<HomeClipboardEntry>? onCopyEntry;

  /// 「作成したもの」の名前を変えたとき（ホームのコピーしたものを新しい
  /// 名前のファイルにする）。
  final void Function(String oldPath, String newPath, String newName)?
  onOutgoingRenamed;

  /// ホームの画面のフォーカス（保存先を読めなかった知らせが消えたとき、
  /// フォーカスを戻す先）。
  final FocusNode? screenFocus;

  @override
  State<SharedScreen> createState() => _SharedScreenState();
}

class _SharedScreenState extends State<SharedScreen>
    with _RememberedListFilters<SharedScreen> {
  @override
  HomeList get filtersList => HomeList.shared;
  @override
  HomeListFilters get filters =>
      HomeListFilters(sort: _sortMode.name, favoritesOnly: _showFavoritesOnly);
  @override
  void restoreFilters(HomeListFilters saved) {
    _sortMode = _savedSortMode(saved.sort);
    _showFavoritesOnly = saved.favoritesOnly;
  }

  // Keep the received and locally exported snapshot collections distinct.
  late bool _showOutgoing = widget.initialOutgoing;
  ProjectViewMode? _standaloneViewMode;
  final _headerKey = GlobalKey(debugLabel: 'sharedListHeader');

  ProjectViewMode _effectiveViewMode(BuildContext context) =>
      widget.viewMode ??
      _standaloneViewMode ??
      switch (tileScreenClassForWidth(MediaQuery.sizeOf(context).width)) {
        TileScreenClass.phone => ProjectViewMode.small,
        TileScreenClass.tablet => ProjectViewMode.medium,
        TileScreenClass.desktop => ProjectViewMode.large,
      };

  void _selectViewMode(ProjectViewMode value) {
    if (widget.onViewModeChanged != null) {
      widget.onViewModeChanged!(value);
    } else {
      setState(() => _standaloneViewMode = value);
    }
  }

  @override
  void initState() {
    super.initState();
    LocalFileTrashService.changes.addListener(_refreshSavedShares);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshSavedShares();
    });
  }

  @override
  void didUpdateWidget(SharedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // ホームが区分を替えたとき（受け取った作品を取り込んだ後に「受け取った
    // もの」を出す）は、開いているこの一覧もそれに合わせる。
    if (oldWidget.initialOutgoing != widget.initialOutgoing &&
        _showOutgoing != widget.initialOutgoing) {
      _showOutgoing = widget.initialOutgoing;
    }
  }

  @override
  void dispose() {
    LocalFileTrashService.changes.removeListener(_refreshSavedShares);
    super.dispose();
  }

  void _refreshSavedShares() {
    if (mounted) context.read<ProjectService>().refreshOutgoingShares();
  }

  // プロジェクトタブと同じ並び替え基準・お気に入り絞り込みを、共有一覧にも
  // 同じ見た目・操作性で提供する。
  @override
  ProjectSortMode _sortMode = ProjectSortMode.updatedDesc;
  bool _showFavoritesOnly = false;

  /// 「お気に入りだけ」を外す（当たるものが無いときの「すべて表示」）。
  void _showAll() => setState(() => _showFavoritesOnly = false);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // 切り替え・並び順は一覧の先頭に置き、一覧と一緒にスクロールする
    // （プロジェクト・作品のタブと同じ）。上に固定していた頃は、低い画面
    // （横向き・分割画面）と大きな文字で一覧の場所が無くなってはみ出し、
    // 空の表示の文を画面に出せなかった。受け取ったもの⇔作成したもので
    // 一覧が替わっても、同じ切り替えのまま（フォーカス・状態を保つ）。
    final header = KeyedSubtree(
      key: _headerKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SharedDirectionSwitch(
            outgoing: _showOutgoing,
            onChanged: (outgoing) {
              setState(() => _showOutgoing = outgoing);
              widget.onDirectionChanged?.call(_showOutgoing);
            },
          ),
          _HomeCollectionSortHeader(
            sortByName: _sortByName,
            sortAscending: _sortAscending,
            onSortByNameChanged: _setSortByName,
            onToggleDirection: _toggleSortDirection,
            leading: ChipFocusRing(
              builder: (context, focusSide) => FilterChip(
                key: const Key('sharedFavoritesOnlyFilter'),
                side: focusSide,
                label: Text(
                  l10n.homeFavoritesOnly,
                  style: localizedHeadingStyle(
                    context,
                    TextStyle(
                      color: _showFavoritesOnly
                          ? Theme.of(context).colorScheme.onPrimary
                          : null,
                    ),
                  ),
                ),
                selectedColor: Theme.of(context).colorScheme.primary,
                checkmarkColor: Theme.of(context).colorScheme.onPrimary,
                selected: _showFavoritesOnly,
                onSelected: (v) => setState(() => _showFavoritesOnly = v),
              ),
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(title: FitOrHideTitle(l10n.homeTabShared)),
      body: _showOutgoing
          ? _OutgoingSharesList(
              header: header,
              screenFocus: widget.screenFocus,
              onCopyEntry: widget.onCopyEntry,
              onRenamed: widget.onOutgoingRenamed,
              viewMode: _effectiveViewMode(context),
              sortMode: _sortMode,
              showFavoritesOnly: _showFavoritesOnly,
              searchQuery: widget.searchQuery,
              onClearSearch: widget.onClearSearch,
              onShowAll: _showAll,
            )
          : _SharedTab(
              bottomClearance: widget.bottomClearance,
              header: header,
              viewMode: _effectiveViewMode(context),
              onViewModeChanged: _selectViewMode,
              sortMode: _sortMode,
              onSortModeChanged: _chooseSort,
              showFavoritesOnly: _showFavoritesOnly,
              searchQuery: widget.searchQuery,
              onClearSearch: widget.onClearSearch,
              onShowAll: _showAll,
              onCopyEntry: widget.onCopyEntry,
              screenFocus: widget.screenFocus,
            ),
      floatingActionButton: widget.embedded || _showOutgoing
          ? null
          : FloatingActionButton(
              heroTag: 'shared-add-folder',
              tooltip: l10n.homeAddSheetNewFolder,
              onPressed: () => showCreateFolderNameDialog(
                context,
                (name) =>
                    context.read<ProjectService>().createSharedFolder(name),
              ),
              child: const Icon(Icons.create_new_folder_outlined),
            ),
    );
  }
}

/// Trash supports four independent multi-select type filters.
enum TrashEntryKind {
  createdProject,
  receivedShare,
  createdShare,
  exportedWork,
}

String _trashKindLabel(BuildContext context, TrashEntryKind kind) {
  final l10n = AppLocalizations.of(context)!;
  return switch (kind) {
    TrashEntryKind.createdProject => l10n.homeTrashKindCreatedProject,
    TrashEntryKind.receivedShare => l10n.homeTrashKindReceivedShare,
    TrashEntryKind.createdShare => l10n.homeTrashKindCreatedShare,
    TrashEntryKind.exportedWork => l10n.homeTrashKindExportedWork,
  };
}

/// 作品一覧・共有の「自分が作成したもの」の行で出すファイルの大きさ
/// （表示の言語の書き方）。
String _homeFileSizeLabel(AppLocalizations l10n, int bytes) =>
    fileSizeLabel(l10n, bytes);

/// ゴミ箱一覧。ホームタブと'/trash'直リンクで共用する。
class TrashScreen extends StatefulWidget {
  const TrashScreen({
    super.key,
    this.embedded = false,
    this.onCopyEntry,
    this.screenFocus,
    this.searchQuery = '',
    this.onClearSearch,
  });

  final bool embedded;
  final String searchQuery;

  /// 検索に当たるものが無いときの「検索をやめる」（ホームの検索を閉じる）。
  final VoidCallback? onClearSearch;
  final ValueChanged<HomeClipboardEntry>? onCopyEntry;

  /// ホームの画面のフォーカス（保存先を読めなかった知らせが消えたとき、
  /// フォーカスを戻す先）。
  final FocusNode? screenFocus;

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen>
    with _RememberedListFilters<TrashScreen> {
  @override
  HomeList get filtersList => HomeList.trash;
  @override
  HomeListFilters get filters => HomeListFilters(
    sort: _sortMode.name,
    hiddenKinds: {
      for (final kind in TrashEntryKind.values)
        if (!_selectedKinds.contains(kind)) kind.name,
    },
  );
  @override
  void restoreFilters(HomeListFilters saved) {
    _sortMode = _savedSortMode(saved.sort);
    _selectedKinds
      ..clear()
      ..addAll([
        for (final kind in TrashEntryKind.values)
          if (!saved.hiddenKinds.contains(kind.name)) kind,
      ]);
  }

  // 共有一覧・プロジェクトタブと同じ並び替え基準を、同じ見た目・操作性で
  // 提供する（ゴミ箱にお気に入りの概念はないため絞り込みは対象外）。
  @override
  ProjectSortMode _sortMode = ProjectSortMode.updatedDesc;
  final Set<TrashEntryKind> _selectedKinds = {...TrashEntryKind.values};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final header = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 6,
              runSpacing: 0,
              children: [
                // 種類の絞り込みは、ふだん全部を出している（全部選んでいる）ので、
                // 選んだチップを差し色で塗ると、何も絞っていないのに4つの桃色の
                // ピルが並び、画面でいちばん強い色になっていた。チップは用紙の
                // 上の細い縁の形にし、選んでいることは差し色の印（チェック）と
                // 字の濃さで示す（外した種類は印が無く、字が薄い）。
                for (final kind in TrashEntryKind.values)
                  ChipFocusRing(
                    builder: (context, focusSide) => FilterChip(
                      key: ValueKey('trashKind_${kind.name}'),
                      side: _quietChipSide(
                        context,
                        focusSide,
                        selected: _selectedKinds.contains(kind),
                      ),
                      backgroundColor: Colors.transparent,
                      selectedColor:
                          Theme.of(context).cardTheme.color ??
                          Theme.of(context).colorScheme.surface,
                      checkmarkColor: AccentTextTheme.of(context),
                      label: Text(
                        _trashKindLabel(context, kind),
                        style: TextStyle(
                          // 選んだチップはメニューの背景色の面なので、
                          // その面の文字色で描く（外したチップは用紙の上）。
                          color: _selectedKinds.contains(kind)
                              ? menuSurfaceScheme(context).onSurface
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      selected: _selectedKinds.contains(kind),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _selectedKinds.add(kind);
                        } else {
                          _selectedKinds.remove(kind);
                        }
                      }),
                    ),
                  ),
              ],
            ),
          ),
        ),
        _HomeCollectionSortHeader(
          sortByName: _sortByName,
          sortAscending: _sortAscending,
          onSortByNameChanged: _setSortByName,
          onToggleDirection: _toggleSortDirection,
        ),
      ],
    );
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(title: FitOrHideTitle(l10n.homeTabTrash)),
      body: _TrashTab(
        header: header,
        sortMode: _sortMode,
        selectedKinds: _selectedKinds,
        searchQuery: widget.searchQuery,
        onClearSearch: widget.onClearSearch,
        onShowAllKinds: () =>
            setState(() => _selectedKinds.addAll(TrashEntryKind.values)),
        onCopyEntry: widget.onCopyEntry,
        screenFocus: widget.screenFocus,
      ),
    );
  }
}

/// Exact same sorting header geometry in Projects and Works (root/folders).
/// The shared SortModeControl is allowed the whole available trailing width,
/// so normal phones display the selected field label instead of only a clock.
class _HomeCollectionSortHeader extends StatelessWidget {
  const _HomeCollectionSortHeader({
    this.leading,
    required this.sortByName,
    required this.sortAscending,
    required this.onSortByNameChanged,
    required this.onToggleDirection,
  });

  final Widget? leading;
  final bool sortByName;
  final bool sortAscending;
  final ValueChanged<bool> onSortByNameChanged;
  final VoidCallback onToggleDirection;

  @override
  Widget build(BuildContext context) => Padding(
    key: const Key('homeCollectionSortHeader'),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final sortControl = SortModeControl(
          sortByName: sortByName,
          sortAscending: sortAscending,
          onSortByNameChanged: onSortByNameChanged,
          onToggleDirection: onToggleDirection,
        );

        // On a phone the translated Favorites chip can use the whole row at
        // large text scales. Keeping the sort buttons beside it then pushes
        // the second child outside the viewport. Give the controls separate
        // rows when the available width is below a phone-sized threshold.
        if (leading != null &&
            constraints.hasBoundedWidth &&
            constraints.maxWidth < 400) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(alignment: Alignment.centerLeft, child: leading!),
              const SizedBox(height: 4),
              Align(alignment: Alignment.centerRight, child: sortControl),
            ],
          );
        }

        return Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: sortControl,
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// 用紙の上に置く控えめな絞り込みのチップの縁：キーボードのフォーカスの
/// 輪（[ChipFocusRing]）があればそれ、無ければ選んでいる間は本文の縁の色、
/// 外している間は淡い線の色。
WidgetStateBorderSide _quietChipSide(
  BuildContext context,
  WidgetStateBorderSide focusSide, {
  required bool selected,
}) {
  final scheme = Theme.of(context).colorScheme;
  // 縁の外側に描く（テーマのチップ・外側に描くフォーカスの輪と同じ。内側に
  // 描くと、フォーカスが来たときにチップが線の太さだけ小さくなった）。
  return WidgetStateBorderSide.resolveWith(
    (states) =>
        focusSide.resolve(states) ??
        BorderSide(
          color: selected ? scheme.outline : scheme.outlineVariant,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
  );
}

class _LibraryFavoritesFilter extends StatelessWidget {
  const _LibraryFavoritesFilter({
    required this.chipKey,
    required this.selected,
    required this.onSelected,
  });

  final Key chipKey;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ChipFocusRing(
      builder: (context, focusSide) => FilterChip(
        key: chipKey,
        side: focusSide,
        label: Text(
          AppLocalizations.of(context)!.homeFavoritesOnly,
          style: localizedHeadingStyle(
            context,
            TextStyle(color: selected ? scheme.onPrimary : null),
          ),
        ),
        selectedColor: scheme.primary,
        checkmarkColor: scheme.onPrimary,
        selected: selected,
        onSelected: onSelected,
      ),
    );
  }
}

/// [ProjectSortMode]に従って並び替えたリストを返す。共有一覧・ゴミ箱一覧
/// ・プロジェクト一覧のいずれでも同じ基準（名前／更新日時）で並び替える。
List<Project> _sortProjects(List<Project> projects, ProjectSortMode mode) {
  final list = List<Project>.from(projects);
  // 名前は人が読む順（数字は数として、大文字・小文字、全角・半角、
  // カタカナ・ひらがなの違いは区別しない）。
  final byName = nameComparator<Project>((p) => p.name);
  switch (mode) {
    case ProjectSortMode.nameAsc:
      list.sort(byName);
    case ProjectSortMode.nameDesc:
      list.sort((a, b) => byName(b, a));
    case ProjectSortMode.updatedAsc:
      list.sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    case ProjectSortMode.updatedDesc:
      list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }
  return list;
}

class _SharedTab extends StatelessWidget {
  /// 一覧の先頭に出し、一覧と一緒にスクロールするもの（切り替え・並び順）。
  final Widget header;
  final double? bottomClearance;
  final ProjectViewMode viewMode;
  final ValueChanged<ProjectViewMode> onViewModeChanged;
  final ProjectSortMode sortMode;

  /// 受け取ったフォルダの中で選んだ並び順（共有のタブの並び順にする）。
  final ValueChanged<ProjectSortMode> onSortModeChanged;
  final bool showFavoritesOnly;
  final String searchQuery;
  final VoidCallback? onClearSearch;
  final VoidCallback? onShowAll;
  final ValueChanged<HomeClipboardEntry>? onCopyEntry;
  final FocusNode? screenFocus;

  const _SharedTab({
    required this.header,
    this.bottomClearance,
    required this.viewMode,
    required this.onViewModeChanged,
    required this.sortMode,
    required this.onSortModeChanged,
    required this.showFavoritesOnly,
    required this.searchQuery,
    this.onClearSearch,
    this.onShowAll,
    this.onCopyEntry,
    this.screenFocus,
  });

  @override
  Widget build(BuildContext context) {
    final service = context.watch<ProjectService>();
    final folders = service.sharedFolders;
    var shared = service.shared;
    if (showFavoritesOnly) {
      shared = shared.where((p) => p.isFavorite).toList();
    }
    // 大文字・小文字、全角・半角、カタカナ・ひらがなの違いを区別しない。
    final query = foldName(searchQuery).trim();
    if (query.isNotEmpty) {
      shared = shared.where((p) => nameMatches(p.name, query)).toList();
    }
    shared = _sortProjects(shared, sortMode);
    final visibleFolders = service.sharedFolders
        .where(
          (folder) =>
              (!showFavoritesOnly ||
                  folder.isFavorite ||
                  shared.any((p) => p.sharedFolderId == folder.id)) &&
              (query.isEmpty ||
                  nameMatches(folder.name, query) ||
                  shared.any((p) => p.sharedFolderId == folder.id)),
        )
        .toList();
    HomeCollectionSelectionScope.maybeOf(context)?.onVisibleIds('shared', {
      for (final folder in visibleFolders) 'shared_folder:${folder.id}',
      for (final project in shared)
        if (project.sharedFolderId == null ||
            !visibleFolders.any((f) => f.id == project.sharedFolderId))
          'shared_file:${project.id}',
    });
    final l10n = AppLocalizations.of(context)!;
    // 受け取ったものは保存先から読む。読めなかったときは知らせ、
    // 「共有プロジェクトがありません」とは言わない。
    final loadFailed = service.projectsLoadFailed;
    return _FolderableList<Project>(
      reserveForFloatingActions: true,
      bottomClearance: bottomClearance,
      allItems: shared,
      everyItem: service.shared,
      folders: visibleFolders,
      viewMode: viewMode,
      gridItemBuilder: (context, project) => _receivedShareProjectTile(
        context,
        project,
        onCopyEntry: onCopyEntry,
        grid: true,
        compactActions: viewMode.size == CollectionViewSize.small,
      ),
      header: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          header,
          if (loadFailed)
            ProjectsLoadFailureNotice(
              key: const Key('sharedProjectsLoadFailed'),
              onRetry: service.retryLoadProjects,
              screenFocus: screenFocus,
            ),
        ],
      ),
      emptyState: loadFailed
          ? null
          : (fitIn) =>
                _filteredLibraryEmptyState(
                  context,
                  fitIn: fitIn,
                  searchQuery: searchQuery,
                  favoritesOnly: showFavoritesOnly,
                  // 検索には当たるが、お気に入りで隠れているだけか。
                  hiddenByFavorites:
                      query.isNotEmpty &&
                      (service.shared.any((p) => nameMatches(p.name, query)) ||
                          service.sharedFolders.any(
                            (f) => nameMatches(f.name, query),
                          )),
                  searchHint: l10n.projectListNoMatchNameHint,
                  onClearSearch: onClearSearch,
                  onShowAll: onShowAll,
                ) ??
                EmptyStatePlaceholder(
                  icon: Icons.share_outlined,
                  title: l10n.homeSharedEmpty,
                  scrollable: false,
                  fitIn: fitIn,
                ),
      folderIdOf: (p) => folders.any((f) => f.id == p.sharedFolderId)
          ? p.sharedFolderId
          : null,
      onEnterFolder: (folderId, folderName, itemsInFolder) =>
          Navigator.of(context).push(
            adMockMaterialPageRoute(
              builder: (_) => _SharedFolderScreen(
                folderId: folderId,
                folderName: folderName,
                viewMode: viewMode,
                onViewModeChanged: onViewModeChanged,
                sortMode: sortMode,
                onSortModeChanged: onSortModeChanged,
                showFavoritesOnly:
                    showFavoritesOnly &&
                    !service.sharedFolders.any(
                      (folder) => folder.id == folderId && folder.isFavorite,
                    ),
                searchQuery: nameMatches(folderName, query) ? '' : searchQuery,
                onCopyEntry: onCopyEntry,
              ),
            ),
          ),
      onToggleFolderFavorite: (folder) =>
          context.read<ProjectService>().toggleSharedFolderFavorite(folder.id),
      onRenameFolder: (id, name) =>
          context.read<ProjectService>().renameSharedFolder(id, name),
      onDeleteFolder: (id) async {
        final messenger = ScaffoldMessenger.of(context);
        final l10n = AppLocalizations.of(context)!;
        final projects = context.read<ProjectService>();
        if (await projects.moveFolderToTrash(id, shared: true) == null) return;
        // プロジェクトのフォルダと同じく、フォルダの名前で知らせて戻せる。
        showMovedToTrashSnackBar(
          messenger,
          l10n,
          projects,
          const [],
          folderIds: [id],
        );
      },
      onSetFolderThumbnail: (id, {required mode, sourceId, imagePath}) =>
          context.read<ProjectService>().setFolderThumbnail(
            id,
            mode: mode,
            sourceId: sourceId,
            imagePath: imagePath,
            shared: true,
          ),
      onCopyFolder: onCopyEntry == null
          ? null
          : (folder) => onCopyEntry!(
              HomeClipboardEntry(
                source: HomePasteArea.received,
                id: folder.id,
                name: folder.name,
                isFolder: true,
              ),
            ),
      itemBuilder: (context, project) => _receivedShareProjectTile(
        context,
        project,
        onCopyEntry: onCopyEntry,
        grid: false,
      ),
    );
  }
}

Widget _receivedShareProjectTile(
  BuildContext context,
  Project project, {
  required bool grid,
  bool compactActions = false,
  ValueChanged<HomeClipboardEntry>? onCopyEntry,
}) {
  final l10n = AppLocalizations.of(context)!;
  final meta = l10n.homeProjectMeta(
    project.fps,
    workLengthSeconds(context.read<ProjectService>(), project, l10n.localeName),
  );
  final theme = Theme.of(context);
  final selection = HomeCollectionSelectionScope.maybeOf(context);
  final selectionId = 'shared_file:${project.id}';
  final selecting = selection?.active ?? false;
  final selectedTap = selecting
      ? () => selection!.onToggle(selectionId)
      : () => context.push('/project/${project.id}');
  final captionStyle = localizedHeadingStyle(
    context,
    const TextStyle(height: kWrappedNameLineHeight),
  );
  // 絵の無い作品の表紙は、プロジェクトのタブと同じく作品の用紙（透明なら
  // 市松模様）に、用紙で読める色の印を置く。用紙は作品の色なので、テーマの
  // アイコンの色だと消えることがあった（ダークテーマの白い用紙）。
  Widget paper() => FramePreviewBackground(
    backgroundColor: project.backgroundColor,
    checkerSize: 8,
    child: Center(
      child: Icon(
        Icons.movie_creation_outlined,
        color: paperMarkColor(project.backgroundColor),
      ),
    ),
  );
  // 絵は枠の中に全体を出す（所有者の判断、2026-12-02「そのサムネイルを
  // 表示する範囲内にサムネイルとなる画像の全体が表示されるように」）。
  // 枠の余りはカードの面のまま。
  Widget cover() {
    final thumbnailPath = project.thumbnailPath;
    if (thumbnailPath == null || thumbnailPath.isEmpty) return paper();
    return Image.file(
      File(thumbnailPath),
      fit: BoxFit.contain,
      cacheWidth: kSharedCoverCacheWidth,
      errorBuilder: (context, error, stack) => paper(),
    );
  }

  void showFolderMove() {
    final service = context.read<ProjectService>();
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => WorkFolderMoveSheet(
        folders: service.sharedFolders,
        filename: project.name,
        onMove: (id) => service.moveToSharedFolder(project.id, id),
      ),
    );
  }

  final selectedLongPress = selection == null
      ? showFolderMove
      : () => selection.onLongPress(selectionId);
  if (grid) {
    return HomeCollectionSelectionSurface(
      selectionId: selectionId,
      child: collectionTileShadow(
        context,
        // menu-surface: n/a — 絵（用紙の色）の上に印を描くカード。名前は自分でメニューの文字色を読む。
        Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Colors.transparent, width: 2),
          ),
          child: InkWell(
            onTap: selectedTap,
            onLongPress: selectedLongPress,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cover()),
                collectionTileCaption(context, project.name),
                if (selecting)
                  CollectionTileActions.selectionSpace
                else
                  CollectionTileActions(
                    compact: compactActions,
                    children: _sharedProjectActions(
                      context,
                      project,
                      onCopyEntry: onCopyEntry,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  // プロジェクトのタブと同じく、詳細の行も大きさで表示する情報を変える。
  // 大は情報を多く（メタ・日時・タグ）、中は今までどおり（メタ・日時）、
  // 小は日時だけ。行の高さも大・中・小で変わる。
  final size = CollectionDetailSizeScope.sizeOf(context);
  final thumb = collectionDetailThumbExtent(context, 56);
  final updatedOn = l10n.projectListUpdatedOn(project.updatedAt);
  final subtitleLines = switch (size) {
    CollectionViewSize.large => [
      meta,
      updatedOn,
      if (project.tags.isNotEmpty) project.tags.map((tag) => '#$tag').join(' '),
    ],
    CollectionViewSize.medium => [meta, updatedOn],
    CollectionViewSize.small => [updatedOn],
  };
  return HomeCollectionSelectionSurface(
    selectionId: selectionId,
    grid: false,
    child: Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: theme.colorScheme.surfaceContainerLow,
      child: ListTile(
        minTileHeight: collectionDetailRowMinHeight(size, thumb, 56),
        minVerticalPadding: collectionDetailRowMinVerticalPadding(size),
        leading: CollectionDetailThumb(extent: thumb, child: cover()),
        title: KoreanWordsText(
          project.name,
          copyMarks: copyMarkParts(project.name),
          keepJapaneseLineStarts: true,
          style: captionStyle,
        ),
        subtitle: DateLineText(
          subtitleLines.join('\n'),
          when: project.updatedAt,
          localeName: l10n.localeName,
          keep: size == CollectionViewSize.small
              ? dateLabelWords(updatedOn)
              : [...numberUnitParts(meta), ...dateLabelWords(updatedOn)],
        ),
        onTap: selectedTap,
        onLongPress: selectedLongPress,
        trailing: selecting
            ? null
            : CollectionActionRow(
                children: _sharedProjectActions(
                  context,
                  project,
                  onCopyEntry: onCopyEntry,
                ),
              ),
        // 行の︙の押せる所（48×48）は、行の右の余白へも届く。
      ).withCollectionActionReach(),
    ),
  );
}

/// Received projects remain editable. Sharing one explicitly creates a new
/// saved .niashare snapshot, whereas outbound snapshots reuse existing bytes.
List<Widget> _sharedProjectActions(
  BuildContext context,
  Project project, {
  ValueChanged<HomeClipboardEntry>? onCopyEntry,
}) {
  final l10n = AppLocalizations.of(context)!;
  // 星と︙の押せる所（48×48）は、丸の外へも届き、隣どうしは隙間を分け合う。
  return [
    CollectionFavoriteButton(
      itemId: project.id,
      favorite: project.isFavorite,
      tooltip: project.isFavorite
          ? l10n.colorPickerFavoriteRemove
          : l10n.colorPickerFavoriteAdd,
      onPressed: () => runProjectAction(
        context,
        () => context.read<ProjectService>().toggleFavorite(project.id),
      ),
    ),
    CollectionActionFrame(
      key: Key('collectionMenu_${project.id}'),
      child: _receivedShareMenu(context, project, onCopyEntry: onCopyEntry),
    ),
  ];
}

Widget _receivedShareMenu(
  BuildContext context,
  Project project, {
  ValueChanged<HomeClipboardEntry>? onCopyEntry,
}) {
  final l10n = AppLocalizations.of(context)!;
  final service = context.read<ProjectService>();
  return PopupMenuButton<String>(
    key: ValueKey('receivedShareMenu_${project.id}'),
    padding: EdgeInsets.zero,
    icon: const Icon(Icons.more_vert, size: CollectionActionFrame.glyphSize),
    tooltip: MaterialLocalizations.of(context).showMenuTooltip,
    onSelected: (action) async {
      switch (action) {
        case 'open':
          context.push('/canvas/${project.id}');
        case 'copyToClipboard':
          onCopyEntry?.call(
            HomeClipboardEntry(
              source: HomePasteArea.received,
              id: project.id,
              name: project.name,
            ),
          );
        case 'rename':
          // 作品の一覧・プロジェクト詳細の名前の変更と同じダイアログ（空白
          // だけの名前は確定させない・確定のボタンは「変更」・入力欄は
          // ダイアログが持って破棄する）。以前は自前のダイアログで、空白だけの
          // 名前は黙って閉じ、入力欄を閉じる動きの途中に破棄していた。
          await showDialog<void>(
            context: context,
            builder: (_) => NameEntryDialog(
              title: l10n.commonRename,
              confirmLabel: l10n.commonChange,
              cancelLabel: l10n.commonCancel,
              initialName: project.name,
              onSubmit: (name) async {
                if (name != project.name) {
                  await service.renameProject(project.id, name);
                }
              },
            ),
          );
        case 'thumbnail':
          if (context.mounted) {
            await showProjectThumbnailDialog(
              context,
              project: project,
              service: service,
            );
          }
        case 'duplicate':
          // 作品のメニューの「複製」と同じく、できた複製の名前を知らせる。
          if (context.mounted) {
            await duplicateProjectWithNotice(
              context,
              service,
              project.id,
              namer: _copyNamer(context),
            );
          }
        case 'share':
          if (context.mounted) {
            await createAndShareProjectNiashare(context, service, project);
          }
        case 'favorite':
          await runProjectAction(
            context,
            () => service.setFavorite(project.id, !project.isFavorite),
          );
        case 'move':
          if (context.mounted) {
            await showModalBottomSheet<void>(
              context: context,
              builder: (_) => WorkFolderMoveSheet(
                folders: service.sharedFolders,
                filename: project.name,
                onMove: (id) => service.moveToSharedFolder(project.id, id),
              ),
            );
          }
        case 'delete':
          if (project.isFavorite) {
            // 前の断りだけを取り下げて出す（続けて押しても積み重ならない）。
            if (context.mounted) {
              showTrashRefusedSnackBar(
                ScaffoldMessenger.of(context),
                l10n.commonFavoriteDeleteBlocked,
              );
            }
            return;
          }
          if (context.mounted) {
            // 移したら作品と同じく知らせ、その場で戻せるようにする。
            final messenger = ScaffoldMessenger.of(context);
            await showDialog<void>(
              context: context,
              builder: (_) => ProjectTrashDialog(
                title: l10n.homeMoveToTrash,
                message: l10n.homeMoveToTrashConfirm(1),
                confirmLabel: l10n.homeMoveToTrash,
                itemNames: [project.name],
                onApply: () async {
                  await service.deleteProject(project.id);
                  showMovedToTrashSnackBar(messenger, l10n, service, [
                    project.id,
                  ]);
                },
              ),
            );
          }
      }
    },
    itemBuilder: (_) => [
      PopupMenuItem(value: 'open', child: Text(l10n.projectListOpenAction)),
      PopupMenuItem(value: 'rename', child: Text(l10n.commonRename)),
      PopupMenuItem(value: 'duplicate', child: Text(l10n.themeDuplicateAction)),
      PopupMenuItem(
        value: 'thumbnail',
        child: Text(l10n.thumbnailChangeAction),
      ),
      PopupMenuItem(
        value: 'share',
        // この作品の共有ファイルの作成・共有が終わるまで、二度目は選べない。
        enabled: !ExportShareService.isRunning(niashareKey(project.id)),
        child: Text(l10n.projectListCreateShareAction),
      ),
      PopupMenuItem(
        value: 'favorite',
        child: Text(
          project.isFavorite
              ? l10n.colorPickerFavoriteRemove
              : l10n.colorPickerFavoriteAdd,
        ),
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
  );
}

/// A saved .niashare is a frozen file, so its file-specific menu
/// intentionally omits canvas editing and folder operations.
Future<void> _outgoingShareAction(
  BuildContext context,
  SavedOutgoingShare entry,
  String action, {
  _OutgoingShareRenamed? onRenamed,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final service = context.read<ProjectService>();
  final file = File(entry.path);
  try {
    switch (action) {
      case 'share':
        await shareSavedNiashare(context, entry.path);
      case 'rename':
        // 作品・フォルダと同じ名前の入力（空白だけの名前は確定させない・
        // 失敗したら中に理由を出して開いたまま・入力欄はダイアログが持つ）。
        // 以前は空の名前を黙って無視し、同じ名前があると閉じてから後ろに
        // 別の失敗の文を出した。
        await showDialog<void>(
          context: context,
          builder: (_) => NameEntryDialog(
            title: l10n.commonRename,
            confirmLabel: l10n.commonChange,
            cancelLabel: l10n.commonCancel,
            initialName: entry.name,
            failureText: (error) => error is _ShareNameTaken
                ? l10n.homeShareFileNameTaken
                : l10n.homeShareFileRenameFailed,
            onSubmit: (value) async {
              final name = value.replaceAll(RegExp(r'[\\/]'), '_');
              if (name == entry.name) return;
              if (name == '.' || name == '..') {
                throw FileSystemException('Invalid share filename', name);
              }
              final target = File('${file.parent.path}/$name.niashare');
              if (await target.exists()) throw const _ShareNameTaken();
              // お気に入り・コピーしたものも新しい名前のファイルへ移す。
              await service.renameOutgoingShare(entry.path, target.path);
              onRenamed?.call(entry.path, target.path, name);
            },
          ),
        );
      case 'duplicate':
        // 作品・書き出したファイルの複製と同じく、画面の言語の「(コピー)」と
        // 番号を付け（拡張子はそのまま）、できた複製の名前を知らせる。以前は
        // どの言語でも「名前 (1).niashare」だった。
        final messenger = ScaffoldMessenger.of(context);
        final target = await _copyFileDestination(l10n, file);
        await file.copy(target.path);
        await service.refreshOutgoingShares();
        final copyName = target.uri.pathSegments.last;
        showProjectDuplicatedSnackBar(
          messenger,
          l10n,
          copyName.endsWith('.niashare')
              ? copyName.substring(0, copyName.length - '.niashare'.length)
              : copyName,
        );
      case 'delete':
        // 作品・フォルダ・書き出したファイルと同じ確認（名前を出し、移せ
        // なかったときはダイアログの中に理由を出して開いたまま）。以前は
        // 名前の無い別のダイアログで、失敗は後ろの知らせだった。
        // 移したら作品と同じく知らせ、その場で戻せるようにする。
        final messenger = ScaffoldMessenger.of(context);
        final moved = await showDialog<bool>(
          context: context,
          builder: (_) => ProjectTrashDialog(
            title: l10n.homeMoveToTrash,
            message: l10n.homeMoveToTrashConfirm(1),
            confirmLabel: l10n.homeMoveToTrash,
            itemNames: [entry.name],
            onApply: () async {
              final LocalTrashedFile trashed;
              try {
                trashed = await LocalFileTrashService.move(
                  file,
                  LocalTrashKind.outgoingShare,
                );
              } catch (error, stackTrace) {
                AppErrorReporter.record(error, stackTrace);
                rethrow;
              }
              StorageInfoService().invalidate();
              showMovedToTrashSnackBar(
                messenger,
                l10n,
                service,
                const [],
                files: [trashed],
              );
            },
          ),
        );
        if (moved != true) return;
        await service.refreshOutgoingShares();
    }
  } catch (error, stackTrace) {
    AppErrorReporter.record(error, stackTrace);
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.homeTrashOperationFailed)));
    }
  }
}

/// 作成した共有ファイルの名前を変えたとき（前の場所・新しい場所・新しい名前）。
typedef _OutgoingShareRenamed =
    void Function(String oldPath, String newPath, String newName);

class _OutgoingSharesList extends StatelessWidget {
  const _OutgoingSharesList({
    required this.header,
    this.screenFocus,
    this.onCopyEntry,
    this.onRenamed,
    required this.viewMode,
    required this.sortMode,
    required this.showFavoritesOnly,
    required this.searchQuery,
    this.onClearSearch,
    this.onShowAll,
  });
  final ValueChanged<HomeClipboardEntry>? onCopyEntry;
  final VoidCallback? onClearSearch;
  final VoidCallback? onShowAll;
  final _OutgoingShareRenamed? onRenamed;
  final ProjectViewMode viewMode;
  final ProjectSortMode sortMode;
  final bool showFavoritesOnly;
  final String searchQuery;

  /// 一覧の先頭に出し、一覧と一緒にスクロールするもの（切り替え・並び順）。
  final Widget header;

  /// ホームの画面のフォーカス（読めなかった知らせが消えたとき、フォーカスを
  /// 戻す先）。
  final FocusNode? screenFocus;

  @override
  Widget build(BuildContext context) {
    final service = context.watch<ProjectService>();
    // 作成した共有ファイルの置き場所を読めなかったときは知らせ、「まだ
    // ありません」とは言わない（受け取ったもの・ゴミ箱と同じ）。
    final loadFailed = service.outgoingSharesLoadFailed;
    final top = loadFailed
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              header,
              ProjectsLoadFailureNotice(
                key: const Key('outgoingSharesLoadFailed'),
                message: AppLocalizations.of(
                  context,
                )!.homeOutgoingSharesLoadFailed,
                onRetry: () async {
                  if (service.projectsLoadFailed) {
                    await service.retryLoadProjects();
                  }
                  await service.refreshOutgoingShares();
                },
                screenFocus: screenFocus,
              ),
            ],
          )
        : header;
    final query = foldName(searchQuery).trim();
    final saved = service.outgoingShares
        .where(
          (entry) =>
              (!showFavoritesOnly ||
                  service.isOutgoingShareFavorite(entry.path)) &&
              (query.isEmpty || nameMatches(entry.name, query)),
        )
        .toList();
    final byName = nameComparator<SavedOutgoingShare>((entry) => entry.name);
    saved.sort((a, b) {
      final n = switch (sortMode) {
        ProjectSortMode.nameAsc => byName(a, b),
        ProjectSortMode.nameDesc => byName(b, a),
        ProjectSortMode.updatedAsc => a.updatedAt.compareTo(b.updatedAt),
        ProjectSortMode.updatedDesc => b.updatedAt.compareTo(a.updatedAt),
      };
      return n == 0 ? a.path.compareTo(b.path) : n;
    });
    HomeCollectionSelectionScope.maybeOf(context)?.onVisibleIds('outgoing', {
      for (final entry in saved) 'outgoing_file:${entry.path}',
    });
    if (saved.isEmpty) {
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: top),
          if (!loadFailed)
            EmptyStateSliver(
              builder: (size) =>
                  _filteredLibraryEmptyState(
                    context,
                    fitIn: size,
                    searchQuery: searchQuery,
                    favoritesOnly: showFavoritesOnly,
                    hiddenByFavorites:
                        query.isNotEmpty &&
                        service.outgoingShares.any(
                          (entry) => nameMatches(entry.name, query),
                        ),
                    onClearSearch: onClearSearch,
                    onShowAll: onShowAll,
                  ) ??
                  EmptyStatePlaceholder(
                    icon: Icons.file_present_outlined,
                    title: _shareCollectionEmptyText(context),
                    scrollable: false,
                    fitIn: size,
                  ),
            ),
        ],
      );
    }
    Widget card(BuildContext context, SavedOutgoingShare entry, bool grid) {
      final l10n = AppLocalizations.of(context)!;
      final scheme = Theme.of(context).colorScheme;
      final isFavorite = service.isOutgoingShareFavorite(entry.path);
      final selection = HomeCollectionSelectionScope.maybeOf(context);
      final selectionId = 'outgoing_file:${entry.path}';
      final selecting = selection?.active ?? false;
      final onTap = selecting
          ? () => selection!.onToggle(selectionId)
          : () => shareSavedNiashare(context, entry.path);
      final onLongPress = selection == null
          ? null
          : () => selection.onLongPress(selectionId);
      // 作品一覧の行と同じ、その言語の日時と大きさの書き方。
      final subtitle = l10n.homeExportedWorkMetadata(
        entry.updatedAt,
        _homeFileSizeLabel(l10n, entry.sizeBytes),
      );
      final favoriteAction = CollectionFavoriteButton(
        itemId: entry.path,
        favorite: isFavorite,
        tooltip: isFavorite
            ? l10n.colorPickerFavoriteRemove
            : l10n.colorPickerFavoriteAdd,
        onPressed: () => runProjectAction(
          context,
          () => service.toggleOutgoingShareFavorite(entry.path),
        ),
      );
      final menuAction = CollectionActionFrame(
        key: Key('collectionMenu_${entry.path}'),
        child: PopupMenuButton<String>(
          key: ValueKey('outgoingShareMenu_${entry.path}'),
          padding: EdgeInsets.zero,
          icon: const Icon(
            Icons.more_vert,
            size: CollectionActionFrame.glyphSize,
          ),
          onSelected: (action) {
            if (action == 'copyToClipboard') {
              onCopyEntry?.call(
                HomeClipboardEntry(
                  source: HomePasteArea.outgoing,
                  id: entry.path,
                  name: entry.name,
                ),
              );
            } else {
              _outgoingShareAction(
                context,
                entry,
                action,
                onRenamed: onRenamed,
              );
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'share',
              child: Text(l10n.projectDetailShareQuickAction),
            ),
            PopupMenuItem(value: 'rename', child: Text(l10n.commonRename)),
            PopupMenuItem(
              value: 'duplicate',
              child: Text(l10n.themeDuplicateAction),
            ),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: 'delete',
              child: MenuActionLabel(
                icon: Icons.delete_outline,
                label: l10n.projectDetailTrashMenuItem,
              ),
            ),
          ],
        ),
      );
      final actions = CollectionActionRow(
        children: [favoriteAction, menuAction],
      );
      if (grid) {
        return HomeCollectionSelectionSurface(
          selectionId: selectionId,
          child: collectionTileShadow(
            context,
            // menu-surface: n/a — 絵（用紙の色）の上に印を描くカード。名前は自分でメニューの文字色を読む。
            Card(
              margin: EdgeInsets.zero,
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Colors.transparent, width: 2),
              ),
              child: InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ColoredBox(
                        color: scheme.surfaceContainerHighest,
                        child: const Center(
                          child: Icon(
                            Icons.insert_drive_file_outlined,
                            size: 52,
                          ),
                        ),
                      ),
                    ),
                    collectionTileCaption(context, entry.name),
                    if (selecting)
                      CollectionTileActions.selectionSpace
                    else
                      CollectionTileActions(
                        compact: viewMode.size == CollectionViewSize.small,
                        children: [favoriteAction, menuAction],
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      // 作成した共有ファイルの行も、詳細の大・中・小で印と行の高さを
      // 連動させる（以前は印の大きさだけ決まっていて、行の高さの下限が
      // 無く、印はListTileの高さ制限で潰れていた）。
      final size = CollectionDetailSizeScope.sizeOf(context);
      final thumb = collectionDetailThumbExtent(context, 36);
      return HomeCollectionSelectionSurface(
        selectionId: selectionId,
        grid: false,
        child: Card(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          color: scheme.surfaceContainerLow,
          child: ListTile(
            minTileHeight: collectionDetailRowMinHeight(size, thumb, 36),
            minVerticalPadding: collectionDetailRowMinVerticalPadding(size),
            leading: CollectionDetailThumb(
              extent: thumb,
              child: Icon(Icons.insert_drive_file_outlined, size: thumb),
            ),
            title: KoreanWordsText(
              entry.name,
              breakAtFileSeparators: true,
              copyMarks: copyMarkParts(entry.name),
              keepJapaneseLineStarts: true,
              style: localizedHeadingStyle(
                context,
                const TextStyle(height: kWrappedNameLineHeight),
              ),
            ),
            subtitle: Text(subtitle),
            onTap: onTap,
            onLongPress: onLongPress,
            trailing: selecting ? null : actions,
            // 行の︙の押せる所（48×48）は、行の右の余白へも届く。
          ).withCollectionActionReach(),
        ),
      );
    }

    if (!viewMode.isDetail) {
      return CustomScrollView(
        key: ValueKey(('outgoing-niashares', viewMode)),
        slivers: [
          SliverToBoxAdapter(child: top),
          SliverPadding(
            // 画面の下の帯（ジェスチャー・3ボタン）の分も空ける（ほかの
            // 一覧と同じ）。
            padding: EdgeInsets.fromLTRB(
              8,
              0,
              8,
              100 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverGrid.builder(
              gridDelegate: _worksGridDelegate(context, viewMode),
              itemCount: saved.length,
              itemBuilder: (context, i) => card(context, saved[i], true),
            ),
          ),
        ],
      );
    }
    return CollectionDetailSizeScope(
      size: viewMode.size,
      child: ListView.builder(
        key: const PageStorageKey('outgoing-niashares'),
        padding: EdgeInsets.only(
          bottom: 100 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: saved.length + 1,
        itemBuilder: (context, i) =>
            i == 0 ? top : card(context, saved[i - 1], false),
      ),
    );
  }
}

String _shareCollectionEmptyText(BuildContext context) =>
    AppLocalizations.of(context)!.sharedArchiveEmpty;

/// 当たるものが無いときの「検索をやめる」（プロジェクトのタブと同じ）。
Widget? _clearSearchButton(AppLocalizations l10n, VoidCallback? onPressed) =>
    onPressed == null
    ? null
    : OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.close),
        label: Text(l10n.projectListClearSearch),
      );

/// 作品一覧・共有のタブで、検索・「お気に入り」の絞り込みに当たるものが
/// 無いときの表示（プロジェクトのタブと同じ文と、絞り込みを外すボタン）。
/// 絞り込んでいなければnull（その一覧が空のときの文を出す）。
/// [hiddenByFavorites]は、検索には当たるがお気に入りで隠れているだけのとき。
/// [fitIn]は表示に使える幅と高さ（[EmptyStatePlaceholder.fitIn]）。
/// [inFolder]はフォルダの中の画面（お気に入りが無いときは「このフォルダに
/// お気に入りはありません」）。[scrollable]は表示が自分でスクロールするか
/// （[EmptyStatePlaceholder.scrollable]。一覧の中に置くときは偽）。
Widget? _filteredLibraryEmptyState(
  BuildContext context, {
  required String searchQuery,
  required bool favoritesOnly,
  required bool hiddenByFavorites,
  String? searchHint,
  VoidCallback? onClearSearch,
  VoidCallback? onShowAll,
  Size? fitIn,
  bool inFolder = false,
  bool scrollable = false,
}) {
  final l10n = AppLocalizations.of(context)!;
  final query = searchQuery.trim();
  if (query.isNotEmpty && !(favoritesOnly && hiddenByFavorites)) {
    return EmptyStatePlaceholder(
      icon: Icons.search_off,
      title: l10n.projectListNoMatchTitle(query),
      hint: searchHint,
      scrollable: scrollable,
      fitIn: fitIn,
      action: _clearSearchButton(l10n, onClearSearch),
    );
  }
  if (!favoritesOnly) return null;
  return EmptyStatePlaceholder(
    icon: Icons.star_border,
    title: query.isNotEmpty
        ? l10n.projectListNoFavoriteMatchTitle(query)
        : inFolder
        ? l10n.projectListNoFavoritesInFolderTitle
        : l10n.projectListNoFavoritesTitle,
    scrollable: scrollable,
    fitIn: fitIn,
    action: onShowAll == null
        ? null
        : OutlinedButton(
            onPressed: onShowAll,
            child: Text(l10n.projectListShowAll),
          ),
  );
}

/// 共有タブのフォルダ内表示（共有タブへのフォルダ新規追加機能）。
class _SharedFolderScreen extends StatefulWidget {
  final String folderId;
  final String folderName;
  final ProjectViewMode viewMode;
  final ValueChanged<ProjectViewMode> onViewModeChanged;

  /// 共有の一覧の並び順（「お気に入りのみ」と同じく、フォルダの中にも
  /// 当てる）。
  final ProjectSortMode sortMode;

  /// フォルダの中で選んだ並び順（共有のタブの並び順にする。作品一覧の
  /// フォルダと同じく、フォルダの中と外で同じ並び順）。
  final ValueChanged<ProjectSortMode> onSortModeChanged;
  final bool showFavoritesOnly;
  final String searchQuery;
  final ValueChanged<HomeClipboardEntry>? onCopyEntry;

  const _SharedFolderScreen({
    required this.folderId,
    required this.folderName,
    required this.viewMode,
    required this.onViewModeChanged,
    required this.sortMode,
    required this.onSortModeChanged,
    required this.showFavoritesOnly,
    required this.searchQuery,
    this.onCopyEntry,
  });
  @override
  State<_SharedFolderScreen> createState() => _SharedFolderScreenState();
}

class _SharedFolderScreenState extends State<_SharedFolderScreen> {
  late ProjectViewMode _viewMode;

  // 共有のタブから引き継いだ検索・「お気に入りだけ」。中身を全部隠したときの
  // 「検索をやめる」「すべて表示」は、このフォルダの中だけで外す。
  late String _searchQuery = widget.searchQuery;
  late bool _favoritesOnly = widget.showFavoritesOnly;

  // 並び順（共有のタブの並び順。変えたら共有のタブの並び順にする）。
  late ProjectSortMode _sortMode = widget.sortMode;

  bool get _sortByName =>
      _sortMode == ProjectSortMode.nameAsc ||
      _sortMode == ProjectSortMode.nameDesc;
  bool get _sortAscending =>
      _sortMode == ProjectSortMode.nameAsc ||
      _sortMode == ProjectSortMode.updatedAsc;
  void _setSortByName(bool byName) => _chooseSort(
    byName
        ? (_sortAscending ? ProjectSortMode.nameAsc : ProjectSortMode.nameDesc)
        : (_sortAscending
              ? ProjectSortMode.updatedAsc
              : ProjectSortMode.updatedDesc),
  );
  void _toggleSortDirection() => _chooseSort(switch (_sortMode) {
    ProjectSortMode.nameAsc => ProjectSortMode.nameDesc,
    ProjectSortMode.nameDesc => ProjectSortMode.nameAsc,
    ProjectSortMode.updatedAsc => ProjectSortMode.updatedDesc,
    ProjectSortMode.updatedDesc => ProjectSortMode.updatedAsc,
  });

  void _chooseSort(ProjectSortMode mode) {
    setState(() => _sortMode = mode);
    widget.onSortModeChanged(mode);
  }

  @override
  void initState() {
    super.initState();
    _viewMode = widget.viewMode;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final query = foldName(_searchQuery).trim();
    final inFolder = context
        .watch<ProjectService>()
        .shared
        .where((p) => p.sharedFolderId == widget.folderId)
        .toList();
    final items = _sortProjects(
      inFolder
          .where(
            (p) =>
                (!_favoritesOnly || p.isFavorite) &&
                (query.isEmpty || nameMatches(p.name, query)),
          )
          .toList(),
      _sortMode,
    );
    Widget card(BuildContext ctx, int i, bool grid) =>
        _receivedShareProjectTile(
          ctx,
          items[i],
          grid: grid,
          compactActions: _viewMode.size == CollectionViewSize.small,
          onCopyEntry: widget.onCopyEntry,
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.folderName),
        actions: [
          ProjectViewModeMenu(
            key: const Key('sharedFolderViewModeMenu'),
            value: _viewMode,
            onChanged: (mode) {
              setState(() => _viewMode = mode);
              widget.onViewModeChanged(mode);
            },
          ),
        ],
      ),
      // 作品一覧のフォルダと同じ並び順の切り替え（今の並び順は共有の
      // タブの並び順。以前は表示も切り替えも無かった）。
      body: Column(
        children: [
          _HomeCollectionSortHeader(
            leading: _LibraryFavoritesFilter(
              chipKey: const Key('sharedFolderFavoritesOnlyFilter'),
              selected: _favoritesOnly,
              onSelected: (value) => setState(() => _favoritesOnly = value),
            ),
            sortByName: _sortByName,
            sortAscending: _sortAscending,
            onSortByNameChanged: _setSortByName,
            onToggleDirection: _toggleSortDirection,
          ),
          Expanded(
            child: items.isEmpty
                // 中身があるのに絞り込みで全部隠れたときは、タブと同じ文と外す
                // ボタン（以前は「このフォルダには共有プロジェクトがありません」
                // と言い、外す道が無かった）。
                ? (inFolder.isEmpty
                          ? null
                          : _filteredLibraryEmptyState(
                              context,
                              searchQuery: _searchQuery,
                              favoritesOnly: _favoritesOnly,
                              hiddenByFavorites:
                                  query.isNotEmpty &&
                                  inFolder.any(
                                    (p) => nameMatches(p.name, query),
                                  ),
                              inFolder: true,
                              scrollable: true,
                              onClearSearch: () =>
                                  setState(() => _searchQuery = ''),
                              onShowAll: () =>
                                  setState(() => _favoritesOnly = false),
                            )) ??
                      EmptyStatePlaceholder(
                        icon: Icons.folder_open_outlined,
                        title: l10n.homeSharedFolderEmpty,
                      )
                : !_viewMode.isDetail
                ? GridView.builder(
                    padding: const EdgeInsets.all(8),
                    gridDelegate: _worksGridDelegate(context, _viewMode),
                    itemCount: items.length,
                    itemBuilder: (ctx, i) => card(ctx, i, true),
                  )
                : ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (ctx, i) => card(ctx, i, false),
                  ),
          ),
        ],
      ),
    );
  }
}

/// フォルダ一覧＋直下アイテム一覧を表示する共通ウィジェット（共有タブ・
/// 作品一覧タブで共用）。フォルダは常にルート直下の1階層のみ（ネスト非対応）。
class _FolderableList<T> extends StatelessWidget {
  final ValueChanged<ProjectFolder>? onCopyFolder;
  final ValueChanged<ProjectFolder>? onToggleFolderFavorite;
  final List<T> allItems;

  /// 絞り込み（お気に入りだけ・検索）の前の全部の項目。フォルダをゴミ箱へ
  /// 移す確認で中身を数え、お気に入りを探すのに使う（絞り込んだ一覧で
  /// 数えると、見えていない中身を数えない）。省けば[allItems]。
  final List<T>? everyItem;
  final Map<File, FileStat>? exportStats;
  final ({List<T> root, Map<String, List<T>> folders})? groupedItems;
  final List<ProjectFolder> folders;
  final String? Function(T) folderIdOf;
  final void Function(String folderId, String folderName, List<T> itemsInFolder)
  onEnterFolder;
  final Future<void> Function(String id, String name) onRenameFolder;
  final Future<void> Function(String id) onDeleteFolder;
  final Future<List<T>> Function(String id)? loadFolderContents;
  final Future<void> Function(
    String id, {
    required String mode,
    String? sourceId,
    String? imagePath,
  })?
  onSetFolderThumbnail;
  final Widget Function(BuildContext, T) itemBuilder;
  final Widget Function(BuildContext, T)? gridItemBuilder;
  final ProjectViewMode? viewMode;

  /// 一覧が空のときの表示。[fitIn]には表示に使える幅と高さ（一覧の残りから
  /// 浮かぶボタンの分を除いたもの）を渡す。空の表示はその中に入る大きさの
  /// 丸い印にする（大きな文字で、「検索をやめる」が浮かぶボタンの下に
  /// 押し出されない）。
  final Widget Function(Size fitIn)? emptyState;
  final bool reserveForFloatingActions;
  final double? bottomClearance;

  /// 一覧の先頭（フォルダより上）に出し、一覧と一緒にスクロールするもの。
  final Widget? header;

  const _FolderableList({
    super.key,
    required this.allItems,
    this.everyItem,
    this.exportStats,
    this.groupedItems,
    required this.folders,
    required this.folderIdOf,
    required this.onEnterFolder,
    required this.onRenameFolder,
    required this.onDeleteFolder,
    this.loadFolderContents,
    this.onSetFolderThumbnail,
    required this.itemBuilder,
    this.gridItemBuilder,
    this.viewMode,
    this.emptyState,
    this.reserveForFloatingActions = false,
    this.bottomClearance,
    this.onCopyFolder,
    this.onToggleFolderFavorite,
    this.header,
  });

  @override
  Widget build(BuildContext context) {
    // フォルダごとの件数を1回の走査で数える。フォルダの数だけallItemsを
    // whereで舐め直すと、作品数×フォルダ数の走査が毎buildで走っていた。
    final grouped = groupedItems;
    final rootItems = grouped?.root ?? <T>[];
    final countByFolder = <String, int>{};
    if (grouped == null) {
      for (final e in allItems) {
        final id = folderIdOf(e);
        if (id == null) {
          rootItems.add(e);
        } else {
          countByFolder[id] = (countByFolder[id] ?? 0) + 1;
        }
      }
    } else {
      for (final entry in grouped.folders.entries) {
        countByFolder[entry.key] = entry.value.length;
      }
    }
    final hasHeader = folders.isNotEmpty;
    final lead = header == null ? 0 : 1;
    // 作品の行は表示されるぶんだけ作る。ListView(children:)だと、実際に
    // 描画されるのは画面内の行だけでも、全作品ぶんのカード（サムネイルの
    // Image.fileを含む）のウィジェットが毎buildで作られて捨てられる。
    return LayoutBuilder(
      builder: (context, constraints) {
        // A collection is empty only when it has neither root files
        // nor folders. A folder containing no files is still an entry.
        if (rootItems.isEmpty && !hasHeader && emptyState != null) {
          return CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (header != null) SliverToBoxAdapter(child: header!),
              EmptyStateSliver(
                clearance: reserveForFloatingActions
                    ? bottomClearance ??
                          88 + MediaQuery.paddingOf(context).bottom
                    : 0,
                builder: emptyState!,
              ),
            ],
          );
        }
        final endClearance = reserveForFloatingActions
            ? bottomClearance ?? 88 + MediaQuery.paddingOf(context).bottom
            : 0.0;
        if (gridItemBuilder != null &&
            viewMode != null &&
            !viewMode!.isDetail) {
          return CustomScrollView(
            slivers: [
              if (header != null) SliverToBoxAdapter(child: header!),
              SliverPadding(
                padding: const EdgeInsets.all(8),
                sliver: SliverGrid.builder(
                  gridDelegate: _worksGridDelegate(
                    context,
                    viewMode!,
                    nameLines: T == File
                        ? ExportedWorkCard.gridNameLines
                        : kCollectionTileNameLines,
                  ),
                  itemCount: folders.length + rootItems.length,
                  itemBuilder: (context, index) => index < folders.length
                      ? _folderGridTile(
                          context,
                          folders[index],
                          countByFolder[folders[index].id] ?? 0,
                        )
                      : gridItemBuilder!(
                          context,
                          rootItems[index - folders.length],
                        ),
                ),
              ),
              if (endClearance > 0)
                SliverToBoxAdapter(child: SizedBox(height: endClearance)),
            ],
          );
        }
        // 詳細の大・中・小を行（絵の大きさ）へ渡す。
        return CollectionDetailSizeScope(
          size: viewMode?.size ?? CollectionViewSize.medium,
          child: ListView.builder(
            padding: EdgeInsets.only(bottom: endClearance),
            itemCount: lead + rootItems.length + (hasHeader ? 2 : 0),
            itemBuilder: (context, position) {
              if (position < lead) return header!;
              final index = position - lead;
              if (hasHeader && index == 0) {
                return _folderChips(context, countByFolder);
              }
              if (hasHeader && index == 1) return const Divider(height: 1);
              return itemBuilder(
                context,
                rootItems[index - (hasHeader ? 2 : 0)],
              );
            },
          ),
        );
      },
    );
  }

  List<FolderThumbnailChoice> _folderCoverChoices(String folderId) {
    final result = <FolderThumbnailChoice>[];
    final members =
        groupedItems?.folders[folderId] ??
        (groupedItems == null
            ? allItems.where((item) => folderIdOf(item) == folderId)
            : Iterable<T>.empty());
    for (final entry in members) {
      if (entry is Project) {
        final path = entry.thumbnailPath;
        if (path != null && path.isNotEmpty) {
          result.add(
            FolderThumbnailChoice(
              id: entry.id,
              name: entry.name,
              imagePath: path,
              updatedAt: entry.updatedAt,
            ),
          );
        }
      } else if (entry is File) {
        final file = entry;
        final extension = file.path.split('.').last.toLowerCase();
        // Still images display directly. Exported videos get a cached
        // first-frame poster through FolderCoverMedia on Android.
        if (!const {
          'png',
          'jpg',
          'jpeg',
          'gif',
          'webp',
          'bmp',
          'mp4',
          'mov',
          'webm',
          'mkv',
          'avi',
        }.contains(extension)) {
          continue;
        }
        final stat = exportStats?[file];
        if (stat == null) continue;
        result.add(
          FolderThumbnailChoice(
            id: file.path,
            name: file.uri.pathSegments.last,
            imagePath: file.path,
            updatedAt: stat.modified,
          ),
        );
      }
    }
    return result;
  }

  List<Widget> _folderActions(BuildContext context, ProjectFolder folder) {
    final l10n = AppLocalizations.of(context)!;
    return [
      if (onToggleFolderFavorite != null)
        CollectionFavoriteButton(
          itemId: folder.id,
          favorite: folder.isFavorite,
          tooltip: folder.isFavorite
              ? l10n.colorPickerFavoriteRemove
              : l10n.colorPickerFavoriteAdd,
          onPressed: () => onToggleFolderFavorite!(folder),
        ),
      CollectionActionFrame(
        child: IconButton(
          key: ValueKey('collectionFolderMenu_${folder.id}'),
          // ほかのカードの「⋮」（PopupMenuButton）と同じメニューの文字色。
          icon: Icon(
            Icons.more_vert,
            size: CollectionActionFrame.glyphSize,
            color: Theme.of(context).popupMenuTheme.iconColor,
          ),
          tooltip: AppLocalizations.of(context)!.homeFolderMenuTooltip,
          padding: EdgeInsets.zero,
          onPressed: () => _showFolderMenu(context, folder),
        ),
      ),
    ];
  }

  Widget _folderGridTile(
    BuildContext context,
    ProjectFolder folder,
    int count,
  ) {
    final selection = HomeCollectionSelectionScope.maybeOf(context);
    final selectionId = T == File
        ? 'work_folder:${folder.id}'
        : 'shared_folder:${folder.id}';
    final selecting = selection?.active ?? false;
    return HomeCollectionSelectionSurface(
      selectionId: selectionId,
      onSecondaryClick: (at) => _showFolderMenuAt(context, folder, at),
      child: collectionTileShadow(
        context,
        // menu-surface: n/a — 絵（用紙の色）の上に印を描くカード。名前は自分でメニューの文字色を読む。
        Card(
          key: ValueKey('collectionFolder_${folder.id}'),
          margin: EdgeInsets.zero,
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Colors.transparent, width: 2),
          ),
          child: InkWell(
            onTap: selecting
                ? () => selection!.onToggle(selectionId)
                : () => onEnterFolder(
                    folder.id,
                    folder.name,
                    allItems.where((e) => folderIdOf(e) == folder.id).toList(),
                  ),
            onLongPress: selection == null
                ? () => _showFolderMenu(context, folder)
                : () => selection.onLongPress(selectionId),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: FolderThumbnail(
                    folder: folder,
                    choices: _folderCoverChoices(folder.id),
                  ),
                ),
                collectionTileCaption(context, folder.name),
                if (selecting)
                  CollectionTileActions.selectionSpace
                else
                  CollectionTileActions(
                    compact: viewMode?.size == CollectionViewSize.small,
                    children: _folderActions(context, folder),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Folder entries use the same full-width, roughly 80dp ListTile as files,
  /// rather than small 48dp chips. Their cover is drawn inside the folder.
  Widget _folderChips(BuildContext context, Map<String, int> countByFolder) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      children: [
        for (final folder in folders)
          HomeCollectionSelectionSurface(
            selectionId: T == File
                ? 'work_folder:${folder.id}'
                : 'shared_folder:${folder.id}',
            grid: false,
            onSecondaryClick: (at) => _showFolderMenuAt(context, folder, at),
            child: Card(
              key: ValueKey('collectionFolder_${folder.id}'),
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              child: ListTile(
                minVerticalPadding: collectionDetailRowMinVerticalPadding(
                  CollectionDetailSizeScope.sizeOf(context),
                ),
                minTileHeight: collectionDetailRowMinHeight(
                  CollectionDetailSizeScope.sizeOf(context),
                  collectionDetailThumbExtent(context, 56),
                  56,
                ),
                leading: CollectionDetailThumb(
                  extent: collectionDetailThumbExtent(context, 56),
                  child: FolderThumbnail(
                    folder: folder,
                    choices: _folderCoverChoices(folder.id),
                  ),
                ),
                title: copyNameText(folder.name, name: folder.name),
                // 作品のフォルダは書き出した作品の数、共有のフォルダは
                // プロジェクトのフォルダと同じ書き方（中は1階層だけ）。
                subtitle: Text(
                  T == File
                      ? l10n.homeWorkFolderContents(
                          countByFolder[folder.id] ?? 0,
                        )
                      : l10n.homeFolderContents(
                          countByFolder[folder.id] ?? 0,
                          0,
                        ),
                ),
                trailing:
                    HomeCollectionSelectionScope.maybeOf(context)?.active ==
                        true
                    ? null
                    : CollectionActionRow(
                        children: _folderActions(context, folder),
                      ),
                onTap: () {
                  final selection = HomeCollectionSelectionScope.maybeOf(
                    context,
                  );
                  final id = T == File
                      ? 'work_folder:${folder.id}'
                      : 'shared_folder:${folder.id}';
                  if (selection?.active == true) {
                    selection!.onToggle(id);
                  } else {
                    onEnterFolder(
                      folder.id,
                      folder.name,
                      allItems
                          .where((e) => folderIdOf(e) == folder.id)
                          .toList(),
                    );
                  }
                },
                onLongPress: () {
                  final selection = HomeCollectionSelectionScope.maybeOf(
                    context,
                  );
                  final id = T == File
                      ? 'work_folder:${folder.id}'
                      : 'shared_folder:${folder.id}';
                  if (selection == null) {
                    _showFolderMenu(context, folder);
                  } else {
                    selection.onLongPress(id);
                  }
                },
                // 行の︙の押せる所（48×48）は、行の右の余白へも届く。
              ).withCollectionActionReach(),
            ),
          ),
      ],
    );
  }

  void _showFolderMenu(BuildContext context, ProjectFolder folder) {
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        // The sheet is a menu: its rows use the menu text/icon colours,
        // not the page body colours (dark-menu themes).
        final menuTheme = Theme.of(ctx).popupMenuTheme;
        final menuInk = menuTheme.textStyle?.color;
        final menuIconInk = menuTheme.iconColor ?? menuInk;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onSetFolderThumbnail != null)
                ListTile(
                  textColor: menuInk,
                  iconColor: menuIconInk,
                  key: const Key('collectionFolderThumbnailMenuItem'),
                  leading: const Icon(Icons.image_outlined),
                  title: Text(
                    AppLocalizations.of(context)!.thumbnailChangeAction,
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    showFolderThumbnailDialog(
                      context,
                      folder: folder,
                      choices: _folderCoverChoices(folder.id),
                      onSave: ({required mode, sourceId, imagePath}) =>
                          onSetFolderThumbnail!(
                            folder.id,
                            mode: mode,
                            sourceId: sourceId,
                            imagePath: imagePath,
                          ),
                    );
                  },
                ),
              ListTile(
                textColor: menuInk,
                iconColor: menuIconInk,
                leading: const Icon(Icons.edit_outlined),
                title: Text(l10n.commonRename),
                onTap: () {
                  Navigator.pop(ctx);
                  showRenameFolderNameDialog(
                    context,
                    folder.name,
                    (name) => onRenameFolder(folder.id, name),
                  );
                },
              ),
              // ほかの行と同じ色（メニューの文字色と差し色のアイコン）のまま、
              // 印のアイコンと文で知らせる。
              ListTile(
                textColor: menuInk,
                iconColor: menuIconInk,
                leading: const Icon(Icons.delete_outline),
                title: Text(l10n.homeMoveToTrash),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmFolderTrash(context, folder);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  /// 右クリック（マウスの副ボタン）では、︙のシート（[_showFolderMenu]）と
  /// 同じ項目を押した所に出し、選んだ項目はシートと同じダイアログを開く
  /// （シートは画面の下から出るので、上の方の行を右クリックすると押した所から
  /// 離れて出ていた）。プロジェクトのタブのフォルダと同じ出し方。
  Future<void> _showFolderMenuAt(
    BuildContext context,
    ProjectFolder folder,
    Offset globalPosition,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final action =
        await SecondaryClickMenu.showItemsAt<String>(context, globalPosition, [
          if (onSetFolderThumbnail != null)
            PopupMenuItem(
              value: 'thumbnail',
              child: Text(l10n.thumbnailChangeAction),
            ),
          PopupMenuItem(value: 'rename', child: Text(l10n.commonRename)),
          const PopupMenuDivider(),
          PopupMenuItem(
            value: 'delete',
            child: MenuActionLabel(
              icon: Icons.delete_outline,
              label: l10n.homeMoveToTrash,
            ),
          ),
        ]);
    if (action == null || !context.mounted) return;
    switch (action) {
      case 'thumbnail':
        showFolderThumbnailDialog(
          context,
          folder: folder,
          choices: _folderCoverChoices(folder.id),
          onSave: ({required mode, sourceId, imagePath}) =>
              onSetFolderThumbnail!(
                folder.id,
                mode: mode,
                sourceId: sourceId,
                imagePath: imagePath,
              ),
        );
      case 'rename':
        showRenameFolderNameDialog(
          context,
          folder.name,
          (name) => onRenameFolder(folder.id, name),
        );
      case 'delete':
        _confirmFolderTrash(context, folder);
    }
  }

  /// フォルダをゴミ箱へ移す確認。プロジェクトのフォルダ・作品・書き出した
  /// ファイルと同じ形（名前と中身の数を出し、「ゴミ箱へ移動」は差し色、移せな
  /// かったときは中に理由を出して開いたまま）。以前は名前の無い別の
  /// ダイアログで、ボタンが危険の赤だった。
  Future<void> _confirmFolderTrash(
    BuildContext context,
    ProjectFolder folder,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    // 受け取ったもののお気に入りのフォルダ・お気に入りを含むフォルダは
    // 移さない（プロジェクトのフォルダのメニューと同じく、開く前に断る）。
    final loader = loadFolderContents;
    late final List<T> inside;
    try {
      inside = loader != null
          ? await loader(folder.id)
          : [
              for (final item in everyItem ?? allItems)
                if (folderIdOf(item) == folder.id) item,
            ];
    } catch (error, stackTrace) {
      AppErrorReporter.record(error, stackTrace);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.homeWorksLoadFailed)));
      }
      return;
    }
    if (!context.mounted) return;
    if (T == Project) {
      final holdsFavorite = inside.any((e) => (e as Project).isFavorite);
      if (folder.isFavorite || holdsFavorite) {
        showTrashRefusedSnackBar(
          ScaffoldMessenger.of(context),
          folder.isFavorite
              ? l10n.commonFavoriteDeleteBlocked
              : l10n.homeTrashFolderHoldsFavorite,
        );
        return;
      }
    }
    final count = inside.length;
    final contents = count == 0
        ? ''
        : '\n${l10n.homeMoveToTrashFolderContents(T == File ? l10n.homeWorkFolderContents(count) : l10n.homeFolderContents(count, 0))}';
    showDialog<void>(
      context: context,
      builder: (_) => ProjectTrashDialog(
        title: l10n.homeMoveToTrash,
        message: l10n.homeMoveToTrashConfirm(1) + contents,
        confirmLabel: l10n.homeMoveToTrash,
        itemNames: [folder.name],
        onApply: () => onDeleteFolder(folder.id),
      ),
    );
  }
}

class _TrashTab extends StatefulWidget {
  const _TrashTab({
    required this.header,
    required this.sortMode,
    required this.selectedKinds,
    this.searchQuery = '',
    this.onClearSearch,
    this.onShowAllKinds,
    this.onCopyEntry,
    this.screenFocus,
  });

  final Widget header;
  final ProjectSortMode sortMode;
  final Set<TrashEntryKind> selectedKinds;
  final String searchQuery;

  /// 検索に当たるものが無いときの「検索をやめる」。
  final VoidCallback? onClearSearch;

  /// 種類の絞り込みで隠れているときの「すべて表示」（すべての種類を選ぶ）。
  final VoidCallback? onShowAllKinds;
  final ValueChanged<HomeClipboardEntry>? onCopyEntry;
  final FocusNode? screenFocus;

  @override
  State<_TrashTab> createState() => _TrashTabState();
}

class _TrashTabState extends State<_TrashTab> {
  final _pending = <String>{};
  final _restoring = <String>{};
  late Future<List<LocalTrashedFile>> _localFiles;

  @override
  void initState() {
    super.initState();
    _localFiles = LocalFileTrashService.list();
    LocalFileTrashService.changes.addListener(_reloadLocal);
  }

  @override
  void dispose() {
    LocalFileTrashService.changes.removeListener(_reloadLocal);
    super.dispose();
  }

  void _reloadLocal() {
    if (!mounted) return;
    // setState must return void: assignment of a Future in an expression body
    // returns that Future and throws during every file-Trash notification.
    setState(() {
      _localFiles = LocalFileTrashService.list();
    });
  }

  String _deletedLabel(DateTime? deleted, AppLocalizations l10n) {
    if (deleted == null) return '';
    final label = l10n.homeTrashDeletedOn(deleted);
    final limit = context.read<SettingsService>().trashAutoDeleteDays;
    if (limit <= 0) return label;
    final expiry = deleted.add(Duration(days: limit));
    final left = expiry.difference(DateTime.now()).inMilliseconds;
    final remaining = (left / Duration.millisecondsPerDay).ceil().clamp(
      0,
      limit,
    );
    return '$label · ${l10n.homeTrashDaysUntilPermanentDelete(remaining)}';
  }

  Future<void> _restoreProject(String id) async {
    if (_pending.contains(id)) return;
    final service = context.read<ProjectService>();
    final project = service.trash.where((p) => p.id == id).firstOrNull;
    if (project == null) return;
    setState(() {
      _pending.add(id);
      _restoring.add(id);
    });
    try {
      if (await runProjectTrashAction(
        context,
        () => service.restoreProject(id),
      )) {
        _announceRestored([_RestoredFromTrash.project(id)], null, project.name);
      }
    } finally {
      if (mounted) {
        setState(() {
          _pending.remove(id);
          _restoring.remove(id);
        });
      }
    }
  }

  Future<void> _restoreLocal(LocalTrashedFile entry) async {
    if (_pending.contains(entry.id)) return;
    setState(() => _pending.add(entry.id));
    try {
      if (entry.isFolder) {
        await LocalFileTrashService.restoreWorkFolder(
          entry,
          context.read<WorkFolderService>(),
        );
      } else {
        await LocalFileTrashService.restore(entry);
      }
      _announceRestored(
        [_RestoredFromTrash.local(entry)],
        null,
        entry.fileName,
      );
      // The exported-work list maintains a cached storage listing.
      StorageInfoService().invalidate();
      if (entry.kind == LocalTrashKind.outgoingShare && mounted) {
        await context.read<ProjectService>().refreshOutgoingShares();
      }
    } catch (error, stackTrace) {
      AppErrorReporter.record(error, stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.homeTrashOperationFailed,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pending.remove(entry.id));
    }
  }

  Future<void> _restoreFolder(String id) async {
    if (_pending.contains(id)) return;
    final service = context.read<ProjectService>();
    final folder = service.trashedFolders
        .where((record) => record.folder.id == id)
        .firstOrNull;
    if (folder == null) return;
    setState(() => _pending.add(id));
    try {
      if (await runProjectTrashAction(
        context,
        () => service.restoreTrashedFolder(id),
      )) {
        _announceRestored(
          [_RestoredFromTrash.folder(id, shared: folder.isShared)],
          null,
          folder.folder.name,
        );
      }
    } finally {
      if (mounted) setState(() => _pending.remove(id));
    }
  }

  void _announceRestored(
    List<_RestoredFromTrash> items,
    String? countMessage, [
    String? name,
  ]) {
    if (!mounted) return;
    _announceRestoredFromTrash(context, items, countMessage, name);
  }

  Future<void> _permanentDeleteFolder(String id) async {
    if (_pending.contains(id)) return;
    final service = context.read<ProjectService>();
    final record = service.trashedFolders
        .where((item) => item.folder.id == id)
        .firstOrNull;
    if (record == null) return;
    final l10n = AppLocalizations.of(context)!;
    final projects = record.projectIds.length;
    final folders = record.subfolders.length;
    final message = [
      l10n.homeTrashFolderPermanentDeleteBody(record.folder.name),
      if (projects + folders > 0)
        l10n.homeTrashFolderPermanentDeleteContents(
          l10n.homeFolderContents(projects, folders),
        ),
    ].join('\n');
    setState(() => _pending.add(id));
    try {
      await showDialog<bool>(
        context: context,
        builder: (_) => ProjectTrashDialog(
          title: l10n.homePermanentDeleteConfirmTitle,
          message: message,
          // ゴミ箱のカードのボタンと同じ言葉（「完全削除」）。
          confirmLabel: l10n.homePermanentDelete,
          destructive: true,
          itemNames: [record.folder.name],
          onApply: () => service.permanentDeleteTrashedFolder(id),
        ),
      );
    } finally {
      if (mounted) setState(() => _pending.remove(id));
    }
  }

  Widget _folderRow(
    TrashedFolder record,
    AppLocalizations l10n, {
    required bool first,
    required bool last,
  }) {
    final id = record.folder.id;
    final projectNames = [
      for (final projectId in record.projectIds)
        ...context
            .read<ProjectService>()
            .trash
            .where((project) => project.id == projectId)
            .map((project) => project.name),
    ];
    // 読めていない作品を含むフォルダは、読めるまで「完全削除」を押せなく
    // する（フォルダの記録だけが消えると、中の作品は読めた後に1件ずつの
    // 行に出る）。「復元」は押せる（読めていない作品は、読めたときに
    // フォルダの中に出る）。中身は、読めた作品の名前だけや「中身なし」では
    // なく、記録にある件数で出し、押せない理由も行の中に出す（一覧の
    // 先頭の知らせは、スクロールすると見えない）。
    final unread = context.read<ProjectService>().trashedFolderHasUnreadWorks(
      record,
    );
    final recorded = l10n.homeFolderContents(
      record.projectIds.length,
      record.subfolders.length,
    );
    // 移したときに読めていなかった作品が、読めたときに入るかもしれない間は、
    // 記録の件数（読めた作品だけ）を出さない（「中身なし」や少ない件数に
    // なった）。読み込めていないことだけを出す。
    final mayGain =
        unread &&
        context.read<ProjectService>().trashedFolderMayGainWorks(record);
    final subtitle = mayGain
        ? l10n.homeProjectsLoadFailed
        : unread
        ? '$recorded\n${l10n.homeProjectsLoadFailed}'
        : projectNames.isNotEmpty
        ? projectNames.join(l10n.commonListSeparator)
        : l10n.homeFolderContents(0, record.subfolders.length);
    // 1行目は作品・ファイルの行と同じく、ゴミ箱へ移した日。種類の名前
    // （「作成したプロジェクト」「受け取った共有ファイル」）は付けない
    // （フォルダを1つの作品・ファイルと言ってしまう。種類は絞り込みの
    // チップで分ける）。
    final heading = _deletedLabel(record.deletedAt, l10n);
    // 中の作品の名前が複製の名前なら、その印（「(コピー 12)」）も途中で
    // 折り返さない。
    final detailKeep = {
      for (final name in projectNames) ...copyMarkParts(name),
    }.toList();
    return _trashCard(
      selectionId: 'trash_folder:$id',
      first: first,
      last: last,
      detailsKey: ValueKey('trashedFolder_$id'),
      leading: const Icon(Icons.folder_delete_outlined, size: 36),
      title: record.folder.name,
      subtitle: heading,
      detail: subtitle,
      folderCount: !unread && projectNames.isNotEmpty ? recorded : null,
      detailKeep: detailKeep,
      // 名前を並べないときの2行目は件数（「プロジェクト2件・フォルダ1件」）。
      detailIsCount: unread || projectNames.isEmpty,
      subtitleDate: record.deletedAt,
      actions: [
        if (widget.onCopyEntry != null)
          TextButton(
            key: ValueKey('trashCopyFolder_$id'),
            onPressed: () => widget.onCopyEntry!(
              HomeClipboardEntry(
                source: HomePasteArea.trash,
                id: id,
                name: record.folder.name,
                isFolder: true,
                originalArea: record.isShared
                    ? HomePasteArea.received
                    : HomePasteArea.projects,
              ),
            ),
            child: Text(l10n.commonCopy),
          ),
        TextButton(
          key: ValueKey('trashedFolderRestore_$id'),
          onPressed: _pending.contains(id) ? null : () => _restoreFolder(id),
          child: Text(l10n.commonRestore),
        ),
        TextButton(
          key: ValueKey('trashedFolderDelete_$id'),
          onPressed: unread || _pending.contains(id)
              ? null
              : () => _permanentDeleteFolder(id),
          // 押せない間は、押せないボタンの色で出す（色を付けたままだと
          // 押せるように見える）。
          child: Text(
            l10n.homePermanentDelete,
            // 名前の下に回して2行に折れても、行ごとに右端へそろえる（折れた
            // 文字は段落の幅いっぱいを取り、左に寄って描かれた）。
            textAlign: TextAlign.end,
            textWidthBasis: TextWidthBasis.longestLine,
          ),
        ),
      ],
    );
  }

  Future<void> _deleteLocal(LocalTrashedFile entry) async {
    if (_pending.contains(entry.id)) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _pending.add(entry.id));
    try {
      // 作品・フォルダの完全削除と同じ確認（名前を出し、消せなかったときは
      // 中に理由を出して開いたまま）。以前は名前の無い別のダイアログで、
      // 消せなかったことは後ろの知らせだった。
      await showDialog<bool>(
        context: context,
        builder: (_) => ProjectTrashDialog(
          title: l10n.homePermanentDeleteConfirmTitle,
          message: l10n.homePermanentDeleteConfirmBody,
          // ゴミ箱のカードのボタンと同じ言葉（「完全削除」）。
          confirmLabel: l10n.homePermanentDelete,
          destructive: true,
          itemNames: [entry.fileName],
          onApply: () async {
            try {
              await LocalFileTrashService.deleteForever(entry);
            } catch (error, stackTrace) {
              AppErrorReporter.record(error, stackTrace);
              rethrow;
            }
            StorageInfoService().invalidate();
          },
        ),
      );
    } finally {
      if (mounted) setState(() => _pending.remove(entry.id));
    }
  }

  Future<void> _confirmPermanentDelete(Project project) async {
    if (_pending.contains(project.id)) return;
    final l10n = AppLocalizations.of(context)!;
    final service = context.read<ProjectService>();
    setState(() => _pending.add(project.id));
    try {
      await showDialog<bool>(
        context: context,
        builder: (_) => ProjectTrashDialog(
          title: l10n.homePermanentDeleteConfirmTitle,
          message: l10n.homePermanentDeleteConfirmBody,
          // ゴミ箱のカードのボタンと同じ言葉（「完全削除」）。
          confirmLabel: l10n.homePermanentDelete,
          destructive: true,
          itemNames: [project.name],
          onApply: () => service.permanentDelete(project.id),
        ),
      );
    } finally {
      if (mounted) setState(() => _pending.remove(project.id));
    }
  }

  Widget _projectRow(
    Project project,
    TrashEntryKind kind,
    AppLocalizations l10n, {
    required bool first,
    required bool last,
  }) {
    final deleted = context.read<ProjectService>().deletedAtOf(project.id);
    final meta = l10n.homeProjectMeta(
      project.fps,
      workLengthSeconds(
        context.read<ProjectService>(),
        project,
        l10n.localeName,
      ),
    );
    final deletedLabel = _deletedLabel(deleted, l10n);
    final subtitle = [
      _trashKindLabel(context, kind),
      if (deletedLabel.isNotEmpty) deletedLabel,
      meta,
    ].join(' · ');
    final actions = <Widget>[
      if (widget.onCopyEntry != null)
        TextButton(
          key: ValueKey('trashCopyProject_${project.id}'),
          onPressed: () => widget.onCopyEntry!(
            HomeClipboardEntry(
              source: HomePasteArea.trash,
              id: project.id,
              name: project.name,
              originalArea: project.isSharedImport
                  ? HomePasteArea.received
                  : HomePasteArea.projects,
            ),
          ),
          child: Text(l10n.commonCopy),
        ),
      TextButton(
        key: ValueKey('trash-restore-${project.id}'),
        onPressed: _pending.contains(project.id)
            ? null
            : () => _restoreProject(project.id),
        child: Text(
          _restoring.contains(project.id)
              ? l10n.homeTrashWorking
              : l10n.commonRestore,
        ),
      ),
      TextButton(
        key: ValueKey('trash-delete-${project.id}'),
        onPressed: _pending.contains(project.id)
            ? null
            : () => _confirmPermanentDelete(project),
        child: Text(
          l10n.homePermanentDelete,
          // 2行に折れても、行ごとに右端へそろえる（フォルダのカードと同じ）。
          textAlign: TextAlign.end,
          textWidthBasis: TextWidthBasis.longestLine,
        ),
      ),
    ];
    return _trashCard(
      selectionId: 'trash_project:${project.id}',
      first: first,
      last: last,
      leading: _trashProjectCover(project),
      title: project.name,
      subtitle: subtitle,
      subtitleDate: deleted,
      actions: actions,
    );
  }

  /// ゴミ箱の作品の表紙。一覧のカードと同じく、作品の用紙（透明なら市松
  /// 模様）の上に最後に保存した絵を出す。用紙の色だけの四角では、どの作品
  /// だったか見分けられず、透明な用紙の作品は何も描かれなかった。
  /// 絵は枠の中に全体を出し（所有者の判断、2026-12-02）、用紙は絵の矩形の
  /// 後ろにだけ敷く。
  Widget _trashProjectCover(Project project) {
    final placeholder = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: FramePreviewBackground(
        backgroundColor: project.backgroundColor,
        checkerSize: 6,
        child: Center(
          child: Icon(
            Icons.image,
            size: 20,
            color: paperMarkColor(project.backgroundColor),
          ),
        ),
      ),
    );
    final path = project.thumbnailPath;
    return SizedBox.square(
      dimension: 48,
      child: path == null
          ? placeholder
          : WholePicture(
              // 細い線が点線にならない幅で読む（一覧の詳細の行と同じ）。
              image: ResizeImage.resizeIfNeeded(
                projectThumbnailDecodeWidth(
                  48,
                  MediaQuery.devicePixelRatioOf(context),
                ),
                null,
                FileImage(File(path)),
              ),
              aspectRatio: project.drawingWidth / project.drawingHeight,
              paper: FramePreviewBackground(
                backgroundColor: project.backgroundColor,
                checkerSize: 6,
              ),
              cornerRadius: 10,
              errorBuilder: (_) => placeholder,
            ),
    );
  }

  Widget _fileRow(
    LocalTrashedFile entry,
    TrashEntryKind kind,
    AppLocalizations l10n, {
    required bool first,
    required bool last,
  }) {
    final actions = <Widget>[
      if (widget.onCopyEntry != null)
        TextButton(
          key: ValueKey('trashCopyLocal_${entry.id}'),
          onPressed: () => widget.onCopyEntry!(
            HomeClipboardEntry(
              source: HomePasteArea.trash,
              id: entry.id,
              name: entry.fileName,
              isFolder: entry.isFolder,
              originalArea: entry.kind == LocalTrashKind.outgoingShare
                  ? HomePasteArea.outgoing
                  : HomePasteArea.works,
            ),
          ),
          child: Text(l10n.commonCopy),
        ),
      TextButton(
        key: ValueKey('trash-restore-local-${entry.id}'),
        onPressed: _pending.contains(entry.id)
            ? null
            : () => _restoreLocal(entry),
        child: Text(l10n.commonRestore),
      ),
      TextButton(
        key: ValueKey('trash-delete-local-${entry.id}'),
        onPressed: _pending.contains(entry.id)
            ? null
            : () => _deleteLocal(entry),
        child: Text(
          l10n.homePermanentDelete,
          // 2行に折れても、行ごとに右端へそろえる（フォルダのカードと同じ）。
          textAlign: TextAlign.end,
          textWidthBasis: TextWidthBasis.longestLine,
        ),
      ),
    ];
    return _trashCard(
      selectionId: 'trash_local:${entry.id}',
      first: first,
      last: last,
      leading: Icon(
        entry.isFolder
            ? Icons.folder_delete_outlined
            : kind == TrashEntryKind.createdShare
            ? Icons.file_present_outlined
            : Icons.video_library_outlined,
        size: 36,
      ),
      title: entry.fileName,
      subtitle: [
        _trashKindLabel(context, kind),
        _deletedLabel(entry.deletedAt, l10n),
      ].join(' · '),
      subtitleDate: entry.deletedAt,
      actions: actions,
    );
  }

  Widget _trashCard({
    required String selectionId,
    required bool first,
    required bool last,
    required Widget leading,
    required String title,
    required String subtitle,
    required List<Widget> actions,
    String? detail,
    String? folderCount,
    List<String> detailKeep = const [],
    bool detailIsCount = false,
    Key? detailsKey,
    DateTime? subtitleDate,
  }) {
    final selection = HomeCollectionSelectionScope.maybeOf(context);
    final selecting = selection?.active ?? false;
    final details = ListTile(
      key: detailsKey,
      // 先頭の絵・印はどの種類のカードも48×48の枠の真ん中に置く（印の
      // アイコン〔36px〕と作品の表紙〔48px〕で名前の始まりが12pxずれた）。
      // 種類の印は補助の文字色（行の先頭の印に差し色を使わない）。
      leading: SizedBox.square(
        dimension: 48,
        child: Center(
          child: IconTheme.merge(
            // 行はメニューの背景色の面（SheetListSegment）に載るので、
            // その面の補助の文字色にする。
            data: IconThemeData(
              color: menuSurfaceScheme(context).onSurfaceVariant,
            ),
            child: leading,
          ),
        ),
      ),
      // 右にtrailingを置かないので、左右の余白を同じ16pxにし、絵と名前の間は
      // 12px（狭い画面・大きな文字でも、ファイル名が拡張子の前で折れない幅を
      // 名前に残す）。
      contentPadding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
      horizontalTitleGap: 12,
      // 韓国語の名前・2行目は語の途中で、日付は日付の途中で行を変えない
      // （「삭제 / 됨」「2026. 11. / 14.」と切れた）。日付の中に空白がある
      // （行を変えうる）のは韓国語の書き方だけなので、ほかの言語の2行目は
      // 普通の文のまま。複製の名前の印（「(コピー 2)」）は印の途中で
      // 行を変えない。
      title: KoreanWordsText(
        title,
        // ファイル名は区切りの記号の前で折り返す（「.m / p4」と切らない）。
        breakAtFileSeparators: true,
        copyMarks: copyMarkParts(title),
        keepJapaneseLineStarts: true,
        style: localizedHeadingStyle(
          context,
          const TextStyle(height: kWrappedNameLineHeight),
        ),
      ),
      // 狭い幅・大きな文字でも、移した日・数と単位（「10秒」）の途中で
      // 折り返さない（「12fps · 10 / 秒」と切れていた）。韓国語の2行目は
      // 語の途中でも折り返さない。
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!containsHangul(subtitle))
            KeepTogetherText(
              subtitle,
              keep: [
                if (subtitleDate != null)
                  DateFormat.yMd(
                    AppLocalizations.of(context)!.localeName,
                  ).format(subtitleDate),
              ],
            )
          else if (subtitleDate == null)
            KoreanWordsText(subtitle)
          else
            DateLineText(
              subtitle,
              when: subtitleDate,
              localeName: AppLocalizations.of(context)!.localeName,
            ),
          // フォルダの中身（作品の名前・件数）は次の行に。中の作品の複製の
          // 名前の印（[detailKeep]）は途中で折り返さない。件数は数と単位の
          // 間で折り返さない（文字2倍のja 360pxで「…フォルダ1 / 件」、en
          // 320pxで「…and 1 / folder」と切れた。韓国語は語ごとにつなぐ）。
          if (folderCount != null) countText(folderCount),
          if (detail != null)
            detailIsCount && !containsHangul(detail)
                ? countText(detail)
                : KoreanWordsText(detail, copyMarks: detailKeep),
        ],
      ),
    );
    // カードを押す・長押しする所とマウスを載せた色は、カード全体（ボタンの
    // 行も含む）。名前の行（ListTile）だけに付けていた頃は、ボタンの行の
    // 空いた所に載せても色が付かず、カードの上半分だけが反応した。
    Widget surface(Widget child) => InkWell(
      onTap: selecting ? () => selection!.onToggle(selectionId) : null,
      onLongPress: selection == null
          ? null
          : () => selection.onLongPress(selectionId),
      child: child,
    );
    // ボタンの上の長押し（ゆっくり押す・マウスで押し続ける）は、カードの
    // 長押し（選択）にせず、そのボタンを押したことにする。カードが取ると、
    // ボタンが消えて押した操作も行われなかった。押せないボタンの上では何も
    // しない（ボタンの長押しはカードの長押しより先に受ける）。
    final ownActions = [
      for (final action in actions)
        GestureDetector(
          excludeFromSemantics: true,
          onLongPress: action is ButtonStyleButton
              ? action.onPressed ?? () {}
              : () {},
          child: action,
        ),
    ];
    return HomeCollectionSelectionSurface(
      selectionId: selectionId,
      grid: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScaler = MediaQuery.textScalerOf(context);
          final compact = constraints.maxWidth - 16 < 600 * textScaler.scale(1);
          // 名前の右に並べるときに名前の行（ListTile）に残す幅：先頭の絵
          // （48）と余白（左右16ずつ＋絵と名前の間12）に、名前の文字15字分。
          final nameFont = Theme.of(context).textTheme.titleMedium?.fontSize;
          final besideMinTile =
              16 + 48 + 12 + 16 + textScaler.scale(nameFont ?? 16) * 15;
          // 行ごとに浮かせたカードにせず、ゴミ箱の一覧を1枚の面にして
          // 行を細い線で区切る（各行が自分の分の面を描く。先頭は上の角、
          // 最後は下の角）。区切りの線は名前の始まり（左の余白16＋絵48＋
          // 間12）から引く。面の上下の空きは面の外に取る（面の大きさ＝
          // 見えている面にして、名前の右のボタンを面の上下の真ん中に置く）。
          return Padding(
            padding: EdgeInsets.fromLTRB(8, first ? 4 : 0, 8, last ? 4 : 0),
            child: SheetListSegment(
              first: first,
              last: last,
              dividerIndent: 16 + 48 + 12,
              child: surface(
                // 広いカードは名前の右・上下の真ん中に、狭いカードは名前の下の
                // 右端に並べる（所有者の判断1。作品・フォルダ・ファイルの
                // カードで同じ）。広いカードでも、右に並べると名前の欄が名前の
                // 文字15字分より狭くなるときは下に回す（600×倍率を少し超えた
                // 幅で、名前が数十pxの欄に押し込まれ「clip_001.m | p4」の
                // ように折れた）。名前の長さでは決めないので、同じ一覧の
                // カードは同じ並べ方になる。
                ActionBesideOrBelow(
                  text: details,
                  action: selecting
                      ? const SizedBox.shrink()
                      : OverflowBar(
                          // 1行に入らず縦に並ぶときも右端にそろえる。
                          overflowAlignment: OverflowBarAlignment.end,
                          spacing: 8,
                          overflowSpacing: 4,
                          children: ownActions,
                        ),
                  gap: 0,
                  // 名前の下に回したボタンの行は、押せる所（48px）の上の空きを
                  // 名前の行の下の余白（8px）に重ねる。重ねないと名前・日付と
                  // ボタンの文字の間（約40px）がカードの上下の余白より広く、
                  // ボタンの行がカードから離れた別の帯に見えた。ボタンは文より
                  // 先に押す所を調べるので、押せる大きさは変わらない。
                  spacing: -8,
                  minTextWidth: compact ? double.infinity : besideMinTile,
                  besideActionPadding: selecting
                      ? EdgeInsets.zero
                      : const EdgeInsetsDirectional.only(end: 8),
                  belowActionPadding: selecting
                      ? EdgeInsets.zero
                      : const EdgeInsets.fromLTRB(12, 0, 12, 8),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final service = context.watch<ProjectService>();
    context.select<SettingsService, int>(
      (settings) => settings.trashAutoDeleteDays,
    );
    return FutureBuilder<List<LocalTrashedFile>>(
      future: _localFiles,
      builder: (context, snapshot) {
        final rows =
            <
              ({
                TrashEntryKind kind,
                Project? project,
                TrashedFolder? folder,
                LocalTrashedFile? local,
                DateTime deletedAt,
                String name,
              })
            >[];
        for (final project in service.trash) {
          // Folder contents are represented by their parent folder row.
          if (service.trashedFolderOf(project.id) != null) continue;
          final kind = project.isSharedImport
              ? TrashEntryKind.receivedShare
              : TrashEntryKind.createdProject;
          rows.add((
            kind: kind,
            project: project,
            folder: null,
            local: null,
            deletedAt:
                service.deletedAtOf(project.id) ??
                DateTime.fromMillisecondsSinceEpoch(0),
            name: project.name,
          ));
        }
        for (final folder in service.trashedFolders) {
          final kind = folder.isShared
              ? TrashEntryKind.receivedShare
              : TrashEntryKind.createdProject;
          rows.add((
            kind: kind,
            project: null,
            folder: folder,
            local: null,
            deletedAt: folder.deletedAt,
            name: folder.folder.name,
          ));
        }
        for (final local in snapshot.data ?? <LocalTrashedFile>[]) {
          final kind = local.kind == LocalTrashKind.outgoingShare
              ? TrashEntryKind.createdShare
              : TrashEntryKind.exportedWork;
          rows.add((
            kind: kind,
            project: null,
            folder: null,
            local: local,
            deletedAt: local.deletedAt,
            name: local.fileName,
          ));
        }
        final query = foldName(widget.searchQuery).trim();
        if (query.isNotEmpty) {
          rows.removeWhere(
            (row) =>
                !nameMatches(row.name, query) &&
                !nameMatches(_trashKindLabel(context, row.kind), query),
          );
        }
        // 選んでいない種類に、探したもの（探していなければ何か）があるか。
        final hiddenByKinds = rows.any(
          (row) => !widget.selectedKinds.contains(row.kind),
        );
        rows.removeWhere((row) => !widget.selectedKinds.contains(row.kind));
        final byName = nameComparator<String>((name) => name);
        rows.sort(
          (a, b) => switch (widget.sortMode) {
            ProjectSortMode.nameAsc => byName(a.name, b.name),
            ProjectSortMode.nameDesc => byName(b.name, a.name),
            ProjectSortMode.updatedAsc => a.deletedAt.compareTo(b.deletedAt),
            ProjectSortMode.updatedDesc => b.deletedAt.compareTo(a.deletedAt),
          },
        );
        HomeCollectionSelectionScope.maybeOf(context)?.onVisibleIds('trash', {
          for (final row in rows)
            if (row.project != null)
              'trash_project:${row.project!.id}'
            else if (row.folder != null)
              'trash_folder:${row.folder!.folder.id}'
            else
              'trash_local:${row.local!.id}',
        });
        // ゴミ箱の作品は保存先から読む。読めなかったときは知らせを先頭に
        // 出し、「ゴミ箱は空です」とは言わない（作品が消えたように見える）。
        final loadFailed = service.projectsLoadFailed;
        final lead = loadFailed ? 2 : 1;
        // 書き出した作品・作成した共有ファイルの控えをまだ読んでいる間は、
        // 読めた行（作品）は出したまま、一覧の先頭に読み込み中の印を出す
        // （控えが多いと数十秒かかり、作品の行だけを全部のように出していた）。
        final loadingFiles =
            snapshot.connectionState != ConnectionState.done &&
            (widget.selectedKinds.contains(TrashEntryKind.createdShare) ||
                widget.selectedKinds.contains(TrashEntryKind.exportedWork));
        if (rows.isEmpty && !loadFailed && !loadingFiles) {
          // 種類の絞り込み・検索で隠れているだけのときは「ゴミ箱は空です」と
          // 言わず、外すボタンを出す（プロジェクトのタブと同じ）。
          final shownQuery = widget.searchQuery.trim();
          // 空のゴミ箱も、ほかの3タブと同じく画面下の浮かぶボタンの
          // 分を確保する。文字2倍・320pxでは解除ボタンがFABに重なった。
          // 見出しを除く実際の残り寸法で印を小さくし、長い文はスクロール可能にする。
          Widget emptyFor(Size fitIn) => hiddenByKinds
              ? EmptyStatePlaceholder(
                  scrollable: false,
                  fitIn: fitIn,
                  icon: Icons.filter_alt_off,
                  title: shownQuery.isEmpty
                      ? l10n.homeTrashNoKindTitle
                      : l10n.homeTrashNoKindMatchTitle(shownQuery),
                  action: widget.onShowAllKinds == null
                      ? null
                      : OutlinedButton(
                          onPressed: widget.onShowAllKinds,
                          child: Text(l10n.projectListShowAll),
                        ),
                )
              : query.isNotEmpty
              ? EmptyStatePlaceholder(
                  scrollable: false,
                  fitIn: fitIn,
                  icon: Icons.search_off,
                  title: l10n.homeTrashNoMatchTitle(shownQuery),
                  action: _clearSearchButton(l10n, widget.onClearSearch),
                )
              : EmptyStatePlaceholder(
                  scrollable: false,
                  fitIn: fitIn,
                  icon: Icons.delete_outline,
                  title: l10n.homeTrashEmpty,
                );
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: widget.header),
              EmptyStateSliver(
                clearance: 88 + MediaQuery.paddingOf(context).bottom,
                builder: emptyFor,
              ),
            ],
          );
        }
        final loadingRow = loadingFiles ? 1 : 0;
        return ListView.builder(
          itemCount: lead + loadingRow + rows.length,
          // 画面の下の帯（ジェスチャー・3ボタン）の分も空ける。
          padding: EdgeInsets.only(
            bottom: 100 + MediaQuery.paddingOf(context).bottom,
          ),
          itemBuilder: (context, position) {
            if (position == 0) return widget.header;
            if (position < lead) {
              return ProjectsLoadFailureNotice(
                key: const Key('trashProjectsLoadFailed'),
                onRetry: service.retryLoadProjects,
                screenFocus: widget.screenFocus,
              );
            }
            if (position < lead + loadingRow) {
              return _TrashFilesLoading(text: l10n.homeTrashLoadingFiles);
            }
            final index = position - lead - loadingRow;
            final row = rows[index];
            final first = index == 0;
            final last = index == rows.length - 1;
            if (row.project != null) {
              return _projectRow(
                row.project!,
                row.kind,
                l10n,
                first: first,
                last: last,
              );
            }
            if (row.folder != null) {
              return _folderRow(row.folder!, l10n, first: first, last: last);
            }
            return _fileRow(
              row.local!,
              row.kind,
              l10n,
              first: first,
              last: last,
            );
          },
        );
      },
    );
  }
}

/// ゴミ箱の一覧の先頭に出す、控え（書き出した作品・作成した共有ファイル）を
/// 読み込み中の印。回る印にはしない：控えの読み込みは数が多いと数十秒かかり、
/// その間ずっと画面を描き直し続ける（読み込みの邪魔をし、「落ち着くまで
/// 待つ」テストも終わらなくなる）。砂時計の印と文で、まだ読んでいることを
/// 伝える。
class _TrashFilesLoading extends StatelessWidget {
  const _TrashFilesLoading({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      key: const Key('trashFilesLoading'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Icon(Icons.hourglass_top, size: 16, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reuse the Projects collection's four sort modes for exported media.
/// The source files are never renamed or modified by a view preference.
List<File> _sortExportedFiles(
  Iterable<File> files,
  ProjectSortMode mode,
  Map<File, FileStat> stats,
) {
  // The scan already orders by newest first with a deterministic path tie-break.
  final sorted = files.toList();
  if (mode == ProjectSortMode.updatedDesc) return sorted;
  final byName = nameComparator<File>((file) => file.uri.pathSegments.last);
  sorted.sort((a, b) {
    final order = switch (mode) {
      ProjectSortMode.nameAsc => byName(a, b),
      ProjectSortMode.nameDesc => byName(b, a),
      ProjectSortMode.updatedAsc => stats[a]!.modified.compareTo(
        stats[b]!.modified,
      ),
      ProjectSortMode.updatedDesc => 0,
    };
    return order == 0 ? a.path.compareTo(b.path) : order;
  });
  return sorted;
}

/// Sort the exported-work folders within their folder section as well.
/// WorkFolderService has creation dates (no separate update timestamp).
List<ProjectFolder> _sortWorkFolders(
  List<ProjectFolder> folders,
  ProjectSortMode mode,
) {
  final sorted = List<ProjectFolder>.of(folders);
  final byName = nameComparator<ProjectFolder>((folder) => folder.name);
  sorted.sort((a, b) {
    final order = switch (mode) {
      ProjectSortMode.nameAsc => byName(a, b),
      ProjectSortMode.nameDesc => byName(b, a),
      ProjectSortMode.updatedAsc => a.createdAt.compareTo(b.createdAt),
      ProjectSortMode.updatedDesc => b.createdAt.compareTo(a.createdAt),
    };
    return order == 0 ? a.id.compareTo(b.id) : order;
  });
  return sorted;
}

/// Reuse the exact Projects 16:12 grid and minimum caption allowance.
SliverGridDelegate _worksGridDelegate(
  BuildContext context,
  ProjectViewMode mode, {
  int nameLines = kCollectionTileNameLines,
}) {
  return collectionTileGridDelegate(
    context,
    mode.isDetail ? kCollectionTileLargeExtent : mode.tileExtent,
    nameLines: nameLines,
    actionBandHeight: collectionActionBandHeight(context),
  );
}

class _WorksTab extends StatefulWidget {
  const _WorksTab({
    super.key,
    required this.viewMode,
    required this.onViewModeChanged,
    required this.active,
    this.bottomClearance,
    this.searchQuery = '',
    this.onClearSearch,
    this.onCopyEntry,
    this.onFileRenamed,
  });
  final ProjectViewMode viewMode;
  final bool active;
  final double? bottomClearance;
  final ValueChanged<ProjectViewMode> onViewModeChanged;
  final String searchQuery;

  /// 検索に当たるものが無いときの「検索をやめる」（ホームの検索を閉じる）。
  final VoidCallback? onClearSearch;
  final ValueChanged<HomeClipboardEntry>? onCopyEntry;

  /// 書き出したファイルの名前を変えたとき（前の場所・新しい場所）。
  final void Function(String oldPath, String newPath)? onFileRenamed;

  @override
  State<_WorksTab> createState() => _WorksTabState();
}

class _WorksTabState extends State<_WorksTab>
    with
        WidgetsBindingObserver,
        AutomaticKeepAliveClientMixin<_WorksTab>,
        _RememberedListFilters<_WorksTab> {
  @override
  bool get wantKeepAlive => true;

  @override
  HomeList get filtersList => HomeList.works;
  @override
  HomeListFilters get filters =>
      HomeListFilters(sort: _sortMode.name, favoritesOnly: _showFavoritesOnly);
  @override
  void restoreFilters(HomeListFilters saved) {
    _sortMode = _savedSortMode(saved.sort);
    _showFavoritesOnly = saved.favoritesOnly;
  }

  static const _favoritePathsKey = 'home.works.favoritePaths.v1';
  final Set<String> _favoritePaths = {};
  bool _showFavoritesOnly = false;
  int _favoritesRevision = 0;
  ({
    ExportedFileListing listing,
    WorkFolderService folders,
    int folderRevision,
    String query,
    bool favoritesOnly,
    int favoritesRevision,
    ProjectSortMode sort,
  })?
  _viewInputs;
  late List<File> _shownFiles;
  late List<ProjectFolder> _shownFolders;
  late Set<String> _shownIds;
  late Map<File, String?> _folderByFile;
  late ({List<File> root, Map<String, List<File>> folders}) _groupedFiles;

  void _updateView(
    ExportedFileListing listing,
    WorkFolderService folders,
    String query,
  ) {
    final inputs = (
      listing: listing,
      folders: folders,
      folderRevision: folders.revision,
      query: query,
      favoritesOnly: _showFavoritesOnly,
      favoritesRevision: _favoritesRevision,
      sort: _sortMode,
    );
    if (_viewInputs == inputs) return;

    // Changing the selection or view size does not change this file listing.
    if (_viewInputs?.listing != listing ||
        _viewInputs?.folders != folders ||
        _viewInputs?.folderRevision != folders.revision) {
      _folderByFile = {
        for (final file in listing.files)
          file: folders.folderIdOf(file.uri.pathSegments.last),
      };
    }
    _viewInputs = inputs;
    _shownFiles = _sortExportedFiles(
      listing.files.where(
        (file) =>
            (!_showFavoritesOnly || _favoritePaths.contains(file.path)) &&
            (query.isEmpty || nameMatches(file.uri.pathSegments.last, query)),
      ),
      _sortMode,
      listing.stats,
    );
    final root = <File>[];
    final byFolder = <String, List<File>>{};
    for (final file in _shownFiles) {
      final id = _folderByFile[file];
      if (id == null) {
        root.add(file);
      } else {
        byFolder.putIfAbsent(id, () => []).add(file);
      }
    }
    _groupedFiles = (root: root, folders: byFolder);
    _shownFolders = _sortWorkFolders(
      folders.folders
          .where(
            (folder) =>
                byFolder.containsKey(folder.id) ||
                ((!_showFavoritesOnly || folder.isFavorite) &&
                    (query.isEmpty || nameMatches(folder.name, query))),
          )
          .toList(),
      _sortMode,
    );
    _shownIds = {
      for (final folder in _shownFolders) 'work_folder:${folder.id}',
      for (final file in root) 'work_file:${file.path}',
    };
  }

  late Future<ExportedFileListing> _future;
  @override
  ProjectSortMode _sortMode = ProjectSortMode.updatedDesc;

  Future<void> _loadFavoritePaths() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored =
          prefs.readStringList(_favoritePathsKey) ?? const <String>[];
      if (mounted && !setEquals(_favoritePaths, stored.toSet())) {
        setState(() {
          _favoritePaths
            ..clear()
            ..addAll(stored);
          _favoritesRevision++;
        });
      }
    } catch (error) {
      debugPrint('Works favorites could not be loaded: $error');
    }
  }

  /// A renamed file keeps its star, and what was copied of it follows it.
  void _fileRenamed(String from, String to) {
    widget.onFileRenamed?.call(from, to);
    _moveFavorite(from, to);
  }

  /// A renamed file keeps its star.
  Future<void> _moveFavorite(String from, String to) async {
    if (!_favoritePaths.contains(from)) return;
    await _toggleFavorite(from);
    await _toggleFavorite(to);
  }

  Future<void> _toggleFavorite(String path) async {
    // _moveFavorite awaits one toggle before the next, so this can run
    // after the tab is gone; the favourite still moves and is saved.
    void toggle() {
      if (!_favoritePaths.add(path)) _favoritePaths.remove(path);
      _favoritesRevision++;
    }

    if (mounted) {
      setState(toggle);
    } else {
      toggle();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _favoritePathsKey,
        _favoritePaths.toList()..sort(),
      );
    } catch (error) {
      debugPrint('Works favorites could not be saved: $error');
    }
  }

  @override
  void initState() {
    super.initState();
    _future = ExportEngine.listExportedFileMetadata();
    _loadFavoritePaths();
    WidgetsBinding.instance.addObserver(this);
    LocalFileTrashService.changes.addListener(_onLocalFilesChanged);
  }

  @override
  void didUpdateWidget(covariant _WorksTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active &&
        !oldWidget.active &&
        (_viewInputs != null || _loadFailed)) {
      // Recheck external file changes on return without blocking the tab.
      _reload();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    LocalFileTrashService.changes.removeListener(_onLocalFilesChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.active) _reload();
  }

  void _onLocalFilesChanged() {
    if (mounted) _reload();
  }

  bool _loadFailed = false;

  Future<List<File>> _loadFolderContents(
    WorkFolderService folders,
    String id,
  ) async {
    final exports = await ExportEngine.listExportedFiles(forceRefresh: true);
    return exports
        .where((file) => folders.folderIdOf(file.uri.pathSegments.last) == id)
        .toList();
  }

  Future<void> _reload() async {
    final request = ExportEngine.listExportedFileMetadata(forceRefresh: true);
    setState(() {
      _future = request;
    });
    try {
      await request;
    } catch (error, stackTrace) {
      AppErrorReporter.record(error, stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context)!;
    final selection = HomeCollectionSelectionScope.maybeOf(context);
    return FutureBuilder<ExportedFileListing>(
      future: _future,
      builder: (context, snapshot) {
        _loadFailed = snapshot.hasError;
        if (snapshot.hasError) {
          selection?.onVisibleIds('work', const {});
          return _WorksLoadFailure(onRetry: _reload);
        }
        if (!snapshot.hasData) {
          selection?.onVisibleIds('work', const {});
          return const Center(child: CircularProgressIndicator());
        }
        final listing = snapshot.data!;
        final query = foldName(widget.searchQuery).trim();
        final workFolders = context.watch<WorkFolderService>();
        _updateView(listing, workFolders, query);
        final files = _shownFiles;
        final folders = _shownFolders;
        final folderByFile = _folderByFile;
        selection?.onVisibleIds('work', _shownIds);
        Widget buildWork(BuildContext context, File file, bool grid) =>
            _WorkListItem(
              key: ValueKey(file.path),
              file: file,
              stat: listing.stats[file]!,
              gridTile: grid,
              compactActions: widget.viewMode.size == CollectionViewSize.small,
              isFavorite: _favoritePaths.contains(file.path),
              onToggleFavorite: () => _toggleFavorite(file.path),
              onRenamed: _fileRenamed,
              onDeleted: _reload,
              onCopy: widget.onCopyEntry == null
                  ? null
                  : () => widget.onCopyEntry!(
                      HomeClipboardEntry(
                        source: HomePasteArea.works,
                        id: file.path,
                        name: file.uri.pathSegments.last,
                      ),
                    ),
            );
        return RefreshIndicator(
          onRefresh: _reload,
          child: _FolderableList<File>(
            key: ValueKey(('works-list', widget.viewMode)),
            header: _HomeCollectionSortHeader(
              leading: _LibraryFavoritesFilter(
                chipKey: const Key('worksFavoritesOnlyFilter'),
                selected: _showFavoritesOnly,
                onSelected: (value) =>
                    setState(() => _showFavoritesOnly = value),
              ),
              sortByName: _sortByName,
              sortAscending: _sortAscending,
              onSortByNameChanged: (value) {
                _setSortByName(value);
                _reload();
              },
              onToggleDirection: () {
                _toggleSortDirection();
                _reload();
              },
            ),
            viewMode: widget.viewMode,
            gridItemBuilder: (context, file) => buildWork(context, file, true),
            emptyState: files.isEmpty && folders.isEmpty
                ? (fitIn) =>
                      _filteredLibraryEmptyState(
                        context,
                        fitIn: fitIn,
                        searchQuery: widget.searchQuery,
                        favoritesOnly: _showFavoritesOnly,
                        // 検索には当たるが、お気に入りで隠れているだけか。
                        hiddenByFavorites:
                            query.isNotEmpty &&
                            (listing.files.any(
                                  (file) => nameMatches(
                                    file.uri.pathSegments.last,
                                    query,
                                  ),
                                ) ||
                                workFolders.folders.any(
                                  (folder) => nameMatches(folder.name, query),
                                )),
                        searchHint: l10n.projectListNoMatchNameHint,
                        onClearSearch: widget.onClearSearch,
                        onShowAll: () =>
                            setState(() => _showFavoritesOnly = false),
                      ) ??
                      EmptyStatePlaceholder(
                        icon: Icons.video_library_outlined,
                        title: l10n.homeWorksEmpty,
                        hint: l10n.homeWorksEmptyHint,
                        scrollable: false,
                        fitIn: fitIn,
                      )
                : null,
            allItems: files,
            everyItem: listing.files,
            exportStats: listing.stats,
            groupedItems: _groupedFiles,
            folders: folders,
            folderIdOf: (file) => folderByFile[file],
            loadFolderContents: (id) => _loadFolderContents(workFolders, id),
            onEnterFolder: (folderId, folderName, itemsInFolder) =>
                Navigator.of(context).push(
                  adMockMaterialPageRoute(
                    builder: (_) => _WorksFolderScreen(
                      folderId: folderId,
                      folderName: folderName,
                      viewMode: widget.viewMode,
                      initialSortMode: _sortMode,
                      onSortModeChanged: _chooseSort,
                      searchQuery: nameMatches(folderName, query)
                          ? ''
                          : widget.searchQuery,
                      favoritesOnly:
                          _showFavoritesOnly &&
                          !workFolders.folders.any(
                            (folder) =>
                                folder.id == folderId && folder.isFavorite,
                          ),
                      favoritePaths: _favoritePaths,
                      onToggleFavorite: _toggleFavorite,
                      onFileRenamed: _fileRenamed,
                      onViewModeChanged: widget.onViewModeChanged,
                      onDeleted: _reload,
                      listing: listing,
                      onCopyEntry: widget.onCopyEntry,
                    ),
                  ),
                ),
            onToggleFolderFavorite: (folder) =>
                workFolders.toggleFolderFavorite(folder.id),
            onRenameFolder: (id, name) => workFolders.renameFolder(id, name),
            onDeleteFolder: (id) async {
              final folder = workFolders.folders
                  .where((f) => f.id == id)
                  .firstOrNull;
              if (folder == null) return;
              final messenger = ScaffoldMessenger.of(context);
              final projects = context.read<ProjectService>();
              final l10n = AppLocalizations.of(context)!;
              final members = await _loadFolderContents(workFolders, id);
              final entry = await LocalFileTrashService.moveWorkFolder(
                folderName: folder.name,
                files: members,
                saveFolderRemoval: () => workFolders.deleteFolder(id),
                folder: folder,
              );
              StorageInfoService().invalidate();
              // 作品のフォルダと同じく、フォルダの名前で知らせて戻せる。
              showMovedToTrashSnackBar(
                messenger,
                l10n,
                projects,
                const [],
                files: [entry],
                workFolders: workFolders,
              );
            },
            onSetFolderThumbnail: (id, {required mode, sourceId, imagePath}) =>
                workFolders.setFolderThumbnail(
                  id,
                  mode: mode,
                  sourceId: sourceId,
                  imagePath: imagePath,
                ),
            onCopyFolder: widget.onCopyEntry == null
                ? null
                : (folder) => widget.onCopyEntry!(
                    HomeClipboardEntry(
                      source: HomePasteArea.works,
                      id: folder.id,
                      name: folder.name,
                      isFolder: true,
                    ),
                  ),
            reserveForFloatingActions: true,
            bottomClearance: widget.bottomClearance,
            itemBuilder: (context, file) => buildWork(context, file, false),
          ),
        );
      },
      // ほかのタブにいる間も作ったまま残すので（開き直しで読み直さない）、
      // 見えない間は中の部品にフォーカスを渡さない（Tabが見えないページの
      // カードに止まり、見せようとして例外になった）。
    ).focusableOnlyWhen(widget.active);
  }
}

class _WorksLoadFailure extends StatelessWidget {
  const _WorksLoadFailure({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // ほかのタブ（プロジェクト・共有・ゴミ箱）と同じ、一覧の上の知らせと
    // 「再試行」。以前は中央の大きな印と塗りのボタンで、同じ「読めなかった」
    // がタブによって違う見た目だった（韓国語の文も語の途中で折れた）。
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        ProjectsLoadFailureNotice(
          message: l10n.homeWorksLoadFailed,
          onRetry: onRetry,
        ),
      ],
    );
  }
}

/// 作品一覧タブのフォルダ内表示。
class _WorksFolderScreen extends StatefulWidget {
  final String folderId;
  final ExportedFileListing listing;
  final String folderName;
  final VoidCallback onDeleted;
  final ValueChanged<HomeClipboardEntry>? onCopyEntry;
  final ProjectViewMode viewMode;
  final ProjectSortMode initialSortMode;

  /// フォルダの中で選んだ並び順（作品一覧の並び順にする。プロジェクトの
  /// フォルダと同じく、フォルダの中と外で同じ並び順）。
  final ValueChanged<ProjectSortMode> onSortModeChanged;
  final ValueChanged<ProjectViewMode> onViewModeChanged;
  final String searchQuery;
  final bool favoritesOnly;
  final Set<String> favoritePaths;
  final ValueChanged<String> onToggleFavorite;
  final void Function(String from, String to)? onFileRenamed;
  const _WorksFolderScreen({
    required this.folderId,
    required this.listing,
    required this.folderName,
    required this.viewMode,
    required this.initialSortMode,
    required this.onSortModeChanged,
    required this.searchQuery,
    required this.favoritesOnly,
    required this.favoritePaths,
    required this.onToggleFavorite,
    required this.onViewModeChanged,
    required this.onDeleted,
    this.onCopyEntry,
    this.onFileRenamed,
  });

  @override
  State<_WorksFolderScreen> createState() => _WorksFolderScreenState();
}

class _WorksFolderScreenState extends State<_WorksFolderScreen> {
  late Future<ExportedFileListing> _future;
  late ProjectViewMode _viewMode;
  late ProjectSortMode _sortMode;

  // 作品一覧のタブから引き継いだ検索・「お気に入りだけ」。中身を全部隠した
  // ときの「検索をやめる」「すべて表示」は、このフォルダの中だけで外す。
  late String _searchQuery = widget.searchQuery;
  late bool _favoritesOnly = widget.favoritesOnly;

  @override
  void initState() {
    super.initState();
    _viewMode = widget.viewMode;
    _sortMode = widget.initialSortMode;
    _future = ExportEngine.listExportedFileMetadata(forceRefresh: true);
  }

  bool get _sortByName =>
      _sortMode == ProjectSortMode.nameAsc ||
      _sortMode == ProjectSortMode.nameDesc;
  bool get _sortAscending =>
      _sortMode == ProjectSortMode.nameAsc ||
      _sortMode == ProjectSortMode.updatedAsc;
  void _setSortByName(bool byName) => _chooseSort(
    byName
        ? (_sortAscending ? ProjectSortMode.nameAsc : ProjectSortMode.nameDesc)
        : (_sortAscending
              ? ProjectSortMode.updatedAsc
              : ProjectSortMode.updatedDesc),
  );
  void _toggleSortDirection() => _chooseSort(switch (_sortMode) {
    ProjectSortMode.nameAsc => ProjectSortMode.nameDesc,
    ProjectSortMode.nameDesc => ProjectSortMode.nameAsc,
    ProjectSortMode.updatedAsc => ProjectSortMode.updatedDesc,
    ProjectSortMode.updatedDesc => ProjectSortMode.updatedAsc,
  });

  // 作品一覧の並び順にする（覚えて、戻ったときもその並びで出す）。
  void _chooseSort(ProjectSortMode mode) {
    setState(() => _sortMode = mode);
    widget.onSortModeChanged(mode);
  }

  void _selectViewMode(ProjectViewMode mode) {
    setState(() => _viewMode = mode);
    widget.onViewModeChanged(mode);
  }

  Future<void> _reload() async {
    setState(() {
      _future = ExportEngine.listExportedFileMetadata(forceRefresh: true);
    });
    try {
      await _future;
    } catch (error, stackTrace) {
      AppErrorReporter.record(error, stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final workFolders = context.watch<WorkFolderService>();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.folderName),
        actions: [
          ProjectViewModeMenu(
            key: const Key('worksFolderViewModeMenu'),
            value: _viewMode,
            onChanged: _selectViewMode,
          ),
        ],
      ),
      body: Column(
        children: [
          _HomeCollectionSortHeader(
            leading: _LibraryFavoritesFilter(
              chipKey: const Key('worksFolderFavoritesOnlyFilter'),
              selected: _favoritesOnly,
              onSelected: (value) => setState(() => _favoritesOnly = value),
            ),
            sortByName: _sortByName,
            sortAscending: _sortAscending,
            onSortByNameChanged: _setSortByName,
            onToggleDirection: _toggleSortDirection,
          ),
          Expanded(
            child: FutureBuilder<ExportedFileListing>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _WorksLoadFailure(onRetry: _reload);
                }
                final listing = snapshot.data ?? widget.listing;
                final query = foldName(_searchQuery).trim();
                final inFolder = listing.files
                    .where(
                      (f) =>
                          workFolders.folderIdOf(f.uri.pathSegments.last) ==
                          widget.folderId,
                    )
                    .toList();
                final items = _sortExportedFiles(
                  inFolder.where(
                    (f) =>
                        (!_favoritesOnly ||
                            widget.favoritePaths.contains(f.path)) &&
                        (query.isEmpty ||
                            nameMatches(f.uri.pathSegments.last, query)),
                  ),
                  _sortMode,
                  listing.stats,
                );
                if (items.isEmpty) {
                  // 中身があるのに絞り込みで全部隠れたときは、タブと同じ文と
                  // 外すボタン（以前は「このフォルダには書き出した作品が
                  // ありません」と言い、外す道が無かった）。
                  return (inFolder.isEmpty
                          ? null
                          : _filteredLibraryEmptyState(
                              context,
                              searchQuery: _searchQuery,
                              favoritesOnly: _favoritesOnly,
                              hiddenByFavorites:
                                  query.isNotEmpty &&
                                  inFolder.any(
                                    (f) => nameMatches(
                                      f.uri.pathSegments.last,
                                      query,
                                    ),
                                  ),
                              inFolder: true,
                              scrollable: true,
                              onClearSearch: () =>
                                  setState(() => _searchQuery = ''),
                              onShowAll: () =>
                                  setState(() => _favoritesOnly = false),
                            )) ??
                      EmptyStatePlaceholder(
                        icon: Icons.folder_open_outlined,
                        title: l10n.homeWorkFolderEmpty,
                      );
                }
                Widget item(BuildContext context, int index, bool grid) {
                  final file = items[index];
                  return _WorkListItem(
                    key: ValueKey(file.path),
                    file: file,
                    stat: listing.stats[file]!,
                    gridTile: grid,
                    compactActions: _viewMode.size == CollectionViewSize.small,
                    isFavorite: widget.favoritePaths.contains(file.path),
                    // お気に入りは作品一覧のタブが持つので、この画面も
                    // 描き直す（以前は星を押しても、画面を開き直すまで
                    // 星の色も「お気に入りだけ」の絞り込みも変わらなかった）。
                    onToggleFavorite: () {
                      widget.onToggleFavorite(file.path);
                      setState(() {});
                    },
                    onRenamed: widget.onFileRenamed,
                    onCopy: widget.onCopyEntry == null
                        ? null
                        : () => widget.onCopyEntry!(
                            HomeClipboardEntry(
                              source: HomePasteArea.works,
                              id: file.path,
                              name: file.uri.pathSegments.last,
                            ),
                          ),
                    onDeleted: () {
                      _reload();
                      widget.onDeleted();
                    },
                  );
                }

                if (!_viewMode.isDetail) {
                  return GridView.builder(
                    key: ValueKey(('works-folder-grid', _viewMode)),
                    padding: const EdgeInsets.all(8),
                    gridDelegate: _worksGridDelegate(
                      context,
                      _viewMode,
                      nameLines: ExportedWorkCard.gridNameLines,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) => item(context, index, true),
                  );
                }
                return ListView.builder(
                  key: const ValueKey('works-folder-detail'),
                  itemCount: items.length,
                  itemBuilder: (context, index) => item(context, index, false),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkListItem extends StatefulWidget {
  final File file;
  final FileStat stat;
  final VoidCallback onDeleted;
  final VoidCallback? onCopy;
  final bool gridTile;
  final bool compactActions;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;

  /// The file was renamed (its favourite moves with it).
  final void Function(String from, String to)? onRenamed;
  const _WorkListItem({
    super.key,
    required this.file,
    required this.stat,
    required this.onDeleted,
    this.onCopy,
    this.gridTile = false,
    this.compactActions = false,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.onRenamed,
  });

  @override
  State<_WorkListItem> createState() => _WorkListItemState();
}

class _WorkListItemState extends State<_WorkListItem> {
  File get file => widget.file;
  bool _sharing = false;
  Object? _shareError;
  Future<Map<String, dynamic>>? _coverSetting;

  @override
  void initState() {
    super.initState();
    _coverSetting = ExportedWorkCoverStore.ensureCached(widget.file);
  }

  @override
  void didUpdateWidget(covariant _WorkListItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.path != widget.file.path) {
      _coverSetting = ExportedWorkCoverStore.ensureCached(widget.file);
    }
  }

  void _refreshCover() {
    if (mounted) {
      setState(() {
        _coverSetting = ExportedWorkCoverStore.ensureCached(widget.file);
      });
    }
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() {
      _sharing = true;
      _shareError = null;
    });
    try {
      await ExportShareService.share(file, origin: exportShareOrigin(context));
    } catch (error, stackTrace) {
      AppErrorReporter.record(error, stackTrace);
      if (mounted) setState(() => _shareError = error);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  bool isOriginalImageFile(File f) => const {
    'png',
    'jpg',
    'jpeg',
    'gif',
    'bmp',
    'webp',
  }.contains(f.path.split('.').last.toLowerCase());

  String get _extension => file.path.split('.').last.toLowerCase();

  IconData get _icon {
    switch (_extension) {
      case 'gif':
        return Icons.gif_box_outlined;
      case 'png':
      case 'jpg':
      case 'jpeg':
        return Icons.image_outlined;
      case 'webm':
        return Icons.movie_filter_outlined;
      default:
        return Icons.movie_outlined;
    }
  }

  String _formatSize(int bytes) =>
      _homeFileSizeLabel(AppLocalizations.of(context)!, bytes);

  @override
  Widget build(BuildContext context) {
    final stat = widget.stat;
    final l10n = AppLocalizations.of(context)!;
    return FutureBuilder<Map<String, dynamic>>(
      future: _coverSetting,
      builder: (context, cover) {
        final setting = cover.data ?? const <String, dynamic>{};
        final path = setting['imagePath'];
        return ExportedWorkCard(
          gridTile: widget.gridTile,
          compactActions: widget.compactActions,
          selectionId: 'work_file:${file.path}',
          isFavorite: widget.isFavorite,
          onToggleFavorite: widget.onToggleFavorite,
          thumbnailPath: path is String && path.isNotEmpty ? path : null,
          // Avoid decoding the original video twice while its compact cover
          // is generated in the queued cache service.
          originalMediaPath:
              const {
                'mp4',
                'm4v',
                'mov',
                'webm',
                'mkv',
                'avi',
                '3gp',
              }.contains(file.path.split('.').last.toLowerCase())
              ? null
              : file.path,
          thumbnailHidden: setting['mode'] == 'none',
          onChangeThumbnail: () => showExportedWorkThumbnailDialog(
            context,
            file: file,
            onApplied: _refreshCover,
          ),
          name: file.path.split(RegExp(r'[\\/]')).last,
          metadata: l10n.homeExportedWorkMetadata(
            stat.modified,
            _formatSize(stat.size),
          ),
          icon: _icon,
          moveLabel: l10n.folderMoveToTitle,
          shareLabel: l10n.homeShareOpenWith,
          deleteLabel: l10n.homeMoveToTrash,
          onOpen: _sharing ? null : () => _openPreview(context),
          onMove: () => _showMoveToFolderSheet(context),
          onRename: _sharing ? null : () => _rename(context),
          onCopy: widget.onCopy,
          onShare: _sharing ? null : _share,
          // 作品一覧から直接広場へ投稿できる（動画は選ばれた状態で開く）。
          onPost: _sharing || !isCommunityPostVideo(file)
              ? null
              : () => Navigator.of(context).push<String>(
                  adMockMaterialPageRoute<String>(
                    builder: (_) =>
                        CommunityPostScreen(initialVideoPath: file.path),
                  ),
                ),
          onDelete: _sharing ? null : () => _confirmDelete(context),
          shareBusy: _sharing,
          shareError: _shareError == null
              ? null
              : exportShareFailureText(l10n, _shareError!),
        );
      },
    );
  }

  /// Renames the exported file (the owner's choice, 2026-11-27: only its
  /// folder could be changed). The extension stays; its folder, thumbnail
  /// setting and favourite go with it.
  Future<void> _rename(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final folders = context.read<WorkFolderService>();
    final name = file.uri.pathSegments.last;
    final dot = name.lastIndexOf('.');
    final stem = dot > 0 ? name.substring(0, dot) : name;
    final extension = dot > 0 ? name.substring(dot) : '';
    await showDialog<void>(
      context: context,
      builder: (_) => NameEntryDialog(
        title: l10n.commonRename,
        confirmLabel: l10n.commonChange,
        cancelLabel: l10n.commonCancel,
        initialName: stem,
        failureText: (error) => error is _ShareNameTaken
            ? l10n.homeWorkFileNameTaken
            : l10n.homeShareFileRenameFailed,
        onSubmit: (value) async {
          final newStem = value.replaceAll(RegExp(r'[\\/]'), '_');
          if (newStem == stem) return;
          if (newStem == '.' || newStem == '..') {
            throw FileSystemException('Invalid file name', newStem);
          }
          final target = File(
            '${file.parent.path}${Platform.pathSeparator}$newStem$extension',
          );
          if (await target.exists()) throw const _ShareNameTaken();
          final from = file.path;
          final renamed = await file.rename(target.path);
          await ExportedWorkCoverStore.renamed(from, renamed.path);
          await folders.renameFile(from, renamed.path);
          ExportStorage.invalidate();
          widget.onRenamed?.call(from, renamed.path);
          widget.onDeleted();
        },
      ),
    );
  }

  void _showMoveToFolderSheet(BuildContext context) {
    final service = context.read<WorkFolderService>();
    final fileName = file.path.split(RegExp(r'[\\/]')).last;
    showModalBottomSheet(
      context: context,
      builder: (_) => WorkFolderMoveSheet(
        filename: fileName,
        folders: service.folders,
        onMove: (folderId) => service.moveFileToFolder(fileName, folderId),
      ),
    );
  }

  void _openPreview(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        constraints: const BoxConstraints(maxWidth: 720),
        child: _WorkPreview(file: file),
      ),
    );
  }

  /// 作品・フォルダと同じ確認（名前を出し、「ゴミ箱へ移動」は差し色。移せなかった
  /// ときはダイアログの中に理由を出し、開いたまま）。以前は名前が無く、
  /// 「移動」が危険な操作の赤だった。
  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    // 移したら作品と同じく知らせ、その場で戻せるようにする（以前は何も
    // 出なかった）。カードは移すと一覧から消えるので、出し先は先に取る。
    final messenger = ScaffoldMessenger.of(context);
    final projects = context.read<ProjectService>();
    final workFolders = context.read<WorkFolderService>();
    final moved = await showDialog<bool>(
      context: context,
      builder: (_) => ProjectTrashDialog(
        title: l10n.homeMoveToTrash,
        message: l10n.homeMoveToTrashConfirm(1),
        confirmLabel: l10n.homeMoveToTrash,
        itemNames: [file.path.split(RegExp(r'[\\/]')).last],
        onApply: () async {
          final LocalTrashedFile entry;
          try {
            entry = await LocalFileTrashService.move(
              file,
              LocalTrashKind.exportedWork,
            );
          } catch (error, stackTrace) {
            AppErrorReporter.record(error, stackTrace);
            rethrow;
          }
          StorageInfoService().invalidate();
          showMovedToTrashSnackBar(
            messenger,
            l10n,
            projects,
            const [],
            files: [entry],
            workFolders: workFolders,
          );
        },
      ),
    );
    if (moved == true && mounted) widget.onDeleted();
  }
}

/// アプリ内プレビュー：MP4/WebMはVideoPlayerController（timeline_screen.dart
/// で既に実績のある仕組み）、GIF/PNG/JPEGはFlutter標準のImage/FileImage（アニメーション
/// GIFを自動再生する）を用いる。いずれも新規ネイティブ依存なし。
class _WorkPreview extends StatefulWidget {
  final File file;
  const _WorkPreview({required this.file});

  @override
  State<_WorkPreview> createState() => _WorkPreviewState();
}

class _WorkPreviewState extends State<_WorkPreview> {
  VideoPlayerController? _controller;
  bool _isImage = false;
  bool _failed = false;
  bool _sharing = false;
  Object? _shareError;
  FileImage? _imageProvider;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;
  double? _imageAspectRatio;
  bool _imageDimensionsResolved = false;

  Future<void> _share() async {
    if (_sharing) return;
    setState(() {
      _sharing = true;
      _shareError = null;
    });
    try {
      await ExportShareService.share(
        widget.file,
        origin: exportShareOrigin(context),
      );
    } catch (error, stackTrace) {
      AppErrorReporter.record(error, stackTrace);
      if (mounted) setState(() => _shareError = error);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  void initState() {
    super.initState();
    final path = widget.file.path.toLowerCase();
    _isImage = ['.gif', '.png', '.jpg', '.jpeg'].any(path.endsWith);
    if (_isImage) {
      _imageProvider = FileImage(widget.file);
    } else {
      _controller = VideoPlayerController.file(widget.file)
        ..initialize()
            .then((_) {
              if (!mounted) return;
              setState(() {});
              _controller?.play();
              _controller?.setLooping(true);
            })
            .catchError((_) {
              if (mounted) setState(() => _failed = true);
            });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isImage || _imageDimensionsResolved || _imageListener != null) return;
    // Share the Image widget's cached stream and release our first-frame clone.
    _imageStream = _imageProvider!.resolve(
      createLocalImageConfiguration(context),
    );
    _imageListener = ImageStreamListener(
      (info, synchronousCall) {
        final ratio = info.image.width / info.image.height;
        info.dispose();
        _imageDimensionsResolved = true;
        _stopImageSizeListener();
        if (!mounted) return;
        if (synchronousCall) {
          _imageAspectRatio = ratio;
        } else {
          setState(() => _imageAspectRatio = ratio);
        }
      },
      onError: (error, stackTrace) {
        _imageDimensionsResolved = true;
        _stopImageSizeListener();
      },
    );
    _imageStream!.addListener(_imageListener!);
  }

  void _stopImageSizeListener() {
    final stream = _imageStream;
    final listener = _imageListener;
    _imageStream = null;
    _imageListener = null;
    if (stream != null && listener != null) stream.removeListener(listener);
  }

  @override
  void dispose() {
    _stopImageSizeListener();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    Widget content;
    if (_isImage) {
      content = Image(
        image: _imageProvider!,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Center(
          child: Text(l10n.homePreviewFailed, textAlign: TextAlign.center),
        ),
      );
    } else if (_failed) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l10n.homePreviewFailed, textAlign: TextAlign.center),
        ),
      );
    } else if (_controller != null && _controller!.value.isInitialized) {
      content = Center(
        child: AspectRatio(
          aspectRatio: _controller!.value.aspectRatio,
          child: GestureDetector(
            onTap: () => setState(() {
              _controller!.value.isPlaying
                  ? _controller!.pause()
                  : _controller!.play();
            }),
            child: VideoPlayer(_controller!),
          ),
        ),
      );
    } else {
      content = const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: SizedBox(
            width: 32,
            height: 32,
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }
    return ExportedWorkPreviewLayout(
      content: content,
      fileName: widget.file.uri.pathSegments.last,
      contentAspectRatio: _isImage
          ? _imageAspectRatio ?? 16 / 9
          : _controller?.value.isInitialized == true
          ? _controller!.value.aspectRatio
          : 16 / 9,
      shareLabel: l10n.homeShareOpenWith,
      closeLabel: l10n.commonClose,
      onShare: _sharing ? null : _share,
      shareBusy: _sharing,
      shareError: _shareError == null
          ? null
          : exportShareFailureText(l10n, _shareError!),
      onClose: () => Navigator.pop(context),
    );
  }
}

/// ホームの「プロジェクト」の一覧の表示を覚える保存キー。
const String homeProjectViewModeKey = 'home.projectViewMode.v1';

/// [prefs]に保存したホームの「プロジェクト」の一覧の表示（無い・読めなければnull）。
/// 起動画面の先読みも、一覧と同じキーをこれで読む。
String? savedHomeProjectViewMode(SharedPreferences prefs) =>
    prefs.readString(homeProjectViewModeKey);

/// ホームの「プロジェクト」の一覧の表示：保存した[saved]、無い・読めない
/// ときは画面の幅[width]で決まる表示（ホームが開いたときと同じ決め方）。
ProjectViewMode homeProjectViewModeFor(String? saved, double width) {
  for (final mode in ProjectViewMode.values) {
    if (mode.name == saved) return mode;
  }
  return switch (tileScreenClassForWidth(width)) {
    TileScreenClass.phone => ProjectViewMode.small,
    TileScreenClass.tablet => ProjectViewMode.medium,
    TileScreenClass.desktop => ProjectViewMode.large,
  };
}

/// 共有のタブのカード・行が作品のサムネイルを読む幅（`Image.file`の
/// `cacheWidth`。保存されたサムネイルはこれより小さいので、その大きさのまま）。
const int kSharedCoverCacheWidth = 320;

/// ホームの一覧の表示：サムネイルのタイルか詳細（行）か、と大きさ（大・中・
/// 小）の組み合わせ。保存は名前で、`detail`は以前からの詳細（中）。
enum ProjectViewMode {
  large,
  medium,
  small,
  detail,
  detailLarge,
  detailSmall;

  /// 詳細（行）の表示か。
  bool get isDetail =>
      this == detail || this == detailLarge || this == detailSmall;

  /// 表示形式によらない大きさ。
  CollectionViewSize get size => switch (this) {
    large || detailLarge => CollectionViewSize.large,
    medium || detail => CollectionViewSize.medium,
    small || detailSmall => CollectionViewSize.small,
  };

  static ProjectViewMode of({
    required bool detail,
    required CollectionViewSize size,
  }) => switch ((detail, size)) {
    (false, CollectionViewSize.large) => ProjectViewMode.large,
    (false, CollectionViewSize.medium) => ProjectViewMode.medium,
    (false, CollectionViewSize.small) => ProjectViewMode.small,
    (true, CollectionViewSize.large) => ProjectViewMode.detailLarge,
    (true, CollectionViewSize.medium) => ProjectViewMode.detail,
    (true, CollectionViewSize.small) => ProjectViewMode.detailSmall,
  };

  /// タイルのカードの基準の幅（[collectionTileGridDelegate]）。詳細の
  /// 表示では使わない。
  double get tileExtent => size.tileExtent;
}

enum ProjectSortMode { nameAsc, nameDesc, updatedAsc, updatedDesc }

// 戻したことを知らせる（以前は一覧から黙って消え、戻ったのか分からなかった）。
// 「元に戻す」で、戻した物をまたゴミ箱へ移す（ゴミ箱へ移したときの知らせと
// 同じ。戻すときに確かめを出さない代わり、所有者の判断 2026-11-30）。
void _announceRestoredFromTrash(
  BuildContext context,
  List<_RestoredFromTrash> items,
  String? countMessage, [
  String? name,
]) {
  if (items.isEmpty) return;
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final ps = context.read<ProjectService>();
  final ws = context.read<WorkFolderService>();
  final label = name ?? '';
  messenger.showSnackBar(
    SnackBar(
      key: const ValueKey('homeRestoredFromTrashNotice'),
      persist: false,
      content: countMessage != null
          ? countText(countMessage)
          : copyNameText(
              l10n.homeRestoredFromTrashSnackbar(label),
              name: label,
            ),
      action: SnackBarAction(
        key: const ValueKey('homeRestoredFromTrashUndo'),
        label: l10n.homeUndoAction,
        onPressed: () =>
            _moveRestoredBackToTrash(items, ps, ws, messenger, l10n),
      ),
    ),
  );
}

Future<void> _moveRestoredBackToTrash(
  List<_RestoredFromTrash> items,
  ProjectService ps,
  WorkFolderService ws,
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
) async {
  try {
    for (final item in items) {
      await _returnRestoredToTrash(item, ps, ws);
    }
  } catch (error, stackTrace) {
    AppErrorReporter.record(error, stackTrace);
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.homeTrashOperationFailed)),
    );
  }
}

/// ゴミ箱から戻した[item]を、またゴミ箱へ移す（戻した知らせの「元に戻す」と、
/// ゴミ箱から戻した貼り付けの取り消し）。もう無ければ何もせずfalse。
Future<bool> _returnRestoredToTrash(
  _RestoredFromTrash item,
  ProjectService ps,
  WorkFolderService ws,
) async {
  switch (item) {
    case _RestoredProject(:final id):
      if (!ps.projects.any((p) => p.id == id)) return false;
      await ps.deleteProject(id);
    case _RestoredFolder(:final id, :final shared):
      if (await ps.moveFolderToTrash(id, shared: shared) == null) return false;
    case _RestoredLocal(:final entry, :final folderId) when entry.isFolder:
      final present = <File>[
        for (final name in entry.fileNames)
          if (await File('${entry.originalPath}/$name').exists())
            File('${entry.originalPath}/$name'),
      ];
      // 戻ったフォルダ（分かっていればそのフォルダ。空のフォルダも移す）。
      final id =
          folderId ??
          (present.isEmpty
              ? null
              : ws.folderIdOf(present.first.uri.pathSegments.last));
      final folder = ws.folders.where((f) => f.id == id).firstOrNull;
      if (present.isEmpty && folder == null) return false;
      await LocalFileTrashService.moveWorkFolder(
        folderName: folder?.name ?? entry.fileName,
        files: present,
        saveFolderRemoval: folder == null
            ? null
            : () => ws.deleteFolder(folder.id),
        folder: folder,
      );
    case _RestoredLocal(:final entry):
      final file = File(entry.originalPath);
      if (!await file.exists()) return false;
      await LocalFileTrashService.move(file, entry.kind);
      if (entry.kind == LocalTrashKind.outgoingShare) {
        await ps.refreshOutgoingShares();
      }
  }
  StorageInfoService().invalidate();
  return true;
}

/// ゴミ箱から戻した1つ（戻した後の知らせの「元に戻す」・貼り付けの取り消しで、
/// またゴミ箱へ移す）。
sealed class _RestoredFromTrash {
  const _RestoredFromTrash();
  const factory _RestoredFromTrash.project(String id) = _RestoredProject;
  const factory _RestoredFromTrash.folder(String id, {required bool shared}) =
      _RestoredFolder;
  const factory _RestoredFromTrash.local(
    LocalTrashedFile entry, {
    String? folderId,
  }) = _RestoredLocal;
}

class _RestoredProject extends _RestoredFromTrash {
  const _RestoredProject(this.id);
  final String id;
}

class _RestoredFolder extends _RestoredFromTrash {
  const _RestoredFolder(this.id, {required this.shared});
  final String id;
  final bool shared;
}

class _RestoredLocal extends _RestoredFromTrash {
  const _RestoredLocal(this.entry, {this.folderId});
  final LocalTrashedFile entry;

  /// 書き出したファイルのフォルダを戻したときの、戻ったフォルダのID（分かる
  /// とき。空のフォルダは中のファイルから分からない）。
  final String? folderId;
}
