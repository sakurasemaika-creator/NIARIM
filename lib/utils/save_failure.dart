import 'dart:io';

/// 背景の保存（作品ファイルの自動書き込み・自動保存）が失敗したこと。
///
/// 以前は失敗を握り潰していたので、容量不足などで保存できていないことに
/// 利用者が気づけなかった。失敗はここへ記録され、画面全体の知らせ
/// （SaveFailureNotice）が利用者へ出す。
class SaveFailure {
  const SaveFailure(this.error, this.serial);

  final Object error;

  /// 何回目の失敗か（同じ失敗を二度知らせないための通し番号）。
  final int serial;

  bool get isNoSpace => isNoSpaceError(error);
}

/// 空き容量不足の失敗か（errno 28 = ENOSPC、Windows 112 =
/// ERROR_DISK_FULL。文でしか分からない場合もある）。
bool isNoSpaceError(Object error) {
  if (error is FileSystemException) {
    final code = error.osError?.errorCode;
    if (code == 28 || code == 112) return true;
  }
  final text = error.toString().toLowerCase();
  return text.contains('no space left') ||
      text.contains('not enough space') ||
      text.contains('disk full');
}
