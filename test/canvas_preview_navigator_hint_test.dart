import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/canvas_preview_navigator.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/docked_panel_scope.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProjectService projects;
  late ThemeService theme;
  late ValueNotifier<Rect?> viewport;

  setUp(() {
    projects = ProjectService();
    theme = ThemeService();
    viewport = ValueNotifier<Rect?>(null);
    addTearDown(projects.dispose);
    addTearDown(theme.dispose);
    addTearDown(viewport.dispose);
  });

  Widget navigator({bool docked = false}) {
    final child = CanvasPreviewNavigator(
      projectId: 'no-such-project',
      sceneId: 'no-such-scene',
      frameIndex: 0,
      viewport: viewport,
      onNavigate: (_) {},
      onClose: () {},
    );
    if (docked) {
      return DockedPanelScope(
        child: SizedBox(width: 300, height: 300, child: child),
      );
    }
    return SizedBox(width: 300, height: 300, child: child);
  }

  Future<void> pumpNavigator(WidgetTester tester, {bool docked = false}) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ProjectService>.value(value: projects),
          ChangeNotifierProvider<ThemeService>.value(value: theme),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: Center(child: navigator(docked: docked)),
          ),
        ),
      ),
    );
    // 900msごとの再描画タイマーが回るため、pumpAndSettleは使わない。
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('浮かぶプレビューに視点移動のヒントが出る', (tester) async {
    await pumpNavigator(tester);
    expect(find.text('タップ／ドラッグで視点移動'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('ドックのプレビューにも視点移動のヒントが出る', (tester) async {
    await pumpNavigator(tester, docked: true);
    expect(find.text('タップ／ドラッグで視点移動'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
