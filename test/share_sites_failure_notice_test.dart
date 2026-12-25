import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/l10n/autofill_names.dart';
import 'package:niarim/screens/autofill/autofill_preset_screen.dart';
import 'package:niarim/screens/canvas/widgets/brush_panel.dart';
import 'package:niarim/screens/canvas/widgets/color_picker_panel.dart';
import 'package:niarim/screens/canvas/widgets/stamp_panel.dart';
import 'package:niarim/screens/canvas/widgets/tone_panel.dart';
import 'package:niarim/screens/settings/theme_settings_screen.dart';
import 'package:niarim/screens/settings/transfer_screen.dart';
import 'package:niarim/screens/settings/workspace_settings_screen.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/stamp_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:niarim/services/workspace_preset_service.dart';
import 'package:niarim/utils/app_error_reporter.dart';
import 'package:niarim/widgets/pixel_art_palette_picker_dialog.dart';
import 'package:niarim/widgets/preset_stroke_row.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_share_channel.dart';
import 'helpers/first_use_tooltips.dart';
import 'helpers/pump_real_async.dart';

/// 書き出した作品以外の共有（テーマ・ブラシ・トーン・スタンプ・自動塗りの
/// プリセット・ワークスペース・パレット・引き継ぎ）。
///
/// 以前はどこも、書き出しと共有を1つの`catch`で受けて「書き出しに失敗しました:
/// MissingPluginException(…)」のように出していた。書き出しはできているのに
/// 失敗と呼び、OSの例外の文をそのまま見せ、共有シートを閉じただけでも
/// 「書き出しました」と出し、二度押しで共有を二重に呼んだ。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final share = FakeShareChannel();
  const mockText = 'no share on this device 4711';

  setUp(share.install);
  tearDown(share.remove);

  Future<AppLocalizations> pumpHome(
    WidgetTester tester,
    Widget home, {
    Size size = const Size(900, 1600),
    Map<String, Object> prefs = const {},
  }) async {
    SharedPreferences.setMockInitialValues({
      'language': 'ja',
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      ...prefs,
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (themeContext) => MaterialApp(
            theme: themeContext.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: home,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    return AppLocalizations.of(tester.element(find.byType(Scaffold).first))!;
  }

  Future<void> clearSnackBars(WidgetTester tester) async {
    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold).first),
    ).clearSnackBars();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  /// SnackBarに出ている文（出ていなければ空）。
  List<String> snackBarTexts(WidgetTester tester) => [
    for (final text in tester.widgetList<Text>(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.bySubtype<Text>(),
      ),
    ))
      text.data ?? '',
  ];

  /// 行のメニューを開いて[item]を選ぶ。選べる項目だったかを返す（選べない
  /// 項目のときはメニューを閉じる）。
  Future<bool> chooseFromMenu(
    WidgetTester tester,
    Finder menuButton,
    String item,
  ) async {
    await tester.ensureVisible(menuButton);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(menuButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final enabled = tester
        .widget<PopupMenuItem<String>>(
          find
              .ancestor(
                of: find.text(item).last,
                matching: find.byWidgetPredicate(
                  (w) => w is PopupMenuItem<String>,
                ),
              )
              .first,
        )
        .enabled;
    await tester.tap(find.text(item).last, warnIfMissed: false);
    await pumpRealAsync(tester, const Duration(milliseconds: 500));
    if (find.text(item).evaluate().isNotEmpty) {
      await tester.tapAt(const Offset(2, 2));
      await pumpRealAsync(tester, const Duration(milliseconds: 400));
    }
    return enabled;
  }

  /// 共有カードの作成ダイアログが出るか、失敗の知らせが出るまで待つ。
  /// カードの作成（描画・PNGの書き出し・読み直し）は本物の非同期処理で、
  /// 固定時間では混んだCIで間に合わないことがある。前の知らせは消して
  /// から呼ぶこと（残っていると失敗と見分けてしまう）。
  Future<bool> waitForCreatedShareCard(
    WidgetTester tester,
    AppLocalizations l10n,
  ) async {
    final created = find.text(l10n.shareCardCreatedTitle);
    for (var i = 0; i < 150; i++) {
      if (created.evaluate().isNotEmpty) return true;
      if (find.byType(SnackBar).evaluate().isNotEmpty) return false;
      await pumpRealAsync(tester, const Duration(milliseconds: 200));
    }
    return created.evaluate().isNotEmpty;
  }

  /// 作成ダイアログのプレビューに出ているカードのファイル。
  File createdShareCardFile(WidgetTester tester) {
    final preview = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(Image),
    );
    expect(preview, findsOneWidget, reason: '作成ダイアログにカードのプレビューがある');
    return (tester.widget<Image>(preview).image as FileImage).file;
  }

  /// 作成ダイアログの「共有」から、そのカードを共有する。
  Future<void> shareCreatedCard(
    WidgetTester tester,
    AppLocalizations l10n,
  ) async {
    // ダイアログの出る動きが終わってから押す。
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(l10n.commonShare),
      ),
    );
    await pumpRealAsync(tester, const Duration(milliseconds: 500));
  }

  /// 書き出しそのものが失敗したときの通知：その所の「書き出しに失敗」の文
  /// （[lead]で始まる）が1つだけで、共有できないことの文ではない。
  Future<void> expectExportFailure(
    WidgetTester tester,
    AppLocalizations l10n,
    String lead,
  ) async {
    expect(tester.takeException(), isNull);
    final shown = snackBarTexts(tester);
    expect(shown, hasLength(1), reason: '書き出しの失敗を知らせる');
    expect(shown.single, startsWith(lead));
    expect(shown.single, isNot(contains(l10n.communityErrorUnsupported)));
    expect(shown.single, isNot(contains(l10n.communityErrorGeneric)));
    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold).first),
    ).hideCurrentSnackBar();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SnackBar), findsNothing, reason: '知らせを2つ積まない');
  }

  /// いま出ている通知を消した後、後ろに積まれた通知が出てこないこと
  /// （開いている共有へ2つの呼び出しが合流すると、失敗の知らせが2つ積まれる）。
  Future<void> expectNoQueuedSnackBar(WidgetTester tester) async {
    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold).first),
    ).hideCurrentSnackBar();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SnackBar), findsNothing, reason: '知らせを2つ積まない');
  }

  testWidgets('theme export: a share problem is reported as a share problem, '
      'once, without the exception text', (tester) async {
    final l10n = await pumpHome(tester, const ThemeSettingsScreen());
    final themes = tester
        .element(find.byType(ThemeSettingsScreen))
        .read<ThemeService>();
    final preset = themes.presets.firstWhere((p) => p.id != themes.current.id);
    final exportFailed = failureLead(l10n.themeExportFailedSnackbar);
    expect(exportFailed, isNotEmpty);
    final written = File('${share.directory.path}/${preset.name}.niatheme');

    Future<bool> export() async {
      await tester.scrollUntilVisible(
        find.text(preset.name),
        110,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 60,
      );
      await tester.pump(const Duration(milliseconds: 250));
      return chooseFromMenu(
        tester,
        find
            .descendant(
              of: find
                  .ancestor(
                    of: find.text(preset.name),
                    matching: find.byType(Row),
                  )
                  .first,
              matching: find.byType(PopupMenuButton<String>),
            )
            .first,
        l10n.themeExportMenuItem,
      );
    }

    // 共有の仕組みが無い端末。
    final recorded = AppErrorReporter.recentErrors.length;
    share.failure = MissingPluginException(mockText);
    await export();
    expect(tester.takeException(), isNull);
    expect(share.calls, 1);
    expect(written.existsSync(), isTrue, reason: '書き出しはできている');
    expect(snackBarTexts(tester), [l10n.communityErrorUnsupported]);
    expectNoInternalText(tester, also: [mockText, exportFailed]);
    expect(AppErrorReporter.recentErrors.length, greaterThan(recorded));
    await clearSnackBars(tester);

    // それ以外の失敗。
    share.failure = PlatformException(code: 'Share failed', message: mockText);
    await export();
    expect(tester.takeException(), isNull);
    expect(share.calls, 2);
    expect(snackBarTexts(tester), [l10n.communityErrorGeneric]);
    expectNoInternalText(tester, also: [mockText, exportFailed]);
    await clearSnackBars(tester);

    // 共有シートを閉じただけなら何も出さない。
    share
      ..failure = null
      ..result = '';
    await export();
    expect(tester.takeException(), isNull);
    expect(share.calls, 3);
    expect(find.byType(SnackBar), findsNothing);

    // 共有シートが開いている間は「書き出し」を選べず、共有は1回だけ。
    // 失敗の知らせも1つだけ。
    share.pending = Completer<String>();
    expect(await export(), isTrue);
    expect(await export(), isFalse, reason: '共有が終わるまで選べない');
    expect(share.calls, 4, reason: '二度押しで共有を二重に呼ばない');
    share.pending!.completeError(
      PlatformException(code: 'Share failed', message: mockText),
    );
    share.pending = null;
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(snackBarTexts(tester), [l10n.communityErrorGeneric]);
    await expectNoQueuedSnackBar(tester);
    // 終わった後は、また共有できる。
    share
      ..failure = null
      ..result = '';
    expect(await export(), isTrue);
    expect(share.calls, 5);

    // 書き出しそのものの失敗は、元の「書き出しに失敗」の文で知らせ、共有は
    // 呼ばない。その後も書き出せる。
    share.breakWrites();
    expect(await export(), isTrue);
    expect(share.calls, 5);
    await expectExportFailure(tester, l10n, exportFailed);
    share.fixWrites();
    expect(await export(), isTrue, reason: '失敗の後も選べる');
    expect(share.calls, 6);
    expect(find.byType(SnackBar), findsNothing);
  });

  // ブラシ・トーン・スタンプの一覧は同じ作り（行のメニューから共有カードを作成）。
  for (final kind in ['brush', 'tone', 'stamp']) {
    testWidgets('$kind export: a share problem is reported as a share problem, '
        'once, without the exception text', (tester) async {
      final l10n = await pumpHome(
        tester,
        Scaffold(
          body: switch (kind) {
            'brush' => BrushPanel(onClose: () {}),
            'tone' => TonePanel(onClose: () {}),
            _ => StampPanel(onClose: () {}),
          },
        ),
        size: const Size(450, 1200),
      );
      final panel = tester.element(find.byType(PresetStrokeRow).first);
      final name = switch (kind) {
        'brush' => panel.read<BrushService>().brushes.first.name,
        'tone' => panel.read<ToneService>().tones.first.name,
        _ => panel.read<StampService>().stamps.first.name,
      };
      final exportFailed = failureLead(switch (kind) {
        'brush' => l10n.brushExportFailedSnackbar,
        'tone' => l10n.toneExportFailedSnackbar,
        _ => l10n.stampExportFailedSnackbar,
      });
      expect(exportFailed, isNotEmpty);
      File? written;

      Future<bool> export() async {
        final row = find.ancestor(
          of: find.text(name).first,
          matching: find.byType(PresetStrokeRow),
        );
        final enabled = await chooseFromMenu(
          tester,
          find.descendant(
            of: row.first,
            matching: find.byIcon(Icons.more_vert),
          ),
          l10n.shareCardExportMenu,
        );
        if (!enabled) return false;
        // 作成ダイアログが出たらその「共有」から共有する。出ずに失敗の
        // 知らせが出たときも、書き出しは始まっているのでtrueを返す
        // （知らせの中身は呼び出し側で確かめる）。
        if (!await waitForCreatedShareCard(tester, l10n)) return true;
        written = createdShareCardFile(tester);
        await shareCreatedCard(tester, l10n);
        return true;
      }

      final recorded = AppErrorReporter.recentErrors.length;
      share.failure = MissingPluginException(mockText);
      await export();
      expect(tester.takeException(), isNull);
      expect(share.calls, 1);
      expect(written, isNotNull);
      expect(
        written!.uri.pathSegments.last,
        matches(RegExp(r'^.+-[0-9a-f]{12}-\d+\.png$')),
        reason: 'カード名は名前-digest12-stamp.png',
      );
      expect(written!.existsSync(), isTrue, reason: '共有カードは生成済み');
      expect(share.lastPaths, [written!.path]);
      expect(snackBarTexts(tester), [l10n.communityErrorUnsupported]);
      expectNoInternalText(tester, also: [mockText, exportFailed]);
      expect(AppErrorReporter.recentErrors.length, greaterThan(recorded));
      await clearSnackBars(tester);

      share.failure = PlatformException(
        code: 'Share failed',
        message: mockText,
      );
      await export();
      expect(tester.takeException(), isNull);
      expect(snackBarTexts(tester), [l10n.communityErrorGeneric]);
      expectNoInternalText(tester, also: [mockText, exportFailed]);
      await clearSnackBars(tester);

      share
        ..failure = null
        ..result = '';
      await export();
      expect(find.byType(SnackBar), findsNothing);
      expect(share.calls, 3);

      // 共有シートが開いている間は「書き出し」を選べず、失敗の知らせも
      // 1つだけ。
      share.pending = Completer<String>();
      expect(await export(), isTrue);
      expect(await export(), isFalse, reason: '共有が終わるまで選べない');
      expect(share.calls, 4, reason: '二度押しで共有を二重に呼ばない');
      share.pending!.completeError(
        PlatformException(code: 'Share failed', message: mockText),
      );
      share.pending = null;
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(snackBarTexts(tester), [l10n.communityErrorGeneric]);
      await expectNoQueuedSnackBar(tester);
      share
        ..failure = null
        ..result = '';
      expect(await export(), isTrue);
      expect(share.calls, 5);

      // 書き出しそのものの失敗は、元の「書き出しに失敗」の文で知らせ、共有は
      // 呼ばない。その後も書き出せる。
      share.breakWrites();
      expect(await export(), isTrue);
      expect(share.calls, 5);
      await expectExportFailure(tester, l10n, exportFailed);
      share.fixWrites();
      expect(await export(), isTrue, reason: '失敗の後も選べる');
      expect(share.calls, 6);
      expect(find.byType(SnackBar), findsNothing);
    });
  }

  testWidgets('auto-fill preset export: a share problem is reported as a share '
      'problem, once, and the bulk export waits for the open sheet', (
    tester,
  ) async {
    final l10n = await pumpHome(
      tester,
      const AutofillPresetScreen(),
      size: const Size(450, 1200),
    );
    final preset = tester
        .element(find.byType(AutofillPresetScreen))
        .read<AutofillPresetService>()
        .presets
        .first;
    // カードを作れないときの文（作成ダイアログ経由の書き出し共通）。
    final exportFailed = failureLead(l10n.shareCardSaveFailedSnackbar);
    expect(exportFailed, isNotEmpty);
    File? written;

    /// 行メニューから共有カードを作り、作成ダイアログの「共有」から
    /// 共有する。作成ダイアログが出たかを返す（共有シートが開いている
    /// 間と、カードを作れなかったときは出ない。行メニューの項目自体は
    /// 常時選べ、重なりは作成側で止める）。
    Future<bool> export({bool whileSharing = false}) async {
      await chooseFromMenu(
        tester,
        find.descendant(
          of: find
              .ancestor(
                of: find.text(preset.name),
                matching: find.byType(ListTile),
              )
              .first,
          matching: find.byType(PopupMenuButton<String>),
        ),
        l10n.shareCardExportMenu,
      );
      if (whileSharing) {
        await pumpRealAsync(tester, const Duration(milliseconds: 500));
        expect(
          find.text(l10n.shareCardCreatedTitle),
          findsNothing,
          reason: '共有中は作成ダイアログを重ねない',
        );
        return false;
      }
      if (!await waitForCreatedShareCard(tester, l10n)) return false;
      written = createdShareCardFile(tester);
      await shareCreatedCard(tester, l10n);
      return true;
    }

    final recorded = AppErrorReporter.recentErrors.length;
    share.failure = MissingPluginException(mockText);
    expect(await export(), isTrue);
    expect(tester.takeException(), isNull);
    expect(share.calls, 1);
    expect(written, isNotNull);
    expect(
      written!.uri.pathSegments.last,
      matches(
        RegExp(
          '^${RegExp.escape(preset.displayName(l10n))}-[0-9a-f]{12}-\\d+\\.png\$',
        ),
      ),
      reason: 'カード名は名前-digest12-stamp.png',
    );
    expect(written!.existsSync(), isTrue, reason: '書き出しはできている');
    expect(share.lastPaths, [written!.path]);
    expect(snackBarTexts(tester), [l10n.communityErrorUnsupported]);
    expectNoInternalText(tester, also: [mockText, exportFailed]);
    expect(AppErrorReporter.recentErrors.length, greaterThan(recorded));
    await clearSnackBars(tester);

    share.failure = PlatformException(code: 'Share failed', message: mockText);
    expect(await export(), isTrue);
    expect(tester.takeException(), isNull);
    expect(snackBarTexts(tester), [l10n.communityErrorGeneric]);
    expectNoInternalText(tester, also: [mockText, exportFailed]);
    await clearSnackBars(tester);

    share
      ..failure = null
      ..result = '';
    expect(await export(), isTrue);
    expect(find.byType(SnackBar), findsNothing);
    expect(share.calls, 3);

    share.pending = Completer<String>();
    expect(await export(), isTrue);
    expect(
      await export(whileSharing: true),
      isFalse,
      reason: '共有が終わるまで作成ダイアログを重ねない',
    );
    expect(share.calls, 4, reason: '二度押しで共有を二重に呼ばない');
    share.pending!.complete('');
    share.pending = null;
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(
      find.text(l10n.shareCardCreatedTitle),
      findsNothing,
      reason: '遅れて2枚目の作成ダイアログも出ない',
    );
    expect(find.byType(SnackBar), findsNothing);

    // カードを作れないときは作成ダイアログを出さず、その失敗の文で知らせ、
    // 共有は呼ばない。その後も書き出せる。
    share.breakWrites();
    expect(await export(), isFalse, reason: 'カードを作れないときは作成ダイアログが出ない');
    expect(share.calls, 4);
    await expectExportFailure(tester, l10n, exportFailed);
    share.fixWrites();
    expect(await export(), isTrue, reason: '失敗の後も選べる');
    expect(share.calls, 5);
    expect(find.byType(SnackBar), findsNothing);

    // まとめての書き出し：共有シートが開いている間はボタンを押せず、
    // 終わったら選択を解く。
    await tester.longPress(find.text(preset.name));
    await tester.pump(const Duration(milliseconds: 300));
    final bulk = find.widgetWithIcon(IconButton, Icons.image_outlined);
    expect(tester.widget<IconButton>(bulk).onPressed, isNotNull);
    share.pending = Completer<String>();
    await tester.tap(bulk);
    // カードの作成が終わって共有が呼ばれるまで待つ。
    for (var i = 0; i < 150 && share.calls < 6; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 200));
    }
    expect(share.calls, 6);
    expect(
      tester.widget<IconButton>(bulk).onPressed,
      isNull,
      reason: '終わるまで押せない',
    );
    await tester.tap(bulk, warnIfMissed: false);
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(share.calls, 6);
    share.pending!.completeError(
      PlatformException(code: 'Share failed', message: mockText),
    );
    share.pending = null;
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(snackBarTexts(tester), [l10n.communityErrorGeneric]);
    expectNoInternalText(tester, also: [mockText, exportFailed]);
    expect(bulk, findsNothing, reason: '終わったら選択を解く');
    await expectNoQueuedSnackBar(tester);
  });

  testWidgets('workspace share: a share problem is reported as a share '
      'problem, once, without the exception text', (tester) async {
    final l10n = await pumpHome(tester, const WorkspaceSettingsScreen());
    final presets = tester
        .element(find.byType(WorkspaceSettingsScreen))
        .read<WorkspacePresetService>();
    await tester.runAsync(
      () => presets.save(
        'AUDIT workspace',
        isLeftHanded: false,
        forcePcMode: null,
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    // カードを作れないときの文（作成ダイアログ経由の書き出し共通）。
    final shareFailed = failureLead(l10n.shareCardSaveFailedSnackbar);
    expect(shareFailed, isNotEmpty);
    File? written;

    /// 共有するものを選ぶ一覧の行のカードボタンから共有カードを作り、
    /// 作成ダイアログの「共有」から共有する。作成ダイアログが出たかを
    /// 返す（共有シートが開いている間と、カードを作れなかったときは
    /// 出ない。ボタン自体は常時押せ、重なりは作成側で止める）。
    Future<bool> shareAsCard({bool whileSharing = false}) async {
      final open = find.text(l10n.workspaceShareButton);
      await tester.scrollUntilVisible(
        open,
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 60,
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(open);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final row = find.widgetWithText(ListTile, 'AUDIT workspace');
      expect(row, findsOneWidget, reason: '共有するものを選ぶ一覧');
      final cardButton = find.descendant(
        of: row,
        matching: find.byTooltip(l10n.shareCardExportMenu),
      );
      expect(cardButton, findsOneWidget, reason: '共有カードを作るボタンがある');
      await tester.ensureVisible(cardButton);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(cardButton);
      await pumpRealAsync(tester, const Duration(milliseconds: 500));
      if (whileSharing) {
        expect(
          find.text(l10n.shareCardCreatedTitle),
          findsNothing,
          reason: '共有中は作成ダイアログを重ねない',
        );
        return false;
      }
      if (!await waitForCreatedShareCard(tester, l10n)) return false;
      written = createdShareCardFile(tester);
      await shareCreatedCard(tester, l10n);
      return true;
    }

    final recorded = AppErrorReporter.recentErrors.length;
    share.failure = MissingPluginException(mockText);
    expect(await shareAsCard(), isTrue);
    expect(tester.takeException(), isNull);
    expect(share.calls, 1);
    expect(written, isNotNull);
    expect(
      written!.uri.pathSegments.last,
      matches(RegExp(r'^AUDIT workspace-[0-9a-f]{12}-\d+\.png$')),
      reason: 'カード名は名前-digest12-stamp.png',
    );
    expect(written!.existsSync(), isTrue, reason: '書き出しはできている');
    expect(share.lastPaths, [written!.path]);
    expect(snackBarTexts(tester), [l10n.communityErrorUnsupported]);
    expectNoInternalText(tester, also: [mockText, shareFailed]);
    expect(AppErrorReporter.recentErrors.length, greaterThan(recorded));
    await clearSnackBars(tester);

    share.failure = PlatformException(code: 'Share failed', message: mockText);
    expect(await shareAsCard(), isTrue);
    expect(tester.takeException(), isNull);
    expect(snackBarTexts(tester), [l10n.communityErrorGeneric]);
    expectNoInternalText(tester, also: [mockText, shareFailed]);
    await clearSnackBars(tester);

    share
      ..failure = null
      ..result = '';
    expect(await shareAsCard(), isTrue);
    expect(find.byType(SnackBar), findsNothing);
    expect(share.calls, 3);

    // 共有シートが開いている間は作成ダイアログを重ねず、失敗の知らせも
    // 1つだけ。
    share.pending = Completer<String>();
    expect(await shareAsCard(), isTrue);
    expect(
      await shareAsCard(whileSharing: true),
      isFalse,
      reason: '共有が終わるまで作成ダイアログを重ねない',
    );
    expect(share.calls, 4, reason: '二度押しで共有を二重に呼ばない');
    share.pending!.completeError(
      PlatformException(code: 'Share failed', message: mockText),
    );
    share.pending = null;
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(
      find.text(l10n.shareCardCreatedTitle),
      findsNothing,
      reason: '遅れて2枚目の作成ダイアログも出ない',
    );
    expect(snackBarTexts(tester), [l10n.communityErrorGeneric]);
    await expectNoQueuedSnackBar(tester);
    share
      ..failure = null
      ..result = '';
    expect(await shareAsCard(), isTrue);
    expect(share.calls, 5);

    // カードを作れないときは作成ダイアログを出さず、その失敗の文で知らせ、
    // 共有は呼ばない。その後も共有できる。
    share.breakWrites();
    expect(await shareAsCard(), isFalse, reason: 'カードを作れないときは作成ダイアログが出ない');
    expect(share.calls, 5);
    await expectExportFailure(tester, l10n, shareFailed);
    share.fixWrites();
    expect(await shareAsCard(), isTrue, reason: '失敗の後も選べる');
    expect(share.calls, 6);
    expect(find.byType(SnackBar), findsNothing);
  });

  /// ダイアログの中の知らせ：先頭の印＋文、その面の文字色、読み上げへ伝わる。
  void expectInlineNotice(WidgetTester tester, Finder host, String message) {
    final notice = find.descendant(of: host, matching: find.text(message));
    expect(notice, findsOneWidget, reason: 'ダイアログの中に出す（SnackBarは幕の下に隠れる）');
    final line = find.ancestor(
      of: notice,
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.liveRegion == true,
      ),
    );
    expect(line, findsWidgets);
    final icon = find.descendant(
      of: line.first,
      matching: find.byIcon(Icons.error_outline),
    );
    expect(icon, findsOneWidget, reason: '色だけで知らせない');
    final scheme = Theme.of(tester.element(notice)).colorScheme;
    final textColor =
        tester.widget<Text>(notice).style?.color ??
        DefaultTextStyle.of(tester.element(notice)).style.color;
    expect(textColor, scheme.onSurface, reason: 'その面の文字色');
    expect(textColor, isNot(scheme.error));
    expect(
      tester.widget<Icon>(icon).color ??
          IconTheme.of(tester.element(icon)).color,
      textColor,
    );
    expect(tester.getSize(notice).height, greaterThan(0));
    expect(notice.hitTestable(), findsOneWidget, reason: '見える所に出ている');
  }

  testWidgets('pixel-art palette dialog: the notice appears inside the dialog '
      'and clears on the next attempt', (tester) async {
    final l10n = await pumpHome(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const PixelArtPalettePickerDialog(),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      size: const Size(450, 900),
      prefs: {
        'pixel_art_palettes': [
          jsonEncode({
            'id': 'PixelPaletteAudit',
            'name': 'AUDIT palette',
            'colors': [0xFF112233, 0xFF445566],
            'isFavorite': false,
          }),
        ],
      },
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    final shareFailed = failureLead(l10n.colorPickerShareFailedSnackbar);
    expect(shareFailed, isNotEmpty);
    final written = File(
      '${share.directory.path}/AUDIT palette.niapixelpalette',
    );
    final shareButton = find.widgetWithIcon(IconButton, Icons.share_outlined);

    /// パレットの共有ボタンから、ファイルで共有する。押せるボタンだったかを
    /// 返す（共有中は押せない）。
    Future<bool> shareAsFile() async {
      final enabled = tester.widget<IconButton>(shareButton).onPressed != null;
      await tester.tap(shareButton, warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final asFile = find.text(l10n.colorPickerShareViaFile);
      if (asFile.evaluate().isEmpty) return enabled;
      await tester.tap(asFile);
      await pumpRealAsync(tester, const Duration(milliseconds: 500));
      return enabled;
    }

    final recorded = AppErrorReporter.recentErrors.length;
    share.failure = MissingPluginException(mockText);
    await shareAsFile();
    expect(tester.takeException(), isNull);
    expect(share.calls, 1);
    expect(written.existsSync(), isTrue, reason: '書き出しはできている');
    expect(find.byType(SnackBar), findsNothing, reason: 'ダイアログの幕の下に出さない');
    expectInlineNotice(tester, dialog, l10n.communityErrorUnsupported);
    expectNoInternalText(tester, also: [mockText, shareFailed]);
    expect(AppErrorReporter.recentErrors.length, greaterThan(recorded));
    expect(find.text('AUDIT palette'), findsOneWidget, reason: '一覧は残る');

    // 次の共有を始めたら前の知らせは消える。別の失敗はその文で出す。
    share.failure = PlatformException(code: 'Share failed', message: mockText);
    await shareAsFile();
    expect(tester.takeException(), isNull);
    expect(find.text(l10n.communityErrorUnsupported), findsNothing);
    expectInlineNotice(tester, dialog, l10n.communityErrorGeneric);
    expectNoInternalText(tester, also: [mockText, shareFailed]);

    // 共有シートを閉じただけ：知らせは消えたまま、何も出さない。
    share
      ..failure = null
      ..result = '';
    await shareAsFile();
    expect(share.calls, 3);
    expect(find.text(l10n.communityErrorGeneric), findsNothing);
    expect(find.byType(SnackBar), findsNothing);

    // 共有シートが開いている間は共有ボタンを押せず、失敗の知らせも
    // ダイアログの中に1つだけ。
    share.pending = Completer<String>();
    expect(await shareAsFile(), isTrue);
    expect(await shareAsFile(), isFalse, reason: '共有が終わるまで押せない');
    expect(share.calls, 4, reason: '二度押しで共有を二重に呼ばない');
    share.pending!.completeError(
      PlatformException(code: 'Share failed', message: mockText),
    );
    share.pending = null;
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.byType(SnackBar), findsNothing);
    expectInlineNotice(tester, dialog, l10n.communityErrorGeneric);
    expect(
      tester.widget<IconButton>(shareButton).onPressed,
      isNotNull,
      reason: '終わったら、また押せる',
    );

    // 書き出しそのものの失敗は、元の文で知らせ（共有できないことの文は
    // 出さない）、共有は呼ばない。その後も共有できる。
    share
      ..failure = null
      ..result = '';
    share.breakWrites();
    expect(await shareAsFile(), isTrue);
    expect(share.calls, 4);
    expect(find.text(l10n.communityErrorGeneric), findsNothing);
    await expectExportFailure(tester, l10n, shareFailed);
    share.fixWrites();
    expect(
      tester.widget<IconButton>(shareButton).onPressed,
      isNotNull,
      reason: '失敗の後も押せる',
    );

    share.pending = Completer<String>();
    expect(await shareAsFile(), isTrue);
    expect(share.calls, 5);
    // 開いたままでもダイアログは閉じられ、後から来た失敗で落ちない。
    await tester.tap(find.widgetWithText(TextButton, l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    share.pending!.completeError(PlatformException(code: 'late'));
    share.pending = null;
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expectNoInternalText(tester, also: [mockText, shareFailed]);
  });

  testWidgets('colour picker inside a dialog: the palette share notice appears '
      'inside it', (tester) async {
    final l10n = await pumpHome(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (ctx) => Dialog(
                  insetPadding: const EdgeInsets.all(16),
                  child: ColorPickerPanel(
                    currentColor: const Color(0xFF336699),
                    onColorChanged: (_) {},
                    onClose: () => Navigator.pop(ctx),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      size: const Size(450, 900),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final dialog = find.byType(Dialog);
    expect(dialog, findsOneWidget);
    final shareFailed = failureLead(l10n.colorPickerShareFailedSnackbar);

    /// パレットの共有方法から、ファイルで共有する。選べる項目だったかを返す。
    Future<bool> shareAsFile() async {
      final manage = find.byTooltip(l10n.colorPickerManagePaletteTooltip);
      await tester.ensureVisible(manage);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(manage);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(l10n.colorPickerSharePaletteTooltip));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      final asFile = find.text(l10n.colorPickerShareViaFile);
      final enabled = tester
          .widget<ListTile>(
            find.widgetWithText(ListTile, l10n.colorPickerShareViaFile),
          )
          .enabled;
      await tester.tap(asFile, warnIfMissed: false);
      await pumpRealAsync(tester, const Duration(milliseconds: 500));
      if (asFile.evaluate().isNotEmpty) {
        await tester.tapAt(const Offset(2, 2));
        await pumpRealAsync(tester, const Duration(milliseconds: 400));
      }
      return enabled;
    }

    share.failure = MissingPluginException(mockText);
    await shareAsFile();
    expect(tester.takeException(), isNull);
    expect(share.calls, 1);
    expect(find.byType(SnackBar), findsNothing, reason: 'ダイアログの幕の下に出さない');
    expectInlineNotice(tester, dialog, l10n.communityErrorUnsupported);
    expectNoInternalText(tester, also: [mockText, shareFailed]);

    share
      ..failure = null
      ..result = '';
    await shareAsFile();
    expect(share.calls, 2);
    expect(find.text(l10n.communityErrorUnsupported), findsNothing);

    // 共有シートが開いている間は「ファイルで共有」を選べず、失敗の知らせも
    // パネルの中に1つだけ。
    share.pending = Completer<String>();
    expect(await shareAsFile(), isTrue);
    expect(await shareAsFile(), isFalse, reason: '共有が終わるまで選べない');
    expect(share.calls, 3, reason: '二度押しで共有を二重に呼ばない');
    share.pending!.completeError(
      PlatformException(code: 'Share failed', message: mockText),
    );
    share.pending = null;
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.byType(SnackBar), findsNothing);
    expectInlineNotice(tester, dialog, l10n.communityErrorGeneric);
    share
      ..failure = null
      ..result = '';
    expect(await shareAsFile(), isTrue);
    expect(share.calls, 4);
    expect(find.text(l10n.communityErrorGeneric), findsNothing);

    // 書き出しそのものの失敗は、元の文で知らせ（共有できないことの文は
    // 出さない）、共有は呼ばない。その後も共有できる。
    share.breakWrites();
    expect(await shareAsFile(), isTrue);
    expect(share.calls, 4);
    expect(find.text(l10n.communityErrorUnsupported), findsNothing);
    expect(find.text(l10n.communityErrorGeneric), findsNothing);
    await expectExportFailure(tester, l10n, shareFailed);
    share.fixWrites();
    expect(await shareAsFile(), isTrue, reason: '失敗の後も選べる');
    expect(share.calls, 5);
  });

  testWidgets('transfer export: closing the share sheet is not a success, a '
      'share problem is not an export failure, and the file keeps its name', (
    tester,
  ) async {
    final l10n = await pumpHome(tester, const TransferScreen());
    final exportFailed = l10n.transferExportFileFailed;
    final exportButton = find.text(l10n.transferExport);
    expect(exportButton, findsOneWidget);

    Future<void> export({bool wait = true}) async {
      final before = share.calls;
      await tester.tap(exportButton, warnIfMissed: false);
      // 書き出し（設定・ブラシ等をまとめる）と一時ファイルの書き込みを待つ
      // （共有が呼ばれるか、書き出しの失敗が知らされるまで）。
      for (
        var i = 0;
        i < 100 &&
            share.calls == before &&
            find.byType(SnackBar).evaluate().isEmpty;
        i++
      ) {
        await pumpRealAsync(tester, const Duration(milliseconds: 100));
        if (!wait) break;
      }
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
    }

    // 共有シートを閉じただけ：「書き出しました」と言わない。
    share.result = '';
    await export();
    expect(tester.takeException(), isNull);
    expect(share.calls, 1);
    expect(find.text(l10n.transferExportSuccessSnackbar), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    // 渡すファイルは.niatraの名前のまま（名前を渡さないと別の拡張子になる）。
    final name = share.lastPaths.single.split(Platform.pathSeparator).last;
    expect(name, matches(RegExp(r'^niarim_\d+\.niatra$')));
    expect(find.byType(CircularProgressIndicator), findsNothing);

    // 共有の仕組みが無い端末。
    final recorded = AppErrorReporter.recentErrors.length;
    share.failure = MissingPluginException(mockText);
    await export();
    expect(tester.takeException(), isNull);
    expect(share.calls, 2);
    expect(snackBarTexts(tester), [l10n.communityErrorUnsupported]);
    expectNoInternalText(tester, also: [mockText, exportFailed]);
    expect(find.text(l10n.transferExportSuccessSnackbar), findsNothing);
    expect(AppErrorReporter.recentErrors.length, greaterThan(recorded));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    // 失敗の知らせの後ろに「書き出しました」を積んでいない（積まれた通知まで
    // 消してしまうと、失敗の後で成功と言う誤りを見逃す）。
    await expectNoQueuedSnackBar(tester);

    // それ以外の失敗。
    share.failure = PlatformException(code: 'Share failed', message: mockText);
    await export();
    expect(tester.takeException(), isNull);
    expect(snackBarTexts(tester), [l10n.communityErrorGeneric]);
    expectNoInternalText(tester, also: [mockText, exportFailed]);
    await expectNoQueuedSnackBar(tester);

    // 渡せた（相手を選んだ）とき、結果が分からない端末のときは知らせる。
    for (final result in [
      'audit.synthetic.status',
      'dev.fluttercommunity.plus/share/unavailable',
    ]) {
      share
        ..failure = null
        ..result = result;
      await export();
      expect(tester.takeException(), isNull);
      expect(snackBarTexts(tester), [
        l10n.transferExportSuccessSnackbar,
      ], reason: result);
      await clearSnackBars(tester);
    }

    // 共有シートが開いている間は押せず、共有は1回だけ。
    final calls = share.calls;
    share.pending = Completer<String>();
    await export();
    expect(share.calls, calls + 1);
    await export(wait: false);
    expect(share.calls, calls + 1, reason: '二度押しで共有を二重に呼ばない');
    // 書き出しの間は、書き出す項目（設定の項目・作品）も選び直せない
    // （DISC389：設定の項目だけ押せた）。
    final tiles = tester.widgetList<CheckboxListTile>(
      find.byType(CheckboxListTile, skipOffstage: false),
    );
    expect(tiles, isNotEmpty);
    for (final tile in tiles) {
      expect(tile.onChanged, isNull, reason: '${tile.title}');
    }
    share.pending!.complete('');
    share.pending = null;
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await clearSnackBars(tester);

    // ボタンが押せない見た目になる前（同じフレーム）の二度押しでも、
    // 書き出しと共有は1回で、「書き出しました」も1回だけ。
    share.result = 'audit.synthetic.status';
    final callsBeforeDoubleTap = share.calls;
    await tester.tap(exportButton);
    await tester.tap(exportButton, warnIfMissed: false);
    for (var i = 0; i < 100 && share.calls == callsBeforeDoubleTap; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 100));
    }
    await pumpRealAsync(tester, const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(share.calls, callsBeforeDoubleTap + 1);
    expect(snackBarTexts(tester), [l10n.transferExportSuccessSnackbar]);
    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold).first),
    ).hideCurrentSnackBar();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SnackBar), findsNothing, reason: '知らせを2つ積まない');

    // 引き継ぎファイルそのものを作れなかったときは、元の「書き出しに失敗」の
    // 文で知らせ、共有は呼ばない。その後も書き出せる。
    final projects = tester
        .element(find.byType(TransferScreen))
        .read<ProjectService>();
    await tester.runAsync(
      () => projects.createProject(
        name: 'AUDIT transfer project',
        fps: 1,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 64,
        exportHeight: 32,
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final projectRow = find.text('AUDIT transfer project');
    await tester.ensureVisible(projectRow);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(projectRow);
    await tester.pump(const Duration(milliseconds: 100));
    share.breakWrites();
    final callsBeforeFailure = share.calls;
    await export();
    expect(share.calls, callsBeforeFailure, reason: '作れなかったものは共有しない');
    expect(snackBarTexts(tester), [exportFailed]);
    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold).first),
    ).hideCurrentSnackBar();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    share.fixWrites();
    await export();
    expect(tester.takeException(), isNull);
    expect(share.calls, callsBeforeFailure + 1, reason: '失敗の後も書き出せる');
    expect(snackBarTexts(tester), [l10n.transferExportSuccessSnackbar]);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
