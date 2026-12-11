// レスポンシブ判定の統一：幅・高さの3段階（compact/medium/expanded）と、
// 作業画面の並び（スマホ／片側ドック／両側ドック）。
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/widgets/responsive.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('window size classes split width and height in three', () {
    expect(widthSizeClass(320), WindowSizeClass.compact);
    expect(widthSizeClass(599), WindowSizeClass.compact);
    expect(widthSizeClass(600), WindowSizeClass.medium);
    expect(widthSizeClass(839), WindowSizeClass.medium);
    expect(widthSizeClass(840), WindowSizeClass.expanded);
    expect(widthSizeClass(1920), WindowSizeClass.expanded);

    expect(heightSizeClass(320), WindowSizeClass.compact);
    expect(heightSizeClass(479), WindowSizeClass.compact);
    expect(heightSizeClass(480), WindowSizeClass.medium);
    expect(heightSizeClass(899), WindowSizeClass.medium);
    expect(heightSizeClass(900), WindowSizeClass.expanded);
    expect(heightSizeClass(1280), WindowSizeClass.expanded);
  });

  testWidgets('workspace layout follows size, pointer and the manual choice', (
    tester,
  ) async {
    final settings = SettingsService();
    await settings.init();
    WorkspaceLayout? layout;
    bool? wide;
    Future<void> pumpAt(Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ChangeNotifierProvider<SettingsService>.value(
          value: settings,
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                layout = workspaceLayout(context);
                wide = isWideScreen(context);
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      await tester.pump();
    }

    // スマホ縦・横はスマホの並び。
    await pumpAt(const Size(390, 844));
    expect(layout, WorkspaceLayout.phone);
    await pumpAt(const Size(844, 390));
    expect(layout, WorkspaceLayout.phone);
    // 小さいタブレット縦（600×960）は紙の幅を守ってスマホの並び。
    await pumpAt(const Size(600, 960));
    expect(layout, WorkspaceLayout.phone);
    // タブレット縦（800×1280）はタッチだけでも片側ドック。
    await pumpAt(const Size(800, 1280));
    expect(layout, WorkspaceLayout.singleDock);
    expect(wide, isTrue);
    // 横向きでもマウス等を検知するまではスマホの並び。
    await pumpAt(const Size(1280, 800));
    expect(layout, WorkspaceLayout.phone);
    settings.notifyPointerDeviceSeen(PointerDeviceKind.mouse);
    await pumpAt(const Size(1280, 800));
    expect(layout, WorkspaceLayout.desktop);
    // 幅1024未満のPC窓は片側ドック（両側開くと紙が細くなる）。
    await pumpAt(const Size(800, 600));
    expect(layout, WorkspaceLayout.singleDock);
    // 低い横画面はマウス検知でもPC化しない。
    await pumpAt(const Size(844, 390));
    expect(layout, WorkspaceLayout.phone);

    // 手動でスマホ固定ならタブレット縦でもスマホの並び。
    await settings.setForcePcMode(false);
    await pumpAt(const Size(800, 1280));
    expect(layout, WorkspaceLayout.phone);
    // 手動でPC固定なら低い横画面・タブレット縦でも作業画面（片側ドック）。
    await settings.setForcePcMode(true);
    await pumpAt(const Size(844, 390));
    expect(layout, WorkspaceLayout.singleDock);
    await pumpAt(const Size(800, 1280));
    expect(layout, WorkspaceLayout.singleDock);
    await pumpAt(const Size(1440, 900));
    expect(layout, WorkspaceLayout.desktop);
    // 縦画面は幅が大きくても片側ドック。
    await pumpAt(const Size(1080, 2280));
    expect(layout, WorkspaceLayout.singleDock);
    // 幅600未満はPC固定でもスマホの並び。
    await pumpAt(const Size(568, 320));
    expect(layout, WorkspaceLayout.phone);
    expect(wide, isFalse);
  });
}
