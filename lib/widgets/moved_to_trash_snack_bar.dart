import 'dart:io';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/local_file_trash_service.dart';
import '../services/project_service.dart';
import '../services/storage_info_service.dart';
import '../services/work_folder_service.dart';
import '../utils/app_error_reporter.dart';
import 'app_toast_messenger.dart';
import 'copy_name_text.dart';
import 'keep_together_text.dart' show messageText;
import 'project_trash_dialog.dart' show showProjectActionFailure;

/// 1回のゴミ箱への移動で移したもの（「元に戻す」で戻すもの）。
class _TrashMove {
  _TrashMove({
    required this.projectIds,
    required this.folderIds,
    this.files = const [],
    this.workFolders,
    _RestoreMark? mark,
  }) : _mark = mark ?? _RestoreMark();

  final List<String> projectIds;
  final List<String> folderIds;

  /// 作品一覧・共有の、書き出したファイル・そのフォルダ・作成した共有
  /// ファイル（[LocalFileTrashService]のゴミ箱）。
  final List<LocalTrashedFile> files;

  /// 書き出したファイルのフォルダを戻す先（[files]にフォルダがあるとき）。
  final WorkFolderService? workFolders;
  final _RestoreMark _mark;

  /// 戻し始めた（同じものを二度戻さない。取り下げた前の知らせが薄くなって
  /// いる途中にその「元に戻す」を押したときも、新しい知らせで二度戻さない）。
  /// [narrowedTo]で絞った写しとも同じ印を使う。
  bool get restoring => _mark.started;
  set restoring(bool value) => _mark.started = value;

  int get count => projectIds.length + folderIds.length + files.length;

  /// この移動のうち、[projectIds]・[folderIds]・[files]だけを戻すもの。
  _TrashMove narrowedTo(
    List<String> projectIds,
    List<String> folderIds,
    List<LocalTrashedFile> files,
  ) => _TrashMove(
    projectIds: projectIds,
    folderIds: folderIds,
    files: files,
    workFolders: workFolders,
    mark: _mark,
  );
}

class _RestoreMark {
  bool started = false;
}

/// ホームの取り消し（Ctrl+Z）で戻せる操作（ゴミ箱へ移す・貼り付け）の順番を
/// 配る。後の操作ほど大きい。ホームは、最後の貼り付けと最後にゴミ箱へ移した
/// ものの新しい方から戻す。
int nextHomeUndoSerial() => ++_homeUndoSerial;
int _homeUndoSerial = 0;

/// [undoLastTrashMove]で戻せる、最後にゴミ箱へ移したことを伝えた知らせの
/// 順番（[nextHomeUndoSerial]）。無ければnull。
int? lastTrashMoveSerial(ScaffoldMessengerState messenger) =>
    _lastTrashNotice[messenger]?.serial;

/// ゴミ箱へ移した知らせの印（取り下げるときに、他の機能の知らせと
/// 見分ける）。知らせごとに別のキーになる。
class _MovedToTrashNoticeKey extends UniqueKey {
  _MovedToTrashNoticeKey(this.moves);

  /// この知らせの「元に戻す」で戻すもの（移した順）。
  final List<_TrashMove> moves;

  /// 移した順番（[nextHomeUndoSerial]）。
  final int serial = nextHomeUndoSerial();

  final _TrashNoticeState state = _TrashNoticeState();
}

/// [_MovedToTrashNoticeKey]の知らせの今の様子（キーは変えられないので別に
/// 持つ）。
class _TrashNoticeState {
  /// 閉じた・取り下げた・「元に戻す」が押された（次の移動に合わせない）。
  bool settled = false;

  // 素の[ScaffoldMessenger]（部品だけのテスト）で取り下げるときに使う。
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? controller;
  bool visible = false;
  bool withdrawn = false;
}

/// 出し先ごとの、まだ「元に戻す」を押せるゴミ箱の知らせ。
final Expando<_MovedToTrashNoticeKey> _openTrashNotice =
    Expando<_MovedToTrashNoticeKey>('movedToTrashNotice');

