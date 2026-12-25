// 自動塗りのプリセットの一覧で、選んでいる間の操作の行（全選択・全解除・
// 件数・複製・貼り付け・書き出し・削除）が、スマホの幅でもはみ出さず、
// どの操作も押せることを見張る（DISC113）。
//
// 以前は［全選択］［全解除］の文字のボタン・件数・48pxのアイコン4つを1行に
// 固定で並べていて、412pxの簡体字（実操作）でも削除のボタンがほとんど隠れた。
// 所有者の判断3：文字は縮めない。入らない幅では文字のボタンをアイコンにし
// （名前は吹き出し・読み上げ）、件数は短くして全文を吹き出しにする。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/l10n/autofill_names.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/screens/autofill/autofill_preset_screen.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/first_that_fits.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 参考線画が無いプリセットはパーツ一覧が操作できない（線画必須）ので、
  // パーツ行の操作を見るテストには実物の線画ファイルを持たせる。
  late File referenceFile;

  setUpAll(() async {
    referenceFile = File(
      '${Directory.systemTemp.path}/niarim_narrow_part_row_test.png',
    );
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
    await referenceFile.writeAsBytes(png!.buffer.asUint8List());
  });

  testWidgets('a narrow part row gives the name room above its actions', (
    tester,
  ) async {
    // 実フォント・実テーマで測る。既定のテスト用フォントは全ての字が
    // 1文字分の幅になるため、参考線画の説明やボタンが実物より何行も
    // 増え、パーツ一覧が画面の下へ押し出されてしまう。
    await loadAppFonts(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final preset = AutofillPreset(
      id: 'part-layout',
      name: 'Layout preset',
      referenceImagePath: referenceFile.path,
      parts: const [
        AutofillPart(
          id: 'long-part',
          name: 'Long animation part name',
          color: 0xFF52678F,
        ),
      ],
    );
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (themeContext) => MaterialApp(
            theme: themeContext.watch<ThemeService>().themeData,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const AutofillPresetScreen(),
          ),
        ),
      ),
    );
    final service = tester
        .element(find.byType(AutofillPresetScreen))
        .read<AutofillPresetService>();
    await service.addPreset(preset);
    await tester.pumpAndSettle();

    // Filter the preset list so the fixture is visible before opening it.
    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.tap(find.byTooltip(l10n.commonSearch));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), preset.name);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, preset.name));
    await tester.pumpAndSettle();

    final name = find.text(preset.parts.single.name);
    final edit = find.byTooltip(l10n.commonEdit);
    final delete = find.byTooltip(l10n.commonDelete);
    // 参考線画のパネルと説明・ボタンでパーツ一覧の表示範囲が狭くなり、
    // 320×740では操作の行が一覧の下に切れる。実利用と同じく一覧を
    // スクロールして操作を一覧の上端へ出してから見る（下端に寄せると
    // 右下の追加ボタンに削除が隠れる）。
    await Scrollable.ensureVisible(tester.element(edit), alignment: 0);
    await tester.pumpAndSettle();
    expect(tester.getRect(edit).top, greaterThan(tester.getRect(name).bottom));
    expect(edit.hitTestable(), findsOneWidget);
    expect(delete.hitTestable(), findsOneWidget);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('7言語×320〜412px×文字1.0/2.0で、選択中の操作の行がはみ出さず、'
      '7つの操作がどれも画面の中で押せる', (tester) async {
    await loadAppFonts(tester);
    final problems = <String>[];
    var shortened = 0;
    var full = 0;
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = lookupAppLocalizations(locale);
      for (final width in const [320.0, 360.0, 380.0, 412.0]) {
        for (final scale in const [1.0, 2.0]) {
          final where = '${locale.toLanguageTag()} ${width.round()} ×$scale';
          SharedPreferences.setMockInitialValues({
            'first_launch': false,
            firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
          });
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1;
          final providers = (await tester.runAsync(buildAppProviders))!;
          await tester.pumpWidget(
            MultiProvider(
              providers: providers,
              child: Builder(
                builder: (themeContext) => MaterialApp(
                  theme: themeContext.watch<ThemeService>().themeData,
                  locale: locale,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: const AutofillPresetScreen(),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 400));
          final presets = tester
              .element(find.byType(AutofillPresetScreen))
              .read<AutofillPresetService>()
              .presets;
          if (presets.isEmpty) {
            problems.add('$where: 組み込みのプリセットが無い');
            continue;
          }
          // 長押しで選ぶ（選択の行が出る）。
          await tester.longPress(
            find.text(presets.first.displayName(l10n)).first,
          );
          await tester.pump(const Duration(milliseconds: 400));
          final error = tester.takeException();
          if (error != null) {
            problems.add('$where: $error');
            continue;
          }
          bool inside(Finder f) {
            if (f.evaluate().isEmpty) return false;
            final r = tester.getRect(f.first);
            return r.left >= -0.5 && r.right <= width + 0.5;
          }

          // 全選択・全解除は文字のボタンか、名前を吹き出しにしたアイコン。
          for (final name in [
            l10n.homeSelectionAllSelect,
            l10n.homeSelectionAllDeselect,
          ]) {
            final asText = find.widgetWithText(TextButton, name);
            final asIcon = find.byTooltip(name);
            if (!inside(asText) && !inside(asIcon)) {
              problems.add('$where: 「$name」が画面の中に無い');
            }
          }
          for (final name in [
            l10n.commonDuplicate,
            l10n.commonPaste,
            l10n.shareCardExportMenu,
            l10n.commonDelete,
          ]) {
            if (!inside(find.byTooltip(name))) {
              problems.add('$where: 「$name」が画面の中に無い');
            }
          }
          // 件数：全文が出ているか、短くした件数の吹き出しに全文がある。
          final count = l10n.homeSelectionCount(1);
          if (inside(find.text(count))) {
            full++;
          } else if (inside(find.byTooltip(count))) {
            shortened++;
          } else {
            problems.add('$where: 件数「$count」が無い');
          }
        }
      }
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    expect(problems, isEmpty, reason: problems.join('\n'));
    // 広い所では件数の全文、狭い所では短い件数（全文は吹き出し）。
    expect(full, greaterThan(0), reason: '短くした件数 $shortened');
  });

  testWidgets('削除のボタンにキーボードのフォーカスがあるまま幅が変わって行の形が'
      '替わっても、フォーカスは削除に残り、Enter で削除の確かめが出る（検索は'
      '開かない）', (tester) async {
    await loadAppFonts(tester);
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final l10n = lookupAppLocalizations(const Locale('en'));
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (themeContext) => MaterialApp(
            theme: themeContext.watch<ThemeService>().themeData,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const AutofillPresetScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final presets = tester
        .element(find.byType(AutofillPresetScreen))
        .read<AutofillPresetService>()
        .presets;
    await tester.longPress(find.text(presets.first.displayName(l10n)).first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    bool deleteFocused() {
      var hit = false;
      FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
        final widget = e.widget;
        hit = widget is Tooltip && widget.message == l10n.commonDelete;
        return !hit;
      });
      return hit;
    }

    for (var i = 0; i < 40 && !deleteFocused(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(deleteFocused(), isTrue, reason: '削除にフォーカスが来ない');
    // 320px と 412px（回転・画面分割）では行の形が違う。
    int chosenForm() =>
        (tester.element(find.byType(FirstThatFits)).findRenderObject()!
                as RenderFirstThatFits)
            .chosenIndex;
    final formAt320 = chosenForm();
    tester.view.physicalSize = const Size(412, 900);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(chosenForm(), isNot(formAt320));
    expect(
      deleteFocused(),
      isTrue,
      reason: '${FocusManager.instance.primaryFocus}',
    );
    final fieldsBefore = find.byType(TextField).evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byType(TextField).evaluate().length, fieldsBefore);
    expect(tester.takeException(), isNull);
  });
}
