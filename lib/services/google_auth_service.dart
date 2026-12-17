import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart'
    as gsi_platform;

import '../utils/app_error_reporter.dart';
import '../utils/runtime_platform.dart';
import 'desktop_oauth/desktop_oauth.dart';

/// A NIARIM login session issued by the backend in exchange for a verified
/// Google ID token (POST /auth/session). The token is opaque; the backend
/// stores only its hash and can revoke it (DELETE /auth/session).
class AuthSessionGrant {
  const AuthSessionGrant({
    required this.sessionToken,
    required this.niarimUserId,
    required this.expiresAtEpochMs,
  });

  final String sessionToken;
  final String niarimUserId;
  final int expiresAtEpochMs;
}

/// Exchanges a Google ID token for a NIARIM session. Bound from
/// app_bootstrap once the API client exists; the auth service itself does
/// not know the API base URL.
typedef AuthSessionExchanger =
    Future<AuthSessionGrant> Function(String googleIdToken);

/// Revokes a NIARIM session on the backend (explicit logout).
typedef AuthSessionRevoker = Future<void> Function(String sessionToken);

/// YouTube authorization for the remembered account when there is no live
/// Google SDK account (after a restart). Injectable for tests; the default
/// asks the platform implementation for the remembered account by id and
/// email, so no account chooser is involved.
typedef RememberedYoutubeTokenProvider =
    Future<String?> Function(
      List<String> scopes, {
      required String accountId,
      required String email,
      required bool promptIfNecessary,
    });

/// Where the NIARIM session is kept between launches. Injectable for
/// tests; the default is the platform secure storage (Android Keystore).
abstract interface class AuthSessionStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

class _SecureAuthSessionStore implements AuthSessionStore {
  static const _key = 'niarim_auth_session_v1';
  final _storage = const FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// The session as kept on the device: who was signed in, plus the backend
/// session token. The expiry is the backend's to enforce (it extends the
/// session on use), so it is recorded for information only and never used
/// to sign the user out locally.
class _StoredSession {
  const _StoredSession({
    required this.googleAccountId,
    required this.email,
    required this.displayName,
    required this.niarimUserId,
    required this.sessionToken,
    required this.expiresAtEpochMs,
  });

  final String googleAccountId;
  final String email;
  final String? displayName;
  final String niarimUserId;
  final String sessionToken;
  final int expiresAtEpochMs;

  String encode() => jsonEncode({
    'version': 1,
    'googleAccountId': googleAccountId,
    'email': email,
    'displayName': displayName,
    'niarimUserId': niarimUserId,
    'sessionToken': sessionToken,
    'expiresAtEpochMs': expiresAtEpochMs,
  });

  static _StoredSession? tryDecode(String raw) {
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic> || json['version'] != 1) return null;
      final googleAccountId = json['googleAccountId'];
      final email = json['email'];
      final displayName = json['displayName'];
      final niarimUserId = json['niarimUserId'];
      final sessionToken = json['sessionToken'];
      final expiresAtEpochMs = json['expiresAtEpochMs'];
      if (googleAccountId is! String || googleAccountId.isEmpty) return null;
      if (email is! String || email.isEmpty) return null;
      if (displayName is! String?) return null;
      if (niarimUserId is! String || niarimUserId.isEmpty) return null;
      if (sessionToken is! String || !sessionToken.startsWith('ns1.')) {
        return null;
      }
      if (expiresAtEpochMs is! int || expiresAtEpochMs <= 0) return null;
      return _StoredSession(
        googleAccountId: googleAccountId,
        email: email,
        displayName: displayName,
        niarimUserId: niarimUserId,
        sessionToken: sessionToken,
        expiresAtEpochMs: expiresAtEpochMs,
      );
    } on FormatException {
      return null;
    }
  }
}

/// The signed-in identity restored from the stored session. It carries the
/// remembered account's id, email and display name, but no live Google SDK
/// session: [authentication] has no ID token (the NIARIM session token is
/// the backend credential instead) and [authorizationClient] is unusable
/// (YouTube tokens go through [GoogleAuthService]'s methods, which ask the
/// platform for the remembered account).
class _RestoredGoogleSignInAccount implements GoogleSignInAccount {
  const _RestoredGoogleSignInAccount({
    required this.id,
    required this.email,
    required this.displayName,
  });

  @override
  final String id;

  @override
  final String email;

  @override
  final String? displayName;

  @override
  String? get photoUrl => null;

  @override
  GoogleSignInAuthentication get authentication =>
      const GoogleSignInAuthentication(idToken: null);

  @override
  GoogleSignInAuthorizationClient get authorizationClient =>
      throw UnsupportedError(
        'A restored NIARIM session has no live Google authorization client; '
        'use GoogleAuthService YouTube token methods',
      );
}

/// Where the Windows desktop OAuth credentials are kept between launches.
/// Injectable for tests; the default is the platform secure storage
/// (Windows Credential Manager via flutter_secure_storage).
abstract interface class DesktopCredentialStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

class _SecureDesktopCredentialStore implements DesktopCredentialStore {
  static const _key = 'niarim_desktop_google_oauth_v1';
  final _storage = const FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// WindowsデスクトップOAuthで保持する資格情報。リフレッシュトークンと、
/// 付与済みスコープ、アカウントの表示情報。アクセストークンは保持せず、
/// 必要なときにリフレッシュトークンから取り直す。
class _StoredDesktopCredentials {
  const _StoredDesktopCredentials({
    required this.accountId,
    required this.email,
    required this.displayName,
    required this.refreshToken,
    required this.grantedScopes,
  });

  final String accountId;
  final String email;
  final String? displayName;
  final String refreshToken;
  final List<String> grantedScopes;

  bool covers(List<String> scopes) => scopes.every(grantedScopes.contains);

  String encode() => jsonEncode({
    'version': 1,
    'accountId': accountId,
    'email': email,
    'displayName': displayName,
    'refreshToken': refreshToken,
    'grantedScopes': grantedScopes,
  });

  static _StoredDesktopCredentials? tryDecode(String raw) {
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic> || json['version'] != 1) return null;
      final accountId = json['accountId'];
      final email = json['email'];
      final displayName = json['displayName'];
      final refreshToken = json['refreshToken'];
      final grantedScopes = json['grantedScopes'];
      if (accountId is! String || accountId.isEmpty) return null;
      if (email is! String || email.isEmpty) return null;
      if (displayName is! String?) return null;
      if (refreshToken is! String || refreshToken.isEmpty) return null;
      if (grantedScopes is! List ||
          grantedScopes.any((scope) => scope is! String)) {
        return null;
      }
      return _StoredDesktopCredentials(
        accountId: accountId,
        email: email,
        displayName: displayName,
        refreshToken: refreshToken,
        grantedScopes: grantedScopes.cast<String>(),
      );
    } on FormatException {
      return null;
    }
  }
}

