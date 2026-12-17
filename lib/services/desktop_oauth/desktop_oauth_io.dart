import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart' show Locale;
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../utils/app_locale.dart';
import 'desktop_oauth_core.dart';

/// dart:ioのある環境（Windowsデスクトップ）でのデスクトップOAuth実行。
/// 認可はシステムブラウザ、結果の受け取りは127.0.0.1の一時サーバー、
/// トークン交換・更新・失効はGoogleのトークンエンドポイントへの
/// HTTPS POSTで行う。
///
/// [languageCode]はアプリの表示言語（SettingsService.languageの値）。
/// 認可後にブラウザへ出す「このタブは閉じて大丈夫です」の文を、その言語で
/// 出すために使う。渡されなければ端末の言語で出す。
DesktopOAuthFlow? createDesktopOAuthFlow(
  DesktopOAuthConfig config, {
  String Function()? languageCode,
}) => config.isConfigured
    ? _DesktopOAuthFlow(config, languageCode: languageCode)
    : null;

class _DesktopOAuthFlow implements DesktopOAuthFlow {
  _DesktopOAuthFlow(this._config, {http.Client? client, this._languageCode})
    : _client = client ?? http.Client();

  static final Uri _tokenEndpoint = Uri.https(
    'oauth2.googleapis.com',
    '/token',
  );
  static final Uri _revokeEndpoint = Uri.https(
    'oauth2.googleapis.com',
    '/revoke',
  );

  /// ブラウザで認可を終えるまでの待ち時間。閉じられたまま放置された
  /// ときに一時サーバーと操作ロックを握り続けないための上限。
  static const Duration _authorizeTimeout = Duration(minutes: 5);

  final DesktopOAuthConfig _config;
  final http.Client _client;
  final String Function()? _languageCode;

