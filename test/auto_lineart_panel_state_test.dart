import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/auto_lineart_engine.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/auto_lineart_canvas_editor.dart';
import 'package:niarim/screens/canvas/widgets/filter_panel.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/pick_filter_card.dart';
import 'helpers/pump_real_async.dart';

void _rough(Uint8List data, int w, int h) {
  void dot(int cx, int cy, int r) {
    for (var y = cy - r; y <= cy + r; y++) {
      for (var x = cx - r; x <= cx + r; x++) {
        if (x < 0 || x >= w || y < 0 || y >= h) continue;
        final dx = x - cx, dy = y - cy;
        if (dx * dx + dy * dy > r * r) continue;
        final i = (y * w + x) * 4;
        data[i] = 25;
        data[i + 1] = 25;
        data[i + 2] = 25;
        data[i + 3] = 255;
      }
    }
  }

  for (var x = 16; x < w - 16; x++) {
    final y = (h / 2 + 20 * math.sin(x / 15)).round();
    dot(x, y, 5);
  }
  for (var i = 0; i <= 80; i++) {
    final t = i / 80.0;
    dot((w * .5 + w * .32 * t).round(), (h * .5 - h * .3 * t).round(), 4);
  }
}

List<(double, double)> _points(AutoLineartGraph graph) => [
  for (final path in graph.paths)
    for (final p in path.points) (p.x, p.y),
];

