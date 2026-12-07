// 行の隅の＋ボタン（20pxの円）、エンドマークの目アイコン（14px）、
// シーンの︙（18px幅）のタップできる範囲は、見た目を変えずに広げる。
// 押したつもりが当たらない、という失敗をなくすためのもの。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/models/audio_clip.dart';
import 'package:niarim/models/timeline_row_kind.dart';
import 'package:niarim/router.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/pump_real_async.dart';

class _CaptureAccount implements GoogleSignInAccount {
  @override
  String get id => 'hit-area-capture';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CaptureAuth extends GoogleAuthService {
  @override
  final GoogleSignInAccount account = _CaptureAccount();
}

Future<({ProjectService ps, String projectId, String sceneId})>
openTimelineForHitAreas(WidgetTester tester, {bool premium = false}) async {
  SharedPreferences.setMockInitialValues({
    'timeline_preview_height_fraction': 0.42,
    'first_launch': false,
    'language': 'ja',
    firstUseTooltipsSeenKey: [for (final key in kAllFirstUseTooltipKeys) key],
  });
  final directory = Directory.systemTemp.createTempSync('timeline-hit-areas-');
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
  addTearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  appRouter.go('/');
  final providers = await tester.runAsync(buildAppProviders);
  await tester.pumpWidget(
    MultiProvider(providers: providers!, child: const NiarimApp()),
  );
  await tester.pump(const Duration(milliseconds: 300));
  final ps = tester
      .element(find.byType(MaterialApp).first)
      .read<ProjectService>();
  if (premium) {
    final premiumService = tester
        .element(find.byType(MaterialApp).first)
        .read<PremiumService>();
    final auth = _CaptureAuth();
    premiumService.bindGoogleAuth(auth);
    premiumService.applyServerCoinPremiumExpiry(
      DateTime.now().add(const Duration(hours: 1)),
      accountId: auth.account.id,
    );
  }

  late String projectId;
  late String sceneId;
  await tester.runAsync(() async {
    final project = await ps.createProject(
      name: 'hit-areas',
      fps: 10,
      durationSeconds: 3,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: 160,
      exportHeight: 90,
    );
    projectId = project.id;
    sceneId = ps.scenesOf(projectId).first.id;
    ps.addAudioClip(
      projectId,
      sceneId,
      const AudioClip(
        id: 'a',
        label: 'A',
        startFrame: 1,
        lengthFrames: 6,
        volume: 1,
      ),
    );
  });
  expect(ps.frameCount(projectId, sceneId), 30);

  appRouter.go('/timeline/$projectId');
  await pumpRealAsync(tester, const Duration(milliseconds: 600));
  return (ps: ps, projectId: projectId, sceneId: sceneId);
}

void main() {
  testWidgets('the add-row button answers a tap outside its 20px circle', (
    tester,
  ) async {
    final (:ps, :projectId, :sceneId) = await openTimelineForHitAreas(tester);
    expect(
      ps.rowNamesOf(projectId, sceneId, TimelineRowKind.audio),
      hasLength(1),
    );
    final addRow = find.byTooltip('トラックに行を追加');
    await tester.ensureVisible(addRow);
    await tester.pump();
    // 32pxのタップ範囲の隅（右端から28px・上から28px）は、20pxの円
    // （右端から4〜24px・上から4〜24px）の外側。
    await tester.tapAt(tester.getTopRight(addRow) + const Offset(-28, 28));
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(
      ps.rowNamesOf(projectId, sceneId, TimelineRowKind.audio),
      hasLength(2),
    );
    final pending = tester.takeException();
    expect(pending == null || pending is MissingPluginException, isTrue);
  });

  testWidgets('the scene menu answers a tap outside its old 18px width', (
    tester,
  ) async {
    final (:ps, :projectId, :sceneId) = await openTimelineForHitAreas(tester);
    final menu = find.byKey(ValueKey('timelineSceneMenu_$sceneId'));
    await tester.ensureVisible(menu);
    await tester.pump();
    // 28px幅のタップ範囲の右寄り（印の中心から12px右）は、以前の18px幅
    // （中心から9px）の外側。
    await tester.tapAt(tester.getCenter(menu) + const Offset(12, 0));
    await pumpRealAsync(tester, const Duration(milliseconds: 500));
    expect(find.text('シーン名変更'), findsOneWidget);
    // 音声クリップの波形はffmpegで作る。flutter test環境にはffmpegの
    // プラットフォーム実装が無いため、波形の要求でMissingPluginException
    // が出る（実機では起きない）。アプリの不具合ではないので区別する。
    Object? pending;
    while ((pending = tester.takeException()) != null) {
      expect(pending, isA<MissingPluginException>());
    }
  });

  testWidgets('the end-card eye answers a tap outside its 14px icon', (
    tester,
  ) async {
    final (:ps, :projectId, :sceneId) = await openTimelineForHitAreas(
      tester,
      premium: true,
    );
    expect(ps.projects.first.hideEndCard, isNot(true));
    // Premium hides the end card by default, so the eye starts in the
    // "show" state.
    final eye = find.byTooltip('エンドマークを表示');
    await tester.ensureVisible(eye);
    await tester.pump();
    // 32pxのタップ範囲の右寄り（印の中心から14px右）は、以前の14pxの
    // 印（中心から7px）の外側。
    await tester.tapAt(tester.getCenter(eye) + const Offset(14, 0));
    await pumpRealAsync(tester, const Duration(milliseconds: 500));
    expect(ps.projects.first.hideEndCard, isFalse);
    // The premium grant starts a one-hour expiry timer; clear the grant
    // so no timer is left pending when the test ends.
    tester
        .element(find.byType(MaterialApp).first)
        .read<PremiumService>()
        .applyServerCoinPremiumExpiry(null);
    final pending = tester.takeException();
    expect(pending == null || pending is MissingPluginException, isTrue);
  });
}
