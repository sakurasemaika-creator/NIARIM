import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/auto_lineart_engine.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/layer.dart' as model;
import 'package:niarim/screens/canvas/widgets/auto_lineart_control_overlay.dart';
import 'package:niarim/screens/canvas/widgets/filter_panel.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/pick_filter_card.dart';
import 'helpers/pump_real_async.dart';

const _width = 480;
const _height = 320;
const _rough = 12.0;
const _smoothing = 5;

/// A wavy stroke and a diagonal crossing it, several pixels wide.
Uint8List _roughStrokes() {
  final bytes = Uint8List(_width * _height * 4);
  void dot(int cx, int cy, int radius) {
    for (var y = cy - radius; y <= cy + radius; y++) {
      for (var x = cx - radius; x <= cx + radius; x++) {
        if (x < 0 || x >= _width || y < 0 || y >= _height) continue;
        final dx = x - cx, dy = y - cy;
        if (dx * dx + dy * dy > radius * radius) continue;
        bytes.setAll((y * _width + x) * 4, const [25, 25, 25, 255]);
      }
    }
  }

  for (var x = 30; x <= _width - 30; x++) {
    final t = (x - 30) / (_width - 60);
    final y = _height * 0.5 + 60 * math.sin(t * math.pi * 2.4);
    dot(x, y.round(), 5);
  }
  for (var i = 0; i <= 120; i++) {
    final t = i / 120;
    dot((90 + 300 * t).round(), (40 + 240 * t).round(), 4);
  }
  return bytes;
}

bool _samePoints(AutoLineartGraph a, AutoLineartGraph b) {
  if (a.width != b.width || a.height != b.height) return false;
  if (a.paths.length != b.paths.length) return false;
  for (var p = 0; p < a.paths.length; p++) {
    final pa = a.paths[p].points, pb = b.paths[p].points;
    if (pa.length != pb.length) return false;
    for (var i = 0; i < pa.length; i++) {
      if (pa[i].x != pb[i].x || pa[i].y != pb[i].y) return false;
    }
  }
  return true;
}

