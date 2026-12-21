import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/utils/runtime_platform.dart';
import 'package:niarim/widgets/ad_banner_mock_widget.dart';
import 'package:niarim/widgets/house_ad_banner.dart';
import 'package:provider/provider.dart';

class _Free extends PremiumService {
  @override
  bool get isPremium => false;
}

class _Member extends PremiumService {
  @override
  bool get isPremium => true;
}

Widget _app(Widget home, {Locale locale = const Locale('ja')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: home)),
  );
}

void main() {
  group('houseAdRotation', () {
    test('URL未設定のSNSはローテーションに入らない', () {
      final rotation = houseAdRotation(hidePremiumPromotion: false);
      expect(rotation, [
        HouseAdDestination.premium,
        HouseAdDestination.youtube,
        HouseAdDestination.niarimHp,
        HouseAdDestination.miranimaHp,
      ]);
    });

    test('プレミアム加入者にはプレミアム宣伝を出さない', () {
      final rotation = houseAdRotation(hidePremiumPromotion: true);
      expect(rotation, isNot(contains(HouseAdDestination.premium)));
      expect(rotation, contains(HouseAdDestination.youtube));
    });

    test('URLを設定すればSNSが有効化される', () {
      const config = HouseAdConfig(
        urls: {
          HouseAdDestination.youtube: 'https://www.youtube.com/@x',
          HouseAdDestination.x: 'https://x.com/example',
          HouseAdDestination.tiktok: 'https://www.tiktok.com/@example',
          HouseAdDestination.instagram: 'https://www.instagram.com/example',
          HouseAdDestination.niarimHp: 'https://niarim.miranima-studio.com/',
          HouseAdDestination.miranimaHp: 'https://miranima-studio.com/',
        },
      );
      final rotation = houseAdRotation(
        hidePremiumPromotion: false,
        config: config,
      );
      expect(rotation.length, HouseAdDestination.values.length);
    });
  });

  group('HouseAdBanner', () {
    for (final size in const [
      Size(728, 90),
      Size(468, 60),
      Size(320, 50),
      Size(300, 250),
    ]) {
      testWidgets('${size.width}x${size.height}で全宣伝先が崩れない', (tester) async {
        tester.view.physicalSize = const Size(1600, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        const config = HouseAdConfig(
          urls: {
            HouseAdDestination.youtube: 'https://www.youtube.com/@x',
            HouseAdDestination.x: 'https://x.com/example',
            HouseAdDestination.tiktok: 'https://www.tiktok.com/@example',
            HouseAdDestination.instagram: 'https://www.instagram.com/example',
            HouseAdDestination.niarimHp: 'https://niarim.miranima-studio.com/',
            HouseAdDestination.miranimaHp: 'https://miranima-studio.com/',
          },
        );
        for (var i = 0; i < HouseAdDestination.values.length; i++) {
          await tester.pumpWidget(
            _app(
              HouseAdBanner(
                key: ValueKey(i),
                size: size,
                hidePremiumPromotion: false,
                config: config,
                initialIndex: i,
                rotationInterval: const Duration(hours: 1),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull, reason: 'index $i');
          expect(
            find.byKey(Key('house-ad-${HouseAdDestination.values[i].name}')),
            findsOneWidget,
          );
        }
      });
    }

    testWidgets('SNS見出しはMIRANIMA公式＋プラットフォーム名', (tester) async {
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          const HouseAdBanner(
            size: Size(728, 90),
            hidePremiumPromotion: false,
            initialIndex: 1,
            rotationInterval: Duration(hours: 1),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('MIRANIMA公式YouTube'), findsOneWidget);
      expect(find.text('動画を見る'), findsOneWidget);
    });

    testWidgets('タップで宣伝先が渡る', (tester) async {
      HouseAdDestination? tapped;
      await tester.pumpWidget(
        _app(
          HouseAdBanner(
            size: const Size(728, 90),
            hidePremiumPromotion: false,
            initialIndex: 0,
            rotationInterval: const Duration(hours: 1),
            onTapDestination: (destination) => tapped = destination,
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('house-ad-premium')));
      expect(tapped, HouseAdDestination.premium);
    });
  });

  group('Windows枠への差し替え', () {
    setUp(() => debugIsWindowsDesktopOverride = true);
    tearDown(() => debugIsWindowsDesktopOverride = null);

    // PC幅のレール画面（/home）では、バナーは画面全体の上ではなく
    // レール右の本文側の固定枠（PcRailBannerSlot）に入る
    // （2026-12-21。レールごと押し下げて跳ねさせない）。
    Widget frame(PremiumService premium) {
      return ChangeNotifierProvider<PremiumService>.value(
        value: premium,
        child: _app(
          const AdPersistentRootFrame(
            route: '/home',
            child: Column(
              children: [
                PcRailBannerSlot(route: '/home'),
                Expanded(child: SizedBox.expand(child: Text('page'))),
              ],
            ),
          ),
        ),
      );
    }

    testWidgets('上部枠に自社宣伝が出る', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(frame(_Free()));
      await tester.pump();
      expect(find.byType(HouseAdBanner), findsOneWidget);
    });

    testWidgets('プレミアム加入者にも上部枠が出る', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(frame(_Member()));
      await tester.pump();
      expect(find.byType(HouseAdBanner), findsOneWidget);
      expect(find.byKey(const Key('house-ad-premium')), findsNothing);
    });

    testWidgets('処理中ダイアログ枠に300x250の自社宣伝が出る', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider<PremiumService>.value(
          value: _Member(),
          child: _app(const AdMediumRectangleMockWidget()),
        ),
      );
      await tester.pump();
      final banner = tester.widget<HouseAdBanner>(find.byType(HouseAdBanner));
      expect(banner.size, const Size(300, 250));
      expect(banner.hidePremiumPromotion, isTrue);
    });
  });
}
