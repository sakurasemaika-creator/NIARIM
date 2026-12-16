// 打つ欄の無い確認のダイアログ（ゴミ箱へ移す・完全に削除する確認）は、
// 狭い画面で題・本文・ボタンの名前を語の途中で折らない（DISC189）。
//
// ダイアログが画面の左右に既定の40pxずつ空けると、320pxの画面では
// Materialの最小の幅（280px）より狭い240pxになり、縦に並べたボタンにも
// 1つの語が入らなかった。打つ欄のあるダイアログと同じく、最小の幅が
// 取れるところまで左右の空きを縮める。
//
// ダイアログはMaterialの最小の幅（280px）を、画面の左右に16pxずつ残せる
// 限り取る。7言語×320/360/412px×文字1.0/1.3/2.0で、その幅に入る語が
// 途中で折れないこと、はみ出さないことを見張る。広い画面（360px以上）
// では、ダイアログの左右の空きは今までどおり（40px）。
//
// キャンバス・タイムラインからプロジェクト一覧へ戻るときの保存確認は
// 無くなった（手動保存していなくても確認を出さずに戻る）ので、その
// ダイアログの見張りはここには無い。代わりに、変えた作品でも確認なしで
// 一覧へ戻ることを見張る。
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/project_trash_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/word_breaks.dart';

const _height = 740.0;

/// Materialのダイアログの最小の幅・画面の左右に残す空きの下限と既定。
const _minDialogWidth = 280.0;
const _screenMargin = 16.0;
const _usualMargin = 40.0;

/// 幅[width]の画面で、ダイアログが少なくとも取れる幅（最小の幅280pxを、
/// 左右に16pxずつ残せる限り。広い画面では既定の空き40pxを除いた幅）。
double _dialogRoom(double width) {
  final usual = width - 2 * _usualMargin;
  final widest = width - 2 * _screenMargin;
  final room = usual > _minDialogWidth ? usual : _minDialogWidth;
  return room < widest ? room : widest;
}

/// 開いているダイアログ（[AlertDialog]の面）の幅。
double _dialogWidth(WidgetTester tester) => tester
    .getRect(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Material),
          )
          .first,
    )
    .width;