/// The signed-in identity on Windows, from the desktop OAuth flow.
/// [authentication] carries the latest ID token obtained from Google
/// (null right after a restart, until a refresh mints one);
/// [authorizationClient] is unusable, as with a restored session —
/// YouTube tokens go through [GoogleAuthService]'s methods.
class _DesktopGoogleSignInAccount implements GoogleSignInAccount {
  const _DesktopGoogleSignInAccount({
    required this.id,
    required this.email,
    required this.displayName,
    required this.idToken,
  });

  @override
  final String id;

  @override
  final String email;

  @override
  final String? displayName;

  final String? idToken;

  @override
  String? get photoUrl => null;

  @override
  GoogleSignInAuthentication get authentication =>
      GoogleSignInAuthentication(idToken: idToken);

  @override
  GoogleSignInAuthorizationClient get authorizationClient =>
      throw UnsupportedError(
        'A desktop OAuth account has no Google authorization client; '
        'use GoogleAuthService YouTube token methods',
      );
}

/// NIARIMバックエンド認証とYouTube投稿認可を同じGoogleアカウントへ
/// ひも付けるサービス。
///
/// 認証（IDトークン）とYouTube Data APIの認可（アクセストークン）は別物。
/// - [backendIdToken] はNIARIM APIの `Authorization: Bearer ...` 用。
/// - [youtubeUploadAccessToken] はYouTube `videos.insert` 用。
///
/// ログイン状態は再起動をまたいで保持する（所有者の決定、2026-12-08）。
/// Googleでログインしたときにバックエンドが長寿命のNIARIMセッションを
/// 発行し、端末の安全な保存領域に保持する。起動時はそのセッションから
/// 最後のアカウントを復元するだけで、Googleの軽量認証は呼ばない
/// （複数アカウントの端末で選択画面が出るため）。明示的にログアウト
/// するまでアカウントはそのままである。
///
/// OAuthクライアントIDはリポジトリへ直書きせず、
/// `--dart-define=NIARIM_GOOGLE_CLIENT_ID=...` で渡す。この値はbackendの
/// `GOOGLE_CLIENT_ID` と同じWeb OAuth client IDにすること。Androidで
/// google-services.jsonを使わない構成ではgoogle_sign_inのserverClientId
/// としても利用する。
///
/// Windowsではgoogle_sign_inに実装が無いため、同じGoogle Cloud
/// プロジェクトのデスクトップ用OAuthクライアントで、ブラウザ経由の
/// PKCE + ループバックリダイレクトを使う（desktop_oauth/）。
/// クライアントIDとシークレットは
/// `--dart-define=NIARIM_GOOGLE_DESKTOP_CLIENT_ID=...` /
/// `NIARIM_GOOGLE_DESKTOP_CLIENT_SECRET=...` で渡す。デスクトップ
/// アプリのシークレットは秘匿できない前提で、横取り対策はPKCEと
/// state照合が担う。IDトークンのaudienceはデスクトップ用クライアント
/// IDになるため、バックエンドは `GOOGLE_DESKTOP_CLIENT_ID` 環境変数が
/// 設定されている場合に限りそのaudienceも受け付ける。スコープの
/// 段階付与（ログイン→投稿→YouTube設定）はAndroid版と同一。
class GoogleAuthService extends ChangeNotifier {
  GoogleAuthService({
    GoogleSignIn? signIn,
    this._clientId = googleClientId,
    AuthSessionStore? sessionStore,
    RememberedYoutubeTokenProvider? rememberedYoutubeTokenProvider,
    bool? useDesktopOAuth,
    DesktopOAuthConfig desktopOAuthConfig = DesktopOAuthConfig.fromEnvironment,
    DesktopOAuthFlow? desktopOAuthFlow,
    // アプリの表示言語（SettingsService.language）。Windowsのブラウザ認可の
    // あとにブラウザへ出す文をその言語で出すために、フローへ渡す。
    String Function()? desktopOAuthLanguageCode,
    DesktopCredentialStore? desktopCredentialStore,
  }) : _signIn = signIn ?? GoogleSignIn.instance,
       _sessionStore = sessionStore ?? _SecureAuthSessionStore(),
       _rememberedYoutubeTokenProvider =
           rememberedYoutubeTokenProvider ?? _platformRememberedYoutubeToken,
       _useDesktopOAuth = useDesktopOAuth ?? isWindowsDesktop,
       _desktopOAuthConfig = desktopOAuthConfig,
       _desktopOAuthFlow =
           desktopOAuthFlow ??
           createDesktopOAuthFlow(
             desktopOAuthConfig,
             languageCode: desktopOAuthLanguageCode,
           ),
       _desktopCredentialStore =
           desktopCredentialStore ?? _SecureDesktopCredentialStore();

  /// ログイン時に要求するスコープ。Android版の対話ログインが返す
  /// IDトークン＋メール＋表示名に相当する分だけ。
  static const List<String> _desktopSignInScopes = <String>[
    'openid',
    'email',
    'profile',
  ];

  static const String googleClientId = String.fromEnvironment(
    'NIARIM_GOOGLE_CLIENT_ID',
    defaultValue: '',
  );

  static const _youtubeReadOnlyScope =
      'https://www.googleapis.com/auth/youtube.readonly';
  static const List<String> youtubeUploadScopes = <String>[
    _youtubeReadOnlyScope,
    'https://www.googleapis.com/auth/youtube.upload',
  ];

  /// Changing a posted video's settings (`videos.update`) and thumbnail.
  /// Asked for only when the owner opens the YouTube settings of a posted
  /// work, never at sign-in or posting.
  static const List<String> youtubeManageScopes = <String>[
    'https://www.googleapis.com/auth/youtube.force-ssl',
  ];

  /// Fallback for [youtubeManageScopes]: asking for `youtube.force-ssl`
  /// alone can fail on accounts that have not granted any YouTube scope
  /// yet (for example right after the user revoked NIARIM's access), so
  /// a failed first request is retried once together with the read-only
  /// scope the posting flow already uses. Both scopes are among the
  /// three registered for verification; nothing new is requested.
  static const List<String> youtubeManageFallbackScopes = <String>[
    _youtubeReadOnlyScope,
    'https://www.googleapis.com/auth/youtube.force-ssl',
  ];

