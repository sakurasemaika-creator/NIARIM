// キーフレームの上書き・削除の確認と、削除後の取り消し。
//
// （監査の項目3・4：追加時の無言の上書きと、確認・知らせなしの削除を直した。
// 上書きは追加時と編集シートの保存時の両方で確認し、削除は一覧の行・
// 編集シートのどちらからでも確認＋知らせ＋取り消しを付ける。）
import 'helpers/project_storage.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/layer_keyframe.dart';
import 'package:niarim/screens/canvas/widgets/layer_keyframe_sheet.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/labeled_slider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  useTemporaryProjectStorage();

  late AppLocalizations l10n;

  List<LayerKeyframe> modelKeyframes(
    ProjectService service,
    String projectId,
    String sceneId,
  ) => service.layersOf(projectId, sceneId, 0).first.keyframes;

  Future<({ProjectService service, String projectId, String sceneId})>
  openSheet(
    WidgetTester tester, {
    required List<LayerKeyframe> keyframes,
    int currentFrame = 0,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final providers = (await tester.runAsync(buildAppProviders))!;

    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) => MaterialApp(
            theme: context.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: SizedBox()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final service = tester
        .element(find.byType(Scaffold))
        .read<ProjectService>();
    final project = (await tester.runAsync(
      () => service.createProject(
        name: 'layer-keyframe-sheet-confirm',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      ),
    ))!;
    final sceneId = service.scenesOf(project.id).first.id;
    final layer = service.layersOf(project.id, sceneId, 0).first;
    await tester.runAsync(
      () async => service.updateLayer(
        projectId: project.id,
        sceneId: sceneId,
        frameIndex: 0,
        layer: layer.copyWith(keyframes: keyframes),
        recordUndo: false,
      ),
    );

    l10n = await AppLocalizations.delegate.load(const Locale('ja'));

    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) => MaterialApp(
            theme: context.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    onPressed: () {
                      final projects = context.read<ProjectService>();
                      final tm = projects.tileManagerOf(project.id);
                      final current = projects
                          .layersOf(project.id, sceneId, 0)
                          .first;
                      showLayerKeyframeSheet(
                        context,
                        layer: current,
                        projects: projects,
                        projectId: project.id,
                        sceneId: sceneId,
                        currentFrame: currentFrame,
                        totalFrames:
                            projects
                                .sceneOf(project.id, sceneId)
                                ?.frames
                                .length ??
                            1,
                        canvasWidth: tm.canvasWidth,
                        canvasHeight: tm.canvasHeight,
                        onChanged: (kfs) {
                          final home = projects.homeOf(project.id, current.id);
                          final latest = projects
                              .storedLayersOf(
                                project.id,
                                home?.sceneId ?? sceneId,
                                home?.frameIndex ?? 0,
                              )
                              .where((l) => l.id == current.id)
                              .firstOrNull;
                          if (latest == null) return;
                          projects.updateLayer(
                            projectId: project.id,
                            sceneId: sceneId,
                            frameIndex: 0,
                            layer: latest.copyWith(keyframes: kfs),
                          );
                        },
                      );
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return (service: service, projectId: project.id, sceneId: sceneId);
  }

  Finder deleteButtonForRow(String title) {
    final row = find.ancestor(
      of: find.text(title),
      matching: find.byType(ListTile),
    );
    return find.descendant(of: row, matching: find.byIcon(Icons.delete));
  }

  testWidgets('現在のフレームに追加で既存があると確認が出て、キャンセルでは編集シートが開かない', (tester) async {
    final handle = await openSheet(
      tester,
      keyframes: const [LayerKeyframe(frameIndex: 0, scale: 2)],
    );

    await tester.tap(find.text(l10n.layerKeyframeAddAtCurrentFrame(1)));
    await tester.pumpAndSettle();
    expect(
      find.text(l10n.layerKeyframeOverwriteConfirmBody(1)),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(find.text(l10n.layerKeyframeEditTitle(1)), findsNothing);
    expect(find.text('F1'), findsOneWidget);

    // 上書きを認めると編集シートが開き、保存しても重複しない。
    await tester.tap(find.text(l10n.layerKeyframeAddAtCurrentFrame(1)));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(FilledButton, l10n.layerKeyframeOverwriteAction),
    );
    await tester.pumpAndSettle();
    expect(find.text(l10n.layerKeyframeEditTitle(1)), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, l10n.commonSave));
    await tester.pumpAndSettle();
    final model = modelKeyframes(
      handle.service,
      handle.projectId,
      handle.sceneId,
    );
    expect(model.length, 1);
    expect(model.first.frameIndex, 0);
  });

  testWidgets('編集シートでフレームを既存の番号へ動かして保存すると確認が出る', (tester) async {
    final handle = await openSheet(
      tester,
      keyframes: const [
        LayerKeyframe(frameIndex: 0, scale: 2),
        LayerKeyframe(frameIndex: 2, scale: 3),
      ],
    );

    await tester.tap(find.text('F1'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.layerKeyframeEditTitle(1)), findsOneWidget);
    final frameRow = find.ancestor(
      of: find.text(l10n.layerKeyframeFrameLabel),
      matching: find.byType(LabeledSlider),
    );
    final plus = find.descendant(
      of: frameRow,
      matching: find.byIcon(Icons.add_circle_outline),
    );
    await tester.tap(plus);
    await tester.pump();
    await tester.tap(plus);
    await tester.pump();
    expect(
      find.descendant(of: frameRow, matching: find.text('F3')),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(FilledButton, l10n.commonSave));
    await tester.pumpAndSettle();
    expect(
      find.text(l10n.layerKeyframeOverwriteConfirmBody(3)),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, l10n.commonCancel));
    await tester.pumpAndSettle();
    // キャンセルでは編集シートは開いたまま、実データも変わらない。
    expect(find.text(l10n.layerKeyframeEditTitle(3)), findsOneWidget);
    expect(
      modelKeyframes(handle.service, handle.projectId, handle.sceneId).length,
      2,
    );

    await tester.tap(find.widgetWithText(FilledButton, l10n.commonSave));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(FilledButton, l10n.layerKeyframeOverwriteAction),
    );
    await tester.pumpAndSettle();
    final model = modelKeyframes(
      handle.service,
      handle.projectId,
      handle.sceneId,
    );
    expect(model.length, 1);
    expect(model.first.frameIndex, 2);
    expect(find.text('F1'), findsNothing);
    expect(find.text('F3'), findsOneWidget);
  });

  testWidgets('一覧のゴミ箱は確認の後に削除し、知らせの取り消しで戻る', (tester) async {
    final handle = await openSheet(
      tester,
      keyframes: const [
        LayerKeyframe(frameIndex: 0),
        LayerKeyframe(frameIndex: 2),
      ],
    );

    await tester.tap(deleteButtonForRow('F1'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.layerKeyframeDeleteConfirmBody(1)), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(find.text('F1'), findsOneWidget);
    expect(
      modelKeyframes(handle.service, handle.projectId, handle.sceneId).length,
      2,
    );

    await tester.tap(deleteButtonForRow('F1'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, l10n.commonDelete));
    await tester.pumpAndSettle();
    expect(find.text('F1'), findsNothing);
    expect(find.text(l10n.layerKeyframeDeletedNotice(1)), findsOneWidget);
    expect(
      find.widgetWithText(SnackBarAction, l10n.commonUndo),
      findsOneWidget,
    );
    expect(
      modelKeyframes(handle.service, handle.projectId, handle.sceneId).length,
      1,
    );

    // SnackBar は出始め（250ms）に高さ 0 から広がるため、開いた直後の
    // pumpAndSettle では「元に戻す」が切り抜かれて当たらないことがある。
    // 入りきるまで進めてから押す。
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(SnackBarAction, l10n.commonUndo));
    await tester.pumpAndSettle();
    expect(find.text('F1'), findsOneWidget);
    expect(
      modelKeyframes(handle.service, handle.projectId, handle.sceneId).length,
      2,
    );
  });

  testWidgets('編集シートのゴミ箱も確認の後に削除し、取り消しで戻る', (tester) async {
    final handle = await openSheet(
      tester,
      keyframes: const [LayerKeyframe(frameIndex: 0)],
    );

    await tester.tap(find.text('F1'));
    await tester.pumpAndSettle();
    final editHeader = find.ancestor(
      of: find.text(l10n.layerKeyframeEditTitle(1)),
      matching: find.byType(Row),
    );
    final editDelete = find.descendant(
      of: editHeader,
      matching: find.byIcon(Icons.delete),
    );
    await tester.tap(editDelete);
    await tester.pumpAndSettle();
    expect(find.text(l10n.layerKeyframeDeleteConfirmBody(1)), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, l10n.commonCancel));
    await tester.pumpAndSettle();
    // キャンセルでは編集シートは開いたまま。
    expect(find.text(l10n.layerKeyframeEditTitle(1)), findsOneWidget);
    expect(
      modelKeyframes(handle.service, handle.projectId, handle.sceneId).length,
      1,
    );

    await tester.tap(editDelete);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, l10n.commonDelete));
    await tester.pumpAndSettle();
    expect(find.text(l10n.layerKeyframeEditTitle(1)), findsNothing);
    expect(find.text(l10n.layerKeyframeEmpty), findsOneWidget);
    expect(find.text(l10n.layerKeyframeDeletedNotice(1)), findsOneWidget);
    expect(
      modelKeyframes(handle.service, handle.projectId, handle.sceneId),
      isEmpty,
    );

    // SnackBar は出始め（250ms）に高さ 0 から広がるため、開いた直後の
    // pumpAndSettle では「元に戻す」が切り抜かれて当たらないことがある。
    // 入りきるまで進めてから押す。
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(SnackBarAction, l10n.commonUndo));
    await tester.pumpAndSettle();
    expect(find.text('F1'), findsOneWidget);
    expect(
      modelKeyframes(handle.service, handle.projectId, handle.sceneId).length,
      1,
    );
  });
}
