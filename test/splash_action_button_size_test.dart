import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/splash/splash_screen.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

/// 1920px の起動画面で、2つの導線ボタンの大きさと3要素の間隔を測る。
/// 1920px ではボタンが大きすぎ（約340×290px）、3要素の間隔も狭かった。
/// 目標：ボタン約300×260px、3要素の間隔 約160px。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;
  setUp(() {
    SharedPreferences.setMockInitialValues({'first_launch': false});
    tempDir = Directory.systemTemp.createTempSync('niarim_splash_size_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Finder svgAsset(String name) => find.byWidgetPredicate(
    (w) =>
        w is SvgPicture &&
        w.bytesLoader is SvgAssetLoader &&
        (w.bytesLoader as SvgAssetLoader).assetName == name,
  );

  Future<void> pumpSplash(WidgetTester tester, Size size) async {
    await loadAppFonts(tester);
    final providers = (await tester.runAsync(buildAppProviders))!;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) => MediaQuery(
            data: MediaQueryData(size: size),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: context.watch<ThemeService>().themeData,
              locale: const Locale('ja'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: const SplashScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('1920px: buttons are about 300px wide with about 160px gaps', (
    tester,
  ) async {
    for (final size in const [Size(1920, 1080), Size(1920, 1200)]) {
      await pumpSplash(tester, size);
      // The visible gradient tile is the Ink inside the button.
      final communityTile = tester.getRect(
        find.descendant(
          of: find.byKey(const Key('splashCommunityActionButton')),
          matching: find.byType(Ink),
        ),
      );
      final createTile = tester.getRect(
        find.descendant(
          of: find.byKey(const Key('splashCreateActionButton')),
          matching: find.byType(Ink),
        ),
      );
      final community = tester.getRect(
        find.byKey(const Key('splashCommunityActionButton')),
      );
      final create = tester.getRect(
        find.byKey(const Key('splashCreateActionButton')),
      );
      final title = tester.getRect(svgAsset('assets/logo/title_logo.svg'));
      // 横画面は左が「作品をつくる」、右が「作品広場」（2026-12-16決定。
      // 縦画面の上から下と同じ順）。間隔はロゴの左右で測る。
      expect(create.right, lessThan(title.left), reason: 'create is left');
      expect(
        community.left,
        greaterThan(title.right),
        reason: 'community is right',
      );
      final gapBefore = title.left - create.right;
      final gapAfter = community.left - title.right;
      debugPrint(
        '$size communityTile=$communityTile createTile=$createTile '
        'gapBefore=$gapBefore gapAfter=$gapAfter',
      );
      expect(
        communityTile.width,
        inInclusiveRange(280, 320),
        reason: 'button width at $size: $communityTile',
      );
      expect(
        communityTile.height,
        inInclusiveRange(240, 320),
        reason: 'button height at $size: $communityTile',
      );
      expect(
        createTile.width,
        inInclusiveRange(280, 320),
        reason: 'button width at $size: $createTile',
      );
      expect(
        (communityTile.height - createTile.height).abs(),
        lessThanOrEqualTo(1.0),
        reason: 'tiles differ: $communityTile vs $createTile',
      );
      expect(
        gapBefore,
        inInclusiveRange(140, 180),
        reason: 'gap before logo at $size: $gapBefore',
      );
      expect(
        gapAfter,
        inInclusiveRange(140, 180),
        reason: 'gap after logo at $size: $gapAfter',
      );
    }
  });
}
