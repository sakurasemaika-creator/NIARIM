import 'dart:io';

/// AdMob・アプリ内課金のネイティブ実装が存在する実行環境かどうか。
bool get supportsMobilePluginRuntime => Platform.isAndroid || Platform.isIOS;

/// Windowsデスクトップ版かどうか。動画再生（video_playerのWindows実装）と
/// 広場YouTube（WebView2）の差し替え先を選ぶために使う。
bool get isWindowsDesktop => Platform.isWindows;
