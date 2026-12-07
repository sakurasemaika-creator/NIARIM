// 範囲のスライダー（開始と終了の2つのつまみ）の下に「開始 ［－］値［＋］」
// 「終了 ［－］値［＋］」を並べる（所有者の判断、2026-12-04「範囲のスライダーの
// 場合はマイナスのところに開始と書いてプラスのところに終了と書いておけば
// わかりやすい」に対して、開始と終了それぞれに［－］［＋］を置く形で決めた）。
// 開始は終了を、終了は開始を越えず、押せる所は48×48、入らない幅では2行に
// なってはみ出さないことを見張る。開始と終了を打つダイアログは［－］［＋］の
// 間の値とペンの印を押して開く（所有者の依頼、2026-12-04「スライダーの下にある
// プラスマイナスボタンの真ん中にある数字の右側にペンアイコンをつけてその数字と
// ペンをボタンとして起動するようにしたほうがわかりやすい」）。画像は
// build/slider-unified/ へ書く。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/labeled_slider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

Future<void> _pump(
  WidgetTester tester, {
  required List<RangeValues> changes,
  RangeValues initial = const RangeValues(0, 7),
  Locale locale = const Locale('ja'),
  double width = 360,
  double textScale = 1,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = Size(width, 400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  var values = initial;
  await tester.pumpWidget(
    RepaintBoundary(
      child: MaterialApp(
        theme: theme,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: StatefulBuilder(
                builder: (context, setState) {
                  final l10n = AppLocalizations.of(context)!;
                  return LabeledRangeSlider(
                    label: l10n.timelineStackScopeRange,
                    valueText: l10n.layerPanelRangeFrameSpan(
                      values.start.round() + 1,
                      values.end.round() + 1,
                    ),
                    startLabel: l10n.layerPanelRangeStartFrameLabel,
                    endLabel: l10n.layerPanelRangeEndFrameLabel,
                    orderError: l10n.layerPanelRangeOrderError,
                    shownOffset: 1,
                    sideText: (v) => 'F${v.round() + 1}',
                    min: 0,
                    max: 11,
                    divisions: 11,
                    values: values,
                    onChanged: (v) {
                      changes.add(v);
                      setState(() => values = v);
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

String _shown(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey('rangeSlider${key}Value'))).data!;

bool _enabled(WidgetTester tester, String key) =>
    tester
        .widget<IconButton>(find.byKey(ValueKey('rangeSlider$key')))
        .onPressed !=
    null;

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
  Directory('build/slider-unified').createSync(recursive: true);
  File('build/slider-unified/$name.png').writeAsBytesSync(bytes!);
}

void main() {
  testWidgets('start and end each step by one frame and never cross', (
    tester,
  ) async {
    final changes = <RangeValues>[];
    await _pump(tester, changes: changes, initial: const RangeValues(0, 2));
    expect(_shown(tester, 'Start'), 'F1');
    expect(_shown(tester, 'End'), 'F3');
    // At the ends of the slider the outer buttons cannot be pressed.
    expect(_enabled(tester, 'StartMinus'), isFalse);
    expect(_enabled(tester, 'StartPlus'), isTrue);

    await tester.tap(find.byKey(const ValueKey('rangeSliderStartPlus')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('rangeSliderStartPlus')));
    await tester.pump();
    expect(changes, const [RangeValues(1, 2), RangeValues(2, 2)]);
    expect(_shown(tester, 'Start'), 'F3');
    // The start has reached the end: neither can pass the other.
    expect(_enabled(tester, 'StartPlus'), isFalse);
    expect(_enabled(tester, 'EndMinus'), isFalse);
    expect(find.text('3〜3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('rangeSliderEndPlus')));
    await tester.pump();
    expect(changes.last, const RangeValues(2, 3));
    expect(_shown(tester, 'End'), 'F4');
    await tester.tap(find.byKey(const ValueKey('rangeSliderStartMinus')));
    await tester.pump();
    expect(changes.last, const RangeValues(1, 3));
  });

  testWidgets('the end stops at the last frame', (tester) async {
    final changes = <RangeValues>[];
    await _pump(tester, changes: changes, initial: const RangeValues(3, 10));
    await tester.tap(find.byKey(const ValueKey('rangeSliderEndPlus')));
    await tester.pump();
    expect(changes.last, const RangeValues(3, 11));
    expect(_enabled(tester, 'EndPlus'), isFalse);
    expect(_shown(tester, 'End'), 'F12');
  });

  testWidgets('the steppers are 48×48 and wrap without overflow when narrow', (
    tester,
  ) async {
    await loadAppFonts(tester);
    SharedPreferences.setMockInitialValues({'language': 'ja'});
    final themes = ThemeService();
    await themes.init();
    debugDisableShadows = false;
    for (final (locale, width, scale) in [
      (const Locale('ja'), 360.0, 1.0),
      (const Locale('fr'), 320.0, 1.0),
      (const Locale('ja'), 320.0, 2.0),
      (const Locale('ko'), 600.0, 1.3),
    ]) {
      await _pump(
        tester,
        changes: [],
        initial: const RangeValues(2, 9),
        locale: locale,
        width: width,
        textScale: scale,
        theme: themes.themeDataFor(locale),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$locale $width $scale');
      for (final key in ['StartMinus', 'StartPlus', 'EndMinus', 'EndPlus']) {
        expect(
          tester.getSize(find.byKey(ValueKey('rangeSlider$key'))),
          const Size(48, 48),
          reason: '$key $locale $width $scale',
        );
      }
      // Nothing reaches past the panel's padding.
      final area = tester.getRect(find.byType(LabeledRangeSlider));
      // With −/+ under it, the slider spans the whole width (所有者の依頼、
      // 2026-12-04「範囲スライダーは左右ではなく下にプラスマイナスボタンを
      // 設けたのならその分スライダーの長さを広げてください」).
      final track = tester.getRect(find.byType(RangeSlider));
      expect(track.left, closeTo(area.left, 0.01), reason: '$locale $width');
      expect(track.right, closeTo(area.right, 0.01), reason: '$locale $width');
      // The −/+ row sits right under the slider (所有者の依頼、2026-12-04
      // 「もっと上に寄せてスライダーの近くにしてください」): the slider's own
      // touch area is 40px with the track in its middle, and the row starts
      // where it ends, without an empty band between.
      final minus = tester.getRect(
        find.byKey(const ValueKey('rangeSliderStartMinus')),
      );
      expect(track.height, 40, reason: 'touch area of the slider');
      expect(minus.top, closeTo(track.bottom, 0.01), reason: '$locale $width');
      for (final key in ['StartMinus', 'EndPlus']) {
        final rect = tester.getRect(find.byKey(ValueKey('rangeSlider$key')));
        expect(rect.left, greaterThanOrEqualTo(area.left - 0.01));
        expect(rect.right, lessThanOrEqualTo(area.right + 0.01));
      }
      // When both fit on one line the end group sits at the right edge, under
      // the slider's end.
      final start = tester.getRect(
        find.byKey(const ValueKey('rangeSliderStartPlus')),
      );
      final end = tester.getRect(
        find.byKey(const ValueKey('rangeSliderEndPlus')),
      );
      if ((start.center.dy - end.center.dy).abs() < 1) {
        expect(end.right, closeTo(area.right, 0.01));
      } else {
        // On two lines the −, the value and the + of both line up.
        for (final key in ['Minus', 'Plus']) {
          expect(
            tester.getRect(find.byKey(ValueKey('rangeSliderStart$key'))).left,
            closeTo(
              tester.getRect(find.byKey(ValueKey('rangeSliderEnd$key'))).left,
              0.01,
            ),
            reason: '$key $locale $width $scale',
          );
        }
      }
      await _shoot(
        tester,
        'range_${locale.toLanguageTag()}_${width.round()}_x$scale',
      );
    }
    debugDisableShadows = true;
  });

  testWidgets('the value and pencil between −/+ open the typing dialog', (
    tester,
  ) async {
    final changes = <RangeValues>[];
    await _pump(tester, changes: changes, initial: const RangeValues(0, 7));
    final l10n = lookupAppLocalizations(const Locale('ja'));
    // The range above the slider is only shown: it opens nothing.
    expect(find.text('1〜8'), findsOneWidget);
    expect(
      find.descendant(
        of: find.ancestor(of: find.text('1〜8'), matching: find.byType(Padding)),
        matching: find.byIcon(Icons.edit),
      ),
      findsNWidgets(2),
      reason: 'only the two values under the slider carry a pencil',
    );
    await tester.tap(find.text('1〜8'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);

    for (final side in ['Start', 'End']) {
      final button = find.byKey(ValueKey('rangeSlider${side}Edit'));
      // As tall as the −/+ beside it, the pencil right of the value.
      expect(tester.getSize(button).height, 48);
      final value = tester.getRect(
        find.byKey(ValueKey('rangeSlider${side}Value')),
      );
      final pencil = tester.getRect(
        find.descendant(of: button, matching: find.byIcon(Icons.edit)),
      );
      expect(pencil.left, greaterThanOrEqualTo(value.right));
      expect(
        tester.getRect(button).left,
        greaterThanOrEqualTo(
          tester.getRect(find.byKey(ValueKey('rangeSlider${side}Minus'))).right,
        ),
      );
      expect(
        tester.getRect(button).right,
        lessThanOrEqualTo(
          tester.getRect(find.byKey(ValueKey('rangeSlider${side}Plus'))).left,
        ),
      );
    }

    // The end's value opens the dialog at the end.
    await tester.tap(find.byKey(const ValueKey('rangeSliderEndEdit')));
    await tester.pumpAndSettle();
    final startField = find.widgetWithText(
      TextField,
      l10n.layerPanelRangeStartFrameLabel,
    );
    final endField = find.widgetWithText(
      TextField,
      l10n.layerPanelRangeEndFrameLabel,
    );
    expect(startField, findsOneWidget);
    expect(endField, findsOneWidget);
    expect(
      tester
          .widget<EditableText>(
            find.descendant(of: endField, matching: find.byType(EditableText)),
          )
          .focusNode
          .hasFocus,
      isTrue,
    );
    await tester.enterText(endField, '5');
    await tester.tap(find.text(l10n.commonOk));
    await tester.pumpAndSettle();
    expect(changes.last, const RangeValues(0, 4));
    expect(_shown(tester, 'End'), 'F5');

    // The start's value opens it at the start.
    await tester.tap(find.byKey(const ValueKey('rangeSliderStartEdit')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: startField,
              matching: find.byType(EditableText),
            ),
          )
          .focusNode
          .hasFocus,
      isTrue,
    );
    await tester.enterText(startField, '3');
    await tester.tap(find.text(l10n.commonOk));
    await tester.pumpAndSettle();
    expect(changes.last, const RangeValues(2, 4));
    expect(_shown(tester, 'Start'), 'F3');
  });

  testWidgets('a range slider that cannot be changed shows plain values', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              final l10n = AppLocalizations.of(context)!;
              return LabeledRangeSlider(
                label: l10n.timelineStackScopeRange,
                valueText: '1〜8',
                startLabel: l10n.layerPanelRangeStartFrameLabel,
                endLabel: l10n.layerPanelRangeEndFrameLabel,
                orderError: l10n.layerPanelRangeOrderError,
                sideText: (v) => 'F${v.round() + 1}',
                min: 0,
                max: 11,
                divisions: 11,
                values: const RangeValues(0, 7),
                onChanged: null,
              );
            },
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('rangeSliderStartEdit')), findsNothing);
    expect(find.byIcon(Icons.edit), findsNothing);
    expect(_shown(tester, 'Start'), 'F1');
  });
}