double _largestControlDisplacement(AutoLineartGraph a, AutoLineartGraph b) {
  // Closing/reopening deliberately regenerates the graph. Parameter changes
  // can also change path topology, so compare each old control with the
  // nearest regenerated control instead of assuming identical path counts.
  final bPoints = _points(b);
  if (bPoints.isEmpty) return double.infinity;
  var largest = 0.0;
  for (final (ax, ay) in _points(a)) {
    var nearest = double.infinity;
    for (final (bx, by) in bPoints) {
      final dx = ax - bx;
      final dy = ay - by;
      nearest = math.min(nearest, math.sqrt(dx * dx + dy * dy));
    }
    largest = math.max(largest, nearest);
  }
  return largest;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'manual controls persist across sliders but reset on close/reopen; bulk hides controls',
    (tester) async {
      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tempDir = Directory.systemTemp.createTempSync(
        'niarim_lineart_state_',
      );
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, (_) async => tempDir.path);
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathChannel, null),
      );
      SharedPreferences.setMockInitialValues({});
      final providers = (await tester.runAsync(buildAppProviders))!;
      BuildContext? providerContext;
      final show = ValueNotifier(true);
      final bulk = ValueNotifier<Set<int>?>(null);
      addTearDown(show.dispose);
      addTearDown(bulk.dispose);
      final editor = ValueNotifier<AutoLineartCanvasEditor?>(null);
      addTearDown(editor.dispose);
      String? projectId;
      String? sceneId;
      String? layerId;

      await tester.pumpWidget(
        MultiProvider(
          providers: providers,
          child: Builder(
            builder: (context) {
              providerContext = context;
              return MaterialApp(
                theme: context.watch<ThemeService>().themeData,
                locale: const Locale('ja'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: Center(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: show,
                      builder: (_, visible, _) =>
                          ValueListenableBuilder<Set<int>?>(
                            valueListenable: bulk,
                            builder: (_, bulkFrames, _) {
                              if (!visible || projectId == null) {
                                return const SizedBox();
                              }
                              return FilterPanel(
                                projectId: projectId,
                                sceneId: sceneId!,
                                layerId: layerId,
                                frameIndex: 0,
                                bulkFrameIndices: bulkFrames,
                                autoLineartEditor: editor,
                                onClose: () => show.value = false,
                              );
                            },
                          ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
      final context = providerContext!;
      final ps = context.read<ProjectService>();
      final fs = context.read<FilterService>();
      final createdProject = await tester.runAsync(
        () => ps.createProject(
          name: 'lineart-state',
          fps: 12,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: 220,
          exportHeight: 220,
        ),
      );
      expect(createdProject, isNotNull);
      final project = createdProject!;
      projectId = project.id;
      final scene = ps.scenesOf(project.id).first;
      sceneId = scene.id;
      layerId = scene.frames.first.layers.first.id;
      final tm = ps.tileManagerOf(project.id);
      final data = Uint8List(tm.canvasWidth * tm.canvasHeight * 4);
      _rough(data, tm.canvasWidth, tm.canvasHeight);
      tm.replaceLayerPixels(
        ps.tileKeyFor(project.id, scene.id, 0, layerId),
        data,
      );
      fs.updateFilterParams(
        'Filter0023',
        autoLineartSmoothing: 5,
        autoLineartRoughWidth: 12,
      );
      show.notifyListeners();
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
      await pickFilterCard(tester, 'Filter0023');
      await pumpRealAsync(tester, const Duration(milliseconds: 900));
      expect(editor.value, isNotNull);
      // No small preview in the panel: the points live on the canvas.
      expect(
        find.descendant(
          of: find.byType(FilterPanel),
          matching: find.byType(RawImage),
        ),
        findsNothing,
      );

      AutoLineartGraph graph() => editor.value!.graph;

      final before = graph();
      final pathIndex = before.paths.indexWhere((p) => p.points.length >= 3);
      expect(pathIndex, greaterThanOrEqualTo(0));
      final path = before.paths[pathIndex];
      final pointIndex = path.points.length ~/ 2;
      final point = path.points[pointIndex];
      // Drag the point on the canvas, through the published editor.
      editor.value!.onEditStart(1);
      editor.value!.onPointMoved(
        pathIndex,
        pointIndex,
        AutoLineartPoint(point.x, point.y - 30),
      );
      editor.value!.onEditEnd(1);
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
      final edited5 = graph();
      final editedPoint = edited5.paths[pathIndex].points[pointIndex];
      final movedDx = editedPoint.x - point.x;
      final movedDy = editedPoint.y - point.y;
      expect(math.sqrt(movedDx * movedDx + movedDy * movedDy), greaterThan(.3));

      final stableBefore = _points(edited5);
      fs.updateFilterParams(
        'Filter0023',
        autoLineartOutputWidth: 6,
        autoLineartTaperLength: 20,
        autoLineartColor: 0xFFE04080,
      );
      await pumpRealAsync(tester, const Duration(milliseconds: 350));
      expect(_points(graph()), stableBefore);

      // 入り抜き is off by default and is turned on with its switch: the
      // length slider comes, the saved setting follows, and the hand-moved
      // controls stay. Turning it off again hides the slider.
      final l10n = AppLocalizations.of(
        tester.element(find.byType(FilterPanel)),
      )!;
      final taperToggle = find.byKey(
        const ValueKey('auto-lineart-taper-toggle'),
      );
      expect(find.text(l10n.filterAutoLineartTaper), findsOneWidget);
      expect(
        fs.filters.firstWhere((f) => f.id == 'Filter0023').autoLineartTaper,
        isFalse,
      );
      expect(
        find.textContaining(l10n.filterAutoLineartTaperLength),
        findsNothing,
      );
      await tester.ensureVisible(taperToggle);
      await tester.pump();
      await tester.tap(taperToggle);
      await pumpRealAsync(tester, const Duration(milliseconds: 350));
      expect(
        fs.filters.firstWhere((f) => f.id == 'Filter0023').autoLineartTaper,
        isTrue,
      );
      expect(
        find.textContaining(l10n.filterAutoLineartTaperLength),
        findsOneWidget,
      );
      expect(_points(graph()), stableBefore);
      await tester.ensureVisible(taperToggle);
      await tester.pump();
      await tester.tap(taperToggle);
      await pumpRealAsync(tester, const Duration(milliseconds: 350));
      expect(
        fs.filters.firstWhere((f) => f.id == 'Filter0023').autoLineartTaper,
        isFalse,
      );
      expect(
        find.textContaining(l10n.filterAutoLineartTaperLength),
        findsNothing,
      );

      fs.updateFilterParams('Filter0023', autoLineartSmoothing: 7);
      await pumpRealAsync(tester, const Duration(milliseconds: 450));
      final edited7 = graph();

      fs.updateFilterParams('Filter0023', autoLineartRoughWidth: 18);
      await pumpRealAsync(tester, const Duration(milliseconds: 450));
      final editedWide = graph();

      show.value = false;
      await tester.pump(const Duration(milliseconds: 100));
      expect(ps.layersOf(project.id, scene.id, 0), hasLength(1));
      show.value = true;
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
      expect(fs.currentFilter, isNull, reason: 'reopening shows the list');
      await pickFilterCard(tester, 'Filter0023');
      await pumpRealAsync(tester, const Duration(milliseconds: 900));
      final freshWide = graph();
      expect(
        _largestControlDisplacement(editedWide, freshWide),
        greaterThan(.15),
      );

      fs.updateFilterParams('Filter0023', autoLineartRoughWidth: 12);
      await pumpRealAsync(tester, const Duration(milliseconds: 400));
      final fresh7 = graph();
      expect(_largestControlDisplacement(edited7, fresh7), greaterThan(.15));

      ps.addFrame(project.id, scene.id);
      bulk.value = {0, 1};
      await pumpRealAsync(tester, const Duration(milliseconds: 400));
      expect(find.byType(FilterPanel), findsOneWidget);
      expect(editor.value, isNull, reason: 'bulk hides the control points');
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
