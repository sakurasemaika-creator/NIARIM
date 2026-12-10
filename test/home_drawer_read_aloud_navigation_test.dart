import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/l10n/irodori_read_aloud_labels.dart';
import 'package:niarim/screens/home/widgets/home_drawer.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:provider/provider.dart';

class _TestAccount extends Fake implements GoogleSignInAccount {
  @override
  String get id => 'drawer-test';
}

class _TestAuth extends GoogleAuthService {
  @override
  GoogleSignInAccount? get account => _TestAccount();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the create-work drawer opens both editing destinations', (
    tester,
  ) async {
    final auth = _TestAuth();
    final community = CommunityService();
    final homeKey = GlobalKey<ScaffoldState>();
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, state) => Scaffold(
            key: homeKey,
            endDrawer: const HomeDrawer(),
            body: const SizedBox.expand(),
          ),
        ),
        GoRoute(
          path: '/autofill-presets',
          builder: (context, state) =>
              const Scaffold(body: Text('autofill presets destination')),
        ),
        GoRoute(
          path: '/read-aloud-editor',
          builder: (context, state) =>
              const Scaffold(body: Text('read-aloud editor destination')),
        ),
      ],
    );
    addTearDown(router.dispose);
    addTearDown(auth.dispose);
    addTearDown(community.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoogleAuthService?>.value(value: auth),
          ChangeNotifierProvider<CommunityService>.value(value: community),
        ],
        child: MaterialApp.router(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    homeKey.currentState!.openEndDrawer();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('homeAutofillPresetsMenuItem')), findsOneWidget);
    expect(find.byKey(const Key('homeReadAloudEditorMenuItem')), findsOneWidget);

    await tester.tap(find.byKey(const Key('homeAutofillPresetsMenuItem')));
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.last.matchedLocation,
        '/autofill-presets');
    expect(find.text('autofill presets destination'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    homeKey.currentState!.openEndDrawer();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('homeReadAloudEditorMenuItem')));
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.last.matchedLocation,
        '/read-aloud-editor');
    expect(find.text('read-aloud editor destination'), findsOneWidget);
  });

  testWidgets('the standalone editor menu title is localized', (tester) async {
    final auth = _TestAuth();
    final community = CommunityService();
    final homeKey = GlobalKey<ScaffoldState>();
    addTearDown(auth.dispose);
    addTearDown(community.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoogleAuthService?>.value(value: auth),
          ChangeNotifierProvider<CommunityService>.value(value: community),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            key: homeKey,
            endDrawer: const HomeDrawer(),
            body: const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    homeKey.currentState!.openEndDrawer();
    await tester.pumpAndSettle();

    expect(
      find.text(IrodoriReadAloudLabels.of(tester.element(find.byType(Drawer))).drawerMenuTitle),
      findsOneWidget,
    );
  });
}
