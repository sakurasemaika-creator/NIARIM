/// Webなど`dart:io`を利用できない環境ではモバイル専用プラグインを使わない。
bool get supportsMobilePluginRuntime => false;

/// Webなど`dart:io`を利用できない環境はWindowsデスクトップではない。
bool get isWindowsDesktop => false;
