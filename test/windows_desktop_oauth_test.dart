import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/desktop_oauth/desktop_oauth.dart';
import 'package:niarim/services/google_auth_service.dart';

/// Windows版のデスクトップOAuth（PKCE + ループバック）の組み立てと、
/// GoogleAuthServiceのWindows経路（ログイン・セッション復元・
/// YouTubeスコープ段階付与・ログアウト）を、実アカウント無しで確かめる。

String _idToken({
  String subject = 'google-sub-1',
  String email = 'user@example.com',
  String name = 'Test User',
}) {
  String segment(Object value) =>
      base64UrlEncode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${segment({'alg': 'RS256', 'typ': 'JWT'})}.'
      '${segment({'sub': subject, 'email': email, 'name': name, 'email_verified': true, 'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600})}.'
      'signature';
}

class _MemoryStore implements AuthSessionStore, DesktopCredentialStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String newValue) async => value = newValue;

  @override
  Future<void> clear() async => value = null;
}

class _AuthorizeCall {
  _AuthorizeCall(this.scopes, this.loginHint, this.prompt, this.includeGranted);

  final List<String> scopes;
  final String? loginHint;
  final String? prompt;
  final bool includeGranted;
}

class _FakeDesktopFlow implements DesktopOAuthFlow {
  final List<DesktopOAuthTokens> authorizeResponses = [];
  final List<Object> refreshResponses = [];
  final List<_AuthorizeCall> authorizeCalls = [];
  final List<String> refreshCalls = [];
  final List<String> revokeCalls = [];

  @override
  Future<DesktopOAuthTokens> authorize({
    required List<String> scopes,
    String? loginHint,
    String? prompt,
    bool includeGrantedScopes = false,
  }) async {
    authorizeCalls.add(
      _AuthorizeCall(scopes, loginHint, prompt, includeGrantedScopes),
    );
    if (authorizeResponses.isEmpty) {
      throw StateError('no authorize response queued');
    }
    return authorizeResponses.removeAt(0);
  }

  @override
  Future<DesktopOAuthTokens> refresh(String refreshToken) async {
    refreshCalls.add(refreshToken);
    if (refreshResponses.isEmpty) {
      throw StateError('no refresh response queued');
    }
    final response = refreshResponses.removeAt(0);
    if (response is DesktopOAuthException) throw response;
    return response as DesktopOAuthTokens;
  }

  @override
  Future<void> revoke(String refreshToken) async {
    revokeCalls.add(refreshToken);
  }
}

