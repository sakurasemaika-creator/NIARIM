import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'niarim_api_exception.dart';

typedef NiarimAuthTokenProvider = Future<String?> Function();
typedef NiarimAuthTokenRefresher = Future<String?> Function(String rejected);
typedef NiarimErasedSessionHandler = Future<void> Function(String token);
typedef NiarimAppCheckTokenProvider = Future<String?> Function();

class NiarimApiClient {
  final String baseUrl;

  final http.Client _httpClient;
  final NiarimAuthTokenProvider _tokenProvider;
  final NiarimAuthTokenRefresher? _refreshToken;
  final NiarimErasedSessionHandler? _onAccountErased;
  final NiarimAppCheckTokenProvider? _appCheckTokenProvider;

  final Duration timeout;
  final int maxGetRetries;
  final Duration retryBackoff;

  NiarimApiClient({
    required String baseUrl,
    http.Client? httpClient,
    NiarimAuthTokenProvider? tokenProvider,
    this._refreshToken,
    this._onAccountErased,
    this._appCheckTokenProvider,
    this.timeout = const Duration(seconds: 15),
    this.maxGetRetries = 2,
    this.retryBackoff = const Duration(milliseconds: 400),
  }) : baseUrl = _normalizeBaseUrl(baseUrl),
       _httpClient = httpClient ?? http.Client(),
       _tokenProvider = tokenProvider ?? _noToken;

  static Future<String?> _noToken() async => null;