  final GoogleSignIn _signIn;
  final String _clientId;
  final AuthSessionStore _sessionStore;
  final RememberedYoutubeTokenProvider _rememberedYoutubeTokenProvider;

  /// WindowsデスクトップOAuth経路を使うかどうか。既定はWindowsのとき
  /// だけ真で、Android/iOSでは常に偽（従来経路のまま）。
  final bool _useDesktopOAuth;
  final DesktopOAuthConfig _desktopOAuthConfig;
  final DesktopOAuthFlow? _desktopOAuthFlow;
  final DesktopCredentialStore _desktopCredentialStore;
  _StoredDesktopCredentials? _desktopCredentials;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _authSubscription;

  /// GoogleSignInごとの`initialize`。SDKは1プロセスにつき1回しか
  /// `initialize`を呼べない（2回目は未定義動作）ため、起動に失敗して
  /// Serviceを作り直した場合も、最初の呼び出しの結果を使い回す。
  static final Expando<Future<void>> _sdkInitializations = Expando();

  /// The signed-in identity the app sees: the live Google account while
  /// the SDK has one, otherwise the identity restored from the stored
  /// NIARIM session. Null only when signed out.
  GoogleSignInAccount? _account;

  /// The live Google SDK account, when the SDK has signed one in during
  /// this process. Null after a restart until the user signs in again;
  /// the NIARIM session keeps the app signed in meanwhile.
  GoogleSignInAccount? _googleAccount;

  _StoredSession? _session;
  AuthSessionExchanger? _sessionExchanger;
  AuthSessionRevoker? _sessionRevoker;
  Future<void>? _sessionEstablishment;
  String? _sessionEstablishmentAccountId;
  DateTime? _lastSessionAttemptAt;

  /// Session-store mutations run one at a time, in the order they were
  /// requested. Without this, a slow write of the previous account's
  /// session could land after logout's (or a switch's) clear and
  /// resurrect that account on the next launch.
  Future<void> _sessionStoreChain = Future<void>.value();

  /// An ACCOUNT_ERASED answer that arrived while another account
  /// operation (a YouTube consent, a sign-in) was running. Applied as
  /// soon as that operation finishes, unless the account has changed
  /// meanwhile (then the token no longer matches and it is dropped).
  String? _pendingErasedToken;

  Future<void>? _initialization;
  bool _initialized = false;
  bool _authOperationInProgress = false;
  bool _disposed = false;
  Object? _lastError;
  Future<String?>? _backendTokenRefresh;
  String? _lastRejectedBackendToken;

  /// The Google sign-in SDK has no implementation on this platform
  /// (google_sign_in throws UnimplementedError/UnsupportedError from
  /// `initialize`, e.g. on Linux). The app runs in anonymous mode and
  /// Google sign-in is reported as unavailable; it is not a startup
  /// failure.
  bool _googleSignInUnsupported = false;
  bool get googleSignInUnsupported => _googleSignInUnsupported;

  GoogleSignInAccount? get account => _account;

  /// The live Google SDK account, if any. Most callers want [account]
  /// (the signed-in identity, restored or live).
  GoogleSignInAccount? get googleAccount => _googleAccount;

  /// The account was signed out by the user (sign out, disconnect, a deleted
  /// account), not lost because a session could not be renewed (offline).
  /// The last verified paid rights are kept in the second case only.
  bool get signedOutByUser => _signedOutByUser;
  bool _signedOutByUser = false;
  bool get isConfigured => _useDesktopOAuth
      ? _desktopOAuthConfig.isConfigured && _desktopOAuthFlow != null
      : _clientId.isNotEmpty;
  bool get isInitialized => _initialized;
  bool get isSignedIn => _account != null;
  bool get authOperationInProgress =>
      _authOperationInProgress || _backendTokenRefresh != null;
  Object? get lastError => _lastError;

  /// GoogleSignIn 7.xはinitializeを1回だけ呼ぶ必要があるため、起動時に
  /// app_bootstrapから1度だけ実行する。
  ///
  /// OAuthクライアントIDを渡していない通常のWidgetテスト・画面監査・
  /// 未設定開発ビルドでは、ネイティブGoogle SDKへ一切触れず匿名モードで
  /// 初期化完了扱いにする。これにより認証未設定がアプリ全体の起動を妨げない。
  Future<void> init() async {
    final existing = _initialization;
    if (existing != null) return existing;
    if (_initialized || _disposed) return;
    if (!isConfigured) {
      _initialized = true;
      return;
    }

    final pending = _initialize();
    _initialization = pending;
    try {
      await pending;
    } on UnimplementedError catch (error) {
      _fallBackToAnonymousMode(error);
    } on UnsupportedError catch (error) {
      _fallBackToAnonymousMode(error);
    } finally {
      _initialization = null;
    }
  }

  /// The Google sign-in SDK is not implemented on this platform
  /// (UnimplementedError/UnsupportedError from `initialize`, e.g. on
  /// Linux): continue in anonymous mode instead of failing startup.
  /// Other errors keep their previous behaviour (they are rethrown, and
  /// the next `init()` retries the initialization).
  void _fallBackToAnonymousMode(Object error) {
    if (_disposed) return;
    _googleSignInUnsupported = true;
    _lastError = error;
    _initialized = true;
    notifyListeners();
  }

  Future<void> _initialize() async {
    // Restore the last signed-in account from the stored NIARIM session
    // before anything else reads the identity (premium binding, plaza
    // owner, login bonus). This never shows sign-in UI.
    await _restoreStoredSession();
    if (_useDesktopOAuth) {
      // Windows: google_sign_in SDKは初期化しない（実装が無く、
      // 匿名モードへ落とす対象でもない）。保存済みのデスクトップ
      // 資格情報があれば、そのアカウントをログイン済みとして復元する。
      await _restoreDesktopCredentials();
      if (_disposed) return;
      _initialized = true;
      return;
    }
    await _initializeSdkOnce();
    if (_disposed) return;
    _initialized = true;

    _authSubscription = _signIn.authenticationEvents.listen(
      (event) {
        switch (event) {
          case GoogleSignInAuthenticationEventSignIn(:final user):
            // A renewal must validate the returned account before adopting
            // it. In particular, an OS account chooser may return a new user.
            if (_backendTokenRefresh == null) _setGoogleAccount(user);
          case GoogleSignInAuthenticationEventSignOut():
            // The SDK signing out does not end the NIARIM session: only
            // the app's own logout does. Without a session this still
            // clears the identity, as before.
            _setGoogleAccount(null);
        }
      },
      onError: (Object error) {
        _lastError = error;
        notifyListeners();
      },
    );

    // 起動時は attemptLightweightAuthentication を呼ばない。Android の
    // google_sign_in_android の軽量認証は、自動選択できるアカウントが無いと
    // アカウント選択シートを出すフォールバックに落ちる。認可済みアカウントが
    // 複数ある端末では起動のたびに選択画面が出てしまうため、起動時にサイン
    // インUIは一切出さない。ログイン状態の復元は保存済みのNIARIM
    // セッションから行い（_restoreStoredSession）、Googleのアカウントは
    // ユーザー操作の地点での対話ログインでだけ確定する（セッション継続中の
    // トークン更新では、対象アカウントが確定しているため軽量認証を使う）。
  }

