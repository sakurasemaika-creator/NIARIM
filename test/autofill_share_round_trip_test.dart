import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/autofill_batch_runner.dart';
import 'package:niarim/engine/autofill_engine.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/font_service.dart';
import 'package:niarim/services/material_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:niarim/widgets/received_work_import.dart';
import 'package:niarim/widgets/share_project_file_action.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_share_channel.dart';
import 'helpers/pump_real_async.dart';

/// 自動塗りの分担作業：線画を描く人（A）と色を決める人（B）が、作品と
/// 自動塗り設定を.niashareで行き来させる。設定はIDのまま渡り、同じIDで中身の
/// 違う設定は「上書きして更新」か「別の設定として追加」かを選べる。どちらの
/// 端末でも、線画レイヤーのパーツの割り当てを付け直さずに済むこと。
///
/// 2台の端末は、それぞれのサービス（作品・自動塗り設定・素材・フォント）で
/// 表す。共有はOSの共有の代わり（[FakeShareChannel]）が受け取ったファイルを、
/// もう1台がホームと同じ取り込み（[importReceivedWork]）で開く。
class _Device {
  _Device(this.name);

  final String name;
  final projects = ProjectService();
  final presets = AutofillPresetService();
  final materials = MaterialService();
  final fonts = FontService();
}