void main() {
  group('desktop oauth core', () {
    test('PKCE challenge matches the RFC 7636 example', () {
      expect(
        PkcePair.challengeFor('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'),
        'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
      );
      final pair = PkcePair.generate();
      expect(pair.verifier.length, 64);
      expect(pair.challenge, PkcePair.challengeFor(pair.verifier));
    });

    test('authorization url carries PKCE, state and offline access', () {
      final url = buildDesktopAuthorizationUrl(
        clientId: 'desktop-client-id',
        redirectUri: Uri.parse('http://127.0.0.1:49152/'),
        scopes: const ['openid', 'email', 'profile'],
        state: 'state-value',
        codeChallenge: 'challenge-value',
        loginHint: 'user@example.com',
        prompt: 'consent',
        includeGrantedScopes: true,
      );
      expect(url.scheme, 'https');
      expect(url.host, 'accounts.google.com');
      expect(url.queryParameters['client_id'], 'desktop-client-id');
      expect(url.queryParameters['redirect_uri'], 'http://127.0.0.1:49152/');
      expect(url.queryParameters['response_type'], 'code');
      expect(url.queryParameters['scope'], 'openid email profile');
      expect(url.queryParameters['state'], 'state-value');
      expect(url.queryParameters['code_challenge'], 'challenge-value');
      expect(url.queryParameters['code_challenge_method'], 'S256');
      expect(url.queryParameters['access_type'], 'offline');
      expect(url.queryParameters['include_granted_scopes'], 'true');
      expect(url.queryParameters['login_hint'], 'user@example.com');
      expect(url.queryParameters['prompt'], 'consent');
    });

    test('loopback redirect parsing checks state and errors', () {
      expect(
        parseLoopbackRedirect(
          Uri.parse('http://127.0.0.1:49152/?code=abc&state=s1'),
          expectedState: 's1',
        ),
        'abc',
      );
      expect(
        () => parseLoopbackRedirect(
          Uri.parse('http://127.0.0.1:49152/?code=abc&state=other'),
          expectedState: 's1',
        ),
        throwsA(
          isA<DesktopOAuthException>().having(
            (e) => e.code,
            'code',
            'state_mismatch',
          ),
        ),
      );
      expect(
        () => parseLoopbackRedirect(
          Uri.parse('http://127.0.0.1:49152/?error=access_denied&state=s1'),
          expectedState: 's1',
        ),
        throwsA(
          isA<DesktopOAuthException>().having((e) => e.isCanceled, 'c', true),
        ),
      );
    });

    test('id token claims are read for identity display', () {
      final claims = parseDesktopIdTokenClaims(_idToken());
      expect(claims.subject, 'google-sub-1');
      expect(claims.email, 'user@example.com');
      expect(claims.displayName, 'Test User');
      expect(claims.emailVerified, isTrue);
      expect(
        () => parseDesktopIdTokenClaims('not-a-jwt'),
        throwsA(isA<DesktopOAuthException>()),
      );
    });
  });

  group('GoogleAuthService desktop path', () {
    late _MemoryStore sessionStore;
    late _MemoryStore credentialStore;
    late _FakeDesktopFlow flow;
    late List<String> exchangedIdTokens;
    late List<String> revokedSessions;

    GoogleAuthService buildService() {
      final service = GoogleAuthService(
        useDesktopOAuth: true,
        desktopOAuthConfig: const DesktopOAuthConfig(
          clientId: 'desktop-client-id',
          clientSecret: 'desktop-secret',
        ),
        desktopOAuthFlow: flow,
        sessionStore: sessionStore,
        desktopCredentialStore: credentialStore,
      );
      service.bindSessionExchange(
        exchanger: (idToken) async {
          exchangedIdTokens.add(idToken);
          return const AuthSessionGrant(
            sessionToken: 'ns1.N0123456789abcdef0123456789abcdef.secret',
            niarimUserId: 'N0123456789abcdef0123456789abcdef',
            expiresAtEpochMs: 4102444800000,
          );
        },
        revoker: (sessionToken) async => revokedSessions.add(sessionToken),
      );
      return service;
    }

    setUp(() {
      sessionStore = _MemoryStore();
      credentialStore = _MemoryStore();
      flow = _FakeDesktopFlow();
      exchangedIdTokens = [];
      revokedSessions = [];
    });

    test('sign-in stores credentials and establishes a session', () async {
      flow.authorizeResponses.add(
        DesktopOAuthTokens(
          accessToken: 'access-1',
          idToken: _idToken(),
          refreshToken: 'refresh-1',
          grantedScopes: const ['openid', 'email', 'profile'],
        ),
      );
      final service = buildService();
      await service.init();
      expect(service.isConfigured, isTrue);
      expect(service.isSignedIn, isFalse);

      final account = await service.signInInteractively();
      expect(account.id, 'google-sub-1');
      expect(account.email, 'user@example.com');
      expect(service.isSignedIn, isTrue);
      expect(flow.authorizeCalls.single.scopes, ['openid', 'email', 'profile']);
      expect(flow.authorizeCalls.single.prompt, 'select_account consent');
      // The backend session exchange receives the Google ID token, and
      // both stores are populated for the next launch.
      expect(exchangedIdTokens, hasLength(1));
      expect(sessionStore.value, isNotNull);
      expect(credentialStore.value, contains('refresh-1'));
      expect(
        await service.backendIdToken(),
        'ns1.N0123456789abcdef0123456789abcdef.secret',
      );
      service.dispose();
    });

    test('restart restores the sign-in without any browser flow', () async {
      flow.authorizeResponses.add(
        DesktopOAuthTokens(
          accessToken: 'access-1',
          idToken: _idToken(),
          refreshToken: 'refresh-1',
        ),
      );
      final first = buildService();
      await first.init();
      await first.signInInteractively();
      first.dispose();

      final restarted = buildService();
      await restarted.init();
      expect(restarted.isSignedIn, isTrue);
      expect(restarted.account?.email, 'user@example.com');
      expect(flow.authorizeCalls, hasLength(1));
      expect(
        await restarted.backendIdToken(),
        'ns1.N0123456789abcdef0123456789abcdef.secret',
      );
      restarted.dispose();
    });

    test(
      'youtube scopes are granted incrementally, then refreshed silently',
      () async {
        flow.authorizeResponses.add(
          DesktopOAuthTokens(
            accessToken: 'access-1',
            idToken: _idToken(),
            refreshToken: 'refresh-1',
          ),
        );
        final service = buildService();
        await service.init();
        await service.signInInteractively();

        // No UI allowed before the grant exists.
        expect(await service.youtubeUploadAccessToken(), isNull);
        expect(flow.authorizeCalls, hasLength(1));

        flow.authorizeResponses.add(
          DesktopOAuthTokens(
            accessToken: 'youtube-access',
            idToken: _idToken(),
            refreshToken: 'refresh-2',
          ),
        );
        final token = await service.youtubeUploadAccessToken(
          promptIfNecessary: true,
        );
        expect(token, 'youtube-access');
        final grant = flow.authorizeCalls.last;
        expect(
          grant.scopes,
          containsAll(GoogleAuthService.youtubeUploadScopes),
        );
        expect(grant.loginHint, 'user@example.com');
        expect(grant.includeGranted, isTrue);

        // Once granted, later tokens come from the refresh token.
        flow.refreshResponses.add(
          const DesktopOAuthTokens(accessToken: 'youtube-access-2'),
        );
        expect(
          await service.youtubeUploadAccessToken(promptIfNecessary: true),
          'youtube-access-2',
        );
        expect(flow.authorizeCalls, hasLength(2));
        expect(flow.refreshCalls, ['refresh-2']);

        // force-ssl is a separate, later grant (YouTube settings).
        flow.authorizeResponses.add(
          DesktopOAuthTokens(
            accessToken: 'manage-access',
            idToken: _idToken(),
            refreshToken: 'refresh-3',
          ),
        );
        expect(
          await service.youtubeManageAccessToken(promptIfNecessary: true),
          'manage-access',
        );
        expect(
          flow.authorizeCalls.last.scopes,
          containsAll(GoogleAuthService.youtubeManageScopes),
        );
        service.dispose();
      },
    );

    test('a different account granting youtube scopes is refused', () async {
      flow.authorizeResponses.add(
        DesktopOAuthTokens(
          accessToken: 'access-1',
          idToken: _idToken(),
          refreshToken: 'refresh-1',
        ),
      );
      final service = buildService();
      await service.init();
      await service.signInInteractively();

      flow.authorizeResponses.add(
        DesktopOAuthTokens(
          accessToken: 'other-access',
          idToken: _idToken(
            subject: 'google-sub-2',
            email: 'other@example.com',
          ),
          refreshToken: 'refresh-other',
        ),
      );
      await expectLater(
        service.youtubeUploadAccessToken(promptIfNecessary: true),
        throwsStateError,
      );
      expect(service.account?.id, 'google-sub-1');
      expect(credentialStore.value, contains('refresh-1'));
      service.dispose();
    });

    test('revoked grant falls back to consent only when prompted', () async {
      flow.authorizeResponses.add(
        DesktopOAuthTokens(
          accessToken: 'access-1',
          idToken: _idToken(),
          refreshToken: 'refresh-1',
        ),
      );
      final service = buildService();
      await service.init();
      await service.signInInteractively();
      flow.authorizeResponses.add(
        DesktopOAuthTokens(
          accessToken: 'youtube-access',
          idToken: _idToken(),
          refreshToken: 'refresh-2',
        ),
      );
      await service.youtubeUploadAccessToken(promptIfNecessary: true);

      flow.refreshResponses.add(const DesktopOAuthException('invalid_grant'));
      expect(await service.youtubeUploadAccessToken(), isNull);
      expect(credentialStore.value, isNull);

      flow.authorizeResponses.add(
        DesktopOAuthTokens(
          accessToken: 'youtube-access-again',
          idToken: _idToken(),
          refreshToken: 'refresh-3',
        ),
      );
      expect(
        await service.youtubeUploadAccessToken(promptIfNecessary: true),
        'youtube-access-again',
      );
      service.dispose();
    });

    test('sign-out clears local state; disconnect also revokes', () async {
      flow.authorizeResponses.add(
        DesktopOAuthTokens(
          accessToken: 'access-1',
          idToken: _idToken(),
          refreshToken: 'refresh-1',
        ),
      );
      final service = buildService();
      await service.init();
      await service.signInInteractively();
      await service.signOut();
      expect(service.isSignedIn, isFalse);
      expect(sessionStore.value, isNull);
      expect(credentialStore.value, isNull);
      expect(revokedSessions, hasLength(1));
      expect(flow.revokeCalls, isEmpty);

      flow.authorizeResponses.add(
        DesktopOAuthTokens(
          accessToken: 'access-2',
          idToken: _idToken(),
          refreshToken: 'refresh-9',
        ),
      );
      await service.signInInteractively();
      await service.disconnect();
      expect(service.isSignedIn, isFalse);
      expect(flow.revokeCalls, ['refresh-9']);
      expect(credentialStore.value, isNull);
      service.dispose();
    });

    test('unconfigured desktop build stays in anonymous mode', () async {
      final service = GoogleAuthService(
        useDesktopOAuth: true,
        desktopOAuthConfig: const DesktopOAuthConfig(
          clientId: '',
          clientSecret: '',
        ),
        desktopOAuthFlow: flow,
        sessionStore: sessionStore,
        desktopCredentialStore: credentialStore,
      );
      await service.init();
      expect(service.isConfigured, isFalse);
      expect(service.isSignedIn, isFalse);
      expect(service.googleSignInUnsupported, isFalse);
      service.dispose();
    });
  });
}
