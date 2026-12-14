import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/help/help_screen.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/first_use_tooltip_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/utils/app_locale.dart';
import 'package:niarim/widgets/app_tutorial.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

/// 初回起動では図つきの使い方（6ページ）が出て、「スキップ」か最後の
/// 「はじめる」で完了する。同じ使い方はホームのメニューから「使い方」→
/// ヘルプでも開け、設定から機能の説明（吹き出し）をもう一度出せる。どの言語・
/// 文字の大きさ・画面の形でも、ボタンが画面に収まり手順を読み切れる。
void main() {
  final captureRoot = Platform.environment['NIARIM_TUTORIAL_CAPTURE'];

  Future<void> openApp(
    WidgetTester tester, {
    required bool firstLaunch,
    String route = '/home',
  }) async {
    await tester.pumpWidget(const SizedBox.shrink());
    SharedPreferences.setMockInitialValues({
      'first_launch': firstLaunch,
      'language': 'ja',
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final directory = Directory.systemTemp.createTempSync('app-tutorial-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => directory.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go(route);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pumpAndSettle();
  }

  final ja = lookupAppLocalizations(const Locale('ja'));

  Future<bool?> savedFirstLaunch() async =>
      (await SharedPreferences.getInstance()).getBool('first_launch');

  // 初回起動の使い方を終えると（「はじめる」でも「スキップ」でも）、
  // ログインボーナスのログインのお誘いが1度だけ出る。開いたまま次の
  // テストへ持ち越さないよう、ここで「ログインしない」で閉じる。
  Future<void> dismissLoginBonusInvite(WidgetTester tester) async {
    expect(
      find.byKey(const Key('loginBonusSignInInviteDialog')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('loginBonusSignInInviteSkip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loginBonusSignInInviteDialog')), findsNothing);
  }

  testWidgets('first launch: the illustrated guide opens and Start on the '
      'last page closes it for good', (tester) async {
    await openApp(tester, firstLaunch: true);
    final guide = find.byType(AppTutorial);
    expect(guide, findsOneWidget);
    expect(find.text(ja.tutorialPage1Title), findsOneWidget);
    expect(find.bySemanticsLabel(ja.homeFirstLaunchMessage), findsOneWidget);
    for (var page = 0; page < 5; page++) {
      await tester.tap(find.byKey(const Key('tutorialNext')));
      await tester.pumpAndSettle();
      expect(await savedFirstLaunch(), isTrue, reason: 'page ${page + 2}');
    }
    expect(find.text(ja.tutorialPage6Title), findsOneWidget);
    await tester.tap(find.byKey(const Key('tutorialStart')));
    await tester.pumpAndSettle();
    expect(guide, findsNothing);
    expect(await savedFirstLaunch(), isFalse);
    await dismissLoginBonusInvite(tester);
    appRouter.go('/');
    await tester.pumpAndSettle();
    appRouter.go('/home');
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(guide, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the figures and steps match today\'s Home: four tabs, and '
      'Help is reached from the menu', (tester) async {
    await openApp(tester, firstLaunch: true);
    final guide = find.byType(AppTutorial);
    await tester.tap(find.byKey(const Key('tutorialNext')));
    await tester.pumpAndSettle();
    expect(find.text(ja.tutorialPage2Title), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(ValueKey('tutorialHomeTab$i')), findsOneWidget);
    }
    expect(
      find.descendant(of: guide, matching: find.text(ja.homeTabBookmarked)),
      findsNothing,
      reason: 'Bookmarks live in the community, not on Home',
    );
    for (var page = 2; page < 6; page++) {
      await tester.tap(find.byKey(const Key('tutorialNext')));
      await tester.pumpAndSettle();
    }
    expect(find.text(ja.tutorialPage6Title), findsOneWidget);
    expect(find.byKey(const ValueKey('tutorialHelpSearch')), findsOneWidget);
    expect(
      find.descendant(of: guide, matching: find.byIcon(Icons.help_outline)),
      findsNothing,
      reason: 'Home has no ? button',
    );
    expect(ja.tutorialPage6Step1, contains(ja.homeDrawerTutorial));
    expect(ja.tutorialPage6Step1, contains(ja.helpScreenTitle));
    await tester.tap(find.byKey(const Key('tutorialStart')));
    await tester.pumpAndSettle();
    await dismissLoginBonusInvite(tester);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('first launch: Skip also closes the guide for good', (
    tester,
  ) async {
    await openApp(tester, firstLaunch: true);
    await tester.tap(find.byKey(const Key('tutorialNext')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tutorialSkip')));
    await tester.pumpAndSettle();
    expect(find.byType(AppTutorial), findsNothing);
    expect(await savedFirstLaunch(), isFalse);
    // 使い方のあとに1度だけ、ログインボーナスのログインのお誘いが出る。
    expect(
      find.byKey(const Key('loginBonusSignInInviteDialog')),
      findsOneWidget,
    );
    expect(find.text(ja.loginBonusSignInInviteTitle), findsOneWidget);
    await tester.tap(find.byKey(const Key('loginBonusSignInInviteSkip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loginBonusSignInInviteDialog')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('first launch: Back turns back a page but never skips the '
      'guide', (tester) async {
    await openApp(tester, firstLaunch: true);
    final guide = find.byType(AppTutorial);
    expect(guide, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(guide, findsOneWidget);
    expect(find.text(ja.tutorialPage1Title), findsOneWidget);
    await tester.tap(find.byKey(const Key('tutorialNext')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(guide, findsOneWidget);
    expect(find.text(ja.tutorialPage1Title), findsOneWidget);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(await savedFirstLaunch(), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('pages turn with Next and by swiping, and announce the page', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openApp(tester, firstLaunch: false, route: '/help');
    await tester.tap(find.byKey(const Key('helpTutorialButton')));
    await tester.pumpAndSettle();
    final titles = [
      ja.tutorialPage1Title,
      ja.tutorialPage2Title,
      ja.tutorialPage3Title,
      ja.tutorialPage4Title,
      ja.tutorialPage5Title,
      ja.tutorialPage6Title,
    ];
    for (var i = 0; i < titles.length; i++) {
      expect(find.text(titles[i]), findsOneWidget, reason: 'page ${i + 1}');
      expect(
        find.bySemanticsLabel(ja.tutorialPageIndicator(i + 1, titles.length)),
        findsOneWidget,
      );
      final last = i == titles.length - 1;
      expect(
        find.byKey(const Key('tutorialSkip')),
        findsNWidgets(last ? 0 : 1),
      );
      expect(
        find.byKey(const Key('tutorialStart')),
        findsNWidgets(last ? 1 : 0),
      );
      if (last) break;
      if (i.isEven) {
        await tester.tap(find.byKey(const Key('tutorialNext')));
      } else {
        await tester.fling(
          find.byKey(const Key('tutorialPages')),
          const Offset(-300, 0),
          1000,
        );
      }
      await tester.pumpAndSettle();
    }
    // 戻る向きにもめくれる。
    await tester.fling(
      find.byKey(const Key('tutorialPages')),
      const Offset(300, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text(titles[4]), findsOneWidget);
    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  // 画面の大きさでPCの枠とスマホの全画面を切り替えても、めくったページの
  // まま（以前は見えるページだけ1ページ目へ戻り、ページの印と食い違った）。
  testWidgets('the page stays when the window switches between the framed '
      'and the full-screen guide', (tester) async {
    final semantics = tester.ensureSemantics();
    await openApp(tester, firstLaunch: false, route: '/help');
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('helpTutorialButton')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('tutorialNext')));
      await tester.pumpAndSettle();
    }
    expect(find.text(ja.tutorialPage4Title), findsOneWidget);
    for (final size in const [Size(390, 844), Size(1280, 800)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(find.text(ja.tutorialPage4Title), findsOneWidget, reason: '$size');
      expect(
        find.bySemanticsLabel(ja.tutorialPageIndicator(4, 6)),
        findsOneWidget,
        reason: '$size',
      );
    }
    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the home menu opens the guide through the Help tab', (
    tester,
  ) async {
    await openApp(tester, firstLaunch: false);
    // メニューは右上のボタンから開く。
    await tester.tap(find.byKey(const Key('homeMenuButton')));
    await tester.pumpAndSettle();
    final entry = find.byKey(const Key('homeGuideMenuItem'));
    expect(entry, findsOneWidget);
    expect(
      find.descendant(of: entry, matching: find.text(ja.homeDrawerTutorial)),
      findsOneWidget,
    );
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsNothing);
    expect(find.widgetWithText(Tab, ja.helpScreenTitle), findsOneWidget);
    expect(find.widgetWithText(Tab, ja.tipsScreenTitle), findsOneWidget);
    await tester.tap(find.byKey(const Key('helpTutorialButton')));
    await tester.pumpAndSettle();
    expect(find.byType(AppTutorial), findsOneWidget);
    await tester.tap(find.byKey(const Key('tutorialSkip')));
    await tester.pumpAndSettle();
    expect(find.byType(AppTutorial), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('settings bring back the feature tips', (tester) async {
    await openApp(tester, firstLaunch: false, route: '/settings');
    final tips = tester
        .element(find.byType(Scaffold).first)
        .read<FirstUseTooltipService>();
    expect(tips.hasSeen(kAllFirstUseTooltipKeys.first), isTrue);
    // 使い方の入口はホームのメニューにあり、設定には置かない。
    expect(find.text(ja.homeDrawerTutorial), findsNothing);

    final tile = find.text(ja.settingsTipsResetTitle);
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    for (final key in kAllFirstUseTooltipKeys) {
      expect(tips.hasSeen(key), isFalse, reason: key);
    }
    expect(find.text(ja.settingsTipsResetDone), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getStringList(
        firstUseTooltipsSeenKey,
      ),
      isNull,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('help opens the guide unless something is being looked up', (
    tester,
  ) async {
    await openApp(tester, firstLaunch: false, route: '/help');
    final entry = find.byKey(const Key('helpTutorialButton'));
    expect(entry, findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(AppTutorial), findsOneWidget);
    await tester.tap(find.byKey(const Key('tutorialSkip')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'ペン');
    await tester.pumpAndSettle();
    expect(entry, findsNothing);
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();
    expect(entry, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a help page opened for one topic shows only that topic', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final themes = ThemeService();
    await tester.runAsync(themes.init);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: themes.themeData,
        home: const HelpScreen(initialTopic: '作品広場'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('helpTutorialButton')), findsNothing);
  });

  testWidgets('every page fits every language, text size and screen', (
    tester,
  ) async {
    await loadAppFonts(tester);
    SharedPreferences.setMockInitialValues({});
    final themes = ThemeService();
    await tester.runAsync(themes.init);
    final boundary = GlobalKey();
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    const sizes = [
      Size(320, 568),
      Size(390, 844),
      Size(640, 360),
      Size(1280, 800),
    ];
    var shots = 0;
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = appLocalizationsFor(locale);
      final titles = [
        l10n.tutorialPage1Title,
        l10n.tutorialPage2Title,
        l10n.tutorialPage3Title,
        l10n.tutorialPage4Title,
        l10n.tutorialPage5Title,
        l10n.tutorialPage6Title,
      ];
      final lastSteps = [
        l10n.tutorialPage1Step3,
        l10n.tutorialPage2Step3,
        l10n.tutorialPage3Step3,
        l10n.tutorialPage4Step3,
        l10n.tutorialPage5Step3,
        l10n.tutorialPage6Step3,
      ];
      for (final size in sizes) {
        for (final scale in [1.0, 2.0]) {
          final label =
              '$locale ${size.width.toInt()}x'
              '${size.height.toInt()} x$scale';
          tester.view.physicalSize = size;
          await tester.pumpWidget(
            KeyedSubtree(
              key: ValueKey(label),
              child: RepaintBoundary(
                key: boundary,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  locale: locale,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  theme: themes.themeData,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: Builder(
                    builder: (context) => Scaffold(
                      body: Center(
                        child: TextButton(
                          onPressed: () => AppTutorial.show(context),
                          child: const Text('open'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          for (var page = 0; page < titles.length; page++) {
            final where = '$label page ${page + 1}';
            expect(tester.takeException(), isNull, reason: where);
            final last = page == titles.length - 1;
            final action = find.byKey(
              Key(last ? 'tutorialStart' : 'tutorialNext'),
            );
            final buttons = [
              action,
              if (!last) find.byKey(const Key('tutorialSkip')),
            ];
            final bar = tester.getRect(action);
            for (final button in buttons) {
              final rect = tester.getRect(button);
              expect(
                rect.left >= 0 &&
                    rect.top >= 0 &&
                    rect.right <= size.width &&
                    rect.bottom <= size.height,
                isTrue,
                reason: '$where button $rect',
              );
              // 折り返しても単語の途中では切れない。
              final paragraph = tester.renderObject<RenderParagraph>(
                find.descendant(of: button, matching: find.byType(RichText)),
              );
              expect(
                paragraph.size.width + .01,
                greaterThanOrEqualTo(
                  paragraph.getMinIntrinsicWidth(double.infinity),
                ),
                reason: '$where label',
              );
            }
            // 見出しも最後の手順も、スクロールすればボタンの上で読める。
            // 文字が大きく見える所より高い文は、始めと終わりをそれぞれ
            // スクロールして読めること（韓国語は語の途中で折り返さないので、
            // 横向きの文字2倍では最後の手順が見える所より高くなる）。
            for (final text in [titles[page], lastSteps[page]]) {
              final finder = find.text(text);
              expect(finder, findsOneWidget, reason: '$where $text');
              await tester.ensureVisible(finder);
              await tester.pumpAndSettle();
              final rect = tester.getRect(finder);
              expect(rect.top, greaterThanOrEqualTo(0), reason: where);
              expect(rect.right, lessThanOrEqualTo(size.width), reason: where);
              unawaited(
                Scrollable.ensureVisible(tester.element(finder), alignment: 1),
              );
              await tester.pumpAndSettle();
              expect(
                tester.getRect(finder).bottom,
                lessThanOrEqualTo(bar.top),
                reason: '$where $text',
              );
            }
            final capture =
                captureRoot != null &&
                (scale == 1 || size.width == 320) &&
                (locale.languageCode == 'ja' || page == 0 || size.width == 320);
            if (capture) {
              shots++;
              await tester.runAsync(() async {
                final image =
                    await (boundary.currentContext!.findRenderObject()!
                            as RenderRepaintBoundary)
                        .toImage();
                final data = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                image.dispose();
                final file = File(
                  '$captureRoot/${locale.toLanguageTag()}-'
                  '${size.width.toInt()}x${size.height.toInt()}-'
                  'x${scale.toStringAsFixed(0)}-p${page + 1}.png',
                )..createSync(recursive: true);
                file.writeAsBytesSync(data!.buffer.asUint8List());
              });
            }
            await tester.tap(action);
            await tester.pumpAndSettle();
          }
          expect(find.byType(AppTutorial), findsNothing, reason: label);
        }
      }
    }
    if (captureRoot != null) debugPrint('tutorial captures: $shots');
  });
}