  Future<void> _restoreStoredSession() async {
    final String? raw;
    try {
      raw = await _sessionStore.read();
    } on Object catch (error) {
      // A secure-storage failure must not fail startup, and must not
      // destroy the stored session either: continue signed out for this
      // launch and leave the stored value for the next one.
      debugPrint('Could not read the stored login session: $error');
      return;
    }
    if (_disposed || raw == null) return;
    final session = _StoredSession.tryDecode(raw);
    if (session == null) {
      // Malformed stored data can never become valid; drop it.
      await _clearStoredSession();
      return;
    }
    _session = session;
    _setIdentity(_identityFromSession(session));
  }

  _RestoredGoogleSignInAccount _identityFromSession(_StoredSession session) =>
      _RestoredGoogleSignInAccount(
        id: session.googleAccountId,
        email: session.email,
        displayName: session.displayName,
      );

  /// Windows: 保存済みのデスクトップ資格情報を復元する。セッションが
  /// 既に復元されている場合は、そのアカウントと一致するときだけ
  /// 資格情報を採用する（別アカウントの資格情報でYouTubeトークンを
  /// 取らないため）。セッションが無い場合は資格情報のアカウントを
  /// ログイン済みとして扱い、セッション確立はIDトークンの更新から
  /// 行う（bindSessionExchange）。
  Future<void> _restoreDesktopCredentials() async {
    final String? raw;
    try {
      raw = await _desktopCredentialStore.read();
    } on Object catch (error) {
      debugPrint('Could not read the stored desktop credentials: $error');
      return;
    }
    if (_disposed || raw == null) return;
    final credentials = _StoredDesktopCredentials.tryDecode(raw);
    if (credentials == null) {
      await _clearDesktopCredentials();
      return;
    }
    final session = _session;
    if (session != null && session.googleAccountId != credentials.accountId) {
      await _clearDesktopCredentials();
      return;
    }
    _desktopCredentials = credentials;
    _googleAccount = _DesktopGoogleSignInAccount(
      id: credentials.accountId,
      email: credentials.email,
      displayName: credentials.displayName,
      idToken: null,
    );
    if (session == null) _setIdentity(_googleAccount);
  }

  Future<void> _storeDesktopCredentials(
    _StoredDesktopCredentials credentials,
  ) async {
    _desktopCredentials = credentials;
    try {
      await _queueSessionStoreOp(() async {
        if (!identical(_desktopCredentials, credentials)) return;
        await _desktopCredentialStore.write(credentials.encode());
      });
    } on Object catch (error) {
      debugPrint('Could not store the desktop credentials: $error');
    }
  }

  /// ローカルのデスクトップ資格情報を消す。[revoke] のときはGoogle側の
  /// 認可そのものも取り消す（disconnect）。失敗してもローカルの
  /// ログアウトは成立させる。
  Future<void> _clearDesktopCredentials({bool revoke = false}) async {
    final credentials = _desktopCredentials;
    _desktopCredentials = null;
    try {
      await _queueSessionStoreOp(_desktopCredentialStore.clear);
    } on Object catch (error) {
      debugPrint('Could not clear the desktop credentials: $error');
    }
    final flow = _desktopOAuthFlow;
    if (revoke && credentials != null && flow != null) {
      try {
        await flow
            .revoke(credentials.refreshToken)
            .timeout(const Duration(seconds: 15));
      } on Object catch (error) {
        debugPrint('Could not revoke the desktop authorization: $error');
      }
    }
  }

  Future<void> _initializeSdkOnce() async {
    final pending =
        _sdkInitializations[_signIn] ??
        _signIn.initialize(serverClientId: _clientId);
    _sdkInitializations[_signIn] = pending;
    try {
      await pending;
    } catch (_) {
      // 失敗した初期化は使い回さず、次の起動の試行でやり直す。
      if (identical(_sdkInitializations[_signIn], pending)) {
        _sdkInitializations[_signIn] = null;
      }
      rethrow;
    }
  }

  /// Binds the backend session exchange (app_bootstrap, once the API
  /// client exists). If a Google account is already signed in without a
  /// session (signed in before the API was ready, or before this feature
  /// existed), a session is established for it now.
  void bindSessionExchange({
    required AuthSessionExchanger exchanger,
    required AuthSessionRevoker revoker,
  }) {
    _sessionExchanger = exchanger;
    _sessionRevoker = revoker;
    if (_googleAccount != null && _session == null) {
      unawaited(_ensureSession(force: true));
    }
  }

  /// Establishes and stores a NIARIM session for the live Google account,
  /// unless one is already stored for it. Failure (offline, backend not
  /// yet deployed) keeps the live sign-in working with Google ID tokens
  /// and is retried on later backend calls; it never signs the user out.
  Future<void> _ensureSession({bool force = false}) {
    final user = _googleAccount;
    if (user == null || _disposed) return Future<void>.value();
    if (_session?.googleAccountId == user.id) return Future<void>.value();
    final exchanger = _sessionExchanger;
    if (exchanger == null) return Future<void>.value();
    final pending = _sessionEstablishment;
    if (pending != null) {
      if (_sessionEstablishmentAccountId == user.id) return pending;
      // The pending establishment belongs to the previous account (the
      // account switched while it was exchanging). Waiting for it alone
      // would leave this account without a stored session until a later
      // backend call, so establish this account's session after it.
      return pending.then((_) {
        if (identical(_sessionEstablishment, pending)) {
          _sessionEstablishment = null;
          _sessionEstablishmentAccountId = null;
        }
        return _ensureSession(force: true);
      });
    }
    final lastAttempt = _lastSessionAttemptAt;
    if (!force &&
        lastAttempt != null &&
        DateTime.now().difference(lastAttempt) < const Duration(seconds: 30)) {
      return Future<void>.value();
    }
    _lastSessionAttemptAt = DateTime.now();
    final establishment = _establishSession(user, exchanger);
    _sessionEstablishment = establishment;
    _sessionEstablishmentAccountId = user.id;
    return establishment.whenComplete(() {
      if (identical(_sessionEstablishment, establishment)) {
        _sessionEstablishment = null;
        _sessionEstablishmentAccountId = null;
      }
    });
  }

