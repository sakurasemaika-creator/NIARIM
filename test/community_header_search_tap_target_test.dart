// 再監査・領域Dの続きの回帰: 作品広場のPC常設検索欄のタップ領域。
//
// PC設定の常設検索欄（f10734f6で48px化）と同型で、広場のヘッダー検索欄
// （communityHeaderSearchInput）も高さ40pxのまま残り、タップ領域の決まり
// （44px以上）を割っていた。48px＋角丸24pxになり、下端を押しても
// フォーカスが入ることを確かめる。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/config/font_fallback.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (locale, size, scale) in <(String, Size, double)>[
    ('ja', const Size(1024, 768), 1),
    ('fr', const Size(1440, 900), 1),
    ('es', const Size(1024, 768), 2),
    ('ja', const Size(1024, 479), 1),
    ('fr', const Size(1023, 768), 1),
  ]) {
    testWidgets('PC plaza header search keeps 44px tap target '
        '$locale ${size.width}x${size.height} x$scale', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final themes = ThemeService();
      await themes.init();
      final community = CommunityService();
      final preview = CommunityPreviewService();
      addTearDown(themes.dispose);
      addTearDown(community.dispose);
      addTearDown(preview.dispose);
      await loadAppFonts(tester);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<CommunityService>.value(value: community),
            ChangeNotifierProvider<CommunityPreviewService>.value(
              value: preview,
            ),
            ChangeNotifierProvider(create: (_) => SettingsService()),
            ChangeNotifierProvider(create: (_) => PremiumService()),
            ChangeNotifierProvider(create: (_) => GoogleAuthService()),
          ],
          child: MaterialApp(
            theme: themes.themeData.copyWith(
              textTheme: themes.themeData.textTheme.apply(
                fontFamily: 'HakkouMincho',
                fontFamilyFallback: kBodyFontFallback,
              ),
            ),
            locale: Locale(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const CommunityScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final search = find.byKey(const Key('communityHeaderSearchInput'));
      if (size.width >= 1024) {
        expect(search, findsOneWidget);
        final rect = tester.getRect(search);
        expect(rect.height, greaterThanOrEqualTo(44));
        final field = tester.widget<TextField>(search);
        final border = field.decoration!.border! as OutlineInputBorder;
        expect(border.borderRadius, BorderRadius.circular(24));
        // 下端2pxの所を押してもフォーカスが入る（帯が死んでいない）。
        await tester.tapAt(Offset(rect.center.dx, rect.bottom - 2));
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          field.focusNode?.hasFocus ??
              tester.binding.focusManager.primaryFocus != null,
          isTrue,
        );
        expect(tester.testTextInput.isVisible, isTrue);
      } else {
        // 1023pxはPCレイアウト未満で常設検索欄は出ない（境界の確認）。
        expect(search, findsNothing);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
