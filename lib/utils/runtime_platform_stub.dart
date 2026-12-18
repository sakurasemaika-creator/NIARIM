bool? _debugSupportsMobilePluginRuntimeOverride;
bool? _debugIsWindowsDesktopOverride;

/// テスト用：[supportsMobilePluginRuntime]を上書きする（nullで実環境判定へ
/// 戻す）。assertの中だけで効くため、リリースビルドでは上書きできず、
/// 製品の挙動は変わらない（runtime_platform_io.dartと同じ）。
set debugSupportsMobilePluginRuntimeOverride(bool? value) {
  assert(() {
    _debugSupportsMobilePluginRuntimeOverride = value;
    return true;
  }());
}

/// Webなど`dart:io`を利用できない環境ではモバイル専用プラグインを使わない。
bool get supportsMobilePluginRuntime =>
    _debugSupportsMobilePluginRuntimeOverride ?? false;

/// Webなど`dart:io`を利用できない環境はWindowsデスクトップではない。
set debugIsWindowsDesktopOverride(bool? value) {
  assert(() {
    _debugIsWindowsDesktopOverride = value;
    return true;
  }());
}

bool get isWindowsDesktop => _debugIsWindowsDesktopOverride ?? false;
