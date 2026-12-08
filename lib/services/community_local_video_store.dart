import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../utils/tolerant_preferences.dart';

/// 投稿した動画ファイルのフルパスを、作品ごとに覚えておく対応表
/// （所有者の提案、2026-12-08）。
///
/// 予約投稿・非公開の作品は YouTube 上では private で、ログインなしの
/// 埋め込みプレーヤーでは本人でも再生できない。投稿時に選んだ端末内の
/// 動画のフルパスを作品（workId＝YouTube動画ID）に紐付けて覚えておき、
/// YouTube で再生できないときだけ、本人に限ってそのファイルを直接
/// 再生する。
///
/// 動画ファイルそのものはコピーしない。コピーするとその動画の2倍の
/// 容量を使い、容量に余裕のない端末では厳しいため（所有者の設計修正、
/// 2026-12-08）。覚えるのはパス文字列だけなので、公開設定によらず
/// すべての投稿で覚える。公開・限定公開でも、後から YouTube 側で
/// 削除・非公開化されたときの代替になる。
///
/// 元ファイルが移動・削除された場合は再生できず、呼び出し側が
/// 「端末内の元の動画がありません」と理由を表示する。投稿動画は作品一覧に
/// 書き出した動画だけ選べる（所有者の決定、2026-12-08）ので、覚えるパスは
/// アプリ管理下のexports領域を指し、安定している。端末のほかの動画を
/// 選んで投稿した過去の作品では、そのパスが Android の一時キャッシュ
/// コピーを指すことがあり、キャッシュが消えるまでのベストエフォートになる。
///
/// 対応表は SharedPreferences に JSON で持つ。サーバーへは送らない。
class CommunityLocalVideoStore {
  static const _keyPrefix = 'community.localVideo.';

  String _key(String workId) => '$_keyPrefix$workId';

  /// 投稿が登録できた作品の動画ファイルのフルパスを覚える。ファイルが
  /// 無い・空なら覚えない。失敗しても投稿自体は成功しているので、
  /// 呼び出し側は例外を握ってよい。
  Future<void> remember(String workId, String sourcePath) async {
    final source = File(sourcePath);
    if (!await source.exists() || await source.length() == 0) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key(workId),
      jsonEncode({
        'path': source.path,
        'savedAt': DateTime.now().millisecondsSinceEpoch,
      }),
    );
  }

  /// [workId] の動画ファイル。覚えていない・消えている・空なら null を
  /// 返し、対応表からも消す（古い投稿でパスが無い場合もここに来る）。
  Future<File?> fileFor(String workId) async {
    final prefs = await SharedPreferences.getInstance();
    final path = _readPath(prefs, workId);
    if (path == null) return null;
    final file = File(path);
    try {
      if (await file.exists() && await file.length() > 0) return file;
    } on FileSystemException {
      // 読めないファイルは無いのと同じに扱う。
    }
    await prefs.remove(_key(workId));
    return null;
  }

  /// 覚えたパスを忘れる。元の動画ファイルは消さない（コピーは持たず、
  /// パスだけを覚えているため）。
  Future<void> forget(String workId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(workId));
  }

  String? _readPath(SharedPreferences prefs, String workId) {
    final raw = prefs.readString(_key(workId));
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return null;
      final path = json['path'];
      if (path is! String || path.isEmpty) return null;
      return path;
    } on FormatException {
      return null;
    }
  }
}
