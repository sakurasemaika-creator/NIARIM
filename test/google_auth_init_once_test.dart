import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/utils/app_error_reporter.dart';

/// GoogleSignInの`initialize`は1プロセスに1回しか呼べない。起動に失敗して
/// GoogleAuthServiceを作り直しても、SDKの初期化が二重にならないことを
/// 確かめる。
class _FakeSignIn implements GoogleSignIn {
  int initializeCalls = 0;
  int lightweightCalls = 0;
  int signOutCalls = 0;
  int authenticateCalls = 0;
  GoogleSignInAccount? nextAccount;
  Completer<void> initialization = Completer<void>();
  // When set, initialize() itself fails with this error, like the real
  // SDK. Completing the completer with an error before initialize() is
  // called would leave the error unhandled while the service first
  // restores the stored session.
  Object? initializationError;
  Future<GoogleSignInAccount?>? Function()? lightweight;
  final _events = StreamController<GoogleSignInAuthenticationEvent>.broadcast();

  @override
  Future<void> initialize({
    String? clientId,
    String? serverClientId,
    String? nonce,
    String? hostedDomain,
  }) {
    initializeCalls++;
    final error = initializationError;
    if (error != null) return Future<void>.error(error);
    return initialization.future;
  }

  @override
  Stream<GoogleSignInAuthenticationEvent> get authenticationEvents =>
      _events.stream;

  void emitSignIn(GoogleSignInAccount user) =>
      _events.add(GoogleSignInAuthenticationEventSignIn(user: user));

  @override
  Future<GoogleSignInAccount?>? attemptLightweightAuthentication({
    bool reportAllExceptions = false,
  }) {
    lightweightCalls++;
    return lightweight?.call();
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }

  @override
  bool supportsAuthenticate() => true;

