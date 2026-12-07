// ホーム画面ウィジェットの設定の文は、日本語の語の途中で折れない（実際に
// 使う大きさの画面で見つけた、2026-12-06）。
//
// 390pxのスマホで、選択肢の「アプリのテーマに合わせ / る」、画面の説明の
// 「3種類のウィ / ジェット」「ホーム画 / 面の長押し」と語の途中で折れていた。
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/settings/widget_settings_screen.dart';
import 'package:niarim/services/home_widget_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/project_storage.dart';
import 'helpers/word_breaks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  tearDown(() {
    final binding = TestWidgetsFlutterBinding.instance;
    binding.platformDispatcher.views.first
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
    binding.platformDispatcher.clearTextScaleFactorTestValue();
  });

  testWidgets('the widget settings keep Japanese words together', (
    tester,
  ) async {
    await loadAppFonts(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 4000);
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final providers = (await tester.runAsync(buildAppProviders))!;
    late BuildContext root;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) {
            root = context;
            return MaterialApp(
              theme: context.watch<ThemeService>().themeDataFor(
                const Locale('ja'),
              ),
              locale: const Locale('ja'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const WidgetSettingsScreen(),
            );
          },
        ),
      ),
    );
    // 「色を選ぶ」の行（文字・アイコンの色・背景色）も出す。
    await tester.runAsync(
      () => root.read<HomeWidgetService>().setBackgroundColor(
        HomeWidgetKind.create,
        0xFF2B6CB0,
      ),
    );
    await tester.pumpAndSettle();

    final problems = <String>[];
    for (final width in [360.0, 390.0]) {
      for (final scale in [1.0, 1.3]) {
        tester.view.physicalSize = Size(width, 4000);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pumpAndSettle();
        final at = '${width.toInt()}px x$scale';
        for (final element
            in find
                .descendant(
                  of: find.byType(WidgetSettingsScreen),
                  matching: find.byType(RichText),
                )
                .evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          if (!paragraph.attached || !paragraph.hasSize) continue;
          for (final broken in japaneseWordsBrokenThatFit(paragraph)) {
            problems.add('$at: $broken');
          }
        }
        final error = tester.takeException();
        if (error != null) problems.add('$at: $error');
      }
    }
    expect(problems, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
  });
}
