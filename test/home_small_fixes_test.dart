import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/export_storage.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/empty_state_placeholder.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/paragraph_lines.dart';
import 'package:niarim/widgets/spaced_segmented_button.dart';

// ホームの小さな直しの見張り（文の折り返し・色・並び・タブの状態）。
// 本物のアプリを起動処理から組み立てて、ホームを開いて確かめる。

typedef _Home = ({
  ProjectService projects,
  SettingsService settings,
  ThemeService themes,
});

Future<void> _frames(WidgetTester tester, [int count = 6]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

/// 本物のファイルの読み書きを待ってから描く。
Future<void> _settleIo(WidgetTester tester, [int rounds = 3]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  await _frames(tester, 3);
}

Future<_Home> _openHome(
  WidgetTester tester, {
  String language = 'ja',
  Size size = const Size(390, 844),
  double scale = 1,
  Map<String, Object> prefs = const {},
}) async {
  await loadAppFonts(tester);
  SharedPreferences.setMockInitialValues({
    'first_launch': false,
    'language': language,
    'force_pc_mode': 0,
    firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    ...prefs,
  });
  final dir = Directory.systemTemp.createTempSync('home-small-fixes-');
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } on FileSystemException {
      // 後始末の途中で保存が走っていても、テストの結果は変えない。
    }
  });
  // 作品一覧は書き出したファイルを本物の読み書きで調べる。先に調べておく
  // （偽の時計の下では終わらず、タブが読み込み中のままになる）。
  ExportStorage.invalidate();
  Directory('${dir.path}/exports').createSync();
  await tester.runAsync(
    () => ExportEngine.listExportedFiles(forceRefresh: true),
  );
  appRouter.go('/home');
  final providers = await tester.runAsync(buildAppProviders);
  await tester.pumpWidget(
    MultiProvider(providers: providers!, child: const NiarimApp()),
  );
  await _frames(tester);
  await _settleIo(tester);
  final home = tester.element(find.byType(HomeScreen));
  return (
    projects: home.read<ProjectService>(),
    settings: home.read<SettingsService>(),
    themes: home.read<ThemeService>(),
  );
}

AppLocalizations _l10n(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(HomeScreen)))!;

Future<void> _showTab(WidgetTester tester, int index) async {
  tester
      .widget<TabBarView>(find.byType(TabBarView))
      .controller!
      .animateTo(index);
  await _frames(tester, 8);
  await _settleIo(tester, 2);
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 100));
}

/// 語（空白で区切った単位）の途中で行が替わっている所。
List<String> _midWordBreaks(ParagraphLines lines) {
  final breaks = <String>[];
  for (var i = 1; i < lines.visible.length; i++) {
    final before = lines.lineOf(i - 1);
    final after = lines.lineOf(i);
    if (before == null || after == null || before == after) continue;
    if (lines.visible[i - 1].trim().isEmpty ||
        lines.visible[i].trim().isEmpty) {
      continue;
    }
    breaks.add('${lines.visible[i - 1]}|${lines.visible[i]}');
  }
  return breaks;
}

/// WCAGのコントラスト比（1〜21）。
double _contrast(Color a, Color b) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  double luminance(Color c) =>
      0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
  final la = luminance(a);
  final lb = luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

