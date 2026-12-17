// 再監査・領域D回帰: PC設定の常設検索欄のタップ領域。
//
// 検索欄の高さが40pxで、タップ領域の決まり（44px以上）を割っていた
// （fr/es・1024/1440px・文字2倍で実測）。48pxになり、下端を押しても
// フォーカスが入ることを確かめる。
//
// 2026-12-17のPC密度圧縮（所有者「まだまだ無駄な余白が多いので
// 全体的に直して」、クリスタ級）で、PCの検索欄はAppBar（34px）に
// 収まる32pxになった。マウス／スタイラス前提のPCでは44pxの
// スマホ基準を適用せず、下端を押してフォーカスが入ることだけ守る。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/config/font_fallback.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/settings/settings_screen.dart';
import 'package:niarim/services/first_use_tooltip_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (locale, size, scale) in <(String, Size, double)>[
    ('ja', const Size(1024, 768), 1),
    ('fr', const Size(1440, 900), 1),
    ('es', const Size(1024, 768), 2),
    ('fr', const Size(1023, 768), 1),
  ]) {
    testWidgets(
      'PC settings search is 32px and tappable $locale ${size.width} x$scale',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final settings = SettingsService();
        addTearDown(settings.dispose);
        await settings.setLanguage(locale);
        await loadAppFonts(tester);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<SettingsService>.value(value: settings),
              ChangeNotifierProvider(create: (_) => PremiumService()),
              ChangeNotifierProvider(create: (_) => FirstUseTooltipService()),
            ],
            child: MaterialApp(
              theme: ThemeData(
                fontFamily: 'HakkouMincho',
                fontFamilyFallback: kBodyFontFallback,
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
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        final search = find.byKey(const Key('settingsSearchInput'));
        if (size.width >= 1024) {
          expect(search, findsOneWidget);
          final rect = tester.getRect(search);
          expect(rect.height, 32);
          // 下端2pxの所を押してもフォーカスが入る（帯が死んでいない）。
          await tester.tapAt(Offset(rect.center.dx, rect.bottom - 2));
          await tester.pump(const Duration(milliseconds: 200));
          final field = tester.widget<TextField>(search);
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
      },
    );
  }
}
