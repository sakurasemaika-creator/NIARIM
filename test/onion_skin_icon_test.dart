// オニオンスキンの印は、スライダー調整（Icons.tune）でもレイヤー
// （Icons.layers_outlined）でもなく、前後のコマを半透明で重ねた
// 描いたアイコン（OnionSkinIcon）で示す（2026-12-16）。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/widgets/onion_skin_icon.dart';
import 'package:niarim/widgets/pc_workspace.dart';

void main() {
  testWidgets('the onion skin icon paints at the asked size and colour', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: OnionSkinIcon(size: 18, color: Colors.red)),
      ),
    );
    final icon = find.byType(OnionSkinIcon);
    expect(icon, findsOneWidget);
    expect(tester.getSize(icon), const Size(18, 18));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a PC tool button can carry the drawn icon', (tester) async {
    var pressed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PcToolButton(
            iconBuilder: (color) => OnionSkinIcon(size: 18, color: color),
            tooltip: 'オニオンスキン',
            onPressed: () => pressed++,
          ),
        ),
      ),
    );
    expect(find.byType(OnionSkinIcon), findsOneWidget);
    await tester.tap(find.byType(PcToolButton));
    expect(pressed, 1);
    expect(tester.takeException(), isNull);
  });
}
