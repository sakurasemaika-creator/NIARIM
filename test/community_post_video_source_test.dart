// 作品広場へ投稿する動画は、作品一覧に書き出した動画だけから選べる
// （所有者の決定、2026-12-08：NIARIMの作品広場なので、NIARIMで書き出した
// 動画以外は選べない）。動画にしていないプロジェクトは、共有プロジェクトを
// 含め、投稿の画面から作品一覧へ書き出してから選ぶ。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/screens/community/community_post_screen.dart';
import 'package:niarim/screens/export/export_screen.dart';
import 'package:niarim/screens/export/widgets/export_complete_dialog.dart';
import 'package:niarim/services/export_storage.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

void main() {
  useTemporaryProjectStorage();
  const locale = Locale('ja');
  final l10n = lookupAppLocalizations(locale);

  Future<void> wait(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
  }

  Future<ProjectService> open(
    WidgetTester tester, {
    List<String> exported = const [],
    Widget screen = const CommunityPostScreen(),
  }) async {
    SharedPreferences.setMockInitialValues({'language': 'ja'});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 1400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(() async {
      final documents = await getApplicationDocumentsDirectory();
      final exports = ExportStorage.managedDirectoryIn(documents)
        ..createSync(recursive: true);
      for (final name in exported) {
        File('${exports.path}/$name').writeAsBytesSync([0, 1, 2]);
      }
      ExportStorage.invalidate();
      // Read the listing in real time (its file I/O does not finish under the
      // test's fake clock); the sheet then gets this cached listing.
      await ExportEngine.listExportedFileMetadata();
      return buildAppProviders();
    }))!;
    // The app's screens sit under the router (the export screen asks it
    // whether it can go back).
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (_, _) => screen)],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) => MaterialApp.router(
            theme: context.watch<ThemeService>().themeDataFor(locale),
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tester.element(find.byType(Scaffold).first).read<ProjectService>();
  }

  Future<void> openSheet(WidgetTester tester) async {
    final pick = find.byKey(const Key('communityPostPickVideo'));
    await tester.ensureVisible(pick);
    await tester.tap(pick.hitTestable());
    await tester.pumpAndSettle();
    await wait(tester);
  }

  testWidgets('the post screen says where the video comes from and lists the '
      'videos in Works that YouTube takes', (tester) async {
    await open(
      tester,
      exported: ['film_a.mp4', 'film_b.webm', 'loop.gif', 'still.png'],
    );
    expect(find.byKey(const Key('communityPostVideoHint')), findsOneWidget);
    expect(find.text(l10n.communityPostVideoHint), findsOneWidget);

    await openSheet(tester);
    expect(find.byKey(const Key('communityPostVideoSheet')), findsOneWidget);
    Finder row(String name) => find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith(
            'communityPostExportedVideo:',
          ) &&
          (widget.key! as ValueKey<String>).value.endsWith('/$name'),
    );
    expect(row('film_a.mp4'), findsOneWidget);
    expect(row('film_b.webm'), findsOneWidget);
    // GIF and still pictures cannot be uploaded to YouTube.
    expect(row('loop.gif'), findsNothing);
    expect(row('still.png'), findsNothing);
    expect(
      find.byKey(const Key('communityPostNoExportedVideos')),
      findsNothing,
    );
    expect(find.byKey(const Key('communityPostExportProject')), findsOneWidget);
    // NIARIMの作品広場なので、端末のほかの動画は選べない。
    expect(find.byKey(const Key('communityPostDeviceVideo')), findsNothing);

    await tester.tap(row('film_a.mp4'));
    await tester.pumpAndSettle();
    await wait(tester);
    expect(find.byKey(const Key('communityPostVideoSheet')), findsNothing);
    // The chosen video is shown on the button and names the work.
    expect(
      find.descendant(
        of: find.byKey(const Key('communityPostPickVideo')),
        matching: find.text('film_a.mp4'),
      ),
      findsOneWidget,
    );
    final title = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const Key('communityPostTitle')),
        matching: find.byType(EditableText),
      ),
    );
    expect(title.controller.text, 'film_a');
    expect(find.byKey(const Key('communityPostVideoHint')), findsNothing);
  });

  testWidgets('with nothing in Works, the sheet says how to get a video and '
      'leads to exporting a project', (tester) async {
    final projects = await open(tester);
    await tester.runAsync(
      () => projects.createProject(
        name: '夏の短編',
        fps: 12,
        durationSeconds: 2,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      ),
    );
    // 共有プロジェクトは編集してもホームのプロジェクトタブへ移らず
    // 「共有」タブに残る。投稿画面から書き出せることを固定する。
    await tester.runAsync(
      () => projects.importSharedProject(
        NiaproData(
          project: Project(
            id: 'shared-source',
            name: '共有の短編',
            fps: 12,
            durationSeconds: 2,
            backgroundColor: 0xFFFFFFFF,
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026),
            totalWorkSeconds: 0,
          ),
          scenes: const [],
          tileData: const {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await openSheet(tester);
    expect(
      find.byKey(const Key('communityPostNoExportedVideos')),
      findsOneWidget,
    );
    expect(find.text(l10n.communityPostNoExportedVideos), findsOneWidget);

    await tester.tap(find.byKey(const Key('communityPostExportProject')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('communityPostProjectSheet')), findsOneWidget);
    expect(find.text(l10n.communityPostChooseProjectTitle), findsOneWidget);
    expect(find.text('夏の短編'), findsOneWidget);
    expect(find.text('共有の短編'), findsOneWidget);
    // 「共有」だけではプロジェクト名「共有の短編」や背後のタブにも当たる。
    // シートの中で、共有プロジェクトの行の「共有 · 更新日時」を確かめる。
    expect(
      find.descendant(
        of: find.byKey(const Key('communityPostProjectSheet')),
        matching: find.textContaining('${l10n.homeTabShared} ·'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('共有の短編'));
    await tester.pumpAndSettle();
    // The export screen opens for posting: no GIF, and it says why.
    final export = tester.widget<ExportScreen>(find.byType(ExportScreen));
    expect(export.forPost, isTrue);
    expect(
      export.projectId,
      projects.projects.singleWhere((p) => p.isSharedImport).id,
    );
    expect(find.text(l10n.exportFormatGif), findsNothing);
    expect(find.text(l10n.exportForPostNote), findsOneWidget);
    expect(find.text(l10n.exportFormatMp4), findsOneWidget);
    // Nothing here leaves the post being written or makes still pictures.
    expect(find.byKey(const ValueKey('exportFrameSequence')), findsNothing);
    expect(find.byKey(const ValueKey('exportPreviewAtFps')), findsNothing);
  });

  testWidgets('the usual export screen still offers GIF', (tester) async {
    await open(tester, screen: const ExportScreen(projectId: 'missing'));
    expect(find.text(l10n.exportFormatGif), findsOneWidget);
    expect(find.text(l10n.exportForPostNote), findsNothing);
    expect(find.byKey(const ValueKey('exportFrameSequence')), findsOneWidget);
  });

  for (final forPost in [false, true]) {
    testWidgets(
      'the export completion offers ${forPost ? 'posting the video '
                'and nothing that leaves the post' : 'Works and the way back'}',
      (tester) async {
        ExportDestination? chosen;
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () async {
                    chosen = await showDialog<ExportDestination>(
                      context: context,
                      builder: (_) => ExportCompleteDialog(
                        file: File('film.mp4'),
                        frames: 24,
                        forPost: forPost,
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(
          find.text(l10n.exportUseForPost),
          forPost ? findsOneWidget : findsNothing,
        );
        for (final away in [
          l10n.exportOpenWorks,
          l10n.exportBackToProjectsButton,
          l10n.exportBackToTimelineButton,
        ]) {
          expect(find.text(away), forPost ? findsNothing : findsOneWidget);
        }
        expect(find.text(l10n.exportAnotherButton), findsOneWidget);
        await tester.tap(
          find.text(forPost ? l10n.exportUseForPost : l10n.exportOpenWorks),
        );
        await tester.pumpAndSettle();
        expect(
          chosen,
          forPost ? ExportDestination.post : ExportDestination.works,
        );
      },
    );
  }
}
