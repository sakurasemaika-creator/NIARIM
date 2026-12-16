import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Windows版のGoogleログイン／YouTube認可で使う、ブラウザ経由の
/// デスクトップOAuth（PKCE + 127.0.0.1ループバックリダイレクト）の
/// プラットフォーム非依存部分。
///
/// google_sign_inにはWindows実装が無いため、WindowsではGoogle公式の
/// デスクトップアプリ向けフローを使う。認可はシステムブラウザで開き、
/// 結果は一時的に立てた `http://127.0.0.1:<port>/` で受け取る。
/// スコープはAndroid版と同一で、新しいスコープは要求しない。
///
/// デスクトップ用OAuthクライアントのシークレットは、配布物に含まれる
/// 以上秘匿できない（Googleもデスクトップアプリでは同様の前提）。
/// そのため認可コードの横取り対策はPKCE（S256）とstate照合で担保し、
/// シークレットはクライアント識別以上の意味を持たせない。値は
/// リポジトリへ直書きせず `--dart-define` で渡す。
class DesktopOAuthConfig {
  const DesktopOAuthConfig({
    required this.clientId,
    required this.clientSecret,
  });

  static const DesktopOAuthConfig fromEnvironment = DesktopOAuthConfig(
    clientId: String.fromEnvironment(
      'NIARIM_GOOGLE_DESKTOP_CLIENT_ID',
      defaultValue: '',
    ),
    clientSecret: String.fromEnvironment(
      'NIARIM_GOOGLE_DESKTOP_CLIENT_SECRET',
      defaultValue: '',
    ),
  );

  final String clientId;
  final String clientSecret;

  bool get isConfigured => clientId.isNotEmpty;
}

/// トークン交換・更新の結果。
class DesktopOAuthTokens {
  const DesktopOAuthTokens({
    required this.accessToken,
    this.idToken,
    this.refreshToken,
    this.grantedScopes = const <String>[],
    this.expiresInSeconds,
  });

  final String accessToken;
  final String? idToken;
  final String? refreshToken;

  /// Googleが返した付与済みスコープ（`scope` フィールド）。返らない
  /// 場合は空で、呼び出し側は要求したスコープが付与されたものとして扱う。
  final List<String> grantedScopes;
  final int? expiresInSeconds;
}

/// デスクトップOAuthの失敗。`code` はGoogleのエラーコード
/// （`access_denied` / `invalid_grant` など）か、ローカルで付けた
/// 識別子（`timeout` / `state_mismatch` / `browser_unavailable`）。
class DesktopOAuthException implements Exception {
  const DesktopOAuthException(this.code, [this.description]);

  final String code;
  final String? description;

  bool get isCanceled => code == 'access_denied';
  bool get isInvalidGrant => code == 'invalid_grant';

  @override
  String toString() =>
      'DesktopOAuthException($code${description == null ? '' : ': $description'})';
}

/// ブラウザ認可・トークン更新・失効の実行口。実物はdart:ioのある
/// 環境でのみ生成され（desktop_oauth_io.dart）、テストでは差し替える。
abstract interface class DesktopOAuthFlow {
  /// システムブラウザで認可画面を開き、ループバックで結果を受け取って
  /// トークンへ交換する。[loginHint] があるときはそのアカウントへ寄せる。
  /// [prompt] はGoogleの `prompt` パラメータ（`consent` /
  /// `select_account consent` など）。[includeGrantedScopes] は段階付与
  /// （投稿時のYouTubeスコープ追加）で既存の許可を引き継ぐために使う。
  Future<DesktopOAuthTokens> authorize({
    required List<String> scopes,
    String? loginHint,
    String? prompt,
    bool includeGrantedScopes = false,
  });

  /// リフレッシュトークンから新しいアクセストークン（openidが付与済み
  /// ならIDトークンも）を得る。UIは出ない。
  Future<DesktopOAuthTokens> refresh(String refreshToken);

  /// リフレッシュトークンをGoogle側で失効させる（認可そのものの取消）。
  Future<void> revoke(String refreshToken);
}