  @override
  Future<DesktopOAuthTokens> authorize({
    required List<String> scopes,
    String? loginHint,
    String? prompt,
    bool includeGrantedScopes = false,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    try {
      final redirectUri = Uri.parse('http://127.0.0.1:${server.port}/');
      final pkce = PkcePair.generate();
      final state = generateOAuthState();
      final authorizationUrl = buildDesktopAuthorizationUrl(
        clientId: _config.clientId,
        redirectUri: redirectUri,
        scopes: scopes,
        state: state,
        codeChallenge: pkce.challenge,
        loginHint: loginHint,
        prompt: prompt,
        includeGrantedScopes: includeGrantedScopes,
      );
      final codeFuture = _waitForAuthorizationCode(server, state);
      // ブラウザ起動に失敗したら待ち受けを止めて即座に失敗させる。
      // codeFuture側のエラーは下のawaitで受けるので、ここでは
      // 未処理の非同期エラーにならないよう握っておく。
      unawaited(codeFuture.then((_) {}, onError: (Object _) {}));
      final launched = await launchUrl(
        authorizationUrl,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw const DesktopOAuthException('browser_unavailable');
      }
      final code = await codeFuture.timeout(
        _authorizeTimeout,
        onTimeout: () => throw const DesktopOAuthException('timeout'),
      );
      return await _exchange(<String, String>{
        'grant_type': 'authorization_code',
        'code': code,
        'code_verifier': pkce.verifier,
        'redirect_uri': redirectUri.toString(),
      });
    } finally {
      await server.close(force: true);
    }
  }

  Future<String> _waitForAuthorizationCode(
    HttpServer server,
    String expectedState,
  ) async {
    final deadline = DateTime.now().add(_authorizeTimeout);
    await for (final request in server) {
      if (DateTime.now().isAfter(deadline)) {
        throw const DesktopOAuthException('timeout');
      }
      // faviconなど、リダイレクト本体以外の要求は無視して待ち続ける。
      if (request.uri.path != '/') {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        continue;
      }
      final String code;
      try {
        code = parseLoopbackRedirect(request.uri, expectedState: expectedState);
      } on DesktopOAuthException catch (error) {
        await _respond(request, success: false);
        if (error.isCanceled) rethrow;
        // state不一致などは想定外の要求の可能性があるため、認可本体の
        // リダイレクトが来るまで待ち続けるのではなく失敗として返す。
        rethrow;
      }
      await _respond(request, success: true);
      return code;
    }
    throw const DesktopOAuthException('timeout');
  }

  Future<void> _respond(HttpRequest request, {required bool success}) async {
    final response = request.response;
    response.statusCode = HttpStatus.ok;
    response.headers.contentType = ContentType.html;
    response.headers.set('Cache-Control', 'no-store');
    final code = _languageCode?.call();
    final l10n = code != null && code.isNotEmpty
        ? appLocalizationsFor(localeFromLanguageCode(code))
        : appLocalizationsFor(_platformLocale());
    final message =
        (success
                ? l10n.desktopOAuthBrowserSuccess
                : l10n.desktopOAuthBrowserFailure)
            .replaceAll('&', '&amp;')
            .replaceAll('<', '&lt;')
            .replaceAll('>', '&gt;');
    response.write(
      '<!doctype html><html lang="${l10n.localeName.replaceAll('_', '-')}">'
      '<head><meta charset="utf-8">'
      '<title>NIARIM</title></head><body>'
      '<p>$message</p>'
      '</body></html>',
    );
    await response.close();
  }

  @override
  Future<DesktopOAuthTokens> refresh(String refreshToken) =>
      _exchange(<String, String>{
        'grant_type': 'refresh_token',
        'refresh_token': refreshToken,
      });

  @override
  Future<void> revoke(String refreshToken) async {
    final response = await _client
        .post(_revokeEndpoint, body: <String, String>{'token': refreshToken})
        .timeout(const Duration(seconds: 15));
    // 既に失効済み（400）も含め、ローカルのログアウトは成立させる。
    if (response.statusCode >= 500) {
      throw DesktopOAuthException('revoke_failed_${response.statusCode}');
    }
  }

  Future<DesktopOAuthTokens> _exchange(Map<String, String> fields) async {
    final response = await _client
        .post(
          _tokenEndpoint,
          body: <String, String>{
            'client_id': _config.clientId,
            if (_config.clientSecret.isNotEmpty)
              'client_secret': _config.clientSecret,
            ...fields,
          },
        )
        .timeout(const Duration(seconds: 30));
    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw DesktopOAuthException('token_http_${response.statusCode}');
    }
    if (decoded is! Map<String, dynamic>) {
      throw DesktopOAuthException('token_http_${response.statusCode}');
    }
    if (response.statusCode != 200) {
      final error = decoded['error'];
      final description = decoded['error_description'];
      throw DesktopOAuthException(
        error is String && error.isNotEmpty
            ? error
            : 'token_http_${response.statusCode}',
        description is String ? description : null,
      );
    }
    final accessToken = decoded['access_token'];
    if (accessToken is! String || accessToken.isEmpty) {
      throw const DesktopOAuthException('missing_access_token');
    }
    final idToken = decoded['id_token'];
    final refreshToken = decoded['refresh_token'];
    final scope = decoded['scope'];
    final expiresIn = decoded['expires_in'];
    return DesktopOAuthTokens(
      accessToken: accessToken,
      idToken: idToken is String && idToken.isNotEmpty ? idToken : null,
      refreshToken: refreshToken is String && refreshToken.isNotEmpty
          ? refreshToken
          : null,
      grantedScopes: scope is String
          ? scope.split(' ').where((s) => s.isNotEmpty).toList()
          : const <String>[],
      expiresInSeconds: expiresIn is int ? expiresIn : null,
    );
  }
}

/// 端末の言語（`ja_JP`・`zh_TW`のような形）をLocaleにする。アプリの表示
/// 言語が渡されなかったときの、ブラウザへ出す文の言語にだけ使う。
Locale _platformLocale() {
  final parts = Platform.localeName.split(RegExp('[_-]'));
  if (parts.isEmpty || parts.first.isEmpty) return const Locale('en');
  final script = parts.where((p) => p.length == 4).firstOrNull;
  final country = parts
      .skip(1)
      .where((p) => p.length == 2 || p.length == 3)
      .firstOrNull;
  return Locale.fromSubtags(
    languageCode: parts.first,
    scriptCode: script,
    countryCode: country,
  );
}
