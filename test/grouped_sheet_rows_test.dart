import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/config/font_fallback.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/grouped_sheet.dart';

import 'helpers/load_app_fonts.dart';

/// 面（GroupedSheet）の行の寸法：区切りの線の始まり、矢印・スイッチの置き方、
/// 面の中のListTileの書式（2026-12-02の1px単位の見直し）。
void main() {
  Future<void> pump(
    WidgetTester tester, {
    required double width,
    required double scale,
    required Widget sheet,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 800);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await loadAppFonts(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeService().themeDataFor(const Locale('fr')),
        locale: const Locale('fr'),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: sheet,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<double> dividerStarts(WidgetTester tester) => [
    for (final divider in tester.widgetList<Divider>(find.byType(Divider)))
      divider.indent!,
  ];

  testWidgets('the rule starts where the row name starts', (tester) async {
    Widget sheet() => GroupedSheet(
      children: [
        SheetRow(icon: Icons.settings, title: 'Général', onTap: () {}),
        SheetRow(icon: Icons.speed, title: 'Performances', onTap: () {}),
      ],
    );
    await pump(tester, width: 360, scale: 1, sheet: sheet());
    expect(dividerStarts(tester), [56]);
    expect(find.byIcon(Icons.speed), findsOneWidget);

    // 狭い幅・大きな文字では印を外し、線も行の余白から引く。
    await pump(tester, width: 320, scale: 2, sheet: sheet());
    expect(find.byIcon(Icons.speed), findsNothing);
    expect(dividerStarts(tester), [GroupedSheet.rowInset]);
  });

  testWidgets('a long word keeps whole by giving up the chevron', (
    tester,
  ) async {
    await pump(
      tester,
      width: 320,
      scale: 2,
      sheet: GroupedSheet(
        children: [
          SheetRow(icon: Icons.settings, title: 'Général', onTap: () {}),
          SheetRow(icon: Icons.speed, title: 'Performances', onTap: () {}),
        ],
      ),
    );
    // 「Général」は矢印の横に入り、「Performances」は入らないので矢印を外す。
    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
    // 1行（15px×2倍×行間1.4＝42px）で描かれ、語の途中で2行に折れない。
    expect(tester.getSize(find.text('Performances')).height, lessThan(60));
  });

  testWidgets('the switch goes under the name when a word needs the room', (
    tester,
  ) async {
    Widget sheet() => GroupedSheet(
      children: [
        SheetSwitchRow(
          tileKey: const Key('push'),
          title: 'Notifications push sur cet appareil',
          subtitle: 'Recevez les mises à jour de la place.',
          value: true,
          onChanged: (_) {},
        ),
      ],
    );
    await pump(tester, width: 360, scale: 1, sheet: sheet());
    expect(find.byType(SwitchListTile), findsOneWidget);
    expect(find.byKey(const Key('push')), findsOneWidget);

    await pump(tester, width: 320, scale: 2, sheet: sheet());
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.byKey(const Key('push')), findsOneWidget);
    final title = tester.getRect(
      find.text('Notifications push sur cet appareil'),
    );
    final toggle = tester.getRect(find.byType(Switch));
    expect(toggle.top, greaterThanOrEqualTo(title.bottom));
    // 行のどこを押しても切り替わり、キーボードは行の1か所にだけ止まる。
    expect(
      find.descendant(
        of: find.byKey(const Key('push')),
        matching: find.byType(ExcludeFocus),
      ),
      findsWidgets,
    );
  });

  testWidgets('list tiles in a sheet get line height and the row insets', (
    tester,
  ) async {
    await pump(
      tester,
      width: 360,
      scale: 1,
      sheet: GroupedSheet(
        children: [
          SwitchListTile(
            title: const Text('Record the making-of for this project'),
            subtitle: const Text('Off by default.'),
            value: false,
            onChanged: (_) {},
          ),
        ],
      ),
    );
    final context = tester.element(find.text('Off by default.'));
    final tile = ListTileTheme.of(context);
    expect(tile.titleTextStyle!.fontSize, 14);
    expect(tile.titleTextStyle!.height, kHeadingLineHeight);
    expect(tile.subtitleTextStyle!.fontSize, 13);
    expect(tile.subtitleTextStyle!.height, 1.45);
    final sheet = tester.getRect(find.byType(Material).at(1));
    final toggle = tester.getRect(find.byType(Switch));
    // スイッチの右端は面の行の余白（16px）の位置（以前は24px）。
    expect(sheet.right - toggle.right, lessThanOrEqualTo(16.5));
  });
}
