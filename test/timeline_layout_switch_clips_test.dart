import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/models/audio_clip.dart';
import 'package:niarim/models/camera_keyframe.dart';
import 'package:niarim/models/effect_filter_instance.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/widgets/pc_workspace.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

/// When the window crosses the PC workspace width (a resized PC window, DeX),
/// the timeline swaps its phone and PC layouts in one frame. For that frame
/// the old and the new track rows both hold a row's scroll controller, and
/// the clips, camera keys and effect bars that read the controller's offset
/// threw "ScrollController attached to multiple scroll views" (an error box
/// in a release build).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void useSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
  }

  testWidgets('track rows with clips survive the phone/PC layout switch', (
    tester,
  ) async {
    tempDir = Directory.systemTemp.createTempSync('niarim_layout_switch_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'ja',
      'force_pc_mode': 1,
    });
    useSize(tester, const Size(400, 800));
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadAppFonts(tester);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settle(tester, 4);
    final service = tester
        .element(find.byType(HomeScreen))
        .read<ProjectService>();
    late String id;
    await tester.runAsync(() async {
      final project = await service.createProject(
        name: '切り替え',
        fps: 4,
        durationSeconds: 4,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 160,
        exportHeight: 90,
      );
      id = project.id;
    });
    final sceneId = service.scenesOf(id).first.id;
    service.addAudioClip(
      id,
      sceneId,
      const AudioClip(
        id: 'switch_audio',
        label: '音',
        startFrame: 0,
        lengthFrames: 8,
      ),
    );
    service.addAudioClip(
      id,
      sceneId,
      const AudioClip(
        id: 'switch_audio_2',
        label: '音2',
        startFrame: 1,
        lengthFrames: 6,
        trackRow: 1,
      ),
    );
    service.addEffectFilter(
      id,
      sceneId,
      const EffectFilterInstance(
        id: 'switch_effect',
        type: EffectFilterType.noise,
        startFrame: 0,
        endFrame: 7,
      ),
    );
    service.addEffectFilter(
      id,
      sceneId,
      const EffectFilterInstance(
        id: 'switch_effect_2',
        type: EffectFilterType.noise,
        startFrame: 2,
        endFrame: 9,
      ),
    );
    service.addCameraKeyframe(id, sceneId, const CameraKeyframe(frameIndex: 0));
    service.addCameraKeyframe(
      id,
      sceneId,
      const CameraKeyframe(frameIndex: 6, zoom: 1.5),
    );
    appRouter.push('/timeline/$id');
    await settle(tester, 12);
    expect(find.byType(TimelineScreen), findsOneWidget);
    expect(find.byType(PcCommandBar), findsNothing, reason: 'phone layout');

    for (final size in const [
      Size(1280, 800),
      Size(400, 800),
      Size(1280, 800),
    ]) {
      useSize(tester, size);
      await tester.pump();
      expect(
        tester.takeException(),
        isNull,
        reason: 'switching to ${size.width}px',
      );
      await settle(tester, 4);
      expect(tester.takeException(), isNull);
      expect(
        find.byType(PcCommandBar),
        size.width >= 600 ? findsWidgets : findsNothing,
      );
    }
  });
}