const _languages = ['ja', 'en', 'es', 'fr', 'ko', 'zh', 'zh_Hant'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 韓国語は語（空白で区切った単位）の途中で折り返さない。空の一覧の文
  // 「프로젝트가 없습니다」が「…없습니／다」、「＋ 버튼으로 새로 만들기」が
  // 「…만들／기」と語の途中で切れていた（幅320px・文字2倍）。
  testWidgets('Korean empty states wrap only between words', (tester) async {
    final handle = tester.ensureSemantics();
    await _openHome(
      tester,
      language: 'ko',
      size: const Size(320, 568),
      scale: 2,
    );
    final l10n = _l10n(tester);
    final seen = <String>[];

    Future<void> check(String where, List<String> expected) async {
      final placeholder = find.byType(EmptyStatePlaceholder);
      expect(placeholder, findsOneWidget, reason: where);
      for (final plain in expected) {
        // 元の文のまま探せる（語結合子は描くときだけ入れる）。
        expect(
          find.descendant(of: placeholder, matching: find.text(plain)),
          findsOneWidget,
          reason: '$where: $plain',
        );
      }
      final drawn = <String>[];
      for (final element
          in find
              .descendant(of: placeholder, matching: find.byType(RichText))
              .evaluate()) {
        final lines = ParagraphLines(element.renderObject! as RenderParagraph);
        // 丸の中のアイコンも1字の段落として描かれる。
        if (lines.visible.trim().length < 2) continue;
        expect(
          _midWordBreaks(lines),
          isEmpty,
          reason: '$where: ${lines.lines.join(' / ')}',
        );
        expect(lines.charsOutsideWidth(), isEmpty, reason: where);
        drawn.add(lines.visible);
      }
      expect(drawn, containsAll(expected), reason: where);
      seen.addAll(drawn);
    }

    await check('projects', [
      l10n.projectListEmptyTitle,
      l10n.homeAddSheetNewProject,
    ]);
    await _showTab(tester, 1);
    await check('works', [l10n.homeWorksEmpty, l10n.homeWorksEmptyHint]);
    await _showTab(tester, 2);
    await check('shared received', [l10n.homeSharedEmpty]);
    tester
        .widget<SpacedSegmentedButton<bool>>(
          find.byKey(const Key('sharedDirectionSegmentedControl')),
        )
        .onSelectionChanged!({true});
    await _settleIo(tester);
    await check('shared created', const []);
    await _showTab(tester, 3);
    await check('trash', [l10n.homeTrashEmpty]);
    // 読み上げには語結合子を除いた元の文を渡す。
    final labels = [
      for (final node in find.semantics.byPredicate((_) => true).evaluate())
        if (node.label.isNotEmpty) node.label,
    ];
    expect(
      labels.where((label) => label.contains(wordJoiner)).toList(),
      isEmpty,
      reason: '$labels',
    );
    expect(
      labels.any((label) => label.contains(l10n.homeTrashEmpty)),
      isTrue,
      reason: '$labels',
    );
    // プロジェクト2・作品2・受け取った共有1・作成した共有1・ゴミ箱1。
    expect(seen, hasLength(7), reason: '$seen');
    expect(tester.takeException(), isNull);
    handle.dispose();
    await _close(tester);
  });

  // ハングルを含まない文はこれまでと同じ（語結合子を入れない）。
  testWidgets('empty states in other languages are drawn as before', (
    tester,
  ) async {
    for (final language in ['ja', 'en', 'zh']) {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          home: const Scaffold(
            body: EmptyStatePlaceholder(
              icon: Icons.delete_outline,
              title: 'ゴミ箱は空です / Trash is empty / 回收站是空的',
              hint: '＋ボタンで新規作成 / Tap + to create',
            ),
          ),
        ),
      );
      for (final element in find.byType(RichText).evaluate()) {
        expect(
          (element.renderObject! as RenderParagraph).text.toPlainText(),
          isNot(contains(wordJoiner)),
        );
      }
      expect(find.bySubtype<Text>(), findsNWidgets(2));
    }
  });

  // タブはアプリバー（メニュー背景色）の上に描く。選んでいないタブの色は
  // メニュー文字色から作る。本文の文字色から作っていたので、メニューが暗く
  // 本文の文字も暗いテーマでは、選んでいないタブがほとんど見えなかった。
  testWidgets('unselected Home tabs take their colour from the app bar '
      'foreground', (tester) async {
    const preset = AppThemePreset(
      id: ThemeService.customCurrentId,
      name: 'dark menu, dark body text',
      accentColor: Color(0xFF2E7D6B),
      textColor: Color(0xFF1F2328),
      buttonTextColor: Color(0xFFFFFFFF),
      menuTextColor: Color(0xFFEDEFF2),
      selectionTextColor: Color(0xFFFFFFFF),
      panelBgColor: Color(0xFFF7F4EC),
      menuBgColor: Color(0xFF1E2430),
      selectionColor: Color(0xFF2E7D6B),
      updateMarkColor: Color(0xFFE0A100),
    );
    final home = await _openHome(tester, size: const Size(390, 844));
    home.themes.previewCurrent(preset);
    await _frames(tester, 10);
    // 幅390pxはアイコンの下に名前（縦並び）、幅1280pxはアイコンの横に名前。
    for (final width in [390.0, 1280.0]) {
      tester.view.physicalSize = Size(width, 844);
      await _frames(tester, 10);
      final background = tester
          .widget<Material>(
            find
                .descendant(
                  of: find.byType(AppBar),
                  matching: find.byType(Material),
                )
                .first,
          )
          .color!;
      expect(background, preset.menuBgColor);
      final scheme = Theme.of(
        tester.element(find.byType(HomeScreen)),
      ).colorScheme;
      for (var i = 0; i < 4; i++) {
        final tab = find.byKey(ValueKey('home_tab_$i'));
        final colours = <Color>[
          for (final icon
              in find
                  .descendant(of: tab, matching: find.byType(Icon))
                  .evaluate())
            (icon.widget as Icon).color ?? IconTheme.of(icon).color!,
          for (final label
              in find
                  .descendant(of: tab, matching: find.byType(RichText))
                  .evaluate())
            if ((label.renderObject! as RenderParagraph).text
                    .toPlainText()
                    .length >
                1)
              (label.renderObject! as RenderParagraph).text.style!.color!,
        ];
        expect(colours, hasLength(2), reason: 'tab $i');
        for (final colour in colours) {
          final where = 'tab $i at ${width.round()}px: $colour on $background';
          if (i == 0) {
            // 選んでいるタブは差し色のまま。
            expect(colour, scheme.primary, reason: where);
            continue;
          }
          expect(
            colour,
            preset.menuTextColor.withValues(alpha: 0.7),
            reason: where,
          );
          expect(
            _contrast(Color.alphaBlend(colour, background), background),
            greaterThan(3),
            reason: where,
          );
        }
      }
    }
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  // アプリバーの題「プロジェクト」は、狭い画面でも「プロジ…」と切れない。
  // 題の左右の余白（16pxずつ）を幅400px未満では詰める。
  testWidgets('the Projects title is not cut on small phones', (tester) async {
    final home = await _openHome(tester, size: const Size(320, 844));
    final cut = <String>[];
    for (final width in [320.0, 360.0, 390.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        tester.view.physicalSize = Size(width, 844);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        for (final language in _languages) {
          await tester.runAsync(() => home.settings.setLanguage(language));
          await _frames(tester, 4);
          final title = _l10n(tester).homeTabProjects;
          final paragraphs = [
            for (final element
                in find
                    .descendant(
                      of: find.byType(AppBar),
                      matching: find.text(title),
                    )
                    .evaluate())
              // 幅が広いとタブにも同じ名前が出る。題だけを見る。
              if (element.findAncestorWidgetOfExactType<TabBar>() == null)
                element.renderObject! as RenderParagraph,
          ];
          // 入らない幅では題を出さない（所有者の判断4）。出すときは1つ。
          expect(
            paragraphs.length,
            lessThanOrEqualTo(1),
            reason: '$language $width x$scale',
          );
          if (paragraphs.isEmpty) continue;
          final paragraph = paragraphs.single;
          if (paragraph.didExceedMaxLines ||
              paragraph.getMaxIntrinsicWidth(double.infinity) >
                  paragraph.size.width + 0.5) {
            cut.add('$language ${width.round()} x$scale');
          }
        }
      }
    }
    // 戻る・表示サイズ・検索・メニューのボタンで題に120pxしか残らない
    // 幅320pxで文字を大きくしたときも、切れた題は出さない（入らなければ
    // 題を出さない。test/home_title_fit_test.dartが全タブで見張る）。
    expect(cut, isEmpty, reason: '$cut');
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  // 起動画面へ戻る矢印は上のバーの左上（所有者の指定 2026-11-22）。
  // Projectsタブの題・検索種別切替は小画面で矢印の欄の12px右、他タブの
  // 検索欄は16pxを保つ。幅400px未満の題だけは矢印の欄のすぐ右（題が入る
  // 幅を残す）。タブごとのAppBar titleSpacingが混ざらないことを確認する。
  testWidgets('the top bar starts 12px from the edge on small phones', (
    tester,
  ) async {
    await _openHome(tester, size: const Size(412, 844));
    final l10n = _l10n(tester);
    expect(find.byKey(const Key('homeBackToSplashButton')), findsOneWidget);
    // 矢印の欄（上のバーの左の欄、幅56）の右端から測る。
    const leadingEdge = kToolbarHeight;
    double titleLeft() => [
      for (final element
          in find
              .descendant(
                of: find.byType(AppBar),
                matching: find.text(l10n.homeTabProjects),
              )
              .evaluate())
        if (element.findAncestorWidgetOfExactType<TabBar>() == null)
          (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dx,
    ].single;
    for (final width in [412.0, 399.0, 360.0, 320.0]) {
      tester.view.physicalSize = Size(width, 844);
      await _frames(tester, 4);
      expect(
        titleLeft(),
        closeTo(leadingEdge + (width < 400 ? 0 : 12), 0.5),
        reason: 'title ${width}px',
      );
    }
    tester.view.physicalSize = const Size(412, 844);
    await _frames(tester, 4);
    await tester.tap(find.byTooltip(l10n.commonSearch));
    await _frames(tester, 8);
    final toggle = find.byKey(const Key('homeSearchTagToggle'));
    for (final width in [412.0, 399.0, 360.0, 320.0]) {
      tester.view.physicalSize = Size(width, 844);
      await _frames(tester, 4);
      expect(
        tester.getRect(toggle).left,
        closeTo(leadingEdge + 12, 0.5),
        reason: 'toggle ${width}px',
      );
    }
    await tester.tap(find.byTooltip(l10n.commonClose));
    await _frames(tester, 8);
    // 他のタブの検索（入力欄だけ）も同じ。
    await _showTab(tester, 1);
    tester.view.physicalSize = const Size(412, 844);
    await _frames(tester, 4);
    await tester.tap(find.byKey(const Key('homeSearchButton')));
    await _frames(tester, 8);
    final field = find.byKey(const Key('homeSearchInput'));
    for (final width in [412.0, 320.0]) {
      tester.view.physicalSize = Size(width, 844);
      await _frames(tester, 4);
      expect(
        tester.getRect(field).left,
        greaterThanOrEqualTo(leadingEdge + 16 - 0.5),
        reason: 'Works ${width}px',
      );
    }
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  // ゴミ箱のカードの操作（コピー・復元・完全に削除）は、1行に入らず縦に
  // 並ぶときも右端にそろえる。英語・フランス語などの狭い画面では、左端に
  // 寄って1つずつ縦に並んでいた（日本語の1行のときは右端）。
  testWidgets('stacked trash card actions stay at the right edge', (
    tester,
  ) async {
    final home = await _openHome(
      tester,
      language: 'en',
      size: const Size(320, 844),
    );
    late final String projectId;
    late final String folderId;
    await tester.runAsync(() async {
      final draft = await home.projects.createProject(
        name: 'Old draft',
        fps: 8,
        durationSeconds: 1,
        backgroundColor: 0xFFF3EAD6,
      );
      projectId = draft.id;
      await home.projects.deleteProject(draft.id);
      final folder = await home.projects.createFolder('Old folder');
      folderId = folder.id;
      await home.projects.moveFolderToTrash(folder.id);
    });
    await _showTab(tester, 3);
    for (final (language, width, stacked) in const [
      ('en', 320.0, true),
      ('en', 360.0, true),
      ('fr', 320.0, true),
      ('es', 360.0, true),
      ('ja', 390.0, false),
    ]) {
      tester.view.physicalSize = Size(width, 844);
      await tester.runAsync(() => home.settings.setLanguage(language));
      await _settleIo(tester, 2);
      for (final (card, keys) in [
        (
          'work',
          [
            'trashCopyProject_$projectId',
            'trash-restore-$projectId',
            'trash-delete-$projectId',
          ],
        ),
        (
          'folder',
          [
            'trashCopyFolder_$folderId',
            'trashedFolderRestore_$folderId',
            'trashedFolderDelete_$folderId',
          ],
        ),
      ]) {
        final where = '$language ${width.round()}px $card card';
        final rects = [
          for (final key in keys) tester.getRect(find.byKey(ValueKey(key))),
        ];
        final rows = {for (final rect in rects) rect.top.round()};
        expect(rows.length > 1, stacked, reason: '$where: $rects');
        // カードの外の余白8px＋中の余白12px。
        final edge = width - 20;
        if (stacked) {
          for (final rect in rects) {
            expect(rect.right, closeTo(edge, 0.5), reason: '$where: $rects');
          }
        } else {
          expect(rects.last.right, closeTo(edge, 0.5), reason: where);
        }
      }
    }
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  // 簡体字の空の一覧の説明は、＋を簡体字の引用符“ ”で囲む（日本語と同じ
  // 「 」で囲んでいた）。繁体字は「 」のまま。
  testWidgets('the Simplified Chinese empty hint quotes the plus button with '
      'Simplified quotation marks', (tester) async {
    final home = await _openHome(tester, language: 'zh');
    await tester.runAsync(() => home.projects.createFolder('Empty'));
    await _settleIo(tester);
    await tester.tap(find.text('Empty').first);
    await _settleIo(tester);
    String hint() => tester
        .widget<Text>(
          find.descendant(
            of: find.byType(EmptyStatePlaceholder),
            matching: find.text(_l10n(tester).projectListEmptyHint),
          ),
        )
        .data!;
    expect(hint(), contains('“＋”'));
    expect(hint(), isNot(contains('「')));
    await tester.runAsync(() => home.settings.setLanguage('zh_Hant'));
    await _frames(tester, 4);
    expect(hint(), contains('「＋」'));
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  // 共有タブで「作成したもの」を選んで他のタブへ行き、戻っても「作成した
  // もの」のまま。タブは離れると作り直されるので「受け取ったもの」に戻って
  // いた（ホームは貼り付け先を「作成したもの」と覚えたままで食い違った）。
  testWidgets('the Shared tab keeps the chosen direction after visiting '
      'another tab', (tester) async {
    await _openHome(tester);
    Set<bool> selected() => tester
        .widget<SpacedSegmentedButton<bool>>(
          find.byKey(const Key('sharedDirectionSegmentedControl')),
        )
        .selected;
    await _showTab(tester, 2);
    expect(selected(), {false});
    final received = _l10n(tester).homeSharedEmpty;
    expect(find.text(received), findsOneWidget);
    await tester.tap(find.byKey(const Key('sharedOutgoingFilter')));
    await _settleIo(tester);
    expect(selected(), {true});
    expect(find.text(received), findsNothing);
    final created = tester
        .widget<Text>(
          find.descendant(
            of: find.byType(EmptyStatePlaceholder),
            matching: find.bySubtype<Text>(),
          ),
        )
        .data!;
    for (final other in [3, 0, 1]) {
      await _showTab(tester, other);
      await _showTab(tester, 2);
      expect(selected(), {true}, reason: 'after tab $other');
      expect(find.text(created), findsOneWidget, reason: 'after tab $other');
      expect(find.text(received), findsNothing, reason: 'after tab $other');
    }
    // 「受け取ったもの」へ戻したら、それも覚える。
    await tester.tap(find.byKey(const Key('sharedReceivedFilter')));
    await _settleIo(tester);
    await _showTab(tester, 3);
    await _showTab(tester, 2);
    expect(selected(), {false});
    expect(find.text(received), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });
}