/// 出し先ごとの、最後にゴミ箱へ移したことを伝えた知らせ（知らせが消えた
/// 後も、[undoLastTrashMove]で戻すために覚えておく）。
final Expando<_MovedToTrashNoticeKey> _lastTrashNotice =
    Expando<_MovedToTrashNoticeKey>('lastTrashNotice');

/// 作品をゴミ箱へ移したことを伝え、その場で戻せるSnackBarを出す。
///
/// 前にゴミ箱へ移した知らせがまだ出ている・順番を待っている（「元に
/// 戻す」をまだ押していない）間に続けて移したときは、前の知らせを取り下げ、
/// 新しい知らせで両方の件数を伝え、その「元に戻す」で両方を戻す（前に
/// 移したものは、いまもゴミ箱にあるものだけを1回ずつ数える。以前は
/// 前の知らせを隠して出したので、続けて移すと前に移したものの「元に戻す」が
/// 消えた）。取り下げるのはゴミ箱の知らせだけ。出ている他の機能の知らせ
/// （コピー・失敗の知らせ等）は、アプリの出し先が新しい知らせへすぐ入れ
/// 替える（所有者の判断、2026-12-02。`AppToastMessenger`）。
///
/// 操作ボタンの付いたSnackBarは、既定では時間が来ても消えない
/// （[SnackBar.persist]の既定値が「操作ボタンがあるか」）。消えないと、
/// 次の画面へ移っても下のツールバーに重なり続け、素のメッセンジャーでは
/// 後から出すSnackBarもその後ろで待ち続けて表示されないので、時間で消す。
void showMovedToTrashSnackBar(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  ProjectService service,
  List<String> projectIds, {
  List<String> folderIds = const [],
  List<LocalTrashedFile> files = const [],
  WorkFolderService? workFolders,
}) {
  if (projectIds.isEmpty && folderIds.isEmpty && files.isEmpty) return;
  // フォルダを1つだけ移したときは、件数ではなくそのフォルダの名前で伝える
  // （[showFolderMovedToTrashSnackBar]と同じ。以前はメニューからも選んで
  // 移したときも「1件をゴミ箱へ移動しました」だった）。書き出したファイルの
  // フォルダも同じ。
  final single = projectIds.isEmpty && folderIds.length == 1 && files.isEmpty
      ? service.trashedFolders
            .where((t) => t.folder.id == folderIds.single)
            .firstOrNull
            ?.folder
            .name
      : projectIds.isEmpty &&
            folderIds.isEmpty &&
            files.length == 1 &&
            files.single.isFolder
      ? files.single.folderName
      : null;
  _showTrashNotice(
    messenger,
    l10n,
    service,
    _TrashMove(
      projectIds: [...projectIds],
      folderIds: [...folderIds],
      files: [...files],
      workFolders: workFolders,
    ),
    folderName: single,
  );
}

/// フォルダを中身ごとゴミ箱へ移したことを伝え、その場で戻せるSnackBarを出す
/// （続けて移したときは[showMovedToTrashSnackBar]と同じく1つの知らせに
/// まとめる）。
void showFolderMovedToTrashSnackBar(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  ProjectService service,
  ProjectFolder folder,
) {
  _showTrashNotice(
    messenger,
    l10n,
    service,
    _TrashMove(projectIds: const [], folderIds: [folder.id]),
    folderName: folder.name,
  );
}

void _showTrashNotice(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  ProjectService service,
  _TrashMove move, {
  String? folderName,
}) {
  final earlier = _openTrashNotice[messenger];
  final carried = <_TrashMove>[];
  if (earlier != null && !earlier.state.settled) {
    carried.addAll(_stillInTrash(earlier.moves, service, newer: move));
    _withdraw(messenger, earlier);
  }
  final key = _MovedToTrashNoticeKey([...carried, move]);
  _openTrashNotice[messenger] = key;
  _lastTrashNotice[messenger] = key;
  final total = key.moves.fold<int>(0, (sum, item) => sum + item.count);
  final controller = messenger.showSnackBar(
    SnackBar(
      key: key,
      // フォルダの名前が複製の名前なら、印（「(コピー 2)」）を途中で折り
      // 返さない。
      content: copyNameText(
        carried.isEmpty && folderName != null
            ? l10n.homeFolderMovedToTrashSnackbar(folderName)
            : l10n.homeMovedToTrashSnackbar(total),
        name: folderName ?? '',
      ),
      persist: false,
      duration: const Duration(seconds: 5),
      onVisible: () {
        key.state.visible = true;
        // 素のメッセンジャーで、順番を待っている間に取り下げた。
        if (key.state.withdrawn) key.state.controller?.close();
      },
      action: SnackBarAction(
        label: l10n.homeUndoAction,
        onPressed: () {
          key.state.settled = true;
          _undo(messenger, l10n, _claimRestores(key.moves, service));
        },
      ),
    ),
  );
  key.state.controller = controller;
  controller.closed.whenComplete(() {
    key.state.settled = true;
    if (identical(_openTrashNotice[messenger], key)) {
      _openTrashNotice[messenger] = null;
    }
  });
}

