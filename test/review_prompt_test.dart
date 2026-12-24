import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/settings/settings_screen.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/review_prompt_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/plaza_review_viewing_tracker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Premium extends ChangeNotifier implements PremiumService {
  @override
  bool get isPremium => false;
  @override
  bool isFeatureAvailable(PremiumFeature feature) => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 評価依頼（所有者の決定、2026-12-24）：書き出し完了のたびに毎回、
/// 作品広場は累計30分ごとに月1回まで、設定に常設導線。Windowsでは
/// ポップアップを出さず、設定の導線だけストアを開く。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('書き出し完了', () {
    test('Androidでは完了のたびに毎回依頼する', () async {
      var requests = 0;
      final service = ReviewPromptService(
        isAndroid: true,
        isWindows: false,
        requestReview: () async {
          requests++;
          return true;
        },
      );
      for (var i = 0; i < 3; i++) {
        expect(await service.requestAfterExport(), isTrue);
      }
      expect(requests, 3);
    });

    test('Windowsとその他の環境では依頼せず、失敗も吸収する', () async {
      var requests = 0;
      for (final service in [
        ReviewPromptService(
          isAndroid: false,
          isWindows: true,
          requestReview: () async {
            requests++;
            return true;
          },
        ),
        ReviewPromptService(
          isAndroid: false,
          isWindows: false,
          requestReview: () async {
            requests++;
            return true;
          },
        ),
      ]) {
        expect(await service.requestAfterExport(), isFalse);
      }
      expect(requests, 0);

      final failing = ReviewPromptService(
        isAndroid: true,
        isWindows: false,
        requestReview: () async => throw StateError('no store'),
      );
      expect(await failing.requestAfterExport(), isFalse);
    });
  });

  group('作品広場の累計視聴', () {
    test('累計30分で1回、同じ月は2回目を出さず、翌月また出せる', () async {
      var requests = 0;
      var now = DateTime(2026, 12, 24, 12);
      final service = ReviewPromptService(
        isAndroid: true,
        isWindows: false,
        now: () => now,
        requestReview: () async {
          requests++;
          return true;
        },
      );

      expect(
        await service.recordPlazaViewing(const Duration(minutes: 29)),
        isFalse,
      );
      expect(requests, 0);
      expect(
        await service.recordPlazaViewing(const Duration(minutes: 1)),
        isTrue,
      );
      expect(requests, 1);

      // 同じ月にさらに30分見ても出さない。たまった分は消費され、
      // 翌月はまた30分見てからになる。
      expect(
        await service.recordPlazaViewing(const Duration(minutes: 30)),
        isFalse,
      );
      now = DateTime(2027, 1, 1, 12);
      expect(
        await service.recordPlazaViewing(const Duration(minutes: 29)),
        isFalse,
      );
      expect(requests, 1);
      expect(
        await service.recordPlazaViewing(const Duration(minutes: 1)),
        isTrue,
      );
      expect(requests, 2);
    });

    test('30分を超えた端数は次の累計に残る', () async {
      var requests = 0;
      var now = DateTime(2026, 12, 24, 12);
      final service = ReviewPromptService(
        isAndroid: true,
        isWindows: false,
        now: () => now,
        requestReview: () async {
          requests++;
          return true;
        },
      );
      expect(
        await service.recordPlazaViewing(const Duration(minutes: 45)),
        isTrue,
      );
      now = DateTime(2027, 1, 24, 12);
      // 残りの15分に15分足すと30分になる。
      expect(
        await service.recordPlazaViewing(const Duration(minutes: 15)),
        isTrue,
      );
      expect(requests, 2);
    });

    test('Windowsでは数えも依頼もしない', () async {
      var requests = 0;
      final service = ReviewPromptService(
        isAndroid: false,
        isWindows: true,
        requestReview: () async {
          requests++;
          return true;
        },
      );
      expect(
        await service.recordPlazaViewing(const Duration(hours: 2)),
        isFalse,
      );
      expect(requests, 0);
    });

    test('同時の記録でも累計を取りこぼさない', () async {
      var requests = 0;
      final service = ReviewPromptService(
        isAndroid: true,
        isWindows: false,
        now: () => DateTime(2026, 12, 24, 12),
        requestReview: () async {
          requests++;
          return true;
        },
      );
      final results = await Future.wait([
        service.recordPlazaViewing(const Duration(minutes: 15)),
        service.recordPlazaViewing(const Duration(minutes: 15)),
      ]);
      expect(results, [false, true]);
      expect(requests, 1);
    });
  });

  group('設定の常設導線', () {
    test('AndroidとWindowsではストアを開き、それ以外では開けない', () async {
      var opens = 0;
      Future<void> opener() async => opens++;
      expect(
        await ReviewPromptService(
          isAndroid: true,
          isWindows: false,
          openStoreListing: opener,
        ).openStoreListing(),
        isTrue,
      );
      expect(
        await ReviewPromptService(
          isAndroid: false,
          isWindows: true,
          openStoreListing: opener,
        ).openStoreListing(),
        isTrue,
      );
      expect(opens, 2);
      expect(
        await ReviewPromptService(
          isAndroid: false,
          isWindows: false,
          openStoreListing: opener,
        ).openStoreListing(),
        isFalse,
      );
      expect(opens, 2);
      expect(
        await ReviewPromptService(
          isAndroid: true,
          isWindows: false,
          openStoreListing: () async => throw StateError('no store'),
        ).openStoreListing(),
        isFalse,
      );
    });

    test('7言語すべてに文言がある', () {
      for (final locale in AppLocalizations.supportedLocales) {
        final l10n = lookupAppLocalizations(locale);
        expect(l10n.settingsRateAppTitle, isNotEmpty, reason: '$locale');
        expect(l10n.settingsRateAppSubtitle, isNotEmpty, reason: '$locale');
        expect(l10n.settingsRateAppLinkFailed, isNotEmpty, reason: '$locale');
      }
    });

    testWidgets('設定の行を押すとストアを開く', (tester) async {
      var opens = 0;
      final service = ReviewPromptService(
        isAndroid: true,
        isWindows: false,
        openStoreListing: () async => opens++,
      );
      await _pumpSettings(tester, service);
      final row = find.text('アプリを評価する');
      await tester.scrollUntilVisible(row, 180);
      expect(row, findsOneWidget);
      expect(find.text('ストアで評価・レビューを書く'), findsOneWidget);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(opens, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('開けない環境では知らせを出す', (tester) async {
      final service = ReviewPromptService(
        isAndroid: false,
        isWindows: false,
        openStoreListing: () async {},
      );
      await _pumpSettings(tester, service);
      final row = find.text('アプリを評価する');
      await tester.scrollUntilVisible(row, 180);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text('ストアを開けませんでした。'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('広場の視聴時間の計測', () {
    testWidgets('最前面の間だけ数え、累計30分で依頼する', (tester) async {
      var requests = 0;
      var now = DateTime(2026, 12, 24, 12);
      final service = ReviewPromptService(
        isAndroid: true,
        isWindows: false,
        now: () => now,
        requestReview: () async {
          requests++;
          return true;
        },
      );
      late BuildContext plazaContext;
      await tester.pumpWidget(
        MaterialApp(
          home: PlazaReviewViewingTracker(
            service: service,
            now: () => now,
            child: Builder(
              builder: (context) {
                plazaContext = context;
                return const Scaffold(body: Text('plaza'));
              },
            ),
          ),
        ),
      );

      now = now.add(const Duration(minutes: 20));
      await tester.pump(const Duration(seconds: 10));
      await tester.pump();
      expect(requests, 0);

      // 上にダイアログが開いている間は数えない。
      showDialog<void>(
        context: plazaContext,
        builder: (_) => const AlertDialog(content: Text('dialog')),
      );
      await tester.pumpAndSettle();
      now = now.add(const Duration(minutes: 20));
      await tester.pump(const Duration(seconds: 10));
      await tester.pump();
      expect(requests, 0);
      Navigator.of(plazaContext).pop();
      await tester.pumpAndSettle();

      now = now.add(const Duration(minutes: 10));
      await tester.pump(const Duration(seconds: 10));
      await tester.pump();
      expect(requests, 1);
    });

    testWidgets('画面を閉じるときの端数も累計に残る', (tester) async {
      var requests = 0;
      var now = DateTime(2026, 12, 24, 12);
      final service = ReviewPromptService(
        isAndroid: true,
        isWindows: false,
        now: () => now,
        requestReview: () async {
          requests++;
          return true;
        },
      );
      await service.recordPlazaViewing(const Duration(minutes: 25));
      await tester.pumpWidget(
        MaterialApp(
          home: PlazaReviewViewingTracker(
            service: service,
            now: () => now,
            child: const Scaffold(body: Text('plaza')),
          ),
        ),
      );
      now = now.add(const Duration(minutes: 5));
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump();
      expect(requests, 1);
    });
  });

  test('書き出し完了と広場の各画面に組み込まれている', () {
    String read(String path) => File(path).readAsStringSync();
    // 動画・GIF等と連番PNGの2つの完了経路。
    expect(
      'requestAfterExport'
          .allMatches(read('lib/screens/export/export_screen.dart'))
          .length,
      greaterThanOrEqualTo(2),
    );
    expect(
      read('lib/screens/project/making_screen.dart'),
      contains('requestAfterExport'),
    );
    // 広場の一覧と作品の詳細（router）、縦画面モード。
    expect(
      'PlazaReviewViewingTracker'.allMatches(read('lib/router.dart')).length,
      greaterThanOrEqualTo(2),
    );
    expect(
      read('lib/screens/community/widgets/community_shorts_viewer.dart'),
      contains('PlazaReviewViewingTracker'),
    );
  });
}

Future<void> _pumpSettings(
  WidgetTester tester,
  ReviewPromptService service,
) async {
  final settings = SettingsService();
  final themes = ThemeService();
  final router = GoRouter(
    initialLocation: '/settings',
    routes: [
      GoRoute(
        path: '/settings',
        builder: (_, _) => SettingsScreen(reviewPromptService: service),
      ),
    ],
  );
  addTearDown(router.dispose);
  addTearDown(settings.dispose);
  addTearDown(themes.dispose);
  // 設定の一覧全部が収まる高さ（下の方の行を押せるように）。
  tester.view.physicalSize = const Size(480, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(value: settings),
        ChangeNotifierProvider<PremiumService>(create: (_) => _Premium()),
        ChangeNotifierProvider(create: (_) => CommunityService()),
        ChangeNotifierProvider(create: (_) => GoogleAuthService()),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: themes.themeDataFor(const Locale('ja')),
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
}