  @override
  Future<GoogleSignInAccount> authenticate({
    List<String> scopeHint = const <String>[],
  }) async {
    authenticateCalls++;
    final account = nextAccount;
    if (account == null) throw StateError('no account configured');
    return account;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestAccount implements GoogleSignInAccount {
  _TestAccount({
    this.id = 'first',
    this.token = 'stale',
    this.email = 'first@example.com',
    this.displayName = 'First',
  });

  @override
  final String id;

  final String token;

  @override
  final String email;

  @override
  final String? displayName;

  @override
  String? get photoUrl => null;

  @override
  GoogleSignInAuthentication get authentication =>
      GoogleSignInAuthentication(idToken: token);

  @override
  final _TestAuthorization authorizationClient = _TestAuthorization();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestAuthorization implements GoogleSignInAuthorizationClient {
  final checked = <List<String>>[];
  final prompted = <List<String>>[];
  final granted = <String>{};

  /// When set, the next [authorizeScopes] throws it once.
  Object? authorizeErrorOnce;

  /// When set, every [authorizeScopes] throws it.
  Object? authorizeError;

  @override
  Future<GoogleSignInClientAuthorization?> authorizationForScopes(
    List<String> scopes,
  ) async {
    checked.add(scopes);
    return granted.containsAll(scopes)
        ? const GoogleSignInClientAuthorization(accessToken: 'cached')
        : null;
  }

  @override
  Future<GoogleSignInClientAuthorization> authorizeScopes(
    List<String> scopes,
  ) async {
    prompted.add(scopes);
    final once = authorizeErrorOnce;
    if (once != null) {
      authorizeErrorOnce = null;
      throw once;
    }
    final error = authorizeError;
    if (error != null) throw error;
    granted.addAll(scopes);
    return const GoogleSignInClientAuthorization(accessToken: 'approved');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemorySessionStore implements AuthSessionStore {
  _MemorySessionStore([this.value]);

  String? value;
  int clearCalls = 0;
  bool failRead = false;

  @override
  Future<String?> read() async {
    if (failRead) throw StateError('secure storage unavailable');
    return value;
  }

  @override
  Future<void> write(String newValue) async {
    value = newValue;
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    value = null;
  }
}

String _storedSession({
  String googleAccountId = 'first',
  String email = 'first@example.com',
  String? displayName = 'First',
  String sessionToken = 'ns1.N0123456789abcdef0123456789abcdef.secret',
}) => jsonEncode({
  'version': 1,
  'googleAccountId': googleAccountId,
  'email': email,
  'displayName': displayName,
  'niarimUserId': 'N0123456789abcdef0123456789abcdef',
  'sessionToken': sessionToken,
  'expiresAtEpochMs': 4102444800000,
});

void main() {
  Future<GoogleAuthService> signedIn(
    _FakeSignIn sdk,
    _TestAccount account,
  ) async {
    final service = GoogleAuthService(
      signIn: sdk,
      clientId: 'test',
      sessionStore: _MemorySessionStore(),
    );
    addTearDown(service.dispose);
    await service.init();
    sdk._events.add(GoogleSignInAuthenticationEventSignIn(user: account));
    await Future<void>.delayed(Duration.zero);
    return service;
  }

  test(
    'concurrent 401 responses retry once with a renewed account token',
    () async {
      final sdk = _FakeSignIn()..initialization.complete();
      final auth = await signedIn(sdk, _TestAccount());
      final refreshed = _TestAccount(token: 'fresh');
      final refreshGate = Completer<GoogleSignInAccount>();
      final renewalStarted = Completer<void>();
      sdk.lightweight = () {
        renewalStarted.complete();
        return refreshGate.future;
      };
      final twoRequests = Completer<void>();
      final tokens = <String?>[];
      final api = NiarimApiClient(
        baseUrl: 'https://example.invalid',
        tokenProvider: auth.backendIdToken,
        refreshToken: auth.refreshRejectedBackendIdToken,
        httpClient: MockClient((request) async {
          final token = request.headers['authorization'];
          tokens.add(token);
          if (tokens.length == 2) twoRequests.complete();
          if (token == 'Bearer fresh') return http.Response('{}', 200);
          return http.Response('{"code":"UNAUTHORIZED"}', 401);
        }),
      );
      addTearDown(api.close);
      final writes = Future.wait([
        api.patchJson('/works/one', body: {'title': 'one'}),
        api.postJson('/users/creator/follow', body: {'follow': true}),
      ]);
      await Future.wait([twoRequests.future, renewalStarted.future]);
      sdk._events.add(GoogleSignInAuthenticationEventSignIn(user: refreshed));
      refreshGate.complete(refreshed);
      await writes;
      expect(sdk.lightweightCalls, 1); // Renewal only; startup never calls it.
      expect(tokens, [
        'Bearer stale',
        'Bearer stale',
        'Bearer fresh',
        'Bearer fresh',
      ]);
    },
  );

  test('known-expired credentials are renewed before they are sent', () async {
    final sdk = _FakeSignIn()..initialization.complete();
    final payload = base64Url.encode(utf8.encode('{"exp":1}'));
    final auth = await signedIn(sdk, _TestAccount(token: 'head.$payload.sig'));
    sdk.lightweight = () async => _TestAccount(token: 'fresh');
    expect(await auth.backendIdToken(), 'fresh');
    expect(await auth.backendIdToken(), 'fresh');
    expect(sdk.lightweightCalls, 1);
  });

  test(
    'a deleted account signs out without automatically refreshing',
    () async {
      final sdk = _FakeSignIn()..initialization.complete();
      final auth = await signedIn(sdk, _TestAccount());
      final api = NiarimApiClient(
        baseUrl: 'https://example.invalid',
        tokenProvider: auth.backendIdToken,
        refreshToken: auth.refreshRejectedBackendIdToken,
        onAccountErased: auth.signOutDeletedAccount,
        httpClient: MockClient((request) async {
          expect(request.headers['authorization'], 'Bearer stale');
          return http.Response('{"code":"ACCOUNT_ERASED"}', 410);
        }),
      );
      addTearDown(api.close);
      await expectLater(
        api.getJson('/me/works', authenticated: true),
        throwsA(
          isA<NiarimApiException>().having(
            (e) => e.code,
            'code',
            'ACCOUNT_ERASED',
          ),
        ),
      );
      expect(sdk.lightweightCalls, 0);
      expect(sdk.signOutCalls, 1);
      expect(await auth.backendIdToken(), isNull);
    },
  );

  test(
    'the deletion response for a prior account preserves the current sign-in',
    () async {
      final sdk = _FakeSignIn()..initialization.complete();
      final auth = await signedIn(
        sdk,
        _TestAccount(id: 'second', token: 'other'),
      );
      await auth.signOutDeletedAccount('stale');
      expect(sdk.signOutCalls, 0);
      expect(await auth.backendIdToken(), 'other');
    },
  );

  test(
    'a different account at renewal signs out and never replays a write',
    () async {
      final sdk = _FakeSignIn()..initialization.complete();
      final auth = await signedIn(sdk, _TestAccount());
      sdk.lightweight = () async {
        final other = _TestAccount(id: 'second', token: 'other');
        sdk._events.add(GoogleSignInAuthenticationEventSignIn(user: other));
        return other;
      };
      final tokens = <String?>[];
      final api = NiarimApiClient(
        baseUrl: 'https://example.invalid',
        tokenProvider: auth.backendIdToken,
        refreshToken: auth.refreshRejectedBackendIdToken,
        httpClient: MockClient((request) async {
          tokens.add(request.headers['authorization']);
          return http.Response('{}', 401);
        }),
      );
      addTearDown(api.close);
      await expectLater(
        api.postJson('/works'),
        throwsA(
          isA<NiarimApiException>().having(
            (e) => e.isUnauthorized,
            '401',
            true,
          ),
        ),
      );
      expect(tokens, ['Bearer stale']);
      expect(auth.isSignedIn, isFalse);
      expect(await auth.backendIdToken(), isNull);
    },
  );

  test('YouTube only requests the scopes needed for each action', () async {
    const read = 'https://www.googleapis.com/auth/youtube.readonly';
    const upload = 'https://www.googleapis.com/auth/youtube.upload';
    final sdk = _FakeSignIn()..initialization.complete();
    final service = GoogleAuthService(
      signIn: sdk,
      clientId: 'test',
      sessionStore: _MemorySessionStore(),
    );
    addTearDown(service.dispose);
    await service.init();
    final account = _TestAccount();
    sdk._events.add(GoogleSignInAuthenticationEventSignIn(user: account));
    await Future<void>.delayed(Duration.zero);
    final auth = account.authorizationClient;

    expect(await service.youtubeReadAccessToken(), isNull);
    expect(auth.prompted, isEmpty);
    expect(
      await service.youtubeReadAccessToken(promptIfNecessary: true),
      'approved',
    );
    expect(auth.prompted.single, [read]);
    expect(await service.youtubeUploadAccessToken(), isNull);
    expect(
      await service.youtubeUploadAccessToken(promptIfNecessary: true),
      'approved',
    );
    expect(auth.prompted.last.toSet(), {read, upload});
    expect(
      await service.youtubeUploadAccessToken(promptIfNecessary: true),
      'cached',
    );
    expect(
      await service.youtubeReadAccessToken(promptIfNecessary: true),
      'cached',
    );
    expect(auth.checked.last, [read]);
    expect(auth.prompted, hasLength(2));
  });

  group('YouTube video settings authorization', () {
    const read = 'https://www.googleapis.com/auth/youtube.readonly';
    const manage = 'https://www.googleapis.com/auth/youtube.force-ssl';

    setUp(() => AppErrorReporter.recentErrors.clear());
    tearDown(() => AppErrorReporter.recentErrors.clear());

    test('asks for force-ssl alone first', () async {
      final sdk = _FakeSignIn()..initialization.complete();
      final account = _TestAccount();
      final service = await signedIn(sdk, account);

      expect(
        await service.youtubeManageAccessToken(promptIfNecessary: true),
        'approved',
      );
      expect(account.authorizationClient.prompted, [
        [manage],
      ]);
      expect(AppErrorReporter.recentErrors, isEmpty);
    });

    test(
      'retries once with readonly + force-ssl when force-ssl alone fails',
      () async {
        final sdk = _FakeSignIn()..initialization.complete();
        final account = _TestAccount();
        account.authorizationClient.authorizeErrorOnce =
            const GoogleSignInException(
              code: GoogleSignInExceptionCode.unknownError,
              description: 'force-ssl alone failed',
            );
        final service = await signedIn(sdk, account);

        expect(
          await service.youtubeManageAccessToken(promptIfNecessary: true),
          'approved',
        );
        expect(account.authorizationClient.prompted, [
          [manage],
          [read, manage],
        ]);
        // The exception code stays readable in the error log.
        expect(AppErrorReporter.recentErrors, hasLength(1));
        expect(
          AppErrorReporter.recentErrors.single,
          contains('GoogleSignInExceptionCode.unknownError'),
        );
        expect(
          AppErrorReporter.recentErrors.single,
          isNot(contains('[hidden]')),
        );
      },
    );

    test('does not retry when the user cancels the consent', () async {
      final sdk = _FakeSignIn()..initialization.complete();
      final account = _TestAccount();
      account.authorizationClient.authorizeError = const GoogleSignInException(
        code: GoogleSignInExceptionCode.canceled,
      );
      final service = await signedIn(sdk, account);

      await expectLater(
        service.youtubeManageAccessToken(promptIfNecessary: true),
        throwsA(
          isA<GoogleSignInException>().having(
            (e) => e.code,
            'code',
            GoogleSignInExceptionCode.canceled,
          ),
        ),
      );
      expect(account.authorizationClient.prompted, [
        [manage],
      ]);
      expect(
        AppErrorReporter.recentErrors.single,
        contains('GoogleSignInExceptionCode.canceled'),
      );
    });

    test('records both failures when the fallback also fails', () async {
      final sdk = _FakeSignIn()..initialization.complete();
      final account = _TestAccount();
      account.authorizationClient.authorizeError = const GoogleSignInException(
        code: GoogleSignInExceptionCode.providerConfigurationError,
        description: 'provider unavailable',
      );
      final service = await signedIn(sdk, account);

      await expectLater(
        service.youtubeManageAccessToken(promptIfNecessary: true),
        throwsA(isA<GoogleSignInException>()),
      );
      expect(account.authorizationClient.prompted, [
        [manage],
        [read, manage],
      ]);
      expect(AppErrorReporter.recentErrors, hasLength(2));
      for (final entry in AppErrorReporter.recentErrors) {
        expect(
          entry,
          contains('GoogleSignInExceptionCode.providerConfigurationError'),
        );
      }
    });
  });

  test('a recreated service reuses the SDK initialization', () async {
    final signIn = _FakeSignIn()..initialization.complete();
    final first = GoogleAuthService(
      signIn: signIn,
      clientId: 'test',
      sessionStore: _MemorySessionStore(),
    );
    await first.init();
    first.dispose();

    final second = GoogleAuthService(
      signIn: signIn,
      clientId: 'test',
      sessionStore: _MemorySessionStore(),
    );
    await second.init();
    expect(second.isInitialized, isTrue);
    expect(signIn.initializeCalls, 1);
    second.dispose();
  });

  test('an unconfigured service starts without calling the SDK', () async {
    final signIn = _FakeSignIn();
    final service = GoogleAuthService(signIn: signIn, clientId: '');
    addTearDown(service.dispose);

    await service.init();

    expect(service.isConfigured, isFalse);
    expect(service.isInitialized, isTrue);
    expect(await service.backendIdToken(), isNull);
    expect(signIn.initializeCalls, 0);
    expect(signIn.lightweightCalls, 0);
  });

  test('startup never calls lightweight authentication and adopts accounts '
      'from authentication events', () async {
    final signIn = _FakeSignIn()..initialization.complete();
    // Even a lightweight sign-in that would succeed must not be
    // requested at startup: on Android the plugin falls back to
    // showing the account chooser when no account can be
    // auto-selected, and launch must never display sign-in UI.
    signIn.lightweight = () async => _TestAccount(id: 'lightweight');
    final service = GoogleAuthService(
      signIn: signIn,
      clientId: 'test',
      sessionStore: _MemorySessionStore(),
    );
    addTearDown(service.dispose);

    await Future.wait([service.init(), service.init()]);

    expect(signIn.initializeCalls, 1);
    expect(signIn.lightweightCalls, 0);
    expect(service.isInitialized, isTrue);
    expect(service.account, isNull);

    final account = _TestAccount(id: 'from-event');
    signIn._events.add(GoogleSignInAuthenticationEventSignIn(user: account));
    await Future<void>.delayed(Duration.zero);
    expect(service.account, same(account));
    expect(signIn.lightweightCalls, 0);
  });

  test(
    'disposal before SDK initialization finishes prevents sign-in',
    () async {
      final signIn = _FakeSignIn();
      final service = GoogleAuthService(
        signIn: signIn,
        clientId: 'test',
        sessionStore: _MemorySessionStore(),
      );
      final initialization = service.init();
      service.dispose();
      signIn.initialization.complete();

      await initialization;

      expect(signIn.lightweightCalls, 0);
    },
  );

  test('concurrent services share one in-flight initialization', () async {
    final signIn = _FakeSignIn();
    final a = GoogleAuthService(
      signIn: signIn,
      clientId: 'test',
      sessionStore: _MemorySessionStore(),
    );
    final b = GoogleAuthService(
      signIn: signIn,
      clientId: 'test',
      sessionStore: _MemorySessionStore(),
    );
    final both = Future.wait([a.init(), b.init()]);
    await Future<void>.delayed(Duration.zero);
    expect(signIn.initializeCalls, 1);
    signIn.initialization.complete();
    await both;
    expect(a.isInitialized && b.isInitialized, isTrue);
    a.dispose();
    b.dispose();
  });

  test('a failed initialization is retried by the next attempt', () async {
    final signIn = _FakeSignIn();
    signIn.initializationError = StateError('offline');
    final first = GoogleAuthService(
      signIn: signIn,
      clientId: 'test',
      sessionStore: _MemorySessionStore(),
    );
    await expectLater(first.init(), throwsStateError);
    expect(first.isInitialized, isFalse);
    first.dispose();

    signIn.initializationError = null;
    signIn.initialization = Completer<void>()..complete();
    final second = GoogleAuthService(
      signIn: signIn,
      clientId: 'test',
      sessionStore: _MemorySessionStore(),
    );
    await second.init();
    expect(second.isInitialized, isTrue);
    expect(signIn.initializeCalls, 2);
    second.dispose();
  });

  test(
    'an SDK without a platform implementation falls back to anonymous mode',
    () async {
      // google_sign_in has no Linux implementation: initialize throws
      // UnimplementedError. Startup must continue anonymously instead of
      // failing, and the service reports that Google sign-in is
      // unavailable on this device.
      final signIn = _FakeSignIn();
      signIn.initializationError = UnimplementedError(
        'GoogleSignIn has no Linux implementation',
      );
      final service = GoogleAuthService(
        signIn: signIn,
        clientId: 'test',
        sessionStore: _MemorySessionStore(),
      );
      addTearDown(service.dispose);

      await service.init();

      expect(service.isInitialized, isTrue);
      expect(service.googleSignInUnsupported, isTrue);
      expect(service.lastError, isA<UnimplementedError>());
      expect(await service.backendIdToken(), isNull);
      expect(signIn.initializeCalls, 1);

      // A second init does not retry the unsupported SDK.
      await service.init();
      expect(signIn.initializeCalls, 1);
      expect(service.isInitialized, isTrue);
      expect(service.googleSignInUnsupported, isTrue);
    },
  );

  group('login session restore', () {
    test('a stored session restores the last account at startup without '
        'lightweight authentication or the account chooser', () async {
      final sdk = _FakeSignIn()..initialization.complete();
      sdk.lightweight = () async => _TestAccount(id: 'lightweight');
      final service = GoogleAuthService(
        signIn: sdk,
        clientId: 'test',
        sessionStore: _MemorySessionStore(_storedSession()),
      );
      addTearDown(service.dispose);

      await service.init();

      expect(sdk.lightweightCalls, 0);
      expect(sdk.authenticateCalls, 0);
      expect(service.isSignedIn, isTrue);
      expect(service.account?.id, 'first');
      expect(service.account?.email, 'first@example.com');
      expect(service.account?.displayName, 'First');
      expect(service.googleAccount, isNull);
      expect(
        await service.backendIdToken(),
        'ns1.N0123456789abcdef0123456789abcdef.secret',
      );
    });

    test(
      'interactive sign-in stores a session that the next launch restores',
      () async {
        final store = _MemorySessionStore();
        final sdk = _FakeSignIn()..initialization.complete();
        sdk.nextAccount = _TestAccount(token: 'google-token');
        final exchanged = <String>[];
        final service = GoogleAuthService(
          signIn: sdk,
          clientId: 'test',
          sessionStore: store,
        );
        service.bindSessionExchange(
          exchanger: (idToken) async {
            exchanged.add(idToken);
            return const AuthSessionGrant(
              sessionToken: 'ns1.N0123456789abcdef0123456789abcdef.secret',
              niarimUserId: 'N0123456789abcdef0123456789abcdef',
              expiresAtEpochMs: 4102444800000,
            );
          },
          revoker: (_) async {},
        );
        await service.init();
        await service.signInInteractively();
        expect(exchanged, ['google-token']);
        expect(store.value, isNotNull);
        expect(
          await service.backendIdToken(),
          'ns1.N0123456789abcdef0123456789abcdef.secret',
        );
        service.dispose();

        // A restart: a fresh service and SDK, the same stored session.
        final sdk2 = _FakeSignIn()..initialization.complete();
        final restarted = GoogleAuthService(
          signIn: sdk2,
          clientId: 'test',
          sessionStore: store,
        );
        addTearDown(restarted.dispose);
        await restarted.init();
        expect(restarted.isSignedIn, isTrue);
        expect(restarted.account?.id, 'first');
        expect(sdk2.lightweightCalls, 0);
        expect(sdk2.authenticateCalls, 0);
      },
    );

    test('explicit logout clears and revokes the session, and the next '
        'sign-in may choose another account', () async {
      final store = _MemorySessionStore(_storedSession());
      final sdk = _FakeSignIn()..initialization.complete();
      final revoked = <String>[];
      final service = GoogleAuthService(
        signIn: sdk,
        clientId: 'test',
        sessionStore: store,
      );
      addTearDown(service.dispose);
      service.bindSessionExchange(
        exchanger: (_) async => const AuthSessionGrant(
          sessionToken: 'ns1.Nfedcba9876543210fedcba9876543210.secret2',
          niarimUserId: 'Nfedcba9876543210fedcba9876543210',
          expiresAtEpochMs: 4102444800000,
        ),
        revoker: (token) async => revoked.add(token),
      );
      await service.init();
      expect(service.isSignedIn, isTrue);

      await service.signOut();

      expect(service.isSignedIn, isFalse);
      expect(service.signedOutByUser, isTrue);
      expect(store.value, isNull);
      expect(revoked, ['ns1.N0123456789abcdef0123456789abcdef.secret']);
      expect(sdk.signOutCalls, 1);

      sdk.nextAccount = _TestAccount(
        id: 'second',
        token: 'google-token-2',
        email: 'second@example.com',
        displayName: 'Second',
      );
      await service.signInInteractively();
      expect(service.account?.id, 'second');
      expect(store.value, contains('second'));
    });

    test('a rejected session token ends a restored sign-in and clears '
        'the stored session', () async {
      final store = _MemorySessionStore(_storedSession());
      final sdk = _FakeSignIn()..initialization.complete();
      final service = GoogleAuthService(
        signIn: sdk,
        clientId: 'test',
        sessionStore: store,
      );
      addTearDown(service.dispose);
      await service.init();
      expect(service.isSignedIn, isTrue);

      final replacement = await service.refreshRejectedBackendIdToken(
        'ns1.N0123456789abcdef0123456789abcdef.secret',
      );

      expect(replacement, isNull);
      expect(service.isSignedIn, isFalse);
      expect(service.signedOutByUser, isFalse);
      expect(store.value, isNull);
    });

    test('a rejected session token is re-exchanged while the Google '
        'account is live', () async {
      final store = _MemorySessionStore();
      final sdk = _FakeSignIn()..initialization.complete();
      sdk.nextAccount = _TestAccount(token: 'google-token');
      var grants = 0;
      final service = GoogleAuthService(
        signIn: sdk,
        clientId: 'test',
        sessionStore: store,
      );
      addTearDown(service.dispose);
      service.bindSessionExchange(
        exchanger: (_) async {
          grants++;
          return AuthSessionGrant(
            sessionToken: 'ns1.N0123456789abcdef0123456789abcdef.secret$grants',
            niarimUserId: 'N0123456789abcdef0123456789abcdef',
            expiresAtEpochMs: 4102444800000,
          );
        },
        revoker: (_) async {},
      );
      await service.init();
      await service.signInInteractively();
      expect(
        await service.backendIdToken(),
        'ns1.N0123456789abcdef0123456789abcdef.secret1',
      );

      final replacement = await service.refreshRejectedBackendIdToken(
        'ns1.N0123456789abcdef0123456789abcdef.secret1',
      );

      expect(replacement, 'ns1.N0123456789abcdef0123456789abcdef.secret2');
      expect(service.isSignedIn, isTrue);
      expect(store.value, contains('secret2'));
    });

    test('a failed Google renewal never replaces the last account while '
        'a session exists', () async {
      final store = _MemorySessionStore();
      final sdk = _FakeSignIn()..initialization.complete();
      sdk.nextAccount = _TestAccount(token: 'google-token');
      final service = GoogleAuthService(
        signIn: sdk,
        clientId: 'test',
        sessionStore: store,
      );
      addTearDown(service.dispose);
      service.bindSessionExchange(
        exchanger: (_) async => const AuthSessionGrant(
          sessionToken: 'ns1.N0123456789abcdef0123456789abcdef.secret',
          niarimUserId: 'N0123456789abcdef0123456789abcdef',
          expiresAtEpochMs: 4102444800000,
        ),
        revoker: (_) async {},
      );
      await service.init();
      await service.signInInteractively();

      // The OS returns a different account at renewal time.
      sdk.lightweight = () async =>
          _TestAccount(id: 'second', token: 'other-token');
      final replacement = await service.refreshRejectedBackendIdToken(
        'google-token',
      );

      expect(replacement, isNull);
      expect(service.isSignedIn, isTrue);
      expect(service.account?.id, 'first');
      expect(
        await service.backendIdToken(),
        'ns1.N0123456789abcdef0123456789abcdef.secret',
      );
    });

    test('YouTube authorization after a restart asks for the remembered '
        'account, never the chooser', () async {
      final sdk = _FakeSignIn()..initialization.complete();
      final asked = <(String, String, bool)>[];
      final service = GoogleAuthService(
        signIn: sdk,
        clientId: 'test',
        sessionStore: _MemorySessionStore(_storedSession()),
        rememberedYoutubeTokenProvider:
            (
              scopes, {
              required accountId,
              required email,
              required promptIfNecessary,
            }) async {
              asked.add((accountId, email, promptIfNecessary));
              return 'youtube-token';
            },
      );
      addTearDown(service.dispose);
      await service.init();

      expect(
        await service.youtubeUploadAccessToken(promptIfNecessary: true),
        'youtube-token',
      );
      expect(asked, [('first', 'first@example.com', true)]);
      expect(sdk.authenticateCalls, 0);
      expect(sdk.lightweightCalls, 0);
    });

    test('the SDK signing out does not end a restored session', () async {
      final sdk = _FakeSignIn()..initialization.complete();
      final service = GoogleAuthService(
        signIn: sdk,
        clientId: 'test',
        sessionStore: _MemorySessionStore(_storedSession()),
      );
      addTearDown(service.dispose);
      await service.init();
      expect(service.isSignedIn, isTrue);

      sdk._events.add(GoogleSignInAuthenticationEventSignOut());
      await Future<void>.delayed(Duration.zero);

      expect(service.isSignedIn, isTrue);
      expect(service.account?.id, 'first');
    });

    test('malformed stored session data is dropped at startup', () async {
      final store = _MemorySessionStore('not json');
      final sdk = _FakeSignIn()..initialization.complete();
      final service = GoogleAuthService(
        signIn: sdk,
        clientId: 'test',
        sessionStore: store,
      );
      addTearDown(service.dispose);

      await service.init();

      expect(service.isSignedIn, isFalse);
      expect(store.value, isNull);
      expect(sdk.lightweightCalls, 0);
    });

    test('a secure-storage read failure neither fails startup nor '
        'destroys the stored session', () async {
      final store = _MemorySessionStore(_storedSession())..failRead = true;
      final sdk = _FakeSignIn()..initialization.complete();
      final service = GoogleAuthService(
        signIn: sdk,
        clientId: 'test',
        sessionStore: store,
      );
      addTearDown(service.dispose);

      await service.init();

      expect(service.isInitialized, isTrue);
      expect(service.isSignedIn, isFalse);
      expect(store.clearCalls, 0);
    });

    test('a failed session exchange keeps the live sign-in on Google '
        'ID tokens', () async {
      final store = _MemorySessionStore();
      final sdk = _FakeSignIn()..initialization.complete();
      sdk.nextAccount = _TestAccount(token: 'google-token');
      final service = GoogleAuthService(
        signIn: sdk,
        clientId: 'test',
        sessionStore: store,
      );
      addTearDown(service.dispose);
      service.bindSessionExchange(
        exchanger: (_) async => throw StateError('backend unavailable'),
        revoker: (_) async {},
      );
      await service.init();

      await service.signInInteractively();

      expect(service.isSignedIn, isTrue);
      expect(store.value, isNull);
      expect(await service.backendIdToken(), 'google-token');
    });

    test('switching accounts while a session is being established still '
        'stores a session for the new account', () async {
      final store = _MemorySessionStore();
      final sdk = _FakeSignIn()..initialization.complete();
      sdk.nextAccount = _TestAccount(token: 'token-first');
      final firstExchange = Completer<AuthSessionGrant>();
      final exchanged = <String>[];
      final revoked = <String>[];
      final service = GoogleAuthService(
        signIn: sdk,
        clientId: 'test',
        sessionStore: store,
      );
      addTearDown(service.dispose);
      service.bindSessionExchange(
        exchanger: (idToken) {
          exchanged.add(idToken);
          if (idToken == 'token-first') return firstExchange.future;
          return Future.value(
            const AuthSessionGrant(
              sessionToken: 'ns1.Nfedcba9876543210fedcba9876543210.secret2',
              niarimUserId: 'Nfedcba9876543210fedcba9876543210',
              expiresAtEpochMs: 4102444800000,
            ),
          );
        },
        revoker: (token) async => revoked.add(token),
      );
      await service.init();

      final signingIn = service.signInInteractively();
      // Let the first account's exchange get under way, then the SDK
      // reports a switch to the second account.
      for (var i = 0; i < 20 && exchanged.isEmpty; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(exchanged, ['token-first']);
      sdk.emitSignIn(
        _TestAccount(
          id: 'second',
          token: 'token-second',
          email: 'second@example.com',
          displayName: 'Second',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(service.account?.id, 'second');

      firstExchange.complete(
        const AuthSessionGrant(
          sessionToken: 'ns1.N0123456789abcdef0123456789abcdef.secret',
          niarimUserId: 'N0123456789abcdef0123456789abcdef',
          expiresAtEpochMs: 4102444800000,
        ),
      );
      await signingIn;
      for (var i = 0; i < 20 && exchanged.length < 2; i++) {
        await Future<void>.delayed(Duration.zero);
      }

      // The first account's just-issued session is revoked, and the
      // second account gets its own stored session without waiting for
      // a later backend call.
      expect(exchanged, ['token-first', 'token-second']);
      expect(revoked, ['ns1.N0123456789abcdef0123456789abcdef.secret']);
      expect(store.value, contains('second'));
      expect(
        await service.backendIdToken(),
        'ns1.Nfedcba9876543210fedcba9876543210.secret2',
      );
    });
  });
}
