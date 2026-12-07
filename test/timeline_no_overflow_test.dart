import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeFilePicker extends FilePicker {
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    @Deprecated('unused') bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('timeline has no RenderFlex overflow at 320 logical pixels', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FilePicker.platform = _FakeFilePicker();
    final tempDir = Directory.systemTemp.createTempSync(
      'niarim_timeline_overflow_',
    );
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (_) async => tempDir.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, null);
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    tester.view.physicalSize = const Size(960, 1707);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.runAsync(() async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets();
      Future<void> family(String name, String needle) async {
        final matches = assets.where((a) => a.contains(needle)).toList();
        if (matches.isEmpty) return;
        final loader = FontLoader(name)
          ..addFont(rootBundle.load(matches.first));
        await loader.load();
      }

      Future<void> materialIcons() async {
        final flutterRoot = Platform.environment['FLUTTER_ROOT'];
        if (flutterRoot == null) return;
        final file = File(
          '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        );
        if (!file.existsSync()) return;
        final data = ByteData.sublistView(
          Uint8List.fromList(await file.readAsBytes()),
        );
        final loader = FontLoader('MaterialIcons')
          ..addFont(Future<ByteData>.value(data));
        await loader.load();
      }

      await Future.wait([
        family('HakkouMincho', 'assets/fonts/HakkouMincho.ttf'),
        family('Kuramubon', 'assets/fonts/Kuramubon.otf'),
        family('HakkouMincho', 'assets/fonts/HakkouMincho.ttf'),
        materialIcons(),
      ]);
    });

    appRouter.go('/');
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);

    final context = tester.element(find.byType(MaterialApp).first);
    final ps = context.read<ProjectService>();
    final project = await tester.runAsync(
      () => ps.createProject(
        name: 'timeline-overflow-probe',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      ),
    );

    appRouter.go('/timeline/${project!.id}');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(
      tester.takeException(),
      isNull,
      reason:
          'Timeline must render without any Flutter layout/runtime exception at 320 logical px',
    );
    // The header is one row: the work name shows only when it fits beside
    // the buttons, and otherwise stays reachable through its tooltip and
    // screen-reader label instead of being cut.
    expect(
      find.text('timeline-overflow-probe').evaluate().length +
          find.byTooltip('timeline-overflow-probe').evaluate().length,
      1,
    );
    // The frame counter remains in the preview, while the duplicated loop
    // control was intentionally removed from its bottom-right corner.
    final frameCount = find.byKey(const Key('timelinePreviewFrameCount'));
    expect(frameCount, findsOneWidget);
    expect(find.text('1/12'), findsOneWidget);
    expect(find.byKey(const Key('timelinePreviewLoopButton')), findsNothing);
    final picture = tester.getRect(
      find.byKey(const Key('timelinePreviewPicture')),
    );
    // Viewport-corner chrome may cover a few edge pixels of a wide frame,
    // but must never obscure the center of the artwork or go off-screen.
    final safeArtwork = Rect.fromLTRB(
      picture.left + 56,
      picture.top + 56,
      picture.right - 56,
      picture.bottom - 56,
    );
    for (final key in const [
      'timelinePreviewFrameCount',
      'timelinePreviewFullscreenButton',
    ]) {
      final rect = tester.getRect(find.byKey(Key(key)));
      expect(
        rect.overlaps(safeArtwork),
        isFalse,
        reason: '$key must not obscure central artwork: $rect $safeArtwork',
      );
      expect(rect.left, greaterThanOrEqualTo(0), reason: key);
      expect(rect.right, lessThanOrEqualTo(320), reason: key);
    }
    final handle = tester.getCenter(
      find.byKey(const Key('timelinePreviewResizeHandle')),
    );
    final currentFinder = find.byKey(const Key('timelineCurrentSeconds'));
    final totalFinder = find.byKey(const Key('timelineTotalSeconds'));
    final first = find.byIcon(Icons.skip_previous);
    final last = find.byIcon(Icons.skip_next);
    expect(currentFinder, findsOneWidget);
    expect(totalFinder, findsOneWidget);
    expect(first, findsOneWidget);
    expect(last, findsOneWidget);

    void expectPlaybackPlacement() {
      final currentRect = tester.getRect(currentFinder);
      final firstRect = tester.getRect(first);
      final lastRect = tester.getRect(last);
      final totalRect = tester.getRect(totalFinder);
      expect(currentRect.right, lessThanOrEqualTo(firstRect.left + 1));
      expect(totalRect.left, greaterThanOrEqualTo(lastRect.right - 1));
      expect((currentRect.center.dy - firstRect.center.dy).abs(), lessThan(12));
      expect((totalRect.center.dy - lastRect.center.dy).abs(), lessThan(12));
      expect(currentRect.center.dy, greaterThan(handle.dy + 10));
      expect(totalRect.center.dy, greaterThan(handle.dy + 10));
      expect(tester.getCenter(frameCount).dy, lessThan(handle.dy));
    }

    expectPlaybackPlacement();
    expect(find.text('0.0s'), findsOneWidget);
    expect(find.text('1.0s'), findsOneWidget);

    // Moving one frame at 12fps updates time without rebuilding the tracks.
    await tester.tap(find.byIcon(Icons.fast_forward));
    await tester.pump();
    expect(find.text('0.1s'), findsOneWidget);
    expect(find.text('2/12'), findsOneWidget);
    await tester.tap(last);
    await tester.pump();
    expect(find.text('0.9s'), findsOneWidget);
    expect(find.text('12/12'), findsOneWidget);
    await tester.tap(first);
    await tester.pump();
    expect(find.text('0.0s'), findsOneWidget);

    for (final width in [360.0, 390.0]) {
      tester.view.physicalSize = Size(width * 3, 1707);
      await tester.pump(const Duration(milliseconds: 100));
      expectPlaybackPlacement();
      expect(tester.takeException(), isNull, reason: 'width $width');
    }

    tester.view.physicalSize = const Size(840, 1710);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull, reason: '280 logical pixels');
    // Below 320px the help button moves into the ⋮ menu as its last item.
    final more = find.byKey(const ValueKey('timelineMoreMenu')).hitTestable();
    expect(more, findsOneWidget);
    expect(find.byIcon(Icons.help_outline), findsNothing);
    await tester.tap(more);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final helpItem = find.byIcon(Icons.help_outline).hitTestable();
    expect(helpItem, findsOneWidget);
    Navigator.of(tester.element(helpItem)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byIcon(Icons.help_outline), findsNothing);

    // Switch modes on the open editor, as when moving a window to DeX.
    await tester.tap(find.byIcon(Icons.fast_forward));
    await tester.pump();
    final settings = context.read<SettingsService>();
    for (final (pc, size) in [
      (true, const Size(1280, 920)),
      (false, const Size(320, 640)),
    ]) {
      tester.view.physicalSize = size * 3;
      await tester.runAsync(() => settings.setForcePcMode(pc));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull, reason: 'PC mode $pc');
      expect(find.text('2/12'), findsOneWidget, reason: 'PC mode $pc');
    }
  }, timeout: const Timeout(Duration(seconds: 120)));
}
