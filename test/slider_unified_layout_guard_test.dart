// アプリのスライダーはどれも同じ形（所有者の依頼、2026-12-04「プラスマイナス
// ボタンと数値入力を含むスライダーの幅は画面幅いっぱいにして、アプリ内の
// スライダーはすべてその幅、配置・デザインでそろえるようにしてほしいです。」）：
// 1行目に項目名と値（押すと数を打てる）、2行目に［－］スライダー［＋］を横幅
// いっぱい。lib配下でスライダーを直に置かず、LabeledSlider（範囲は
// LabeledRangeSlider）を通していること、値を出して打てることを見張り、対数の
// 目盛りの速さのスライダーの［－］［＋］と打った値を確かめる。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/timeline/widgets/clip_speed_control.dart';
import 'package:niarim/widgets/labeled_slider.dart';

/// 直にスライダーを置いてよい所と、その数。
const _allowed = <String, int>{
  // 部品そのもの（説明の文に2つ、呼び出しの名前に1つを含む）。
  'lib/widgets/stepped_slider.dart': 4,
  // 統一部品の中：SteppedSliderの呼び出し2つと、範囲スライダー
  // （LabeledRangeSlider）本体のRangeSlider1つ。画面はどちらも
  // LabeledSlider／LabeledRangeSliderを通す。
  'lib/widgets/labeled_slider.dart': 3,
  // 再生のシークバー：左右にコマ送りのボタンがあり、時間の欄も別にある。
  'lib/widgets/playback_controls.dart': 1,
  // シーンの長さ：スライダーの下にフレーム数と秒の2つの欄があり、スライダー
  // より長い長さ（上限まで）も秒でも打てる。
  'lib/screens/timeline/timeline_screen.dart': 1,
};

/// [source]の中の、[open]で始まる呼び出しの括弧の中身。
Iterable<String> _calls(String source, RegExp open) sync* {
  for (final match in open.allMatches(source)) {
    var depth = 0;
    for (var i = match.end - 1; i < source.length; i++) {
      final c = source[i];
      if (c == '(') depth++;
      if (c == ')') {
        depth--;
        if (depth == 0) {
          yield source.substring(match.end, i);
          break;
        }
      }
    }
  }
}

void main() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('no screen places a slider of its own', () {
    final raw = RegExp(
      r'(?<![\w.])(?:Slider|RangeSlider|SteppedSlider|CupertinoSlider)\(',
    );
    final found = <String, int>{};
    for (final file in files) {
      final source = file.readAsStringSync();
      final count = raw.allMatches(source).length;
      if (count > 0) found[file.path.replaceAll(r'\', '/')] = count;
    }
    expect(found, _allowed);
  });

  test('every LabeledSlider shows its value, can be typed and has −/+', () {
    final open = RegExp(r'(?<![\w.])LabeledSlider\(');
    final problems = <String>[];
    var seen = 0;
    for (final file in files) {
      if (file.path.endsWith('labeled_slider.dart')) continue;
      for (final args in _calls(file.readAsStringSync(), open)) {
        seen++;
        if (!args.contains('valueText:')) {
          problems.add('${file.path}: no value shown');
        }
        if (args.contains('editable: false')) {
          problems.add('${file.path}: value cannot be typed');
        }
        if (args.contains('showSteppers: false')) {
          problems.add('${file.path}: no −/+');
        }
      }
    }
    expect(seen, greaterThan(90));
    expect(problems, isEmpty);
  });

  Future<void> pumpSpeed(
    WidgetTester tester, {
    required double rate,
    required List<double> applied,
  }) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Padding(
              padding: const EdgeInsets.all(16),
              child: ClipSpeedControl(
                rate: rate,
                endFrameAt: (r) => (24 / r).round(),
                onApply: (r) {
                  applied.add(r);
                  setState(() => rate = r);
                  return null;
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('the speed slider steps between round speeds with −/+', (
    tester,
  ) async {
    final applied = <double>[];
    await pumpSpeed(tester, rate: 1, applied: applied);
    final slider = tester.getRect(find.byType(Slider));
    // The slider spans the width between −/+ like every other slider.
    expect(slider.width, greaterThanOrEqualTo(360 - 32 - 2 * 40));
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.remove_circle_outline));
    await tester.pump();
    expect(applied, [1.25, 1.5, 1.25]);
    expect(find.text('1.25x'), findsWidgets);
  });

  testWidgets('a typed speed beyond the slider is kept, and − steps back '
      'onto the slider', (tester) async {
    final applied = <double>[];
    await pumpSpeed(tester, rate: 1, applied: applied);
    await tester.tap(find.text('1x').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '50');
    await tester.tap(
      find.text(lookupAppLocalizations(const Locale('ja')).commonOk),
    );
    await tester.pumpAndSettle();
    expect(applied, [50]);
    // + is at its end beyond the slider; − comes back to 16x.
    final plus = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.add_circle_outline),
        matching: find.byType(IconButton),
      ),
    );
    expect(plus.onPressed, isNull);
    await tester.tap(find.byIcon(Icons.remove_circle_outline));
    await tester.pump();
    expect(applied, [50, 16]);
    // A comma decimal (French, Spanish) is read as a decimal point.
    await tester.tap(find.text('16x').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '0,5');
    await tester.tap(
      find.text(lookupAppLocalizations(const Locale('ja')).commonOk),
    );
    await tester.pumpAndSettle();
    expect(applied, [50, 16, 0.5]);
  });

  testWidgets('a LabeledSlider passes a typed value to onTyped when given', (
    tester,
  ) async {
    double? dragged;
    double? typed;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LabeledSlider(
            label: '角度',
            valueText: '10°',
            value: 10,
            min: -180,
            max: 180,
            onChanged: (v) => dragged = v,
            onTyped: (v) => typed = v,
          ),
        ),
      ),
    );
    await tester.tap(find.text('10°'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1');
    await tester.tap(
      find.text(lookupAppLocalizations(const Locale('ja')).commonOk),
    );
    await tester.pumpAndSettle();
    expect(typed, 1);
    expect(dragged, isNull);
  });
}
