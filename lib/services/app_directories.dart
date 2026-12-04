import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// アプリの永続領域の場所。`path_provider` を直接呼ぶ代わりに使う。
///
/// Linux で `xdg-user-dirs` が無い環境では `getApplicationDocumentsDirectory()`
/// が `MissingPlatformDirectoryException` になり、アプリが開けなかった
/// （P0）。その「場所が無い」という失敗のときだけ、XDG の設定から順に
/// フォールバックする：
///
/// 1. `~/.config/user-dirs.dirs` の `XDG_DOCUMENTS_DIR`
/// 2. `$HOME/Documents`
/// 3. `$HOME/.local/share/com.niarim.niarim/documents`
///
/// それ以外の失敗（権限・I/O 等の `PlatformException`）は、そのまま
/// 呼び出し側へ伝える（保存先が本当に使えないことを知らせるため）。
/// フォールバック先は作ってから返す（`path_provider` の呼び出し側は
/// ディレクトリがある前提でファイルを書く）。
/// サポート領域も同じ考え方で、`$XDG_DATA_HOME`（無ければ
/// `$HOME/.local/share`）配下の `com.niarim.niarim` を使う。
/// 一時領域は `xdg-user-dirs` に依存しないので対象外。
Future<Directory> appDocumentsDirectory() async {
  try {
    return await getApplicationDocumentsDirectory();
  } on MissingPlatformDirectoryException {
    // xdg-user-dirs が無い等の Linux 環境。フォールバックへ。
  }
  final home = Platform.environment['HOME'];
  if (home == null || home.isEmpty) {
    throw const FileSystemException(
      'Could not determine the home directory',
      '',
    );
  }
  final config = await _readUserDirsConfig(home);
  final xdgDir = config == null
      ? null
      : xdgDocumentsDirFromConfig(config, home);
  final candidates = <String>[
    if (xdgDir != null) xdgDir,
    '$home/Documents',
    '$home/.local/share/com.niarim.niarim/documents',
  ];
  for (final path in candidates) {
    try {
      return await Directory(path).create(recursive: true);
    } on FileSystemException {
      // 次の候補へ。
    }
  }
  // どの候補も作れなければ、元の例外ではなく最後の失敗をそのまま出す。
  throw FileSystemException('Could not create a documents directory', home);
}

Future<Directory> appSupportDirectory() async {
  try {
    return await getApplicationSupportDirectory();
  } on MissingPlatformDirectoryException {
    // xdg-user-dirs が無い等の Linux 環境。フォールバックへ。
  }
  final home = Platform.environment['HOME'];
  if (home == null || home.isEmpty) {
    throw const FileSystemException(
      'Could not determine the home directory',
      '',
    );
  }
  final dataHome = Platform.environment['XDG_DATA_HOME'];
  final base = (dataHome != null && dataHome.isNotEmpty)
      ? dataHome
      : '$home/.local/share';
  return Directory('$base/com.niarim.niarim').create(recursive: true);
}

Future<String?> _readUserDirsConfig(String home) async {
  try {
    final file = File('$home/.config/user-dirs.dirs');
    if (!await file.exists()) return null;
    return await file.readAsString();
  } on FileSystemException {
    return null;
  }
}

/// `~/.config/user-dirs.dirs` の中身から `XDG_DOCUMENTS_DIR` を読む。
/// `$HOME`・`${HOME}`・絶対パス・`$HOME` からの相対パスに対応し、
/// 読めなければ null を返す。
String? xdgDocumentsDirFromConfig(String contents, String home) {
  for (final line in contents.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.startsWith('#')) continue;
    final match = RegExp(r'^XDG_DOCUMENTS_DIR\s*=\s*"?([^"\n]*)"?\s*$')
        .firstMatch(trimmed);
    if (match == null) continue;
    var value = match.group(1)!.trim();
    if (value.isEmpty) return null;
    if (value.startsWith(r'$HOME/')) {
      value = home + value.substring(r'$HOME'.length);
    } else if (value.startsWith(r'${HOME}/')) {
      value = home + value.substring(r'${HOME}'.length);
    } else if (value == r'$HOME' || value == r'${HOME}') {
      value = home;
    } else if (!value.startsWith('/')) {
      // XDG の仕様では相対パスはホームからの相対。
      value = '$home/$value';
    }
    return value;
  }
  return null;
}
