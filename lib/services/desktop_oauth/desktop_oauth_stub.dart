import 'desktop_oauth_core.dart';

/// dart:ioの無い環境（Webなど）ではデスクトップOAuthは使えない。
DesktopOAuthFlow? createDesktopOAuthFlow(DesktopOAuthConfig config) => null;