/// [moves]を戻す手順（戻し始めた印を付ける。もう戻し始めたものは除く）。
/// 後から移したものを先に戻す（作品を移した後にその作品の入っていた
/// フォルダを移したときは、フォルダが戻ってから作品を戻す）。1回の移動の
/// 中ではフォルダを先に戻す（中の作品はフォルダと一緒に元の場所へ戻る）。
List<Future<void> Function()> _claimRestores(
  List<_TrashMove> moves,
  ProjectService service,
) {
  final restores = <Future<void> Function()>[];
  for (final item in moves.reversed) {
    if (item.restoring) continue;
    item.restoring = true;
    restores.addAll([
      for (final id in item.folderIds) () => service.restoreTrashedFolder(id),
      for (final id in item.projectIds) () => service.restoreProject(id),
      for (final file in item.files)
        () => _restoreFile(file, service, item.workFolders),
    ]);
  }
  return restores;
}

/// 最後にゴミ箱へ移したもの（1つの知らせにまとめて伝えたもの）のうち、
/// いまもゴミ箱にあり、まだ戻していないものを元に戻す（ホームのCtrl+Z。
/// 所有者の判断、2026-11-22「Ctrl+Zで戻せるようにする」）。知らせが消えた
/// 後でも戻せる。知らせが出ていれば閉じ、戻したら件数を知らせる。戻すものが
/// 無ければ何もせずfalse。続けて押しても、前に移したものまでは戻さない。
bool undoLastTrashMove(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  ProjectService service,
) {
  final key = _lastTrashNotice[messenger];
  _lastTrashNotice[messenger] = null;
  if (key == null) return false;
  final moves = _stillInTrash(
    key.moves,
    service,
    newer: _TrashMove(projectIds: const [], folderIds: const []),
  );
  if (moves.isEmpty) return false;
  if (!key.state.settled) _withdraw(messenger, key);
  key.state.settled = true;
  final count = moves.fold<int>(0, (sum, item) => sum + item.count);
  _undo(
    messenger,
    l10n,
    _claimRestores(moves, service),
    done: l10n.homeTrashMoveUndone(count),
  );
  return true;
}

/// 前の知らせの[moves]のうち、まだ戻し始めておらず、いまもゴミ箱にある
/// もの（作品は1件ずつ移したまま、フォルダは中身ごと移したまま）。ゴミ箱の
/// タブから戻した・完全に削除した・戻してまた移した（[newer]にもある）ものは
/// 除き、同じものは後の移動の分だけを数える。以前は前の移動をそのまま足し、
/// ゴミ箱に1件しか無いのに「2件をゴミ箱へ移動しました」と言い、「元に戻す」は
/// 無いものを戻そうとした。
List<_TrashMove> _stillInTrash(
  List<_TrashMove> moves,
  ProjectService service, {
  required _TrashMove newer,
}) {
  final looseProjects = {for (final p in service.looseTrash) p.id};
  final trashedFolders = {for (final t in service.trashedFolders) t.folder.id};
  final seenProjects = {...newer.projectIds};
  final seenFolders = {...newer.folderIds};
  final seenFiles = {for (final file in newer.files) file.id};
  final kept = <_TrashMove>[];
  for (final previous in moves.reversed) {
    if (previous.restoring) continue;
    final projectIds = [
      for (final id in previous.projectIds)
        if (looseProjects.contains(id) && seenProjects.add(id)) id,
    ];
    final folderIds = [
      for (final id in previous.folderIds)
        if (trashedFolders.contains(id) && seenFolders.add(id)) id,
    ];
    // 書き出したファイル・共有ファイルは、ゴミ箱に控えがまだあるものだけ
    // （ゴミ箱のタブから戻した・完全に削除したものは控えが無い）。
    final files = [
      for (final file in previous.files)
        if (_stillArchived(file) && seenFiles.add(file.id)) file,
    ];
    if (projectIds.isEmpty && folderIds.isEmpty && files.isEmpty) continue;
    kept.insert(0, previous.narrowedTo(projectIds, folderIds, files));
  }
  return kept;
}

