import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/widgets/checked_menu_item.dart';
import 'package:niarim/widgets/grouped_sheet.dart';
import 'package:niarim/widgets/pc_density.dart';
import 'package:niarim/widgets/pc_layout.dart';
import 'package:niarim/widgets/pc_workspace.dart';
import 'package:niarim/widgets/rotation_reset_icon.dart';

/// PC密度（所有者の依頼、2026-12-17）：スマホ基準（48px・14px・24px）を
/// PCへ持ち込まず、CLIP STUDIO PAINT級に詰める。数値の前提を固定する。
void main() {
  test('PC密度トークンはスマホ基準より小さい', () {
    expect(PcDensity.controlExtent, 24);
    expect(PcDensity.fontBody, 12);
    expect(PcDensity.fontSmall, 11);
    expect(PcDensity.iconSize, 16);
    expect(PcCommandBar.height, 28);
    expect(PcDockColumn.headerHeight, 22);
    expect(PcDockColumn.splitterHeight, 5);
    expect(PcDockColumn.foldedWidth, 34);
    expect(PcStatusBar.height, 18);
    expect(PcDensity.appBarHeight, 34);
    expect(PcDensity.listTileHeight, 28);
    expect(PcDensity.buttonHeight, 32);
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
    // 見出し書体の字が上下に見切れない高さ（32px）がそのまま出る
    // （visualDensity compactで8px引かれないこと）。
    expect(tester.getSize(find.byType(FilledButton)).height, 32);
    expect(tester.getSize(find.byType(ListTile)).height, lessThanOrEqualTo(28));
    expect(
      tester.getSize(find.byType(IconButton)).height,
      lessThanOrEqualTo(24),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('PCレールの幅は92px', (tester) async {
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
    expect(width, 92);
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

  // 設定系の共有行（SheetRow）は明示の行高を持つのでテーマだけでは
  // 詰まらなかった。PC幅では34px、スマホ幅では従来の56pxのまま。
  testWidgets('SheetRowはPC幅で34px・スマホ幅で56px', (tester) async {
    Future<double> rowHeight(double width) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GroupedSheet(
              children: [
                SheetRow(
                  key: const Key('sheetRow'),
                  icon: Icons.settings,
                  title: '項目',
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      );
      return tester.getSize(find.byKey(const Key('sheetRow'))).height;
    }

    expect(await rowHeight(1280), 34);
    expect(await rowHeight(360), 56);
    expect(tester.takeException(), isNull);
  });

  // ポップアップメニューの項目は既定48pxでテーマでは変えられない。
  // 共通部品はPCで30px、スマホで48pxのまま。
  testWidgets('checkedMenuItemの高さはPCで30px・スマホで48px', (tester) async {
    Future<double> itemHeight(double width) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.reset);
      late double height;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              height = checkedMenuItem<String>(
                context,
                value: 'a',
                checked: true,
                label: '項目',
              ).height;
              return const SizedBox();
            },
          ),
        ),
      );
      return height;
    }

    expect(await itemHeight(1280), 30);
    expect(await itemHeight(360), 48);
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
