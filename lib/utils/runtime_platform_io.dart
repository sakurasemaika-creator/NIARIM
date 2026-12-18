import 'dart:io';

bool? _debugSupportsMobilePluginRuntimeOverride;
bool? _debugIsWindowsDesktopOverride;

/// テスト用：[supportsMobilePluginRuntime]を上書きする（nullで実OS判定へ
/// 戻す）。Linux等のCIでAndroid/iOS専用の経路（ホーム画面ウィジェットの
/// 更新等）を検証するために使う。assertの中だけで効くため、リリース
/// ビルドでは上書きできず、製品の挙動は変わらない。
set debugSupportsMobilePluginRuntimeOverride(bool? value) {
  assert(() {
    _debugSupportsMobilePluginRuntimeOverride = value;
    return true;
  }());
}

/// AdMob・アプリ内課金のネイティブ実装が存在する実行環境かどうか。
bool get supportsMobilePluginRuntime =>
    _debugSupportsMobilePluginRuntimeOverride ??
    (Platform.isAndroid || Platform.isIOS);

/// Windowsデスクトップ版かどうか。動画再生（video_playerのWindows実装）と
/// 広場YouTube（WebView2）の差し替え先を選ぶために使う。
set debugIsWindowsDesktopOverride(bool? value) {
  assert(() {
    _debugIsWindowsDesktopOverride = value;
    return true;
  }());
}

bool get isWindowsDesktop =>
    _debugIsWindowsDesktopOverride ?? Platform.isWindows;