  Future<void> _establishSession(
    GoogleSignInAccount user,
    AuthSessionExchanger exchanger,
  ) async {
    try {
      final idToken = await _freshGoogleIdToken(user);
      if (idToken == null) return;
      final grant = await exchanger(idToken);
      if (_disposed || _googleAccount?.id != user.id || _signedOutByUser) {
        // Signed out or switched while exchanging: do not resurrect the
        // old account. Revoke the just-issued session instead.
        await _revokeSessionBestEffort(grant.sessionToken);
        return;
      }
      final session = _StoredSession(
        googleAccountId: user.id,
        email: user.email,
        displayName: user.displayName,
        niarimUserId: grant.niarimUserId,
        sessionToken: grant.sessionToken,
        expiresAtEpochMs: grant.expiresAtEpochMs,
      );
      _session = session;
      try {
        await _queueSessionStoreOp(() async {
          // Signed out or switched while this write was queued: the
          // stored value must stay cleared (or the new account's), so
          // a stale session never comes back on the next launch.
          if (!identical(_session, session) || _signedOutByUser) return;
          await _sessionStore.write(session.encode());
        });
      } on Object catch (error) {
        // The session still works for this process; persistence retries
        // on the next sign-in.
        debugPrint('Could not store the login session: $error');
      }
      notifyListeners();
    } on Object catch (error) {
      debugPrint('Could not establish a login session: $error');
    }
  }

  Future<void> _queueSessionStoreOp(Future<void> Function() operation) {
    final run = _sessionStoreChain.then((_) => operation());
    // A failed mutation must not wedge the ones queued after it.
    _sessionStoreChain = run.then((_) {}, onError: (Object _) {});
    return run;
  }

  Future<void> _clearStoredSession({String? revokeToken}) async {
    try {
      await _queueSessionStoreOp(_sessionStore.clear);
    } on Object catch (error) {
      debugPrint('Could not clear the stored login session: $error');
    }
    if (revokeToken != null) await _revokeSessionBestEffort(revokeToken);
  }

  Future<void> _revokeSessionBestEffort(String sessionToken) async {
    final revoker = _sessionRevoker;
    if (revoker == null) return;
    try {
      await revoker(sessionToken).timeout(const Duration(seconds: 5));
    } on Object catch (error) {
      // Local logout must succeed even when the backend is unreachable.
      // The orphaned session expires on the backend by itself.
      debugPrint('Could not revoke the login session: $error');
    }
  }

  /// ユーザー操作から呼ぶ対話ログイン。
  ///
  /// Google SDKのauthenticate/signOut/disconnect/追加scope認可は同時実行しない。
  /// アカウント切替と投稿用scope取得が競合すると、IDトークンとYouTube tokenが
  /// 別アカウント由来になる可能性があるため、先行操作中の新規操作は明示的に
  /// 拒否してUI側から再試行してもらう。
  ///
  /// 既にログインしていても、明示的に呼ばれたらアカウント選択を出す
  /// （作品管理のアカウント切替）。ログイン済みかどうかで呼ぶかどうかは
  /// 呼び出し側が決める。復元されたセッションがある間は呼び出し側が
  /// ログイン済みと見るため、選択画面は出ない。
  Future<GoogleSignInAccount> signInInteractively() =>
      _runExclusive(_signInInteractivelyInternal);

  Future<GoogleSignInAccount> _signInInteractivelyInternal() async {
    _ensureReadyForGoogle();
    if (_useDesktopOAuth) return _desktopSignInInteractively();
    if (!_signIn.supportsAuthenticate()) {
      throw UnsupportedError('このプラットフォームでは対話Googleログインに未対応です');
    }
    final user = await _signIn.authenticate();
    _setGoogleAccount(user);
    // Persist the sign-in across restarts. Failure keeps this process
    // signed in with Google ID tokens (see _ensureSession).
    await _ensureSession(force: true);
    return user;
  }

  /// Windowsの対話ログイン。システムブラウザでアカウント選択と同意を
  /// 行い、IDトークンからアカウントを確定して、Android版と同じく
  /// NIARIMセッションを確立する。明示的に呼ばれたらアカウント選択を
  /// 出す（アカウント切替）点もAndroid版と同じ。
  Future<GoogleSignInAccount> _desktopSignInInteractively() async {
    final flow = _desktopOAuthFlow;
    if (flow == null) {
      throw UnsupportedError('このプラットフォームでは対話Googleログインに未対応です');
    }
    final tokens = await flow.authorize(
      scopes: _desktopSignInScopes,
      // アカウント選択を常に出し、リフレッシュトークンを確実に受け取る。
      prompt: 'select_account consent',
    );
    final user = await _adoptDesktopTokens(
      tokens,
      requestedScopes: _desktopSignInScopes,
    );
    await _ensureSession(force: true);
    return user;
  }

  /// デスクトップOAuthのトークンをアカウントとして採用し、資格情報を
  /// 保存する。[expectedAccountId] があるとき（YouTubeスコープの
  /// 段階付与）は、別アカウントで認可されたら採用せず失敗させる。
  Future<_DesktopGoogleSignInAccount> _adoptDesktopTokens(
    DesktopOAuthTokens tokens, {
    required List<String> requestedScopes,
    String? expectedAccountId,
  }) async {
    final idToken = tokens.idToken;
    if (idToken == null) {
      throw const DesktopOAuthException('missing_id_token');
    }
    final claims = parseDesktopIdTokenClaims(idToken);
    if (expectedAccountId != null && claims.subject != expectedAccountId) {
      throw StateError('ログイン中のアカウントとは別のアカウントが認可されました');
    }
    final previous = _desktopCredentials;
    final refreshToken =
        tokens.refreshToken ??
        (previous?.accountId == claims.subject ? previous!.refreshToken : null);
    if (refreshToken == null) {
      throw const DesktopOAuthException('missing_refresh_token');
    }
    final granted = <String>{
      if (previous?.accountId == claims.subject) ...previous!.grantedScopes,
      ...requestedScopes,
      ...tokens.grantedScopes,
    }.toList();
    await _storeDesktopCredentials(
      _StoredDesktopCredentials(
        accountId: claims.subject,
        email: claims.email,
        displayName: claims.displayName,
        refreshToken: refreshToken,
        grantedScopes: granted,
      ),
    );
    final user = _DesktopGoogleSignInAccount(
      id: claims.subject,
      email: claims.email,
      displayName: claims.displayName,
      idToken: idToken,
    );
    _setGoogleAccount(user);
    return user;
  }