  static String _normalizeBaseUrl(String url) {
    var normalized = url.trim();
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = Uri.parse('$baseUrl$path');
    if (query == null || query.isEmpty) return base;
    return base.replace(queryParameters: {...base.queryParameters, ...query});
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, String>? query,
    bool authenticated = false,
  }) => _sendWithRetry(
    'GET',
    _uri(path, query),
    authenticated: authenticated,
    retries: maxGetRetries,
  );

  Future<Map<String, dynamic>> postJson(
    String path, {
    Object? body,
    bool authenticated = true,
    int retries = 0,
    String? bearerToken,
  }) => _sendWithRetry(
    'POST',
    _uri(path),
    body: body,
    authenticated: authenticated,
    retries: retries,
    bearerToken: bearerToken,
  );

  Future<Map<String, dynamic>> patchJson(
    String path, {
    Object? body,
    bool authenticated = true,
    int retries = 0,
  }) => _sendWithRetry(
    'PATCH',
    _uri(path),
    body: body,
    authenticated: authenticated,
    retries: retries,
  );

  Future<Map<String, dynamic>> putJson(
    String path, {
    Object? body,
    bool authenticated = true,
  }) => _sendWithRetry(
    'PUT',
    _uri(path),
    body: body,
    authenticated: authenticated,
    retries: 0,
  );

  Future<Map<String, dynamic>> deleteJson(
    String path, {
    bool authenticated = true,
    String? bearerToken,
  }) => _sendWithRetry(
    'DELETE',
    _uri(path),
    authenticated: authenticated,
    retries: 0,
    bearerToken: bearerToken,
  );

  /// Whether a request turned away as unauthorised may be sent once more
  /// with a fresh token. The server did not carry it out, so this is not
  /// the retry after a lost response that only reads may make (see
  /// [_sendWithRetry]'s `retries`): reads, and the writes that come out the
  /// same however often they are made (a work is posted under its video's
  /// id; PATCH sets its fields to the values sent).
  bool _canRetryUnauthorized(String method, Uri uri) {
    if (method == 'GET') return true;
    if (method == 'POST' && uri.path == '/works') return true;
    if (method == 'PATCH' && RegExp(r'^/works/[^/]+$').hasMatch(uri.path)) {
      return true;
    }
    return false;
  }

  /// [bearerToken] sends exactly that credential instead of the token
  /// provider's, with no refresh or erased-session handling: creating a
  /// NIARIM session needs the Google ID token while the provider would
  /// return the session token, and revoking one needs the exact session
  /// token being revoked.
  Future<Map<String, dynamic>> _sendWithRetry(
    String method,
    Uri uri, {
    Object? body,
    required bool authenticated,
    required int retries,
    String? bearerToken,
  }) async {
    NiarimApiException? lastError;
    var transientAttempts = 0;
    var authRetryUsed = false;
    String? refreshedToken;
    // The credential the first attempt went out with. A retry (after a
    // lost response, or the one authorised resend) belongs to that
    // account: if the user signed out or switched accounts while the
    // request was in flight or backing off, the token provider now
    // answers for somebody else, and resending would carry the first
    // account's write (a posted work, a post reservation, a visibility
    // change) out under the second account, or hand the second
    // account's data to a caller still acting for the first. Stop
    // instead; the caller can retry as the current account.
    String? firstToken;
    var firstAttempt = true;
    // The next attempt is the one authorised resend after a 401 (below),
    // whose whole point is to go out with a re-evaluated token, so the
    // account-switch guard in the loop must not reject it for differing from
    // [firstToken]. A token from the refresher was already checked to
    // belong to the same account there, so the provider must still be
    // answering with exactly that token; without a refresher, the
    // re-evaluated token becomes the credential any later transient
    // retry is compared against.
    var authResendPending = false;

    while (true) {
      final token =
          bearerToken ?? (authenticated ? await _tokenProvider() : null);
      if (firstAttempt) {
        firstAttempt = false;
        firstToken = token;
      } else if (authResendPending) {
        authResendPending = false;
        if (refreshedToken != null && token != refreshedToken) {
          throw lastError!;
        }
        firstToken = token;
      } else if (token != firstToken) {
        throw lastError!;
      }
      try {
        return await _sendOnce(method, uri, body: body, token: token);
      } on NiarimApiException catch (e) {
        if (authenticated &&
            bearerToken == null &&
            token != null &&
            e.code == 'ACCOUNT_ERASED') {
          try {
            await _onAccountErased?.call(token);
          } on Object {
            // Preserve the server's deletion response if sign-out fails.
          }
          rethrow;
        }
        if (authenticated &&
            bearerToken == null &&
            e.isUnauthorized &&
            !authRetryUsed &&
            (e.code == 'UNAUTHORIZED' || _canRetryUnauthorized(method, uri))) {
          // NIARIM returns UNAUTHORIZED before a protected route mutates
          // anything. Keep the legacy retry rules for other callers.
          final refresh = _refreshToken;
          if (refresh == null && !_canRetryUnauthorized(method, uri)) rethrow;
          if (refresh != null) {
            if (token == null || token.isEmpty) rethrow;
            refreshedToken = await refresh(token);
            if (refreshedToken == null ||
                refreshedToken.isEmpty ||
                refreshedToken == token) {
              rethrow;
            }
          }
          authRetryUsed = true;
          authResendPending = true;
          lastError = e;
          continue;
        }

        if (!e.isNetworkError && !e.isServerError) rethrow;
        lastError = e;
        if (transientAttempts >= retries) break;
        transientAttempts++;
        await Future<void>.delayed(retryBackoff * transientAttempts);
      }
    }
    throw lastError;
  }

  Future<Map<String, dynamic>> _sendOnce(
    String method,
    Uri uri, {
    Object? body,
    String? token,
  }) async {
    final headers = <String, String>{'accept': 'application/json'};
    if (body != null) headers['content-type'] = 'application/json';
    if (token != null && token.isNotEmpty) {
      headers['authorization'] = 'Bearer $token';
    }
    // App Check is observe-only: attach the attestation token when
    // available, never fail or delay the request for it.
    try {
      final appCheck = await _appCheckTokenProvider?.call().timeout(
        const Duration(seconds: 2),
      );
      if (appCheck != null && appCheck.isNotEmpty) {
        headers['x-firebase-appcheck'] = appCheck;
      }
    } catch (_) {
      // Fail open by design until backend enforcement is decided.
    }

    final request = http.Request(method, uri)..headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);

    http.Response response;
    try {
      final streamed = await _httpClient.send(request).timeout(timeout);
      response = await http.Response.fromStream(streamed).timeout(timeout);
    } on TimeoutException {
      throw NiarimApiException.network('通信がタイムアウトしました');
    } catch (e) {
      throw NiarimApiException.network('通信に失敗しました: $e');
    }

    return _decode(response);
  }

  Map<String, dynamic> _decode(http.Response response) {
    final raw = response.bodyBytes.isEmpty
        ? ''
        : utf8.decode(response.bodyBytes, allowMalformed: true);
    Map<String, dynamic>? json;
    if (raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) json = decoded;
      } catch (_) {}
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (json != null) return json;
      if (raw.isEmpty) return const {};
      throw NiarimApiException(response.statusCode, 'サーバーの応答を解釈できませんでした');
    }

    throw NiarimApiException(
      response.statusCode,
      json?['error'] is String
          ? json!['error'] as String
          : 'サーバーがエラーを返しました（${response.statusCode}）',
      code: json?['code'] is String ? json!['code'] as String : null,
      body: json,
    );
  }

  void close() => _httpClient.close();
}