const _size = 24;
const _team = AutofillPreset(
  id: 'team_preset',
  name: 'チームの子',
  parts: [
    AutofillPart(id: 'team_skin', name: '肌', color: 0xFFFFD5B0),
    AutofillPart(id: 'team_hair', name: '髪', color: 0xFF4A3728),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final share = FakeShareChannel();

  setUp(() {
    share.install();
    SharedPreferences.setMockInitialValues({'language': 'ja'});
  });
  tearDown(share.remove);

  late AppLocalizations l10n;

  Future<BuildContext> show(WidgetTester tester, _Device device) async {
    await tester.pumpWidget(
      KeyedSubtree(
        key: ValueKey(device.name),
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<ProjectService>.value(
              value: device.projects,
            ),
            ChangeNotifierProvider<AutofillPresetService>.value(
              value: device.presets,
            ),
            ChangeNotifierProvider<MaterialService>.value(
              value: device.materials,
            ),
            ChangeNotifierProvider<FontService>.value(value: device.fonts),
          ],
          child: MaterialApp(
            theme: ThemeService().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: SizedBox.expand(key: Key('device'))),
          ),
        ),
      ),
    );
    await tester.pump();
    final context = tester.element(find.byKey(const Key('device')));
    l10n = AppLocalizations.of(context)!;
    return context;
  }

  Future<_Device> device(WidgetTester tester, String name) async {
    final device = _Device(name);
    await tester.runAsync(device.presets.init);
    return device;
  }

  /// [part]の自動塗り用線画レイヤーを足し、([x], [y])から[side]の四角い枠を描く。
  Layer drawLines(
    _Device device,
    String projectId,
    String part, {
    int x = 3,
    int y = 3,
    int side = 10,
  }) {
    final service = device.projects;
    final layer = service.addLayer(
      projectId: projectId,
      sceneId: 'Scene0001',
      frameIndex: 0,
      type: LayerType.autoFillLineart,
      name: 'lines',
    );
    service.assignAutofillPart(
      projectId: projectId,
      sceneId: 'Scene0001',
      frameIndex: 0,
      lineartLayerId: layer.id,
      partId: part,
      lineartName: part,
      fillName: part,
    );
    final tiles = service.tileManagerOf(projectId);
    final width = tiles.canvasWidth;
    final pixels = Uint8List(width * tiles.canvasHeight * 4);
    void ink(int px, int py) => pixels[(py * width + px) * 4 + 3] = 255;
    for (var i = 0; i <= side; i++) {
      ink(x + i, y);
      ink(x + i, y + side);
      ink(x, y + i);
      ink(x + side, y + i);
    }
    tiles.replaceLayerPixels(frameLayerKey('Scene0001', 0, layer.id), pixels);
    return service
        .layersOf(projectId, 'Scene0001', 0)
        .firstWhere((l) => l.id == layer.id);
  }

  /// 作品の自動塗りを実行する（線画レイヤーごと）。
  Future<void> runAutofill(
    WidgetTester tester,
    _Device device,
    String projectId,
  ) async {
    final lines = [
      for (final layer in device.projects.layersOf(projectId, 'Scene0001', 0))
        if (layer.type == LayerType.autoFillLineart) layer,
    ];
    for (final layer in lines) {
      final result = await tester.runAsync(
        () => runAutofillForLayer(
          projectService: device.projects,
          presetService: device.presets,
          toneService: ToneService(),
          projectId: projectId,
          sceneId: 'Scene0001',
          frameIndex: 0,
          lineartLayer: layer,
          mode: AutofillMode.repaint,
        ),
      );
      expect(result, AutofillBatchResult.applied, reason: layer.partId);
    }
  }

  /// [lineart]（パーツの線画）の下の塗りの、枠の中の色。
  int? fillColour(
    _Device device,
    String projectId,
    String partId, {
    int x = 8,
    int y = 8,
  }) {
    final layers = device.projects.layersOf(projectId, 'Scene0001', 0);
    final index = layers.indexWhere(
      (l) => l.type == LayerType.autoFillLineart && l.partId == partId,
    );
    if (index < 0 || index + 1 >= layers.length) return null;
    final fill = layers[index + 1];
    if (fill.type != LayerType.autoFill) return null;
    return device.projects
        .tileManagerOf(projectId)
        .getPixelColorAt(frameLayerKey('Scene0001', 0, fill.id), x, y)
        ?.toARGB32();
  }

  /// [device]で作品を共有する（同梱の確認で自動塗り設定の選択を確かめる）。
  /// 共有したファイルの場所を返す。
  Future<String> shareWork(
    WidgetTester tester,
    _Device device,
    Project project, {
    required int presetCount,
    bool includeAutofill = true,
  }) async {
    final context = await show(tester, device);
    final calls = share.calls;
    unawaited(createAndShareProjectNiashare(context, device.projects, project));
    final box = find.byKey(const Key('niashareIncludeAutofillPresets'));
    for (var i = 0; i < 50 && box.evaluate().isEmpty; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 40));
    }
    expect(box, findsOneWidget, reason: '作品が自動塗り設定を使う');
    expect(
      tester.widget<CheckboxListTile>(box).value,
      isTrue,
      reason: '既定は含める',
    );
    expect(
      find.text(l10n.projectListIncludeAutofillPresetsHint(presetCount)),
      findsOneWidget,
    );
    if (!includeAutofill) {
      await tester.tap(box);
      await tester.pump();
      expect(tester.widget<CheckboxListTile>(box).value, isFalse);
    }
    await tester.tap(find.widgetWithText(FilledButton, l10n.commonCreate));
    for (var i = 0; i < 100 && share.calls == calls; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 50));
    }
    expect(share.calls, calls + 1);
    return share.lastPaths.single;
  }

  /// [device]で共有ファイルを開いて取り込む。同じIDで中身の違う設定があれば
  /// [answer]のボタンを押す（無ければ確認が出ないことを確かめる）。
  /// 取り込んだ作品を返す（取り消したらnull）。
  Future<Project?> receive(
    WidgetTester tester,
    _Device device,
    String path, {
    String? answer,
    String? expectedNotice,
  }) async {
    final data = (await tester.runAsync(
      () => NiaproSerializer.loadShare(path),
    ))!;
    final context = await show(tester, device);
    final before = {for (final p in device.projects.projects) p.id};
    var done = false;
    unawaited(
      importReceivedWork(context, data).whenComplete(() => done = true),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, l10n.commonSave));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final ask = find.byKey(const Key('autofillShareConflictDialog'));
    if (answer == null) {
      expect(ask, findsNothing, reason: '同じ中身・この端末に無い設定は聞かない');
    } else {
      expect(ask, findsOneWidget);
      expect(
        find.descendant(
          of: ask,
          matching: find.text(l10n.autofillShareConflictAddNewWorkHint),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(Key(answer)));
      await tester.pump();
    }
    for (var i = 0; i < 100 && !done; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 40));
    }
    expect(done, isTrue);
    await tester.pump();
    if (expectedNotice != null) {
      expect(find.text(expectedNotice), findsOneWidget);
    }
    // 知らせが消えきるまで進める（次の取り込みの知らせが後ろで待たない。
    // 知らせの時間は出切ってから数えるので、1回の長いpumpでは足りない）。
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 3));
    }
    final added = [
      for (final p in device.projects.projects)
        if (!before.contains(p.id)) p,
    ];
    return added.isEmpty ? null : added.single;
  }

  testWidgets('lines and colours go back and forth without reassigning '
      'parts', (tester) async {
    final a = await device(tester, 'A');
    final b = await device(tester, 'B');
    await tester.runAsync(() => a.presets.addPreset(_team));

    // A：パーツごとの線を描いて、設定ごと共有する。
    final original = (await tester.runAsync(
      () => a.projects.createProject(
        name: '分担の作品',
        fps: 1,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _size,
        exportHeight: _size,
      ),
    ))!;
    drawLines(a, original.id, 'team_skin');
    final toB = await shareWork(tester, a, original, presetCount: 1);
    final sent = (await tester.runAsync(
      () => NiaproSerializer.loadShare(toB),
    ))!;
    expect([for (final p in sent.autofillPresets) p.id], ['team_preset']);
    expect(
      sent.autofillPresets.single.thumbnailPath,
      isNull,
      reason: 'この端末の画像の場所は渡さない',
    );

    // B：受け取ると、同じIDの設定が入り、レイヤーはそのままパーツを見つける。
    final atB = (await receive(
      tester,
      b,
      toB,
      expectedNotice: l10n.homeSharedImportedWithAutofillSnackbar,
    ))!;
    expect(b.presets.presets.where((p) => p.id == 'team_preset'), hasLength(1));
    expect(
      b.projects
          .layersOf(atB.id, 'Scene0001', 0)
          .where((l) => l.type == LayerType.autoFillLineart)
          .single
          .partId,
      'team_skin',
    );

    // B：色を決めて自動塗りし、設定ごと返す。
    final colours = b.presets.presets
        .singleWhere((p) => p.id == 'team_preset')
        .copyWith(
          parts: [
            for (final part in _team.parts)
              part.id == 'team_skin' ? part.copyWith(color: 0xFF3290CE) : part,
          ],
        );
    await tester.runAsync(() => b.presets.updatePreset(colours));
    await runAutofill(tester, b, atB.id);
    expect(fillColour(b, atB.id, 'team_skin'), 0xFF3290CE);
    final toA = await shareWork(tester, b, atB, presetCount: 1);

    // A：受け取ると、中身の違う同じ設定があるので聞かれる。上書きすると、
    // 設定もBの色になり、Aの元の作品のレイヤーも割り当てを変えずに新しい色を
    // 使う。
    final atA = (await receive(
      tester,
      a,
      toA,
      answer: 'autofillShareOverwrite',
      expectedNotice: l10n.homeSharedImportedWithAutofillSnackbar,
    ))!;
    expect(
      a.presets.presets
          .singleWhere((p) => p.id == 'team_preset')
          .sameSharedContent(colours),
      isTrue,
      reason: '設定がBと同じになる',
    );
    expect(
      a.presets.presets.where((p) => p.name == colours.name),
      hasLength(1),
    );
    expect(fillColour(a, atA.id, 'team_skin'), 0xFF3290CE, reason: '作品もBと同じ');
    expect(
      a.projects
          .layersOf(original.id, 'Scene0001', 0)
          .where((l) => l.type == LayerType.autoFillLineart)
          .single
          .partId,
      'team_skin',
    );
    expect(a.presets.findPart('team_skin')?.color, 0xFF3290CE);
    await runAutofill(tester, a, original.id);
    expect(
      fillColour(a, original.id, 'team_skin'),
      0xFF3290CE,
      reason: '元の作品も、次の自動塗りで新しい色になる',
    );

    // A：線を描き足して、また返す。
    drawLines(a, atA.id, 'team_hair', x: 1, y: 15, side: 7);
    final toBAgain = await shareWork(tester, a, atA, presetCount: 1);

    // B：中身は同じなので聞かれない。描き足した線も、Bの設定のパーツを使う。
    final presetsBefore = [
      for (final p in b.presets.presets) p.toSharedJson().toString(),
    ];
    final again = (await receive(
      tester,
      b,
      toBAgain,
      expectedNotice: l10n.homeSharedImportedSnackbar,
    ))!;
    expect([
      for (final p in b.presets.presets) p.toSharedJson().toString(),
    ], presetsBefore);
    await runAutofill(tester, b, again.id);
    expect(fillColour(b, again.id, 'team_skin'), 0xFF3290CE);
    expect(fillColour(b, again.id, 'team_hair', x: 4, y: 18), 0xFF4A3728);
  });

  testWidgets('add as new: the received work uses the added setting, and '
      'this device\'s works keep theirs', (tester) async {
    final a = await device(tester, 'A');
    final b = await device(tester, 'B');
    await tester.runAsync(() => a.presets.addPreset(_team));
    await tester.runAsync(() => b.presets.addPreset(_team));
    // Bは同じ設定の色を変えている。Aでは前からの作品が設定を使っている。
    await tester.runAsync(
      () => b.presets.updatePreset(
        _team.copyWith(
          parts: [
            _team.parts.first.copyWith(color: 0xFF00AA00),
            _team.parts[1],
          ],
        ),
      ),
    );
    final mine = (await tester.runAsync(
      () => a.projects.createProject(
        name: 'Aの作品',
        fps: 1,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _size,
        exportHeight: _size,
      ),
    ))!;
    drawLines(a, mine.id, 'team_skin');
    final theirs = (await tester.runAsync(
      () => b.projects.createProject(
        name: 'Bの作品',
        fps: 1,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _size,
        exportHeight: _size,
        enabledAutofillPresetIds: ['team_preset'],
      ),
    ))!;
    drawLines(b, theirs.id, 'team_skin');
    final path = await shareWork(tester, b, theirs, presetCount: 1);

    final received = (await receive(
      tester,
      a,
      path,
      answer: 'autofillShareAddNew',
    ))!;
    final copy = a.presets.presets.singleWhere((p) => p.name == 'チームの子 (2)');
    expect(copy.id, isNot('team_preset'));
    expect(
      a.presets.findPart('team_skin')?.color,
      0xFFFFD5B0,
      reason: 'Aの設定はそのまま',
    );
    final line = a.projects
        .layersOf(received.id, 'Scene0001', 0)
        .singleWhere((l) => l.type == LayerType.autoFillLineart);
    expect(line.partId, copy.parts.first.id, reason: '前からある設定を指さない');
    expect(a.presets.findPart(line.partId!)?.color, 0xFF00AA00);
    expect(
      a.projects.projects
          .singleWhere((p) => p.id == received.id)
          .enabledAutofillPresetIds,
      [copy.id],
    );
    expect(
      a.projects
          .layersOf(mine.id, 'Scene0001', 0)
          .singleWhere((l) => l.type == LayerType.autoFillLineart)
          .partId,
      'team_skin',
    );
  });

  testWidgets('a received setting missing parts keeps every part only this '
      'device has, and the same file again is not asked about', (tester) async {
    final a = await device(tester, 'A');
    final b = await device(tester, 'B');
    // Aだけのパーツ（目）は、どの作品も使っていない（手動の保存・自動保存の
    // レイヤーが指しているかもしれない）。
    await tester.runAsync(
      () => a.presets.addPreset(
        _team.copyWith(
          parts: [
            ..._team.parts,
            const AutofillPart(id: 'team_eye', name: '目', color: 0xFF0000FF),
          ],
        ),
      ),
    );
    // Bの設定には髪のパーツが無い（Bで消した）。
    await tester.runAsync(
      () => b.presets.addPreset(
        _team.copyWith(parts: [_team.parts.first.copyWith(color: 0xFF123456)]),
      ),
    );
    final mine = (await tester.runAsync(
      () => a.projects.createProject(
        name: 'Aの作品',
        fps: 1,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _size,
        exportHeight: _size,
      ),
    ))!;
    drawLines(a, mine.id, 'team_hair');
    final theirs = (await tester.runAsync(
      () => b.projects.createProject(
        name: 'Bの作品',
        fps: 1,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _size,
        exportHeight: _size,
      ),
    ))!;
    drawLines(b, theirs.id, 'team_skin');
    final path = await shareWork(tester, b, theirs, presetCount: 1);
    await receive(tester, a, path, answer: 'autofillShareOverwrite');
    List<String> partIds() => [
      for (final p
          in a.presets.presets.singleWhere((p) => p.id == 'team_preset').parts)
        p.id,
    ];
    expect(partIds(), ['team_skin', 'team_hair', 'team_eye']);
    expect(a.presets.findPart('team_skin')?.color, 0xFF123456);
    expect(a.presets.findPart('team_eye')?.color, 0xFF0000FF);
    await runAutofill(tester, a, mine.id);
    expect(
      fillColour(a, mine.id, 'team_hair'),
      0xFF4A3728,
      reason: 'Aの作品の髪のレイヤーは、まだ塗れる',
    );

    // 同じファイルをもう一度開いても聞かれず、設定は変わらない。
    final presets = [
      for (final p in a.presets.presets) p.toSharedJson().toString(),
    ];
    expect(
      await receive(
        tester,
        a,
        path,
        expectedNotice: l10n.homeSharedImportedSnackbar,
      ),
      isNotNull,
    );
    expect([
      for (final p in a.presets.presets) p.toSharedJson().toString(),
    ], presets);
    expect(partIds(), ['team_skin', 'team_hair', 'team_eye']);
  });

  testWidgets('cancelling the question changes nothing', (tester) async {
    final a = await device(tester, 'A');
    final b = await device(tester, 'B');
    await tester.runAsync(() => a.presets.addPreset(_team));
    await tester.runAsync(
      () => b.presets.addPreset(
        _team.copyWith(
          parts: [
            _team.parts.first.copyWith(color: 0xFF654321),
            _team.parts[1],
          ],
        ),
      ),
    );
    final theirs = (await tester.runAsync(
      () => b.projects.createProject(
        name: 'Bの作品',
        fps: 1,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _size,
        exportHeight: _size,
      ),
    ))!;
    drawLines(b, theirs.id, 'team_skin');
    final path = await shareWork(tester, b, theirs, presetCount: 1);
    final presets = a.presets.presets.length;
    expect(
      await receive(tester, a, path, answer: 'autofillShareConflictCancel'),
      isNull,
    );
    expect(a.presets.presets.length, presets);
    expect(a.presets.findPart('team_skin')?.color, 0xFFFFD5B0);
  });

  testWidgets('with the box unticked no setting goes in, and files without '
      'settings still open', (tester) async {
    final a = await device(tester, 'A');
    final b = await device(tester, 'B');
    await tester.runAsync(() => a.presets.addPreset(_team));
    final work = (await tester.runAsync(
      () => a.projects.createProject(
        name: '設定なし',
        fps: 1,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _size,
        exportHeight: _size,
      ),
    ))!;
    drawLines(a, work.id, 'team_skin');
    final path = await shareWork(
      tester,
      a,
      work,
      presetCount: 1,
      includeAutofill: false,
    );
    final entries = (await tester.runAsync(
      () async => ZipDecoder().decodeBytes(await File(path).readAsBytes()),
    ))!;
    expect(
      entries.findFile(NiaproSerializer.autofillPresetsEntry),
      isNull,
      reason: '設定を入れない',
    );
    final count = b.presets.presets.length;
    final received = await receive(
      tester,
      b,
      path,
      expectedNotice: l10n.homeSharedImportedSnackbar,
    );
    expect(received, isNotNull);
    expect(b.presets.presets.length, count);

    // 以前の版の共有ファイル（設定の項目が無い）も、今までどおり開ける。
    final older = (await tester.runAsync(
      () => NiaproSerializer.saveShare(
        project: work,
        scenes: a.projects.scenesOf(work.id),
        tileManager: a.projects.tileManagerOf(work.id),
        outputDir: share.directory.path,
      ),
    ))!;
    expect(await receive(tester, b, older.path), isNotNull);
    expect(b.presets.presets.length, count);
  });

  testWidgets('a work without auto-fill settings is not asked about them', (
    tester,
  ) async {
    final a = await device(tester, 'A');
    final work = (await tester.runAsync(
      () => a.projects.createProject(
        name: '線だけ',
        fps: 1,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _size,
        exportHeight: _size,
      ),
    ))!;
    final context = await show(tester, a);
    unawaited(createAndShareProjectNiashare(context, a.projects, work));
    final dialog = find.byKey(const Key('niashareIncludeDialog'));
    for (var i = 0; i < 50 && dialog.evaluate().isEmpty; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 40));
    }
    expect(dialog, findsOneWidget);
    expect(
      find.byKey(const Key('niashareIncludeAutofillPresets')),
      findsNothing,
    );
    await tester.tap(find.widgetWithText(TextButton, l10n.commonCancel));
    await tester.pump(const Duration(seconds: 1));
  });
}
