import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/screens/home/widgets/exported_work_card.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/collection_tile_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

void main() {
  final boundary = GlobalKey();
  const name = 'AUDIT_1_animation_海と空_Animation_étude_动画_動畫_애니메이션.gif';
  Finder titleFor(String filename) => find.byWidgetPredicate(
    (widget) =>
        widget is Text && (widget.semanticsLabel ?? widget.data) == filename,
  );
  RenderParagraph paragraphFor(WidgetTester tester, String filename) =>
      tester.renderObject<RenderParagraph>(
        find.descendant(
          of: titleFor(filename),
          matching: find.byType(RichText),
        ),
      );
  Widget host(
    ThemeService theme,
    Locale locale,
    double scale,
    void Function(String) action, {
    bool bold = false,
    String exportName = name,
  }) => MaterialApp(
    theme: theme.themeData,
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale), boldText: bold),
      child: RepaintBoundary(key: boundary, child: child!),
    ),
    home: Scaffold(
      body: Builder(
        builder: (context) {
          final l10n = AppLocalizations.of(context)!;
          return ListView(
            children: [
              ExportedWorkCard(
                name: exportName,
                metadata: '2026/10/27 12:34 ・ 863B',
                icon: Icons.gif_box_outlined,
                moveLabel: l10n.folderMoveToTitle,
                shareLabel: l10n.homeShareOpenWith,
                deleteLabel: l10n.commonDelete,
                onOpen: () => action('open'),
                onMove: () => action('move'),
                onShare: () => action('share'),
                onDelete: () => action('delete'),
              ),
            ],
          );
        },
      ),
    ),
  );

  testWidgets('move has a visible localized action and keyboard access', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeService();
    await theme.init();
    addTearDown(theme.dispose);
    await loadAppFonts(tester);
    final actions = <String>[];
    await tester.pumpWidget(host(theme, const Locale('fr'), 1, actions.add));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(ExportedWorkCard));
    final l10n = AppLocalizations.of(context)!;
    final menu = find.byKey(const Key('exportedWorkMoreMenu'));
    expect(menu, findsOneWidget);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.folderMoveToTitle));
    await tester.pumpAndSettle();
    expect(actions, ['move']);
    Focus.of(tester.element(titleFor(name))).requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.f10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(actions, ['move', 'move']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('secondary mouse and context keys open the move picker', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeService();
    await theme.init();
    addTearDown(theme.dispose);
    await loadAppFonts(tester);
    final actions = <String>[];
    await tester.pumpWidget(host(theme, const Locale('en'), 1, actions.add));
    await tester.pumpAndSettle();
    final label = titleFor(name);
    final pointer = await tester.startGesture(
      tester.getCenter(label),
      kind: ui.PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await pointer.up();
    await tester.pumpAndSettle();
    expect(actions, ['move']);
    Focus.of(tester.element(label)).requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.f10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await tester.pumpAndSettle();
    expect(actions, ['move', 'move', 'move']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filename wraps at separators without splitting its extension', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeService();
    await theme.init();
    addTearDown(theme.dispose);
    await loadAppFonts(tester);
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const filename = 'AUDIT_keep.gif';
    await tester.pumpWidget(
      host(theme, const Locale('fr'), 2, (_) {}, exportName: filename),
    );
    await tester.pumpAndSettle();
    final paragraph = paragraphFor(tester, filename);
    final displayed = paragraph.text.toPlainText();
    expect(displayed.replaceAll('\u200B', ''), filename);
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(
      paragraph.getBoxesForSelection(
        TextSelection(
          baseOffset: displayed.lastIndexOf('.'),
          extentOffset: displayed.length,
        ),
      ),
      hasLength(1),
    );
    final semantics = tester.ensureSemantics();
    expect(tester.getSemantics(titleFor(filename)).label, contains(filename));
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'export actions stay independent for mouse, long press and keyboard',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final theme = ThemeService();
      await theme.init();
      addTearDown(theme.dispose);
      await loadAppFonts(tester);
      final actions = <String>[];
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(host(theme, const Locale('fr'), 2, actions.add));
      await tester.pumpAndSettle();
      final label = titleFor(name);
      await tester.tap(label);
      await tester.pumpAndSettle();
      await tester.longPress(label);
      await tester.pumpAndSettle();
      final menu = find.byKey(const Key('exportedWorkMoreMenu'));
      Future<void> chooseAction(String value, Offset edge) async {
        await tester.ensureVisible(menu);
        await tester.pumpAndSettle();
        // The action draws a 40px circle inside a 48px hit target.
        await tester.tapAt(tester.getCenter(menu) + edge);
        await tester.pumpAndSettle();
        final item = find.byWidgetPredicate(
          (widget) => widget is PopupMenuItem<String> && widget.value == value,
        );
        await tester.ensureVisible(item);
        await tester.pumpAndSettle();
        await tester.tap(item);
        await tester.pumpAndSettle();
      }

      await chooseAction('share', const Offset(23, 0));
      await chooseAction('delete', const Offset(0, 23));
      expect(actions, ['open', 'move', 'share', 'delete']);
      Focus.of(tester.element(label)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(actions, ['open', 'move', 'share', 'delete', 'open']);
      tester.view.physicalSize = const Size(320, 220);
      await tester.pumpAndSettle();
      await chooseAction('share', const Offset(23, 0));
      expect(actions.last, 'share');
      final semantics = tester.ensureSemantics();
      await tester.ensureVisible(label);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(label).label, contains(name));
      semantics.dispose();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'bold export names fit and actions remain reachable in a short viewport',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final theme = ThemeService();
      await theme.init();
      addTearDown(theme.dispose);
      await loadAppFonts(tester);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final width in [
        320,
        360,
        375,
        390,
        430,
        480,
        520,
        559,
        560,
        600,
        640,
        641,
        700,
        759,
        760,
        834,
        900,
        1024,
        1180,
        1280,
        1366,
        1440,
        1600,
        1920,
      ]) {
        tester.view.physicalSize = Size(width.toDouble(), 220);
        await tester.pumpWidget(
          host(theme, const Locale('fr'), 2, (_) {}, bold: true),
        );
        await tester.pumpAndSettle();
        expect(paragraphFor(tester, name).didExceedMaxLines, isFalse);
        final button = find.byKey(const Key('exportedWorkMoreMenu'));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(tester.getCenter(button).dy, inInclusiveRange(24, 196));
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'all preset surfaces, locales and widths preserve complete export identity',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final theme = ThemeService();
      await theme.init();
      addTearDown(theme.dispose);
      await loadAppFonts(tester);
      final presets = [
        ...theme.presets,
        AppThemePreset.defaultLight.copyWith(
          menuBgColor: const Color(0xFFFFD6BC),
          menuTextColor: const Color(0xFF153E6F),
          panelBgColor: const Color(0xFFF5DFAF),
          textColor: const Color(0xFF163A5F),
        ),
        AppThemePreset.defaultDark.copyWith(
          menuBgColor: const Color(0x88387345),
          panelBgColor: const Color(0xAA652D7D),
          menuTextColor: const Color(0xFFFFD06E),
        ),
      ];
      final original = jsonEncode(presets.map((p) => p.toJson()).toList());
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final capture = Platform.environment['NIARIM_AUDIT_CAPTURE'];
      final manifest = <Map<String, Object?>>[];
      var conditions = 0;
      for (var index = 0; index < presets.length; index++) {
        final preset = presets[index];
        theme.previewCurrent(preset);
        for (final locale in AppLocalizations.supportedLocales) {
          for (final width in [
            320,
            360,
            375,
            390,
            430,
            480,
            520,
            559,
            560,
            600,
            640,
            641,
            700,
            759,
            760,
            834,
            900,
            1024,
            1180,
            1280,
            1366,
            1440,
            1600,
            1920,
          ]) {
            for (final scale in [1.0, 2.0]) {
              tester.view.physicalSize = Size(width.toDouble(), 844);
              await tester.pumpWidget(host(theme, locale, scale, (_) {}));
              await tester.pumpAndSettle();
              final paragraph = paragraphFor(tester, name);
              expect(paragraph.didExceedMaxLines, isFalse);
              expect(
                paragraph.text.toPlainText().replaceAll('\u200B', ''),
                name,
              );
              expect(paragraph.text.style?.color, preset.menuTextColor);
              final card = tester.widget<Card>(find.byType(Card));
              expect(card.color, theme.themeData.cardTheme.color);
              final menu = find.byKey(const Key('exportedWorkMoreMenu'));
              final menuLabel = MaterialLocalizations.of(
                tester.element(menu),
              ).showMenuTooltip;
              final button = tester.widget<IconButton>(
                find.descendant(of: menu, matching: find.byType(IconButton)),
              );
              expect(button.color, preset.menuTextColor);
              expect(button.tooltip, menuLabel);
              expect(
                tester.takeException(),
                isNull,
                reason: '$index/$locale/$width/$scale',
              );
              conditions++;
              if (capture != null &&
                  locale.languageCode == 'fr' &&
                  width == 320 &&
                  scale == 2) {
                final file = 'preset-$index-fr320-text2.png';
                await tester.runAsync(() async {
                  final image =
                      await (boundary.currentContext!.findRenderObject()!
                              as RenderRepaintBoundary)
                          .toImage();
                  final data = await image.toByteData(
                    format: ui.ImageByteFormat.png,
                  );
                  final dir = Directory(capture)..createSync(recursive: true);
                  File(
                    '${dir.path}/$file',
                  ).writeAsBytesSync(data!.buffer.asUint8List());
                  image.dispose();
                });
                manifest.add({
                  'image': file,
                  'preset': preset.toJson(),
                  'locale': locale.toString(),
                  'viewport': [320, 844],
                  'scale': scale,
                  'direct_visual': false,
                });
              }
            }
          }
        }
      }
      expect(conditions, 10080);
      expect(jsonEncode(presets.map((p) => p.toJson()).toList()), original);
      if (capture != null) {
        File('$capture/manifest.json').writeAsStringSync(
          jsonEncode({'conditions': conditions, 'images': manifest}),
        );
      }
    },
  );

  // 詳細の大・中・小で、表紙の幅と行の高さが連動する（大だけ横に広く
  // 行は文字の高さのまま、にならない。所有者の指摘、2026-12-17）。
  testWidgets('detail cover width and row height follow the view size', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final entry in const {
      CollectionViewSize.small: (72.0, 64.0),
      CollectionViewSize.medium: (96.0, 80.0),
      CollectionViewSize.large: (168.0, 96.0),
    }.entries) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CollectionDetailSizeScope(
              size: entry.key,
              child: ExportedWorkCard(
                name: 'clip.mp4',
                metadata: '2026/12/17 12:34 ・ 863B',
                icon: Icons.movie_outlined,
                moveLabel: '移動',
                shareLabel: '共有',
                deleteLabel: '削除',
                onOpen: () {},
                onMove: () {},
                onShare: () {},
                onDelete: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final cover = tester.getSize(
        find.byKey(const Key('exportedWorkThumbnailArea')),
      );
      expect(cover.width, entry.value.$1, reason: '${entry.key}');
      // 表紙の欄は行の高さいっぱいに広がり、行は大きさの下限以上。
      expect(cover.height, greaterThanOrEqualTo(entry.value.$2));
      expect(
        tester.getSize(find.byType(ExportedWorkCard)).height,
        cover.height + 8,
        reason: '${entry.key}',
      );
      expect(tester.takeException(), isNull);
    }
  });
}
