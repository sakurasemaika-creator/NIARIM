import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/local_file_trash_service.dart';
import 'package:niarim/services/project_service.dart' show ProjectFolder;
import 'package:niarim/widgets/project_trash_dialog.dart';
import 'package:niarim/services/work_folder_service.dart';
import 'package:niarim/screens/home/widgets/exported_work_card.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/exported_work_name.dart';
import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/pump_real_async.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var fontsLoaded = false;
  Future<({AppLocalizations l10n, WorkFolderService folders})> open(
    WidgetTester tester, {
    String language = 'en',
    bool pc = false,
    double? width,
    double height = 844,
    bool libraryHasFile = true,
    bool seedFolder = true,
  }) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': language,
      'force_pc_mode': pc ? 1 : 0,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      if (seedFolder)
        'work_folders': jsonEncode([
          ProjectFolder(
            id: 'audit-folder',
            name: 'AUDIT',
            createdAt: DateTime.utc(2026, 10, 27),
          ).toJson(),
        ]),
    });
    final dir = Directory.systemTemp.createTempSync('work-folder-empty-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => dir.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      dir.deleteSync(recursive: true);
    });
    final exports = Directory('${dir.path}/exports')..createSync();
    if (libraryHasFile) {
      File('${exports.path}/AUDIT_root.gif').writeAsBytesSync(
        base64Decode(
          'R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7',
        ),
      );
    }
    await tester.runAsync(
      () => ExportEngine.listExportedFiles(forceRefresh: true),
    );
    if (!fontsLoaded) {
      await loadAppFonts(tester);
      fontsLoaded = true;
    }
    tester.view.physicalSize = Size(width ?? (pc ? 1440 : 320), height);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    appRouter.go('/home');
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(HomeScreen));
    final l10n = AppLocalizations.of(context)!;
    expect(l10n.localeName, language);
    final folders = context.read<WorkFolderService>();
    final tab = find.byKey(const ValueKey('home_tab_1'));
    await tester.ensureVisible(tab);
    await tester.tap(tab);
    await tester.pumpAndSettle();
    return (l10n: l10n, folders: folders);
  }

  Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
    for (var attempt = 0; attempt < 40 && !ready(); attempt++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 50));
    }
    expect(ready(), isTrue);
  }

  Future<void> openFolderMenu(WidgetTester tester) async {
    final menu = find.byKey(
      const ValueKey('collectionFolderMenu_audit-folder'),
    );
    await tester.ensureVisible(menu);
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
  }

  Future<void> openFolderTrash(
    WidgetTester tester,
    AppLocalizations l10n,
  ) async {
    await openFolderMenu(tester);
    await tester.tap(find.widgetWithText(ListTile, l10n.homeMoveToTrash));
    final dialog = find.byType(ProjectTrashDialog);
    await waitFor(tester, () => dialog.evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    expect(dialog, findsOneWidget);
  }

  testWidgets(
    'folder-only Works collection hides no-works message and restores it after delete',
    (tester) async {
      final env = await open(tester, language: 'ja', libraryHasFile: false);
      expect(find.text('AUDIT'), findsOneWidget);
      expect(
        find.text(env.l10n.homeWorksEmpty),
        findsNothing,
        reason: 'Folder-only root is not an empty collection',
      );
      await tester.tap(find.text('AUDIT'));
      await tester.pumpAndSettle();
      expect(
        find.text(env.l10n.homeWorkFolderEmpty),
        findsOneWidget,
        reason: 'An opened empty folder may show its own empty message',
      );
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text(env.l10n.homeWorksEmpty), findsNothing);
      await env.folders.deleteFolder('audit-folder');
      await tester.pumpAndSettle();
      expect(
        find.text(env.l10n.homeWorksEmpty),
        findsOneWidget,
        reason: 'Only the genuinely empty root shows the message',
      );
    },
  );

  testWidgets('an existing empty Works folder never claims no folders exist', (
    tester,
  ) async {
    final env = await open(tester);
    await tester.tap(find.text('AUDIT'));
    await tester.pumpAndSettle();
    expect(
      find.text(env.l10n.folderManagementEmpty),
      findsNothing,
      reason: 'The folder exists; only its exported works are empty',
    );
    expect(find.text(env.l10n.homeWorkFolderEmpty), findsOneWidget);
  });

  testWidgets(
    'visible move preserves the real export through cancel, folders and revisit in seven locales',
    (tester) async {
      var profiles = 0;
      for (final language in ['ja', 'en', 'fr', 'es', 'zh', 'zh_Hant', 'ko']) {
        for (final pc in [false, true]) {
          final env = await open(tester, language: language, pc: pc);
          final files = await tester.runAsync(
            () => ExportEngine.listExportedFiles(forceRefresh: true),
          );
          final file = files!.singleWhere(
            (file) => file.path.endsWith('/AUDIT_root.gif'),
          );
          final original = file.readAsBytesSync();
          Future<void> openMove() async {
            final menu = find.byKey(const Key('exportedWorkMoreMenu'));
            await tester.ensureVisible(menu);
            await tester.tap(menu);
            await tester.pumpAndSettle();
            await tester.tap(find.text(env.l10n.folderMoveToTitle).last);
            await tester.pumpAndSettle();
          }

          await openMove();
          expect(
            find.widgetWithText(ListTile, env.l10n.folderNone),
            findsOneWidget,
          );
          expect(find.widgetWithText(ListTile, 'AUDIT'), findsOneWidget);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(env.folders.folderIdOf('AUDIT_root.gif'), isNull);
          expect(file.readAsBytesSync(), original);

          await openMove();
          await tester.tap(find.widgetWithText(ListTile, 'AUDIT'));
          await tester.pumpAndSettle();
          expect(env.folders.folderIdOf('AUDIT_root.gif'), 'audit-folder');
          expect(find.byType(ExportedWorkCard), findsNothing);
          await tester.tap(find.text('AUDIT'));
          await tester.pumpAndSettle();
          expect(findExportedWorkName('AUDIT_root.gif'), findsOneWidget);
          await openMove();
          await tester.tap(find.widgetWithText(ListTile, env.l10n.folderNone));
          await tester.pumpAndSettle();
          expect(env.folders.folderIdOf('AUDIT_root.gif'), isNull);
          expect(find.text(env.l10n.homeWorkFolderEmpty), findsOneWidget);
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();
          expect(findExportedWorkName('AUDIT_root.gif'), findsOneWidget);

          final restored = WorkFolderService();
          await restored.init();
          expect(restored.folderIdOf('AUDIT_root.gif'), isNull);
          expect(restored.folders.single.name, 'AUDIT');
          restored.dispose();
          expect(file.readAsBytesSync(), original);
          expect(tester.takeException(), isNull, reason: '$language/$pc');
          profiles++;
        }
      }
      expect(profiles, 14);
    },
  );

  testWidgets(
    'a newly created folder remains reachable with zero exported files',
    (tester) async {
      final env = await open(tester, libraryHasFile: false, seedFolder: false);
      await env.folders.createFolder('AUDIT');
      await tester.pumpAndSettle();
      expect(
        find.text('AUDIT'),
        findsOneWidget,
        reason:
            'Successful folder creation must show the folder even before the first export',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'empty folders stay usable in every locale, mode and compact height',
    (tester) async {
      var profiles = 0;
      const widths = <double>[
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
      ];
      for (final language in ['ja', 'en', 'zh', 'zh_Hant', 'ko', 'fr', 'es']) {
        for (final pc in [false, true]) {
          for (final (width, height) in [
            for (final width in widths) (width, pc ? 900.0 : 844.0),
            (320.0, 220.0),
          ]) {
            final env = await open(
              tester,
              language: language,
              pc: pc,
              width: width,
              height: height,
              libraryHasFile: false,
              seedFolder: false,
            );
            expect(find.text(env.l10n.homeWorksEmpty), findsOneWidget);
            await env.folders.createFolder('AUDIT');
            await tester.pumpAndSettle();
            // 低い画面では空の表示の下にあり、画面の外にいる。
            final folder = find.text('AUDIT', skipOffstage: false);
            await tester.ensureVisible(folder);
            await tester.pumpAndSettle();
            await tester.tap(folder);
            await tester.pumpAndSettle();
            // 韓国語は語を折らないよう語結合子を入れた`Text.rich`で描くので、
            // 結合子を除いた文で探す（読み上げは元の文）。
            final message = find.byWidgetPredicate(
              (w) =>
                  w is Text &&
                  (w.data ?? w.textSpan?.toPlainText())?.replaceAll('⁠', '') ==
                      env.l10n.homeWorkFolderEmpty,
            );
            await tester.ensureVisible(message);
            await tester.pumpAndSettle();
            expect(find.text(env.l10n.folderManagementEmpty), findsNothing);
            // 語をつなぐ文（KeepTogetherText）は段落を中に持つ。
            expect(
              tester
                  .renderObject<RenderParagraph>(
                    find
                        .descendant(
                          of: message,
                          matching: find.byType(RichText),
                        )
                        .first,
                  )
                  .didExceedMaxLines,
              isFalse,
            );
            // 低い画面では空の表示がアイコンを省いて見出しを残す。
            final icon = find.byIcon(Icons.folder_open_outlined);
            expect(
              tester.getCenter(icon.evaluate().isEmpty ? message : icon).dx,
              closeTo(width / 2, 0.5),
              reason: 'Empty folder content must stay centered at $width px',
            );
            await tester.tap(find.byType(BackButton));
            await tester.pumpAndSettle();
            expect(find.text('AUDIT'), findsOneWidget);
            expect(env.folders.folders.single.name, 'AUDIT');
            expect(
              tester.takeException(),
              isNull,
              reason: '$language/$pc/$width/$height',
            );
            profiles++;
            if (profiles % 50 == 0) {
              debugPrint('Home empty-folder profiles verified: $profiles/350');
            }
          }
        }
      }
      expect(profiles, 350);
    },
  );

  testWidgets(
    'moving a real export into a folder then deleting it preserves the empty folder',
    (tester) async {
      final env = await open(tester);
      final files = await tester.runAsync(
        () => ExportEngine.listExportedFiles(forceRefresh: true),
      );
      final file = files!.singleWhere(
        (file) => file.path.endsWith('/AUDIT_root.gif'),
      );
      expect(file.existsSync(), isTrue);
      await tester.tap(find.text('AUDIT'));
      await tester.pumpAndSettle();
      expect(find.text(env.l10n.homeWorkFolderEmpty), findsOneWidget);
      await env.folders.moveFileToFolder('AUDIT_root.gif', 'audit-folder');
      await tester.pumpAndSettle();
      expect(findExportedWorkName('AUDIT_root.gif'), findsOneWidget);
      expect(find.text(env.l10n.homeWorkFolderEmpty), findsNothing);
      await tester.tap(find.byKey(const Key('exportedWorkMoreMenu')));
      await tester.pumpAndSettle();
      final deleteAction = find.text(env.l10n.homeMoveToTrash).last;
      await tester.ensureVisible(deleteAction);
      await tester.pumpAndSettle();
      await tester.tap(deleteAction);
      await tester.pumpAndSettle();
      final confirm = find.byKey(const Key('trash-dialog-confirm'));
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
      // Moving the source into trash first copies and flushes the archive.
      // On slower test runners it may still be running after 300ms; wait
      // for the actual source to disappear instead of racing an async IO job.
      for (var attempt = 0; attempt < 15 && file.existsSync(); attempt++) {
        await pumpRealAsync(tester, const Duration(milliseconds: 100));
      }
      final remaining = await tester.runAsync(
        () => ExportEngine.listExportedFiles(forceRefresh: true),
      );
      await tester.pumpAndSettle();
      expect(
        file.existsSync(),
        isFalse,
        reason: 'The confirmed delete must finish archiving the file',
      );
      expect(remaining!.any((entry) => entry.path == file.path), isFalse);
      for (
        var attempt = 0;
        attempt < 12 &&
            find.text(env.l10n.homeWorkFolderEmpty).evaluate().isEmpty;
        attempt++
      ) {
        // The folder's FutureBuilder waits for a real filesystem future,
        // which pumpAndSettle alone does not drive in widget tests.
        await pumpRealAsync(tester, const Duration(milliseconds: 100));
      }
      expect(find.text(env.l10n.homeWorkFolderEmpty), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await pumpRealAsync(tester, const Duration(milliseconds: 150));
      expect(find.text('AUDIT'), findsOneWidget);
      expect(find.byType(ExportedWorkCard), findsNothing);
      // An empty folder is still a library entry. The global empty-library
      // message only appears when there are no exports AND no folders.
      expect(find.text(env.l10n.homeWorksEmpty), findsNothing);
      expect(env.folders.folders, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('exports inside folders are not described as an empty library', (
    tester,
  ) async {
    final env = await open(tester);
    await env.folders.moveFileToFolder('AUDIT_root.gif', 'audit-folder');
    await tester.pumpAndSettle();
    expect(find.byType(ExportedWorkCard), findsNothing);
    expect(find.text(env.l10n.homeWorksEmpty), findsNothing);
    await tester.tap(find.text('AUDIT'));
    await tester.pumpAndSettle();
    expect(findExportedWorkName('AUDIT_root.gif'), findsOneWidget);
    expect(find.text(env.l10n.homeWorkFolderEmpty), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('multiple empty folders remain reachable in a compact library', (
    tester,
  ) async {
    final env = await open(
      tester,
      height: 220,
      libraryHasFile: false,
      seedFolder: false,
    );
    for (var i = 1; i <= 3; i++) {
      await env.folders.createFolder('AUDIT $i');
    }
    await tester.pumpAndSettle();
    for (var i = 1; i <= 3; i++) {
      final folder = find.text('AUDIT $i');
      // 文字2倍の幅320pxではカードが2列になり（collectionTileColumnCount）、
      // 3つ目のフォルダは画面の外の行にある。作ってある行を探して送る。
      await tester.ensureVisible(find.text('AUDIT $i', skipOffstage: false));
      await tester.pumpAndSettle();
      await tester.tap(folder);
      await tester.pumpAndSettle();
      expect(find.text(env.l10n.homeWorkFolderEmpty), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }
    expect(env.folders.folders, hasLength(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'empty-library folder rename and delete cancellation retain the correct state',
    (tester) async {
      final env = await open(tester, libraryHasFile: false);
      await openFolderMenu(tester);
      await tester.tap(find.text(env.l10n.commonRename));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'RENAMED');
      await tester.tap(find.text(env.l10n.commonChange));
      await tester.pumpAndSettle();
      expect(find.text('RENAMED'), findsOneWidget);
      await openFolderTrash(tester, env.l10n);
      await tester.tap(find.text(env.l10n.commonCancel));
      await tester.pumpAndSettle();
      expect(env.folders.folders.single.name, 'RENAMED');
      expect(find.text('RENAMED'), findsOneWidget);
      await openFolderTrash(tester, env.l10n);
      await tester.tap(find.byKey(const Key('trash-dialog-confirm')));
      await waitFor(
        tester,
        () => find.byType(ProjectTrashDialog).evaluate().isEmpty,
      );
      await tester.pumpAndSettle();
      expect(env.folders.folders, isEmpty);
      expect(find.text('RENAMED'), findsNothing);
      expect(find.text(env.l10n.homeWorksEmpty), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('moving a Works folder through Trash preserves its real GIF', (
    tester,
  ) async {
    final env = await open(tester);
    await env.folders.moveFileToFolder('AUDIT_root.gif', 'audit-folder');
    await tester.pumpAndSettle();
    final files = await tester.runAsync(
      () => ExportEngine.listExportedFiles(forceRefresh: true),
    );
    final file = files!.singleWhere(
      (file) => file.path.endsWith('/AUDIT_root.gif'),
    );
    final originalBytes = file.readAsBytesSync();
    await openFolderTrash(tester, env.l10n);
    final dialog = tester.widget<ProjectTrashDialog>(
      find.byType(ProjectTrashDialog),
    );
    expect(dialog.itemNames, ['AUDIT']);
    expect(dialog.message, contains(env.l10n.homeWorkFolderContents(1)));
    await tester.tap(find.text(env.l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(env.folders.folders.single.name, 'AUDIT');
    expect(env.folders.folderIdOf('AUDIT_root.gif'), 'audit-folder');
    expect(file.readAsBytesSync(), originalBytes);

    await openFolderTrash(tester, env.l10n);
    await tester.tap(find.byKey(const Key('trash-dialog-confirm')));
    await waitFor(
      tester,
      () => find.byType(ProjectTrashDialog).evaluate().isEmpty,
    );
    await tester.pumpAndSettle();
    expect(env.folders.folders, isEmpty);
    expect(file.existsSync(), isFalse);
    final archive = (await tester.runAsync(
      LocalFileTrashService.list,
    ))!.singleWhere((entry) => entry.isFolder);
    expect(
      File('${archive.archivedPath}/AUDIT_root.gif').readAsBytesSync(),
      originalBytes,
    );
    await tester.tap(find.byKey(const ValueKey('home_tab_3')));
    await tester.pumpAndSettle();
    final restore = find.byKey(ValueKey('trash-restore-local-${archive.id}'));
    await waitFor(tester, () => restore.evaluate().isNotEmpty);
    await tester.ensureVisible(restore);
    await tester.pumpAndSettle();
    await tester.tap(restore);
    await tester.pumpAndSettle();
    await waitFor(
      tester,
      () =>
          file.existsSync() && env.folders.folderIdOf('AUDIT_root.gif') != null,
    );
    await tester.pumpAndSettle();
    expect(file.readAsBytesSync(), originalBytes);
    expect(env.folders.folders.single.name, 'AUDIT');
    expect(
      env.folders.folderIdOf('AUDIT_root.gif'),
      env.folders.folders.single.id,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Works folder deletion retains usable copy and controls in every locale and width',
    (tester) async {
      const widths = <double>[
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
      ];
      var profiles = 0;
      for (final language in ['ja', 'en', 'zh', 'zh_Hant', 'ko', 'fr', 'es']) {
        for (final pc in [false, true]) {
          final env = await open(tester, language: language, pc: pc);
          await openFolderTrash(tester, env.l10n);
          final dialog = tester.widget<ProjectTrashDialog>(
            find.byType(ProjectTrashDialog),
          );
          expect(dialog.itemNames, ['AUDIT']);
          final body = find.text(dialog.message);
          expect(body, findsOneWidget);
          for (final (width, height) in [
            for (final width in widths) (width, pc ? 900.0 : 844.0),
            (320.0, 220.0),
          ]) {
            tester.view.physicalSize = Size(width, height);
            await tester.pumpAndSettle();
            await tester.ensureVisible(body);
            await tester.pumpAndSettle();
            expect(
              tester
                  .renderObject<RenderParagraph>(
                    find.descendant(of: body, matching: find.byType(RichText)),
                  )
                  .didExceedMaxLines,
              isFalse,
            );
            for (final button in [
              find.widgetWithText(TextButton, env.l10n.commonCancel),
              find.byKey(const Key('trash-dialog-confirm')),
            ]) {
              await tester.ensureVisible(button);
              await tester.pumpAndSettle();
              final rect = tester.getRect(button);
              // 48px指定でも配置の丸めで47.999…pxになることがある
              // （1e-13pxの不足で落ちた）。0.01pxの誤差は許す。
              final where = '$language/$pc/$width/$height';
              expect(
                rect.width,
                greaterThanOrEqualTo(48 - 0.01),
                reason: where,
              );
              expect(
                rect.height,
                greaterThanOrEqualTo(48 - 0.01),
                reason: where,
              );
              expect(rect.left, greaterThanOrEqualTo(0));
              expect(rect.right, lessThanOrEqualTo(width));
              expect(rect.top, greaterThanOrEqualTo(0));
              expect(rect.bottom, lessThanOrEqualTo(height));
            }
            expect(
              tester.takeException(),
              isNull,
              reason: '$language/$pc/$width/$height',
            );
            profiles++;
          }
          await tester.tap(
            find.widgetWithText(TextButton, env.l10n.commonCancel),
          );
          await tester.pumpAndSettle();
          expect(env.folders.folders.single.name, 'AUDIT');
          expect(tester.takeException(), isNull);
        }
      }
      expect(profiles, 350);
    },
  );
}
