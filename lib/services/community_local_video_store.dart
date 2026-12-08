import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../utils/tolerant_preferences.dart';
import 'app_directories.dart';

/// 端末内に残した「投稿した動画そのもの」の控え（所有者の提案、2026-12-08）。
///
/// 予約投稿・非公開の作品は YouTube 上では private で、ログインなしの
/// 埋め込みプレーヤーでは本人でも再生できない。投稿時に選んだ端末内の
/// 動画を作品（workId＝YouTube動画ID）に紐付けて覚えておき、YouTube で
/// 再生できないときだけ、本人に限ってその控えを再生する。
///
/// 控えの持ち方：
/// - 非公開・予約投稿：アプリの永続領域（`posted_videos/`）へコピーする。
///   元ファイルが移動・削除されても、ファイル選択の一時コピーが消えても
///   再生できる。コピーの合計には上限があり、超えたら古い控えから消す。
/// - 公開・限定公開：YouTube で再生できるのでコピーしない。書き出し済み
///   動画のようにアプリの永続領域にあるファイルだけ、パスを覚える
///   （後から YouTube 側で消えた場合の控えになる）。
///
/// 対応表は SharedPreferences に JSON で持つ。サーバーへは送らない。
class CommunityLocalVideoStore {
  CommunityLocalVideoStore({
    Future<Directory> Function()? supportDirectory,
    Future<Directory> Function()? documentsDirectory,
    this.maxCopiedBytes = 512 * 1024 * 1024,
  }) : _supportDirectory = supportDirectory ?? appSupportDirectory,
       _documentsDirectory = documentsDirectory ?? appDocumentsDirectory;

  final Future<Directory> Function() _supportDirectory;
  final Future<Directory> Function() _documentsDirectory;

  /// コピーした控えの合計上限（バイト）。1本で上限を超える動画は、その
  /// 1本だけは残し、ほかの古い控えを消す。
  final int maxCopiedBytes;

  static const _keyPrefix = 'community.localVideo.';
  static const _directoryName = 'posted_videos';

  String _key(String workId) => '$_keyPrefix$workId';

  /// 投稿が登録できた作品の動画を覚える。[copy] が真なら永続領域へ
  /// コピーし、偽なら永続領域にあるファイルのパスだけを覚える（永続領域の
  /// 外のファイルは、消える前提なので覚えない）。失敗しても投稿自体は
  /// 成功しているので、呼び出し側は例外を握ってよい。
  Future<void> remember(
    String workId,
    String sourcePath, {
    required bool copy,
  }) async {
    final source = File(sourcePath);
    if (!await source.exists() || await source.length() == 0) return;
    final prefs = await SharedPreferences.getInstance();
    if (!copy) {
      if (!await _isInPersistentArea(source.path)) return;
      await _save(prefs, workId, source.path, copied: false);
      return;
    }
    final directory = Directory(
      '${(await _supportDirectory()).path}/$_directoryName',
    );
    await directory.create(recursive: true);
    final extension = _safeExtension(source.path);
    final destination = File('${directory.path}/$workId$extension');
    if (destination.path != source.path) {
      // 途中でアプリが終わっても壊れた控えを掴まないよう、一時名へ
      // コピーしてから置き換える。
      final partial = File('${destination.path}.partial');
      await source.copy(partial.path);
      await partial.rename(destination.path);
    }
    await _save(prefs, workId, destination.path, copied: true);
    await _pruneCopies(prefs, keepWorkId: workId);
  }

  /// [workId] の控えのファイル。無い・消えている・空なら null を返し、
  /// 対応表からも消す（古い投稿で控えが無い場合もここに来る）。
  Future<File?> fileFor(String workId) async {
    final prefs = await SharedPreferences.getInstance();
    final entry = _read(prefs, workId);
    if (entry == null) return null;
    final file = File(entry.path);
    try {
      if (await file.exists() && await file.length() > 0) return file;
    } on FileSystemException {
      // 読めない控えは無いのと同じに扱う。
    }
    await prefs.remove(_key(workId));
    return null;
  }

  /// 控えを忘れる。コピーしたファイルは消し、パスだけ覚えた元の
  /// ファイル（書き出し済み動画など）は消さない。
  Future<void> forget(String workId) async {
    final prefs = await SharedPreferences.getInstance();
    final entry = _read(prefs, workId);
    await prefs.remove(_key(workId));
    if (entry != null && entry.copied) {
      try {
        await File(entry.path).delete();
      } on FileSystemException {
        // 既に無いならそれでよい。
      }
    }
  }

  Future<bool> _isInPersistentArea(String path) async {
    for (final directory in [
      await _supportDirectory(),
      await _documentsDirectory(),
    ]) {
      final base = directory.path.endsWith('/')
          ? directory.path
          : '${directory.path}/';
      if (path.startsWith(base)) return true;
    }
    return false;
  }

  String _safeExtension(String path) {
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    if (dot <= 0) return '.mp4';
    final extension = name.substring(dot).toLowerCase();
    return RegExp(r'^\.[a-z0-9]{1,5}$').hasMatch(extension)
        ? extension
        : '.mp4';
  }

  Future<void> _save(
    SharedPreferences prefs,
    String workId,
    String path, {
    required bool copied,
  }) => prefs.setString(
    _key(workId),
    jsonEncode({
      'path': path,
      'copied': copied,
      'savedAt': DateTime.now().millisecondsSinceEpoch,
    }),
  );

  ({String path, bool copied, int savedAt})? _read(
    SharedPreferences prefs,
    String workId,
  ) {
    final raw = prefs.readString(_key(workId));
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return null;
      final path = json['path'];
      if (path is! String || path.isEmpty) return null;
      return (
        path: path,
        copied: json['copied'] == true,
        savedAt: (json['savedAt'] as num?)?.toInt() ?? 0,
      );
    } on FormatException {
      return null;
    }
  }

  /// コピーした控えの合計が上限を超えたら、古い順に消す。[keepWorkId]
  /// （いま投稿した作品）は消さない。
  Future<void> _pruneCopies(
    SharedPreferences prefs, {
    required String keepWorkId,
  }) async {
    final copies = <({String workId, String path, int savedAt, int bytes})>[];
    var total = 0;
    for (final key in prefs.getKeys()) {
      if (!key.startsWith(_keyPrefix)) continue;
      final workId = key.substring(_keyPrefix.length);
      final entry = _read(prefs, workId);
      if (entry == null || !entry.copied) continue;
      var bytes = 0;
      try {
        bytes = await File(entry.path).length();
      } on FileSystemException {
        bytes = 0;
      }
      copies.add((
        workId: workId,
        path: entry.path,
        savedAt: entry.savedAt,
        bytes: bytes,
      ));
      total += bytes;
    }
    if (total <= maxCopiedBytes) return;
    copies.sort((a, b) => a.savedAt.compareTo(b.savedAt));
    for (final copy in copies) {
      if (total <= maxCopiedBytes) break;
      if (copy.workId == keepWorkId) continue;
      await prefs.remove(_key(copy.workId));
      try {
        await File(copy.path).delete();
      } on FileSystemException {
        // 既に無いならそれでよい。
      }
      total -= copy.bytes;
    }
  }
}