/// Auto line art's preview analyses the layer at the canvas's size (in a
/// background isolate), so the lines it shows, and the points moved by
/// hand, are the ones Apply draws at full resolution.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() {
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          pathChannel,
          (_) async => '${Directory.systemTemp.path}/niarim_lineart_full_size',
        );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
  });

  final rough = _roughStrokes();
  final analysed = AutoLineartEngine.analyze(
    rough,
    _width,
    _height,
    roughWidthPx: _rough,
  );
  final prepared = AutoLineartEngine.prepareEditableGraph(
    analysed,
    smoothingLevel: _smoothing,
  );
  Uint8List draw(AutoLineartGraph graph) => AutoLineartEngine.render(
    graph,
    _width,
    _height,
    outputWidthPx: 2,
    taperLengthPx: 0,
    smoothing: 0,
    color: 0xFF000000,
  );

  Future<
    ({
      ProjectService projects,
      FilterService filters,
      String projectId,
      String sceneId,
      String sourceId,
    })
  >
  open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2160);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = await tester.runAsync(buildAppProviders);
    Widget app(Widget home) => MultiProvider(
      providers: providers!,
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: home),
      ),
    );
    await tester.pumpWidget(app(const SizedBox()));
    final context = tester.element(find.byType(SizedBox).first);
    final projects = context.read<ProjectService>();
    final filters = context.read<FilterService>();
    final project = (await tester.runAsync(
      () => projects.createProject(
        name: 'lineart-full-size',
        fps: 24,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _width,
        exportHeight: _height,
      ),
    ))!;
    final sceneId = projects.scenesOf(project.id).first.id;
    final sourceId = projects
        .layersOf(project.id, sceneId, 0)
        .firstWhere((layer) => layer.type == model.LayerType.normal)
        .id;
    projects
        .tileManagerOf(project.id)
        .replaceLayerPixels(
          projects.tileKeyFor(project.id, sceneId, 0, sourceId),
          rough,
        );
    filters.updateFilterParams(
      'Filter0023',
      autoLineartRoughWidth: _rough,
      autoLineartSmoothing: _smoothing.toDouble(),
      autoLineartOutputWidth: 2,
      autoLineartTaper: false,
      autoLineartColor: 0xFF000000,
    );
    await tester.pumpWidget(
      app(
        FilterPanel(
          projectId: project.id,
          sceneId: sceneId,
          layerId: sourceId,
          frameIndex: 0,
          onClose: () {},
        ),
      ),
    );
    await pickFilterCard(tester, 'Filter0023');
    for (var i = 0; i < 100; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 60));
      if (find.byType(AutoLineartControlOverlay).evaluate().isNotEmpty) break;
    }
    return (
      projects: projects,
      filters: filters,
      projectId: project.id,
      sceneId: sceneId,
      sourceId: sourceId,
    );
  }

  AutoLineartGraph shownGraph(WidgetTester tester) => tester
      .widget<AutoLineartControlOverlay>(find.byType(AutoLineartControlOverlay))
      .graph;

  /// Taps Apply and reads back the layer it made.
  Future<Uint8List> applyAndRead(
    WidgetTester tester,
    ProjectService projects,
    String projectId,
    String sceneId,
    String sourceId,
  ) async {
    await tester.tap(
      find.descendant(
        of: find.byType(FilterPanel),
        matching: find.byType(FilledButton),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 100; i++) {
      if (projects.layersOf(projectId, sceneId, 0).length >= 2) break;
      await pumpRealAsync(tester, const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 400));
    final generated = projects
        .layersOf(projectId, sceneId, 0)
        .singleWhere((layer) => layer.id != sourceId);
    final bytes = await tester.runAsync(() async {
      final image = await projects
          .tileManagerOf(projectId)
          .compositeLayerToImage(
            projects.tileKeyFor(projectId, sceneId, 0, generated.id),
          );
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data;
    });
    return bytes!.buffer.asUint8List();
  }

  testWidgets(
    'the preview shows the full-size analysis and Apply draws exactly it',
    (tester) async {
      final h = await open(tester);
      final graph = shownGraph(tester);
      expect(graph.width, _width, reason: 'analysed at the canvas width');
      expect(graph.height, _height);
      expect(
        _samePoints(graph, prepared),
        isTrue,
        reason: 'the preview shows the analysis Apply would make',
      );

      final filter = h.filters.currentFilter!;
      final applied = await applyAndRead(
        tester,
        h.projects,
        h.projectId,
        h.sceneId,
        h.sourceId,
      );
      expect(tester.takeException(), isNull);
      final expected = draw(prepared);
      expect(applied, orderedEquals(expected));
      expect(
        applied,
        orderedEquals(
          applyDrawFilterInIsolate((rough, _width, _height, filter, null)),
        ),
        reason: 'the same as analysing the layer without the preview',
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets('a point moved by hand is applied at full resolution', (
    tester,
  ) async {
    final h = await open(tester);
    final overlay = find.byType(AutoLineartControlOverlay);
    final before = shownGraph(tester);

    Offset onScreen(AutoLineartPoint p) {
      final rect = tester.getRect(overlay);
      final scale = (rect.width / before.width) < (rect.height / before.height)
          ? rect.width / before.width
          : rect.height / before.height;
      final left = rect.left + (rect.width - before.width * scale) / 2;
      final top = rect.top + (rect.height - before.height * scale) / 2;
      return Offset(left + p.x * scale, top + p.y * scale);
    }

    // The longest line's middle point.
    final pathIndex = List.generate(before.paths.length, (i) => i).reduce(
      (a, b) => before.paths[a].points.length >= before.paths[b].points.length
          ? a
          : b,
    );
    final points = before.paths[pathIndex].points;
    final picked = points[points.length ~/ 2];
    final gesture = await tester.startGesture(onScreen(picked));
    for (var i = 0; i < 4; i++) {
      await gesture.moveBy(const Offset(0, -3));
      await tester.pump();
    }
    await gesture.up();
    await pumpRealAsync(tester, const Duration(milliseconds: 200));
    final edited = shownGraph(tester);
    expect(edited.width, _width);

    // Only the dragged point moved; every other point keeps its full-size
    // position exactly.
    final moved = <(int, int)>[];
    for (var p = 0; p < before.paths.length; p++) {
      final a = before.paths[p].points, b = edited.paths[p].points;
      expect(b.length, a.length);
      for (var i = 0; i < a.length; i++) {
        if (a[i].x != b[i].x || a[i].y != b[i].y) moved.add((p, i));
      }
    }
    expect(moved, hasLength(1));
    final (movedPath, movedIndex) = moved.single;
    expect(
      edited.paths[movedPath].points[movedIndex].y,
      lessThan(before.paths[movedPath].points[movedIndex].y - 4),
    );

    final applied = await applyAndRead(
      tester,
      h.projects,
      h.projectId,
      h.sceneId,
      h.sourceId,
    );
    expect(tester.takeException(), isNull);
    expect(applied, orderedEquals(draw(edited)));

    // Away from the moved point's curve the line art is the unedited one,
    // pixel for pixel.
    final unedited = draw(before);
    final near = edited.paths[movedPath].points;
    final around = [
      for (var i = movedIndex - 2; i <= movedIndex + 2; i++)
        if (i >= 0 && i < near.length) ...[
          near[i],
          before.paths[movedPath].points[i],
        ],
    ];
    var left = around.first.x, right = left;
    var top = around.first.y, bottom = top;
    for (final p in around) {
      if (p.x < left) left = p.x;
      if (p.x > right) right = p.x;
      if (p.y < top) top = p.y;
      if (p.y > bottom) bottom = p.y;
    }
    const margin = 8.0;
    var differing = 0;
    for (var y = 0; y < _height; y++) {
      for (var x = 0; x < _width; x++) {
        final inside =
            x >= left - margin &&
            x <= right + margin &&
            y >= top - margin &&
            y <= bottom + margin;
        if (inside) continue;
        final i = (y * _width + x) * 4;
        for (var c = 0; c < 4; c++) {
          if (applied[i + c] != unedited[i + c]) differing++;
        }
      }
    }
    expect(differing, 0, reason: 'only the dragged curve changed');
    expect(applied, isNot(orderedEquals(unedited)));
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('a new rough width shows the analysis running, then its lines', (
    tester,
  ) async {
    final h = await open(tester);
    expect(find.byKey(const ValueKey('auto-lineart-analysing')), findsNothing);
    h.filters.updateFilterParams('Filter0023', autoLineartRoughWidth: 20);
    await tester.pump();
    await tester.pump();
    expect(
      find.byKey(const ValueKey('auto-lineart-analysing')),
      findsOneWidget,
    );
    for (var i = 0; i < 100; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 60));
      if (find
          .byKey(const ValueKey('auto-lineart-analysing'))
          .evaluate()
          .isEmpty) {
        break;
      }
    }
    await pumpRealAsync(tester, const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('auto-lineart-analysing')), findsNothing);
    final expected = AutoLineartEngine.prepareEditableGraph(
      AutoLineartEngine.analyze(rough, _width, _height, roughWidthPx: 20),
      smoothingLevel: _smoothing,
    );
    expect(_samePoints(shownGraph(tester), expected), isTrue);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
