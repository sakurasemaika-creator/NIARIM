import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/engine/niatra_serializer.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/export/export_screen.dart';
import 'package:niarim/screens/export/widgets/export_complete_dialog.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/home/widgets/exported_work_card.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/utils/save_failure.dart';
import 'package:niarim/widgets/save_failure_notice.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/pump_real_async.dart';

/// 監査修正バッチ：書き出しの段階表示・GIF容量の事前警告・保存失敗の通知・
/// 投稿への導線・書き出し設定の保持・0フレームの停止。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l10n = lookupAppLocalizations(const Locale('ja'));

  test('GIFの容量推定と警告の境目', () {
    // 640×360・90コマは警告なし、1920×1080・150コマは警告あり。
    expect(
      estimatedGifBytes(width: 640, height: 360, frames: 90),
      lessThan(gifSizeWarningBytes),
    );
    expect(
      estimatedGifBytes(width: 1920, height: 1080, frames: 150),
      greaterThan(gifSizeWarningBytes),
    );
    expect(estimatedGifBytes(width: 100, height: 100, frames: 0), 0);
  });

  test('容量不足の失敗を見分ける', () {
    expect(
      isNoSpaceError(
        const FileSystemException(
          'write failed',
          '/x',
          OSError('No space left on device', 28),
        ),
      ),
      isTrue,
    );
    expect(isNoSpaceError(StateError('no space left')), isTrue);
    expect(
      isNoSpaceError(
        const FileSystemException('denied', '/x', OSError('denied', 13)),
      ),
      isFalse,
    );
  });

  test('書き出し設定（プリセット・FPS・大きさ・画質）が残り引き継がれる', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();
    await settings.init();
    await settings.setExportPreset('custom');
    await settings.setExportCustomFps(24);
    await settings.setExportSizeShare(2 / 3);
    await settings.setExportQuality('high');

    final again = SettingsService();
    await again.init();
    expect(again.exportPreset, 'custom');
    expect(again.exportCustomFps, 24);
    expect(again.exportSizeShare, closeTo(2 / 3, 0.001));
    expect(again.exportQuality, 'high');
    for (final key in [
      'export_preset',
      'export_custom_fps',
      'export_size_share_permille',
      'export_quality',
    ]) {
      expect(NiatraSerializer.settingKeys, contains(key));
    }
  });

  Widget host(Widget child) => MaterialApp(
    locale: const Locale('ja'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );

  testWidgets('書き出し完了から広場へ投稿できる（GIFでは出ない）', (tester) async {
    ExportDestination? destination;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => FilledButton(
            onPressed: () async {
              destination = await showDialog<ExportDestination>(
                context: context,
                builder: (_) =>
                    ExportCompleteDialog(file: File('/tmp/a.mp4'), frames: 12),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final post = find.byKey(const ValueKey('exportCompletePostToPlaza'));
    expect(post, findsOneWidget);
    expect(find.text(l10n.exportPostToPlaza), findsOneWidget);
    await tester.ensureVisible(post);
    await tester.tap(post);
    await tester.pumpAndSettle();
    expect(destination, ExportDestination.postToPlaza);

    await tester.pumpWidget(
      host(ExportCompleteDialog(file: File('/tmp/a.gif'), frames: 12)),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('exportCompletePostToPlaza')),
      findsNothing,
    );
  });

  testWidgets('作品一覧のカードのメニューから投稿できる', (tester) async {
    var posted = 0;
    await tester.pumpWidget(
      host(
        ExportedWorkCard(
          name: 'a.mp4',
          metadata: '2026/12/11 ・ 1MB',
          icon: Icons.movie_outlined,
          moveLabel: '移動',
          shareLabel: '共有',
          deleteLabel: '削除',
          onOpen: () {},
          onMove: () {},
          onShare: () {},
          onPost: () => posted++,
          onDelete: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('exportedWorkMoreMenu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.exportPostToPlaza));
    await tester.pumpAndSettle();
    expect(posted, 1);
  });

  testWidgets('保存失敗が知らされる（容量不足はその文で）', (tester) async {
    final projects = _FakeProjectService();
    await tester.pumpWidget(
      ChangeNotifierProvider<ProjectService>.value(
        value: projects,
        child: host(const SaveFailureNotice(child: Text('body'))),
      ),
    );
    await tester.pumpAndSettle();
    projects.fail(
      const FileSystemException(
        'write failed',
        '/x',
        OSError('No space left on device', 28),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(l10n.projectSaveFailedNoSpace), findsOneWidget);
  });

  group('書き出し画面', () {
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    late Directory temp;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('niarim-export-audit-');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, (_) async => temp.path);
      SharedPreferences.setMockInitialValues({
        firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
        'first_launch': false,
        'language': 'ja',
        // 前回選んだ書き出し設定。
        'export_preset': 'custom',
        'export_custom_fps': 24,
        'export_size_share_permille': 500,
        'export_quality': 'high',
      });
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, null);
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });

    testWidgets('設定が復元され、大きいGIFは事前に警告し、0フレームは止まる', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      appRouter.go('/home');
      final providers = (await tester.runAsync(buildAppProviders))!;
      await tester.pumpWidget(
        MultiProvider(providers: providers, child: const NiarimApp()),
      );
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
      final projects = tester
          .element(find.byType(HomeScreen))
          .read<ProjectService>();
      final work = (await tester.runAsync(
        () => projects.createProject(
          name: '監査',
          fps: 30,
          durationSeconds: 5,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: 1920,
          exportHeight: 1080,
        ),
      ))!;

      appRouter.push('/export/${work.id}');
      await pumpRealAsync(tester, const Duration(milliseconds: 400));
      expect(find.byType(ExportScreen), findsOneWidget);
      // カスタム24fps・半分の大きさ（960×540）・画質「きれいに」が復元される。
      expect(find.textContaining('960 × 540'), findsWidgets);
      expect(find.textContaining('24'), findsWidgets);
      final highChip = tester.widget<ChoiceChip>(
        find.byKey(const ValueKey('exportQuality-high')),
      );
      expect(highChip.selected, isTrue);

      // GIFにすると推定容量の警告が書き出す前に出る。
      final gif = find.widgetWithText(RadioListTile<ExportFormat>, 'GIF');
      await tester.ensureVisible(gif);
      await tester.tap(gif);
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
      final warning = find.byKey(
        const ValueKey('exportGifSizeWarning'),
        skipOffstage: false,
      );
      await tester.ensureVisible(warning);
      await tester.pump();
      expect(warning, findsOneWidget);

      // コマが無い作品（空のシーン）では開始ボタンが無効になり、理由が出る。
      // 通常の操作では最後の1コマは消せないので、空のシーンを直接作る。
      projects.scenesOf(work.id).first.frames.clear();
      final mp4 = find.widgetWithText(RadioListTile<ExportFormat>, 'MP4');
      await tester.ensureVisible(mp4);
      await tester.tap(mp4);
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
      final noFrames = find.byKey(
        const ValueKey('exportNoFrames'),
        skipOffstage: false,
      );
      await tester.ensureVisible(noFrames);
      await tester.pump();
      expect(noFrames, findsOneWidget);
      final start = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, l10n.exportStartButton),
      );
      expect(start.onPressed, isNull);
      expect(tester.takeException(), isNull);
    });
  });
}

class _FakeProjectService extends ProjectService {
  SaveFailure? _failure;

  @override
  SaveFailure? get lastSaveFailure => _failure;

  void fail(Object error) {
    _failure = SaveFailure(error, (_failure?.serial ?? 0) + 1);
    notifyListeners();
  }
}
