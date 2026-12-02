import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';
import 'helpers/surface_ink_contrast.dart';

/// 入力欄の浮いた名前は欄の上の縁にまたがり、上の半分は欄の外（用紙）に
/// 描かれる。本文とメニューの文字色が違うテーマでは、名前はメニューの文字色
/// （欄の上で読める色）なので、用紙にかかる上の半分が読めなかった。名前の
/// 周りを欄の色で縁取り、上の半分も欄の上と同じ見え方にする。
///
/// 同じ欄を、用紙の上と欄と同じ色の面の上に置いて撮り、上の半分の名前の字の
/// 画素が同じ色か比べる。組み込みの28テーマ（2つの文字色が同じ）には縁取りを
/// 付けない（見た目は今までと同じ）。
void main() {
  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  Future<Uint8List> shoot(
    WidgetTester tester,
    ThemeData theme,
    Color behind,
    GlobalKey key,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          backgroundColor: behind,
          body: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: behind,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: TextField(
                  controller: TextEditingController(text: 'Text'),
                  decoration: const InputDecoration(labelText: 'Label label'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    return bytes!;
  }

  for (final (name, preset) in [
    ('dark menu, light paper', darkMenuTheme),
    ('light menu, dark paper', lightMenuTheme),
  ]) {
    testWidgets('$name: the floating label reads on the paper as on the '
        'field', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 200);
      addTearDown(tester.view.reset);
      await loadAppFonts(tester);
      final themes = ThemeService();
      await tester.runAsync(themes.init);
      themes.previewCurrent(preset);
      final theme = themes.themeData;
      final paper = preset.panelBgColor;
      final fill = preset.menuBgColor;
      final key = GlobalKey();

      final onPaper = await shoot(tester, theme, paper, key);
      final width = (key.currentContext!.findRenderObject()! as RenderBox)
          .size
          .width
          .round();
      final label = tester.getRect(find.text('Label label'));
      final field = tester.getRect(find.byType(InputDecorator));
      final origin = tester.getTopLeft(find.byKey(key));
      int at(int x, int y) =>
          ((y - origin.dy.round()) * width + (x - origin.dx.round())) * 4;
      bool near(Uint8List px, int i, Color c, [int tolerance = 12]) =>
          (px[i] - (c.r * 255).round()).abs() <= tolerance &&
          (px[i + 1] - (c.g * 255).round()).abs() <= tolerance &&
          (px[i + 2] - (c.b * 255).round()).abs() <= tolerance;
      // The top of the field's fill, away from the label.
      final probeX = field.right.round() - 12;
      var fillTop = field.top.round();
      while (fillTop < field.bottom &&
          !near(onPaper, at(probeX, fillTop), fill)) {
        fillTop++;
      }
      expect(
        fillTop,
        greaterThan(label.top.round()),
        reason: 'label straddles',
      );
      expect(
        fillTop,
        lessThan(label.bottom.round()),
        reason: 'label straddles',
      );

      final onFill = await shoot(tester, theme, fill, key);
      var glyph = 0;
      var same = 0;
      for (var y = label.top.floor(); y < fillTop; y++) {
        for (var x = label.left.floor(); x < label.right.ceil(); x++) {
          final i = at(x, y);
          if (near(onFill, i, fill, 24)) continue;
          glyph++;
          if (near(
            onPaper,
            i,
            Color.fromARGB(255, onFill[i], onFill[i + 1], onFill[i + 2]),
            40,
          )) {
            same++;
          }
        }
      }
      expect(
        glyph,
        greaterThan(10),
        reason: 'the label has ink above the field',
      );
      expect(
        same / glyph,
        greaterThanOrEqualTo(0.9),
        reason: '$same of $glyph label pixels above the field match the field',
      );
    });
  }

  test('built-in themes keep their floating labels as they were', () async {
    final themes = ThemeService();
    await themes.init();
    final builtIns = [
      for (final p in themes.presets)
        if (ThemeService.isBuiltInPreset(p.id)) p,
    ];
    expect(builtIns, hasLength(28));
    for (final AppThemePreset preset in builtIns) {
      themes.previewCurrent(preset);
      final style = themes.themeData.inputDecorationTheme.floatingLabelStyle;
      for (final states in [
        <WidgetState>{},
        {WidgetState.focused},
        {WidgetState.disabled},
      ]) {
        expect(
          WidgetStateProperty.resolveAs<TextStyle?>(style, states)?.shadows,
          isNull,
          reason: '${preset.id} $states',
        );
      }
    }
  });
}