  /// NIARIM APIの `Authorization: Bearer ...` 用の資格情報。
  ///
  /// NIARIMセッションがあればそれを返す（再起動後も、GoogleのIDトークンが
  /// 切れていても有効）。無ければGoogleのIDトークンを返し、ついでに
  /// セッションの確立を試みる。IDトークンが期限切れの場合は、同じ
  /// アカウントでの軽量認証を一度試す。
  Future<String?> backendIdToken() async {
    if (!isConfigured || _disposed) return null;
    final session = _session;
    if (session != null) return session.sessionToken;
    final user = _googleAccount;
    if (user == null) return null;
    await _ensureSession();
    // Signed out or switched while establishing: this request was made
    // for the previous account, so it gets no credential at all rather
    // than the new account's.
    if (_account?.id != user.id) return null;
    if (_session != null) return _session!.sessionToken;
    final original = user.authentication.idToken;
    final token = await _freshGoogleIdToken(user);
    if (token != null && token != original) {
      // Renewal produced a token the failed establishment did not have.
      await _ensureSession(force: true);
      if (_account?.id != user.id) return null;
      if (_session != null) return _session!.sessionToken;
    }
    return _account?.id == user.id ? token : null;
  }

  /// A Google ID token for [user], renewing it with lightweight
  /// authentication when it is missing or known-expired. Renewal failure
  /// signs out only when there is no NIARIM session to fall back on.
  Future<String?> _freshGoogleIdToken(GoogleSignInAccount user) async {
    final token = user.authentication.idToken;
    if (token != null && token.isNotEmpty && !_isExpired(token)) return token;
    return _renewBackendIdToken(user);
  }

  Future<String?> refreshRejectedBackendIdToken(String rejected) async {
    if (!isConfigured || _disposed) return null;
    final session = _session;
    if (session != null && session.sessionToken == rejected) {
      // The backend refused the session (revoked or expired). Drop it;
      // with a live Google account for the same identity, establish a
      // fresh session, otherwise the sign-in is over until the user
      // signs in again.
      _session = null;
      _lastRejectedBackendToken = rejected;
      await _clearStoredSession();
      final user = _googleAccount;
      if (user != null && user.id == session.googleAccountId) {
        await _ensureSession(force: true);
        if (_account?.id != user.id) return null;
        if (_session != null) return _session!.sessionToken;
        return _freshGoogleIdToken(user);
      }
      // Only end the sign-in that was refused. If the user switched to
      // another account while the stored session was being cleared,
      // that new sign-in is not this refusal's to end, and the refused
      // request must not be resent under it either.
      if (_account?.id == session.googleAccountId) {
        if (_googleAccount?.id == session.googleAccountId) {
          _googleAccount = null;
        }
        _setIdentity(null);
      }
      return null;
    }
    final user = _googleAccount;
    if (user == null) return null;
    final current = user.authentication.idToken;
    if (current == rejected) {
      final renewed = await _renewBackendIdToken(user);
      if (renewed == null || _account?.id != user.id) return null;
      await _ensureSession(force: true);
      if (_account?.id != user.id) return null;
      return _session?.sessionToken ?? renewed;
    }
    // Parallel requests might both have sent the same old token. Reuse the
    // completed renewal only if this is the token actually replaced.
    if (rejected == _lastRejectedBackendToken) {
      return _session?.sessionToken ?? current;
    }
    return null;
  }

