// 監査順位5/9：アカウント切替・ログイン・ログアウトの競合。
//
// 切替やログアウトの最中に届く非同期の完了が、前の アカウントの
// 書き込みを次のアカウントで送ったり、消えたはずのアカウントを
// 復活させたり、新しいログインを終わらせたりしないことを確かめる。
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/widgets/community_plaza_menu.dart';
import 'package:niarim/screens/rewards/membership_benefits_screen.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSignIn implements GoogleSignIn {
  final _events = StreamController<GoogleSignInAuthenticationEvent>.broadcast();
  int signOutCalls = 0;

  @override
  Future<void> initialize({
    String? clientId,
    String? serverClientId,
    String? nonce,
    String? hostedDomain,
  }) async {}

  @override
  Stream<GoogleSignInAuthenticationEvent> get authenticationEvents =>
      _events.stream;

  void emitSignIn(GoogleSignInAccount user) =>
      _events.add(GoogleSignInAuthenticationEventSignIn(user: user));

  @override
  Future<void> signOut() async => signOutCalls++;

  @override
  bool supportsAuthenticate() => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Account implements GoogleSignInAccount {
  _Account(this.id, this.token, {this.gate});

  @override
  final String id;
  final String token;

  /// When set, YouTube scope authorization waits for it (the consent
  /// screen is up).
  final Completer<void>? gate;

  @override
  String get email => '$id@example.com';
  @override
  String get displayName => id;
  @override
  String? get photoUrl => null;
  @override
  GoogleSignInAuthentication get authentication =>
      GoogleSignInAuthentication(idToken: token);
  @override
  GoogleSignInAuthorizationClient get authorizationClient =>
      _Authorization(gate);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Authorization implements GoogleSignInAuthorizationClient {
  _Authorization(this.gate);
  final Completer<void>? gate;

  @override
  Future<GoogleSignInClientAuthorization?> authorizationForScopes(
    List<String> scopes,
  ) async => null;

  @override
  Future<GoogleSignInClientAuthorization> authorizeScopes(
    List<String> scopes,
  ) async {
    await gate?.future;
    return const GoogleSignInClientAuthorization(accessToken: 'youtube');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Store implements AuthSessionStore {
  _Store([this.value]);
  String? value;
  Completer<void>? writeGate;
  Completer<void>? clearGate;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String newValue) async {
    await writeGate?.future;
    value = newValue;
  }

  @override
  Future<void> clear() async {
    await clearGate?.future;
    value = null;
  }
}

String _stored(String id, String token) => jsonEncode({
  'version': 1,
  'googleAccountId': id,
  'email': '$id@example.com',
  'displayName': id,
  'niarimUserId': 'N$id',
  'sessionToken': token,
  'expiresAtEpochMs': 4102444800000,
});

Future<void> _pump([int times = 20]) async {
  for (var i = 0; i < times; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test('a transient retry is not resent under the account switched to '
      'while backing off', () async {
    var token = 'ns1.first';
    final sent = <String?>[];
    final api = NiarimApiClient(
      baseUrl: 'https://example.invalid',
      retryBackoff: const Duration(milliseconds: 1),
      tokenProvider: () async => token,
      httpClient: MockClient((request) async {
        sent.add(request.headers['authorization']);
        // The user switches accounts after the first attempt fails.
        token = 'ns1.second';
        return http.Response('{"code":"INTERNAL"}', 500);
      }),
    );
    addTearDown(api.close);
    await expectLater(
      api.postJson('/works', retries: 1, body: {'youtubeVideoId': 'v'}),
      throwsA(isA<NiarimApiException>()),
    );
    expect(sent, ['Bearer ns1.first']);
  });

  test('a transient retry still resends for the same account', () async {
    var calls = 0;
    final api = NiarimApiClient(
      baseUrl: 'https://example.invalid',
      retryBackoff: const Duration(milliseconds: 1),
      tokenProvider: () async => 'ns1.first',
      httpClient: MockClient((request) async {
        calls++;
        return calls == 1
            ? http.Response('{"code":"INTERNAL"}', 500)
            : http.Response('{}', 200);
      }),
    );
    addTearDown(api.close);
    await api.postJson('/works', retries: 1, body: {'youtubeVideoId': 'v'});
    expect(calls, 2);
  });

  test('a session write landing after logout does not resurrect the '
      'account on the next launch', () async {
    final store = _Store()..writeGate = Completer<void>();
    final sdk = _FakeSignIn();
    final auth = GoogleAuthService(
      signIn: sdk,
      clientId: 'test',
      sessionStore: store,
    );
    addTearDown(auth.dispose);
    auth.bindSessionExchange(
      exchanger: (_) async => const AuthSessionGrant(
        sessionToken: 'ns1.first.secret',
        niarimUserId: 'Nfirst',
        expiresAtEpochMs: 4102444800000,
      ),
      revoker: (_) async {},
    );
    await auth.init();
    sdk.emitSignIn(_Account('first', 'google-first'));
    await _pump();
    expect(auth.isSignedIn, isTrue);

    // Logout while the session write is still in flight.
    final signingOut = auth.signOut();
    await _pump();
    store.writeGate!.complete();
    await signingOut;
    await _pump();
    expect(auth.isSignedIn, isFalse);
    expect(store.value, isNull);
  });

  test('an erased-account answer during a YouTube consent still signs '
      'the erased account out afterwards', () async {
    final store = _Store(_stored('first', 'ns1.first.secret'));
    final sdk = _FakeSignIn();
    final gate = Completer<void>();
    final auth = GoogleAuthService(
      signIn: sdk,
      clientId: 'test',
      sessionStore: store,
    );
    addTearDown(auth.dispose);
    await auth.init();
    sdk.emitSignIn(_Account('first', 'google-first', gate: gate));
    await _pump();

    final consent = auth.youtubeUploadAccessToken(promptIfNecessary: true);
    await _pump();
    await auth.signOutDeletedAccount('ns1.first.secret');
    expect(auth.isSignedIn, isTrue); // consent still running
    gate.complete();
    await consent;
    await _pump();
    expect(auth.isSignedIn, isFalse);
    expect(store.value, isNull);
  });

  test('a refused session does not end the account switched to while it '
      'was being cleared', () async {
    final store = _Store(_stored('first', 'ns1.first.secret'))
      ..clearGate = Completer<void>();
    final sdk = _FakeSignIn();
    final auth = GoogleAuthService(
      signIn: sdk,
      clientId: 'test',
      sessionStore: store,
    );
    addTearDown(auth.dispose);
    await auth.init();
    expect(auth.account?.id, 'first');

    final refresh = auth.refreshRejectedBackendIdToken('ns1.first.secret');
    await _pump();
    sdk.emitSignIn(_Account('second', 'google-second'));
    await _pump();
    expect(auth.account?.id, 'second');
    store.clearGate!.complete();
    expect(await refresh, isNull);
    expect(auth.account?.id, 'second');
  });

  group('membership account buttons', () {
    setUp(() => SharedPreferences.setMockInitialValues({'language': 'ja'}));

    Future<_CountingAuth> open(WidgetTester tester, Size size) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = _CountingAuth();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PremiumService>.value(
              value: PremiumService(),
            ),
            ChangeNotifierProvider<SettingsService>.value(
              value: SettingsService(),
            ),
            ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
            ChangeNotifierProvider<CommunityService>.value(
              value: CommunityService(),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: MembershipBenefitsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return auth;
    }

    testWidgets('double taps do not stack deletion dialogs or throw', (
      tester,
    ) async {
      final auth = await open(tester, const Size(390, 844));
      final delete = find.byKey(const Key('membershipDeleteAccountButton'));
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      await tester.tap(delete, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('accountDeletionConfirmDialog')),
        findsOneWidget,
      );
      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('accountDeletionConfirmDialog')),
        findsNothing,
      );

      final signOut = find.byKey(const Key('membershipSignOutButton'));
      await tester.ensureVisible(signOut);
      await tester.tap(signOut);
      await tester.tap(signOut, warnIfMissed: false);
      await tester.pump();
      expect(auth.signOutCalls, 1);
      auth.gate.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('no overflow at SP390, PC1440 and doubled text', (
      tester,
    ) async {
      for (final (size, scale) in [
        (const Size(390, 844), 1.0),
        (const Size(1440, 900), 1.0),
        (const Size(390, 844), 2.0),
        (const Size(844, 390), 1.0),
      ]) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<PremiumService>.value(
                value: PremiumService(),
              ),
              ChangeNotifierProvider<SettingsService>.value(
                value: SettingsService(),
              ),
              ChangeNotifierProvider<GoogleAuthService>.value(
                value: _CountingAuth(),
              ),
              ChangeNotifierProvider<CommunityService>.value(
                value: CommunityService(),
              ),
            ],
            child: MaterialApp(
              locale: const Locale('ja'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const MembershipBenefitsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size x$scale');
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  });

  testWidgets('plaza menu and switch dialog do not stack on double tap', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ja'});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<PremiumService>.value(value: PremiumService()),
          ChangeNotifierProvider<GoogleAuthService>.value(
            value: _CountingAuth(),
          ),
          ChangeNotifierProvider<CommunityService>.value(
            value: CommunityService(),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: CommunityPlazaMenuButton(
              onMyWorks: () {},
              onMuteSettings: () {},
              onBlockedUsers: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final menu = find.byKey(const Key('communityPlazaMenuButton'));
    await tester.tap(menu);
    await tester.tap(menu, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('communityPlazaMenu')), findsOneWidget);

    final account = find.byKey(const Key('communityPlazaMenuAccount'));
    await tester.tap(account);
    await tester.tap(account, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('communityPlazaAccountSwitchDialog')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

class _CountingAuth extends GoogleAuthService {
  final _user = _Account('first', 'google-first');
  final gate = Completer<void>();
  int signOutCalls = 0;

  @override
  GoogleSignInAccount? get account => _user;
  @override
  bool get isConfigured => true;
  @override
  Future<void> signOut() async {
    signOutCalls++;
    await gate.future;
  }
}