/// PKCE（RFC 7636）の verifier / challenge の組。
class PkcePair {
  const PkcePair({required this.verifier, required this.challenge});

  factory PkcePair.generate([Random? random]) {
    final rng = random ?? Random.secure();
    const alphabet =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final verifier = String.fromCharCodes(
      List<int>.generate(
        64,
        (_) => alphabet.codeUnitAt(rng.nextInt(alphabet.length)),
      ),
    );
    return PkcePair(verifier: verifier, challenge: challengeFor(verifier));
  }

  final String verifier;
  final String challenge;

  static String challengeFor(String verifier) => base64UrlEncode(
    sha256.convert(ascii.encode(verifier)).bytes,
  ).replaceAll('=', '');
}

/// CSRF対策のstate値（URLセーフなランダム文字列）。
String generateOAuthState([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
  return base64UrlEncode(bytes).replaceAll('=', '');
}

/// Googleの認可エンドポイントURLを組み立てる。
Uri buildDesktopAuthorizationUrl({
  required String clientId,
  required Uri redirectUri,
  required List<String> scopes,
  required String state,
  required String codeChallenge,
  String? loginHint,
  String? prompt,
  bool includeGrantedScopes = false,
}) {
  return Uri.https('accounts.google.com', '/o/oauth2/v2/auth', <String, String>{
    'client_id': clientId,
    'redirect_uri': redirectUri.toString(),
    'response_type': 'code',
    'scope': scopes.join(' '),
    'state': state,
    'code_challenge': codeChallenge,
    'code_challenge_method': 'S256',
    // リフレッシュトークンを受け取り、再起動後もログインとYouTube
    // トークン更新をUIなしで行えるようにする。
    'access_type': 'offline',
    if (includeGrantedScopes) 'include_granted_scopes': 'true',
    if (loginHint != null && loginHint.isNotEmpty) 'login_hint': loginHint,
    if (prompt != null && prompt.isNotEmpty) 'prompt': prompt,
  });
}

/// ループバックへ戻ってきたリダイレクトURLから認可コードを取り出す。
/// stateが一致しない、エラーが返った、コードが無い場合は例外にする。
String parseLoopbackRedirect(Uri uri, {required String expectedState}) {
  final params = uri.queryParameters;
  final error = params['error'];
  if (error != null && error.isNotEmpty) {
    throw DesktopOAuthException(error, params['error_description']);
  }
  if (params['state'] != expectedState) {
    throw const DesktopOAuthException('state_mismatch');
  }
  final code = params['code'];
  if (code == null || code.isEmpty) {
    throw const DesktopOAuthException('missing_code');
  }
  return code;
}

/// IDトークン（JWT）のクレーム。署名検証はしない（本人確認は
/// バックエンドが検証済みIDトークンで行う）。ここでは表示用のアカウント
/// 情報と、認可したアカウントが想定と一致するかの確認だけに使う。
class DesktopIdTokenClaims {
  const DesktopIdTokenClaims({
    required this.subject,
    required this.email,
    this.displayName,
    this.emailVerified = false,
  });

  final String subject;
  final String email;
  final String? displayName;
  final bool emailVerified;
}

DesktopIdTokenClaims parseDesktopIdTokenClaims(String idToken) {
  final parts = idToken.split('.');
  if (parts.length != 3) {
    throw const DesktopOAuthException('malformed_id_token');
  }
  final Object? payload;
  try {
    payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
  } on FormatException {
    throw const DesktopOAuthException('malformed_id_token');
  }
  if (payload is! Map<String, dynamic>) {
    throw const DesktopOAuthException('malformed_id_token');
  }
  final subject = payload['sub'];
  final email = payload['email'];
  if (subject is! String ||
      subject.isEmpty ||
      email is! String ||
      email.isEmpty) {
    throw const DesktopOAuthException('malformed_id_token');
  }
  final name = payload['name'];
  return DesktopIdTokenClaims(
    subject: subject,
    email: email,
    displayName: name is String && name.isNotEmpty ? name : null,
    emailVerified: payload['email_verified'] == true,
  );
}
