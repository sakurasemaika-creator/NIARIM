import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/screens/canvas/widgets/pen_sub_tool_panel.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/stamp_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:niarim/utils/color_contrast.dart';
import 'package:niarim/widgets/preset_stroke_row.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/surface_ink_contrast.dart';

/// 選んだ行（地はテーマの選択色）の上の印（お気に入りの星・︙・並べ替えの
/// つまみ・押せない結合・削除）は、行の名前と同じ選択色の上の文字色で描く。
///
/// 以前は面の補助の文字色のままで、組み込みのダークのテーマで|Lc|19〜27
/// （オレンジ26・イエロー20・グリーン19）しかなかった。組み込みの28テーマと、
/// 本文とメニューの文字色が違う2つの自作テーマで、スマホのブラシ・トーン・
/// スタンプ・レイヤーのパネルとPCのキャンバス（ドックの一覧）を開き、選択色の
/// 上に描かれた字・印を全部その地と比べる。どのテーマも行の名前は|Lc|54以上
/// なので、印も45を下回らないこと。テーマの色の値は変えない。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');

  testWidgets('built-in light themes', (tester) async {
    await _sweep(tester, pathChannel, (id) => id.endsWith('_light'));
  }, timeout: const Timeout(Duration(minutes: 20)));
  testWidgets('built-in dark themes and the split custom themes', (
    tester,
  ) async {
    await _sweep(
      tester,
      pathChannel,
      (id) => id.endsWith('_dark'),
      extra: const [darkMenuTheme, lightMenuTheme],
    );
  }, timeout: const Timeout(Duration(minutes: 20)));
}

Future<void> _sweep(
  WidgetTester tester,
  MethodChannel pathChannel,
  bool Function(String id) builtIn, {
  List<AppThemePreset> extra = const [],
}) async {
  SharedPreferences.setMockInitialValues({
    'first_launch': false,
    'language': 'ja',
    firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
  });
  final temp = Directory.systemTemp.createTempSync('niarim-selected-row-');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    pathChannel,
    (_) async => temp.path,
  );
  addTearDown(() {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      pathChannel,
      null,
    );
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 780);
  addTearDown(tester.view.reset);
  await loadAppFonts(tester);

  Future<void> settle([int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pump();
  }

  appRouter.go('/home');
  final providers = await tester.runAsync(buildAppProviders);
  await tester.pumpWidget(
    MultiProvider(providers: providers!, child: const NiarimApp()),
  );
  await settle();
  final context = tester.element(find.byType(Scaffold).first);
  final themes = context.read<ThemeService>();
  final settings = context.read<SettingsService>();
  final l10n = AppLocalizations.of(context)!;
  final project = (await tester.runAsync(
    () => context.read<ProjectService>().createProject(
      name: 'Selected row',
      fps: 12,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: 320,
      exportHeight: 180,
    ),
  ))!;
  // The chosen brush, tone and stamp are favourites: their filled star is
  // drawn on the selected row too.
  final brushes = context.read<BrushService>();
  final tones = context.read<ToneService>();
  final stamps = context.read<StampService>();
  final brush = brushes.currentBrush;
  if (brush != null && !brush.isFavorite) brushes.toggleFavoriteBrush(brush.id);
  final tone = tones.currentTone;
  if (tone != null && !tone.isFavorite) tones.toggleFavorite(tone.id);
  final stamp = stamps.currentStamp;
  if (stamp != null && !stamp.isFavorite) stamps.toggleFavorite(stamp.id);

  final presets = [
    for (final p in themes.presets)
      if (ThemeService.isBuiltInPreset(p.id) && builtIn(p.id)) p,
    ...extra,
  ];
  expect(presets.length, greaterThanOrEqualTo(extra.length + 14));

  final problems = <String>[];
  var measured = 0;
  void measure(AppThemePreset theme, String where) {
    final title = apcaContrast(
      theme.selectionTextColor,
      theme.selectionColor,
    ).abs();
    for (final problem in surfaceInkProblems(
      tester,
      minimum: title < 45 ? title - 1 : 45,
      onlyBackgrounds: {theme.selectionColor},
    )) {
      problems.add(
        '${theme.id == ThemeService.customCurrentId ? theme.name : theme.id} $where: $problem',
      );
    }
    // The selected row was on screen (the sweep looked at something).
    expect(
      find.byWidgetPredicate(
        (w) =>
            (w is ListTile && w.selected) ||
            (w is PresetStrokeRow && w.selected),
      ),
      findsWidgets,
      reason: '${theme.name} $where',
    );
    measured++;
    tester.takeException();
  }

  for (final theme in presets) {
    themes.previewCurrent(theme);
    await tester.runAsync(() => settings.setForcePcMode(false));
    tester.view.physicalSize = const Size(360, 780);
    // The phone's floating brush panel: brushes, then tones and stamps.
    appRouter.go('/home');
    await settle(3);
    appRouter.go('/canvas/${project.id}');
    await settle(8);
    // The brush window opens with a long press on the pen.
    final pen = find.byIcon(Icons.brush);
    await tester.ensureVisible(pen.first);
    await settle(2);
    await tester.longPress(pen.first);
    await settle(6);
    expect(find.byType(PenSubToolPanel), findsOneWidget);
    measure(theme, 'brushes');
    for (final (tab, name) in [
      (l10n.penSubToolTabTone, 'tones'),
      (l10n.penSubToolTabStamp, 'stamps'),
    ]) {
      await tester.tap(find.text(tab).last);
      await settle(6);
      measure(theme, name);
    }
    // The layer panel: the only layer is selected, and it cannot be merged
    // down or deleted (both icons are drawn disabled on the selection).
    appRouter.go('/home');
    await settle(3);
    appRouter.go('/canvas/${project.id}');
    await settle(8);
    final layers = find.byIcon(Icons.layers);
    await tester.ensureVisible(layers.first);
    await settle(2);
    await tester.tap(layers.first);
    await settle(6);
    expect(find.byType(LayerPanel), findsOneWidget);
    measure(theme, 'layers');
    // The PC canvas: the docked brush list.
    await tester.runAsync(() => settings.setForcePcMode(true));
    tester.view.physicalSize = const Size(1280, 800);
    appRouter.go('/home');
    await settle(3);
    appRouter.go('/canvas/${project.id}');
    await settle(8);
    measure(theme, 'PC canvas');
  }
  await tester.runAsync(() => settings.setForcePcMode(null));
  appRouter.go('/');
  await settle(2);
  expect(measured, presets.length * 5);
  expect(problems, isEmpty, reason: problems.join('\n'));
}