/// [file]の控えがゴミ箱にまだあるか。
bool _stillArchived(LocalTrashedFile file) => file.isFolder
    ? Directory(file.archivedPath).existsSync()
    : File(file.archivedPath).existsSync();

/// 「元に戻す」で、書き出したファイル・そのフォルダ・作成した共有ファイルを
/// 元の場所へ戻す（ゴミ箱のタブの「復元」と同じ）。
Future<void> _restoreFile(
  LocalTrashedFile file,
  ProjectService service,
  WorkFolderService? workFolders,
) async {
  if (file.isFolder) {
    if (workFolders == null) {
      throw StateError('No work folders to restore ${file.fileName}');
    }
    await LocalFileTrashService.restoreWorkFolder(file, workFolders);
  } else {
    await LocalFileTrashService.restore(file);
  }
  StorageInfoService().invalidate();
  if (file.kind == LocalTrashKind.outgoingShare) {
    await service.refreshOutgoingShares();
  }
}

/// 前のゴミ箱の知らせを取り下げる（出ていれば薄くして閉じ、順番を待って
/// いれば出さずに下げる）。他の知らせには触れない。
void _withdraw(ScaffoldMessengerState messenger, _MovedToTrashNoticeKey key) {
  key.state.settled = true;
  if (messenger is AppToastMessengerState) {
    messenger.withdrawSnackBars((snackBar) => identical(snackBar.key, key));
    return;
  }
  // 素のメッセンジャー：閉じられるのは出ている知らせだけなので、待って
  // いる知らせは出た所で閉じる。
  key.state.withdrawn = true;
  if (key.state.visible) key.state.controller?.close();
}

/// ゴミ箱へ移せなかった（お気に入りが含まれる等）断りの知らせの印。
class _TrashRefusalKey extends UniqueKey {}

/// ゴミ箱へ移すのを断ったことを[message]で知らせる（出ている他の機能の
/// 知らせは、アプリの出し先がこの知らせへすぐ入れ替える）。前の断りの知らせが
/// まだ出ている・待っているときは、それだけを取り下げる（続けて押しても
/// 断りが積み重ならない）。
void showTrashRefusedSnackBar(
  ScaffoldMessengerState messenger,
  String message,
) {
  if (messenger is AppToastMessengerState) {
    messenger.withdrawSnackBars((snackBar) => snackBar.key is _TrashRefusalKey);
  }
  messenger.showSnackBar(
    SnackBar(key: _TrashRefusalKey(), content: Text(message)),
  );
}

/// 「元に戻す」の[restores]を順に行う。戻せなかった（ゴミ箱の記録を保存
/// できない等）ときは、黙らずにホームのゴミ箱と同じ文で知らせる（以前は
/// 何も出ず、作品はゴミ箱に残ったままだった）。戻せるものは戻し切る。
/// すべて戻せたときは[done]を知らせる（あれば）。
Future<void> _undo(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  List<Future<void> Function()> restores, {
  String? done,
}) async {
  Object? failure;
  for (final restore in restores) {
    try {
      await restore();
    } catch (error, stack) {
      AppErrorReporter.record(error, stack);
      failure ??= error;
    }
  }
  if (!messenger.mounted) return;
  if (failure != null) {
    showProjectActionFailure(messenger, l10n, failure);
  } else if (done != null) {
    messenger.showSnackBar(SnackBar(content: messageText(done)));
  }
}
