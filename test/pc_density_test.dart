import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/widgets/pc_density.dart';
import 'package:niarim/widgets/pc_layout.dart';
import 'package:niarim/widgets/pc_workspace.dart';
import 'package:niarim/widgets/rotation_reset_icon.dart';

/// PC密度（所有者の依頼、2026-12-17）：スマホ基準（48px・14px・24px）を
/// PCへ持ち込まず、CLIP STUDIO PAINT級に詰める。数値の前提を固定する。
void main() {
  test('PC密度トークンはスマホ基準より小さい', () {
    expect(PcDensity.controlExtent, 26);
    expect(PcDensity.fontBody, 12);
    expect(PcDensity.fontSmall, 11);
    expect(PcDensity.iconSize, 16);
    expect(PcCommandBar.height, 30);
    expect(PcDockColumn.headerHeight, 24);
    expect(PcDockColumn.splitterHeight, 6);
    expect(PcDockColumn.foldedWidth, 40);
    expect(PcStatusBar.height, 20);
  });

  testWidgets('PcDensityScopeは文字・ボタン・行をPC基準にする', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PcDensityScope(
            child: Column(
              children: [
                Builder(
                  builder: (context) => Text(
                    'body',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                FilledButton(onPressed: () {}, child: const Text('ok')),
                const ListTile(title: Text('row')),
                IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
              ],
            ),
          ),
        ),
      ),
    );
    final context = tester.element(find.text('body'));
    expect(Theme.of(context).textTheme.bodyMedium?.fontSize, 12);
    expect(Theme.of(context).textTheme.titleMedium?.fontSize, 13);
    expect(Theme.of(context).iconTheme.size, 16);
    expect(
      tester.getSize(find.byType(FilledButton)).height,
      lessThanOrEqualTo(36),
    );
    expect(tester.getSize(find.byType(ListTile)).height, lessThan(48));
    expect(
      tester.getSize(find.byType(IconButton)).height,
      lessThanOrEqualTo(30),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('PCレールの幅は76px', (tester) async {
    late double width;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            width = pcNavRailWidth(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(width, 76);
  });

  // 素のテーマ（popupMenuTheme.labelTextStyleがnull）でも、PC密度
  // テーマを通したあとポップアップメニューを開いて落ちないこと。
  // 以前はnullを返す非nullプロパティに包んでいて、PopupMenuItemの
  // 強制アンラップで落ちた（ランキングのメニューで顕在化）。
  testWidgets('素のテーマでPopupMenuButtonを開いても落ちない', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PcDensityScope(
            child: PopupMenuButton<String>(
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'a', child: Text('項目')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.text('項目'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('回転リセットの印は指定サイズで描ける', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: RotationResetIcon(size: 16, color: Colors.black)),
      ),
    );
    expect(tester.getSize(find.byType(RotationResetIcon)), const Size(16, 16));
    expect(tester.takeException(), isNull);
  });
}
