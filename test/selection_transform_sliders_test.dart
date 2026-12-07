import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/selection_transform_sliders.dart';

/// 選択ツールの変形スライダー（位置・倍率・角度）の切り分けテスト。
/// Linux での報告は「スライダーが反応しない」だが、コード上の原因は
/// 特定できず、Xvfb の合成入力による環境要因の可能性が高い。
/// ウィジェット自体がドラッグ・±ボタン・確定コールバックに反応する
/// ことをここで見張り、環境要因と切り分ける。
void main() {
  Future<void> pumpSliders(
    WidgetTester tester, {
    required void Function({
      double? moveX,
      double? moveY,
      double? scale,
      double? rotateDeg,
    })
    onChanged,
    required VoidCallback onCommit,
    double moveX = 0,
    double moveY = 0,
    double scale = 1.0,
    double rotateDeg = 0,
  }) async {
    // 4行が SingleChildScrollView の maxHeight（画面の1/3）に収まるよう、
    // 高めの画面で出す。
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SelectionTransformSliders(
            moveX: moveX,
            moveY: moveY,
            scale: scale,
            rotateDeg: rotateDeg,
            onChanged: onChanged,
            onCommit: onCommit,
            maxMove: 200,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('＋ボタンで横の移動量が増える', (tester) async {
    final seen = <String, double>{};
    var commits = 0;
    await pumpSliders(
      tester,
      onChanged: ({moveX, moveY, scale, rotateDeg}) {
        if (moveX != null) seen['moveX'] = moveX;
        if (moveY != null) seen['moveY'] = moveY;
        if (scale != null) seen['scale'] = scale;
        if (rotateDeg != null) seen['rotateDeg'] = rotateDeg;
      },
      onCommit: () => commits++,
    );
    // 1行目（横の移動量）の＋ボタン。
    await tester.tap(find.byIcon(Icons.add_circle_outline).first);
    await tester.pump();
    expect(seen['moveX'], 1);
    expect(commits, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('スライダーのドラッグで値が変わり、離すと確定する', (tester) async {
    final seen = <String, double>{};
    var commits = 0;
    await pumpSliders(
      tester,
      onChanged: ({moveX, moveY, scale, rotateDeg}) {
        if (moveX != null) seen['moveX'] = moveX;
        if (moveY != null) seen['moveY'] = moveY;
        if (scale != null) seen['scale'] = scale;
        if (rotateDeg != null) seen['rotateDeg'] = rotateDeg;
      },
      onCommit: () => commits++,
    );
    expect(find.byType(Slider), findsNWidgets(4));
    await tester.drag(find.byType(Slider).first, const Offset(60, 0));
    await tester.pump();
    expect(seen.containsKey('moveX'), isTrue);
    expect(seen['moveX'], greaterThan(0));
    expect(commits, greaterThanOrEqualTo(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('倍率・角度のスライダーも反応する', (tester) async {
    final seen = <String, double>{};
    await pumpSliders(
      tester,
      onChanged: ({moveX, moveY, scale, rotateDeg}) {
        if (moveX != null) seen['moveX'] = moveX;
        if (moveY != null) seen['moveY'] = moveY;
        if (scale != null) seen['scale'] = scale;
        if (rotateDeg != null) seen['rotateDeg'] = rotateDeg;
      },
      onCommit: () {},
    );
    // 3行目が倍率、4行目が角度。
    await tester.drag(find.byType(Slider).at(2), const Offset(40, 0));
    await tester.pump();
    expect(seen.containsKey('scale'), isTrue);
    await tester.drag(find.byType(Slider).at(3), const Offset(40, 0));
    await tester.pump();
    expect(seen.containsKey('rotateDeg'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('リセットボタンで4つの値が初期値に戻り、確定はしない', (tester) async {
    final seen = <String, double>{};
    var commits = 0;
    await pumpSliders(
      tester,
      moveX: 10,
      moveY: -5,
      scale: 1.5,
      rotateDeg: 30,
      onChanged: ({moveX, moveY, scale, rotateDeg}) {
        if (moveX != null) seen['moveX'] = moveX;
        if (moveY != null) seen['moveY'] = moveY;
        if (scale != null) seen['scale'] = scale;
        if (rotateDeg != null) seen['rotateDeg'] = rotateDeg;
      },
      onCommit: () => commits++,
    );
    // リセットは未確定の調整だけを初期値へ戻す。実画素への確定はしない。
    await tester.tap(find.text('リセット'));
    await tester.pump();
    expect(seen['moveX'], 0);
    expect(seen['moveY'], 0);
    expect(seen['scale'], 1.0);
    expect(seen['rotateDeg'], 0);
    expect(commits, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('初期値のときリセットボタンは押せない', (tester) async {
    await pumpSliders(
      tester,
      onChanged: ({moveX, moveY, scale, rotateDeg}) {},
      onCommit: () {},
    );
    final button = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'リセット'),
    );
    expect(button.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });
}
