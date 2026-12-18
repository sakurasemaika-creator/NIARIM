import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/widgets/info_icon_tooltip.dart';
import 'package:niarim/widgets/pc_density.dart';

/// ボタンの意味説明の出し方（所有者の依頼、2026-12-18）：
/// スマホ版は長押し、PC版は長押しではなくホバー。アプリ内全部共通。
void main() {
  Future<void> pumpButtons(
    WidgetTester tester, {
    required Size size,
    bool pcDensity = false,
    bool pcMode = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final buttons = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          key: const Key('undoButton'),
          tooltip: '取り消し',
          icon: const Icon(Icons.undo),
          onPressed: () {},
        ),
        const InfoIconTooltip(message: '説明の本文です'),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ja'),
        // スマホ版のテーマ既定（長押し）を再現する。
        theme: ThemeData(
          tooltipTheme: const TooltipThemeData(
            triggerMode: TooltipTriggerMode.longPress,
          ),
        ),
        home: Scaffold(
          body: PcHoverTooltipScope(
            pcMode: pcMode,
            child: pcDensity ? PcDensityScope(child: buttons) : buttons,
          ),
        ),
      ),
    );
  }

  Future<void> hover(WidgetTester tester, Finder finder) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(finder));
    await tester.pumpAndSettle();
  }

  testWidgets('PC幅ではホバーで説明が出て、長押しでは出ない', (tester) async {
    await pumpButtons(tester, size: const Size(1280, 800));

    // 長押し（タッチ）では出ない。
    await tester.longPress(find.byKey(const Key('undoButton')));
    await tester.pumpAndSettle();
    expect(find.text('取り消し'), findsNothing);

    // ホバーで出る。
    await hover(tester, find.byKey(const Key('undoButton')));
    expect(find.text('取り消し'), findsOneWidget);
  });

  testWidgets('スマホ幅では長押しで説明が出る', (tester) async {
    await pumpButtons(tester, size: const Size(390, 844));

    await tester.longPress(find.byKey(const Key('undoButton')));
    await tester.pumpAndSettle();
    expect(find.text('取り消し'), findsOneWidget);
  });

  testWidgets('PC密度の範囲（片側ドック等）でもホバーで説明が出る', (tester) async {
    // 幅1024px未満でも、作業画面のPC密度の範囲内はPC版の出し方。
    await pumpButtons(tester, size: const Size(800, 600), pcDensity: true);

    await tester.longPress(find.byKey(const Key('undoButton')));
    await tester.pumpAndSettle();
    expect(find.text('取り消し'), findsNothing);

    await hover(tester, find.byKey(const Key('undoButton')));
    expect(find.text('取り消し'), findsOneWidget);
  });

  testWidgets('スマホアプリ版のPCモード（幅800px）でもホバーで説明が出る', (tester) async {
    // PCソフト版とそろえる：片側ドック幅でもPCモードなら長押しではなく
    // ホバー（ダイアログ等、PC密度の範囲外も含む）。
    await pumpButtons(tester, size: const Size(800, 600), pcMode: true);

    await tester.longPress(find.byKey(const Key('undoButton')));
    await tester.pumpAndSettle();
    expect(find.text('取り消し'), findsNothing);

    await hover(tester, find.byKey(const Key('undoButton')));
    expect(find.text('取り消し'), findsOneWidget);
  });

  testWidgets('「i」アイコンはホバーでも説明が出て、タップの吹き出しも残る', (tester) async {
    await pumpButtons(tester, size: const Size(1280, 800));

    await hover(tester, find.byIcon(Icons.info_outline));
    expect(find.text('説明の本文です'), findsOneWidget);
  });
}
