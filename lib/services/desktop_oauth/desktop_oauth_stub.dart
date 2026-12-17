import 'desktop_oauth_core.dart';

/// dart:ioの無い環境（Webなど）ではデスクトップOAuthは使えない。
/// [languageCode]はブラウザへ出す文の言語（io版だけが使う）。
DesktopOAuthFlow? createDesktopOAuthFlow(
  DesktopOAuthConfig config, {
  String Function()? languageCode,
}) => null;