/// 開いているダイアログを、幅と文字の大きさを変えながら調べる。ダイアログが
/// 取れる幅より狭く描かれているときは、その差だけ広い欄で入る語を数える。
Future<List<String>> _sweep(WidgetTester tester, String where) async {
  final problems = <String>[];
  final errors = <String>[];
  final onError = FlutterError.onError;
  FlutterError.onError = (d) => errors.add(d.exceptionAsString());
  try {
    for (final width in [320.0, 360.0, 412.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        tester.view.physicalSize = Size(width, _height);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final at = '$where ${width.toInt()}px x$scale';
        final dialog = find.byType(AlertDialog);
        expect(dialog, findsOneWidget, reason: at);
        final missing = math.max(
          0.0,
          _dialogRoom(width) - _dialogWidth(tester),
        );
        for (final paragraph in textParagraphsIn(dialog)) {
          for (final broken in wordsBrokenThatFit(
            paragraph,
            fitWidth: paragraph.constraints.maxWidth + missing,
          )) {
            problems.add('$at: $broken');
          }
        }
        for (final error in errors) {
          problems.add('$at: $error');
        }
        errors.clear();
      }
    }
  } finally {
    FlutterError.onError = onError;
  }
  tester.view.physicalSize = const Size(360, _height);
  tester.platformDispatcher.clearTextScaleFactorTestValue();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  return problems;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;
  var fontsLoaded = false;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_narrow_dialog_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    final binding = TestWidgetsFlutterBinding.instance;
    binding.platformDispatcher.views.first
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
    binding.platformDispatcher.clearTextScaleFactorTestValue();
  });

  Future<void> fonts(WidgetTester tester) async {
    if (fontsLoaded) return;
    await loadAppFonts(tester);
    fontsLoaded = true;
  }

  Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// [language]のアプリで作品を1つ作り、[route]（`/canvas/` か
  /// `/timeline/`）で開く。
  Future<void> openProject(
    WidgetTester tester,
    String language,
    String route,
  ) async {
    await fonts(tester);
    tester.view.physicalSize = const Size(360, _height);
    tester.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': language,
    });
    appRouter.go('/home');
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settle(tester, 4);
    final service = tester
        .element(find.byType(HomeScreen))
        .read<ProjectService>();
    final project = (await tester.runAsync(
      () => service.createProject(
        name: 'Storyboard',
        fps: 2,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 160,
        exportHeight: 90,
      ),
    ))!;
    appRouter.push('$route${project.id}');
    await settle(tester, 10);
    // 作品を変えておく（変えていても、確かめずに一覧へ戻る）。
    await tester.runAsync(() => service.setProjectTags(project.id, ['edit']));
  }

  void report(List<String> problems) {
    for (final problem in problems.take(12)) {
      debugPrint(problem);
    }
    expect(problems, isEmpty, reason: '${problems.length} problems');
  }

  for (final locale in AppLocalizations.supportedLocales) {
    final tag = locale.toLanguageTag();
    final l10n = lookupAppLocalizations(locale);

    testWidgets('the trash questions keep their words whole ($tag)', (
      tester,
    ) async {
      await fonts(tester);
      tester.view.physicalSize = const Size(360, _height);
      tester.view.devicePixelRatio = 1;
      final host = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          theme: ThemeService().themeDataFor(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(key: host, body: const SizedBox.expand()),
        ),
      );
      final context = host.currentContext!;
      final problems = <String>[];
      final korean = locale.languageCode == 'ko';
      final names = korean
          ? ['애니메이션 연습', '애니메이션 연습 2']
          : ['Storyboard practice', 'Storyboard practice 2'];
      for (final (where, title, message, confirm) in [
        (
          'move to trash',
          l10n.homeMoveToTrash,
          '${l10n.homeMoveToTrashConfirm(2)}\n'
              '${l10n.homeMoveToTrashFolderContents(l10n.homeFolderContents(2, 1))}',
          l10n.homeMoveToTrash,
        ),
        (
          'delete for good',
          l10n.homePermanentDeleteConfirmTitle,
          l10n.homePermanentDeleteConfirmBody,
          l10n.commonDelete,
        ),
      ]) {
        showDialog<void>(
          context: context,
          builder: (_) => ProjectTrashDialog(
            title: title,
            message: message,
            confirmLabel: confirm,
            itemNames: names,
            onApply: () async {},
          ),
        );
        await tester.pumpAndSettle();
        problems.addAll(await _sweep(tester, where));
        await tester.tap(find.byKey(const Key('trash-dialog-cancel')));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
      }
      report(problems);
    });
  }

  // 広い画面では、ダイアログの形（左右の空き）は今までのまま（狭い画面だけ
  // 空きを縮める）。
  testWidgets('a wide screen keeps the usual dialog margins', (tester) async {
    await fonts(tester);
    tester.view.physicalSize = const Size(360, _height);
    tester.view.devicePixelRatio = 1;
    final host = GlobalKey();
    final l10n = lookupAppLocalizations(const Locale('fr'));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        theme: ThemeService().themeDataFor(const Locale('fr')),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(key: host, body: const SizedBox.expand()),
      ),
    );
    showDialog<void>(
      context: host.currentContext!,
      builder: (_) => ProjectTrashDialog(
        title: l10n.homePermanentDeleteConfirmTitle,
        message: l10n.homePermanentDeleteConfirmBody,
        confirmLabel: l10n.commonDelete,
        itemNames: const ['Storyboard practice'],
        onApply: () async {},
      ),
    );
    await tester.pumpAndSettle();
    for (final width in [360.0, 412.0]) {
      for (final scale in [1.0, 2.0]) {
        tester.view.physicalSize = Size(width, _height);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final dialog = tester.getRect(
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(dialog.left, greaterThanOrEqualTo(_usualMargin - 0.5));
        expect(dialog.right, lessThanOrEqualTo(width - _usualMargin + 0.5));
        // 上下の空きも既定のまま（キーボードの無いダイアログ）。
        expect(dialog.top, greaterThanOrEqualTo(24 - 0.5));
      }
    }
    // 320pxでは、最小の幅（280px）を取る。
    tester.view.physicalSize = const Size(320, _height);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_dialogWidth(tester), closeTo(_minDialogWidth, 0.5));
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    await tester.tap(find.byKey(const Key('trash-dialog-cancel')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  // 変えた作品でも、キャンバス・タイムラインのホームボタンは保存の
  // 確認を出さずにプロジェクト一覧へ戻る。
  for (final (name, route) in [
    ('canvas', '/canvas/'),
    ('timeline', '/timeline/'),
  ]) {
    testWidgets('the $name home button returns without asking to save', (
      tester,
    ) async {
      await openProject(tester, 'ja', route);
      final l10n = lookupAppLocalizations(const Locale('ja'));
      await tester.tap(
        find.byTooltip(l10n.timelineBackToProjectListTooltip).first,
      );
      await settle(tester, 3);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      appRouter.go('/');
    });
  }
}
