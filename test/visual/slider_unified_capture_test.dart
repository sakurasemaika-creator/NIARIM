// スライダーをどの画面でも同じ形（1行目に項目名と値、2行目に［－］スライダー
// ［＋］を横幅いっぱい）にした画面を撮る。自動塗り設定のパーツの詳細の
// ダイアログ（スライダー9本）を上から順に送って撮り、クリップの速さを並べる。
// 画像は build/slider-unified/ へ書く。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/l10n/autofill_names.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/timeline/widgets/clip_speed_control.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/labeled_slider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';

const _out = 'build/slider-unified';

Future<void> _shoot(WidgetTester tester, String name) async {
  await tester.pump();
  final boundary =
      tester.renderObject(find.byType(RepaintBoundary).first)
          as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  Directory(_out).createSync(recursive: true);
  File('$_out/$name.png').writeAsBytesSync(bytes!);
}

void main() {
  setUpAll(() => debugDisableShadows = false);

  testWidgets('autofill part detail sliders', (tester) async {
    await loadAppFonts(tester);
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': 'ja',
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final dir = Directory.systemTemp.createTempSync('niarim-slider-cap-');
    addTearDown(() => dir.deleteSync(recursive: true));
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    appRouter.go('/');
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      RepaintBoundary(
        child: MultiProvider(providers: providers!, child: const NiarimApp()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final context = tester.element(find.byType(Scaffold).first);
    final l10n = AppLocalizations.of(context)!;
    final service = context.read<AutofillPresetService>();
    final AutofillPreset preset = service.presets.first;
    // 参考用の線画が必須になり、未設定だとパーツ一覧は薄表示で
    // 操作できない。実ファイルを用意して設定済みの状態にしてから
    // 開き、パーツの詳細へ進めることを状態で確かめる。
    final referenceFile = File('${dir.path}/reference.png');
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(25, 25, 50, 50),
        Paint()
          ..color = const Color(0xFF000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      final image = await recorder.endRecording().toImage(100, 100);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await referenceFile.writeAsBytes(png!.buffer.asUint8List());
    });
    await service.updatePreset(
      preset.copyWith(referenceImagePath: referenceFile.path),
    );
    expect(service.presets.first.referenceImagePath, referenceFile.path);
    appRouter.push('/autofill-presets');
    await tester.pumpAndSettle();
    await tester.tap(find.text(preset.displayName(l10n)).first);
    await tester.pumpAndSettle();
    final partTile = find.byKey(ValueKey(preset.parts.first.id));
    expect(partTile, findsOneWidget);
    for (final ignore in tester.widgetList<IgnorePointer>(
      find.ancestor(of: partTile, matching: find.byType(IgnorePointer)),
    )) {
      expect(ignore.ignoring, isFalse, reason: '参考線画を設定済みならパーツ一覧は操作できる');
    }
    await tester.ensureVisible(partTile);
    await tester.pumpAndSettle();
    await tester.tap(partTile);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(LabeledSlider),
      ),
      findsWidgets,
    );
    final scroll = find
        .descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(Scrollable),
        )
        .first;
    for (var i = 0; i < 6; i++) {
      await _shoot(tester, 'autofill_part_${i + 1}');
      await tester.drag(scroll, const Offset(0, -420));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
    debugDisableShadows = true;
  });

  testWidgets('clip speed', (tester) async {
    await loadAppFonts(tester);
    tester.view.physicalSize = const Size(360, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'language': 'ja'});
    final theme = ThemeService();
    await theme.init();
    var rate = 1.0;
    await tester.pumpWidget(
      RepaintBoundary(
        child: MaterialApp(
          theme: theme.themeData,
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Padding(
                padding: const EdgeInsets.all(16),
                child: ClipSpeedControl(
                  rate: rate,
                  endFrameAt: (r) => (48 / r).round(),
                  onApply: (r) {
                    setState(() => rate = r);
                    return null;
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await _shoot(tester, 'clip_speed');
    await tester.tap(find.text('1x').first);
    await tester.pumpAndSettle();
    await _shoot(tester, 'clip_speed_typing');
    debugDisableShadows = true;
  });
}