  bool _isExpired(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return false;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      final expiry = payload is Map<String, dynamic> ? payload['exp'] : null;
      return expiry is int &&
          expiry <= DateTime.now().millisecondsSinceEpoch ~/ 1000;
    } on FormatException {
      return false;
    }
  }

  Future<String?> _renewBackendIdToken(GoogleSignInAccount user) {
    final pending = _backendTokenRefresh;
    if (pending != null) return pending;
    if (_authOperationInProgress) return Future<String?>.value();

    final renewal = Completer<String?>();
    _backendTokenRefresh = renewal.future;
    notifyListeners();
    unawaited(_completeBackendTokenRenewal(user, renewal));
    return renewal.future;
  }

  Future<void> _completeBackendTokenRenewal(
    GoogleSignInAccount user,
    Completer<String?> renewal,
  ) async {
    String? replacement;
    try {
      GoogleSignInAccount? renewed;
      try {
        renewed = _useDesktopOAuth
            ? await _renewDesktopAccount(user)
            : await _signIn.attemptLightweightAuthentication();
      } on Object {
        // A failed renewal is handled like an expired session.
      }
      if (_disposed || _googleAccount?.id != user.id) return;

      final rejected = user.authentication.idToken;
      final token = renewed?.authentication.idToken;
      if (renewed == null ||
          renewed.id != user.id ||
          token == null ||
          token.isEmpty ||
          token == rejected ||
          _isExpired(token)) {
        // With a NIARIM session the sign-in survives a failed Google
        // renewal, and a different account returned by the OS chooser
        // never silently replaces the last signed-in account. Without a
        // session, keep the previous behaviour: sign out so the next
        // action can sign in again.
        final session = _session;
        if (session != null && session.googleAccountId == user.id) {
          _googleAccount = null;
          _setIdentity(_identityFromSession(session));
        } else {
          _googleAccount = null;
          _setIdentity(null);
        }
        return;
      }

      _lastRejectedBackendToken = rejected;
      _googleAccount = renewed;
      _setIdentity(renewed);
      replacement = token;
    } finally {
      _backendTokenRefresh = null;
      renewal.complete(replacement);
      if (!_disposed) notifyListeners();
    }
  }

  /// Windows: リフレッシュトークンからIDトークンを取り直す。UIは
  /// 出ない。資格情報が無い・別アカウント・失効済みの場合はnullを
  /// 返し、呼び出し側の失敗処理（セッションがあれば維持、無ければ
  /// ログアウト）に任せる。
  Future<GoogleSignInAccount?> _renewDesktopAccount(
    GoogleSignInAccount user,
  ) async {
    final flow = _desktopOAuthFlow;
    final credentials = _desktopCredentials;
    if (flow == null ||
        credentials == null ||
        credentials.accountId != user.id) {
      return null;
    }
    final DesktopOAuthTokens tokens;
    try {
      tokens = await flow.refresh(credentials.refreshToken);
    } on DesktopOAuthException catch (error) {
      if (error.isInvalidGrant) await _clearDesktopCredentials();
      return null;
    }
    final idToken = tokens.idToken;
    if (idToken == null) return null;
    final claims = parseDesktopIdTokenClaims(idToken);
    if (claims.subject != user.id) return null;
    if (tokens.refreshToken != null &&
        tokens.refreshToken != credentials.refreshToken) {
      await _storeDesktopCredentials(
        _StoredDesktopCredentials(
          accountId: credentials.accountId,
          email: claims.email,
          displayName: claims.displayName ?? credentials.displayName,
          refreshToken: tokens.refreshToken!,
          grantedScopes: credentials.grantedScopes,
        ),
      );
    }
    return _DesktopGoogleSignInAccount(
      id: claims.subject,
      email: claims.email,
      displayName: claims.displayName ?? credentials.displayName,
      idToken: idToken,
    );
  }

  /// 動画の投稿と、登録時のチャンネル・動画の所有確認に使う。
  ///
  /// [promptIfNecessary] がfalseならUIを出さず、既に許可済みの時だけ返す。
  /// trueは必ずボタン等のユーザー操作から呼ぶこと。
  Future<String?> youtubeUploadAccessToken({bool promptIfNecessary = false}) =>
      _youtubeAccessToken(
        youtubeUploadScopes,
        promptIfNecessary: promptIfNecessary,
      );

  /// 投稿した動画のYouTubeの設定（題・説明・公開範囲・申告・サムネイル）を
  /// 作品管理から変えるときに使う。必要になったときだけ同意を求める。
  /// [promptIfNecessary] がtrueのときは必ずボタン等のユーザー操作から呼ぶこと。
  ///
  /// まず `youtube.force-ssl` だけを要求し、失敗したら
  /// [youtubeManageFallbackScopes]（`youtube.readonly` +
  /// `youtube.force-ssl`）で一度だけ再要求する。失敗は例外コード付きで
  /// エラーの記録へ残す。ユーザーが同意画面を取り消した場合は
  /// 再要求せず、そのまま失敗として返す。
  Future<String?> youtubeManageAccessToken({
    bool promptIfNecessary = false,
  }) async {
    try {
      final token = await _youtubeAccessToken(
        youtubeManageScopes,
        promptIfNecessary: promptIfNecessary,
      );
      if (token != null || !promptIfNecessary) return token;
    } on Object catch (error, stack) {
      _recordYoutubeManageFailure('force-ssl only', error, stack);
      if (!_shouldRetryYoutubeManage(error)) rethrow;
    }
    try {
      return await _youtubeAccessToken(
        youtubeManageFallbackScopes,
        promptIfNecessary: promptIfNecessary,
      );
    } on Object catch (error, stack) {
      _recordYoutubeManageFailure('readonly + force-ssl', error, stack);
      rethrow;
    }
  }

  /// A cancelled consent and configuration/state errors would fail the
  /// same way with the fallback scopes, so only other failures retry.
  bool _shouldRetryYoutubeManage(Object error) => switch (error) {
    GoogleSignInException(code: GoogleSignInExceptionCode.canceled) => false,
    StateError() || UnsupportedError() => false,
    _ => true,
  };

  void _recordYoutubeManageFailure(
    String stage,
    Object error,
    StackTrace stack,
  ) {
    // Keep the exception code readable in the error log: write the enum
    // value itself, never `code=...`, which the log masking would hide.
    final code = error is GoogleSignInException ? ' ${error.code}' : '';
    AppErrorReporter.record(
      'YouTube video settings authorization failed ($stage)$code: $error',
      stack,
    );
  }

  /// チャンネルの更新や、アップロード済み動画の登録だけを行う場合に使う。
  Future<String?> youtubeReadAccessToken({bool promptIfNecessary = false}) =>
      _youtubeAccessToken(const [
        _youtubeReadOnlyScope,
      ], promptIfNecessary: promptIfNecessary);

  Future<String?> _youtubeAccessToken(
    List<String> scopes, {
    required bool promptIfNecessary,
  }) => _runExclusive(() async {
    _ensureReadyForGoogle();
    if (_useDesktopOAuth) {
      return _desktopYoutubeAccessToken(
        scopes,
        promptIfNecessary: promptIfNecessary,
      );
    }
    var user = _googleAccount;
    if (user == null) {
      final identity = _account;
      if (identity != null && _session != null) {
        // Signed in through a restored session: ask for the remembered
        // account's authorization by id and email. This shows at most
        // that account's consent, never an account chooser, and never
        // switches accounts. Failure is surfaced; the repair path is an
        // explicit logout and sign-in.
        final token = await _rememberedYoutubeTokenProvider(
          scopes,
          accountId: identity.id,
          email: identity.email,
          promptIfNecessary: promptIfNecessary,
        );
        // The consent may have taken a while; if the account changed
        // meanwhile, this token belongs to the previous account and
        // must not be handed to a caller now acting for the new one.
        return _account?.id == identity.id ? token : null;
      }
      if (!promptIfNecessary) return null;
      user = await _signInInteractivelyInternal();
    }

    var authorization = await user.authorizationClient.authorizationForScopes(
      scopes,
    );
    if (authorization == null && promptIfNecessary) {
      authorization = await user.authorizationClient.authorizeScopes(scopes);
    }
    return _account?.id == user.id ? authorization?.accessToken : null;
  });

  /// WindowsのYouTubeトークン取得。付与済みスコープの範囲内なら
  /// リフレッシュトークンからUIなしで取り、足りないスコープは
  /// ユーザー操作のときにだけブラウザで段階付与する（Android版と
  /// 同じタイミング）。認可はログイン中のアカウントに寄せ、別
  /// アカウントで認可されたら採用しない。
  Future<String?> _desktopYoutubeAccessToken(
    List<String> scopes, {
    required bool promptIfNecessary,
  }) async {
    final flow = _desktopOAuthFlow;
    if (flow == null) {
      throw UnsupportedError('このプラットフォームではGoogleログインに未対応です');
    }
    var identity = _account;
    if (identity == null) {
      if (!promptIfNecessary) return null;
      identity = await _desktopSignInInteractively();
    }
    final credentials = _desktopCredentials;
    if (credentials != null &&
        credentials.accountId == identity.id &&
        credentials.covers(scopes)) {
      try {
        final tokens = await flow.refresh(credentials.refreshToken);
        if (tokens.refreshToken != null &&
            tokens.refreshToken != credentials.refreshToken) {
          await _storeDesktopCredentials(
            _StoredDesktopCredentials(
              accountId: credentials.accountId,
              email: credentials.email,
              displayName: credentials.displayName,
              refreshToken: tokens.refreshToken!,
              grantedScopes: credentials.grantedScopes,
            ),
          );
        }
        return _account?.id == identity.id ? tokens.accessToken : null;
      } on DesktopOAuthException catch (error) {
        if (!error.isInvalidGrant) rethrow;
        // 認可が取り消されている。資格情報を捨て、下の段階付与へ進む
        // （promptIfNecessaryが偽ならUIを出さずにnullを返す）。
        await _clearDesktopCredentials();
        if (!promptIfNecessary) return null;
      }
    } else if (!promptIfNecessary) {
      return null;
    }
    final requestedScopes = <String>[..._desktopSignInScopes, ...scopes];
    final tokens = await flow.authorize(
      scopes: requestedScopes,
      loginHint: identity.email,
      prompt: 'consent',
      includeGrantedScopes: true,
    );
    await _adoptDesktopTokens(
      tokens,
      requestedScopes: requestedScopes,
      expectedAccountId: identity.id,
    );
    return _account?.id == identity.id ? tokens.accessToken : null;
  }

  static Future<String?> _platformRememberedYoutubeToken(
    List<String> scopes, {
    required String accountId,
    required String email,
    required bool promptIfNecessary,
  }) async {
    final data = await gsi_platform.GoogleSignInPlatform.instance
        .clientAuthorizationTokensForScopes(
          gsi_platform.ClientAuthorizationTokensForScopesParameters(
            request: gsi_platform.AuthorizationRequestDetails(
              scopes: scopes,
              userId: accountId,
              email: email,
              promptIfUnauthorized: promptIfNecessary,
            ),
          ),
        );
    return data?.accessToken;
  }

  /// 明示的なログアウト。保持セッションを消去してバックエンドでも
  /// 失効させ、次回は別アカウントでログインできる。ローカルの
  /// ログアウトは、バックエンドやGoogle SDKが失敗しても必ず成立する。
  Future<void> signOut() => _runExclusive(() async {
    final sessionToken = _session?.sessionToken;
    _session = null;
    _googleAccount = null;
    _signedOutByUser = true;
    _setIdentity(null);
    await _clearStoredSession(revokeToken: sessionToken);
    // Windows: ローカルの資格情報も消し、次回は別アカウントで
    // ログインできるようにする。Google側の認可は取り消さない
    // （Android版のsignOutと同じ）。
    if (_useDesktopOAuth) await _clearDesktopCredentials();
    await _signOutGoogleBestEffort();
  });

  Future<void> _signOutGoogleBestEffort() async {
    if (_useDesktopOAuth) return;
    if (!isConfigured || !_initialized || _googleSignInUnsupported) return;
    try {
      await _signIn.signOut();
    } on Object catch (error) {
      debugPrint('Google sign-out failed: $error');
    }
  }

  Future<void> signOutDeletedAccount(String token) async {
    await _backendTokenRefresh;
    final identity = _account;
    if (_disposed || identity == null) return;
    if (_authOperationInProgress) {
      // Dropping this would leave the erased account signed in (and
      // its stored session ready to restore it on the next launch)
      // until some later request happened to be refused again. Hold
      // it and apply it when the running operation finishes.
      _pendingErasedToken = token;
      return;
    }
    final isSessionToken = _session?.sessionToken == token;
    if (!isSessionToken &&
        _googleAccount?.authentication.idToken != token &&
        _lastRejectedBackendToken != token) {
      return;
    }
    await _runExclusive(() async {
      // The account is erased on the backend, so its sessions are gone
      // with it; only the local copy needs clearing.
      _session = null;
      _googleAccount = null;
      _signedOutByUser = true;
      _setIdentity(null);
      await _clearStoredSession();
      if (_useDesktopOAuth) await _clearDesktopCredentials();
      await _signOutGoogleBestEffort();
    });
  }

  /// Google側のNIARIM認可そのものも取り消す場合に使う。
  Future<void> disconnect() => _runExclusive(() async {
    final sessionToken = _session?.sessionToken;
    _session = null;
    _googleAccount = null;
    _signedOutByUser = true;
    _setIdentity(null);
    await _clearStoredSession(revokeToken: sessionToken);
    if (_useDesktopOAuth) {
      await _clearDesktopCredentials(revoke: true);
      return;
    }
    if (isConfigured && _initialized && !_googleSignInUnsupported) {
      try {
        await _signIn.disconnect();
      } on Object catch (error) {
        debugPrint('Google disconnect failed: $error');
      }
    }
  });

  Future<T> _runExclusive<T>(Future<T> Function() operation) async {
    if (authOperationInProgress) {
      throw StateError('Googleアカウント操作を処理中です。完了後にもう一度お試しください');
    }
    _authOperationInProgress = true;
    notifyListeners();
    try {
      return await operation();
    } catch (error) {
      _lastError = error;
      notifyListeners();
      rethrow;
    } finally {
      _authOperationInProgress = false;
      notifyListeners();
      final erased = _pendingErasedToken;
      if (erased != null && !_disposed) {
        _pendingErasedToken = null;
        unawaited(signOutDeletedAccount(erased));
      }
    }
  }

  /// Adopts a live Google account (sign-in event, interactive sign-in),
  /// or records that the SDK no longer has one. A different account than
  /// the stored session's is an explicit switch: the old session is
  /// dropped and revoked, and a new one is established.
  void _setGoogleAccount(GoogleSignInAccount? user) {
    if (user == null) {
      _googleAccount = null;
      final session = _session;
      _setIdentity(session == null ? null : _identityFromSession(session));
      return;
    }
    final session = _session;
    if (session != null && session.googleAccountId != user.id) {
      _session = null;
      unawaited(_clearStoredSession(revokeToken: session.sessionToken));
    }
    _googleAccount = user;
    _setIdentity(user);
    unawaited(_ensureSession());
  }

  void _setIdentity(GoogleSignInAccount? value) {
    if (identical(_account, value)) return;
    if (value != null) _signedOutByUser = false;
    if (_account?.id != value?.id) _lastRejectedBackendToken = null;
    _account = value;
    _lastError = null;
    notifyListeners();
  }

  void _ensureReadyForGoogle() {
    if (!_initialized) {
      throw StateError('GoogleAuthService.init() がまだ呼ばれていません');
    }
    if (!isConfigured) {
      throw StateError(
        _useDesktopOAuth
            ? 'NIARIM_GOOGLE_DESKTOP_CLIENT_ID が未設定です。Google認証は匿名モードです'
            : 'NIARIM_GOOGLE_CLIENT_ID が未設定です。Google認証は匿名モードです',
      );
    }
    if (_googleSignInUnsupported) {
      throw UnsupportedError('このプラットフォームではGoogleログインに未対応です');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _authSubscription?.cancel();
    super.dispose();
  }
}
