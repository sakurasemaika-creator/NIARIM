import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/home/widgets/project_list_widget.dart';

import 'helpers/color_channels.dart';
import 'helpers/home_keyboard_harness.dart';

/// ホームの浮かぶボタン（「一番上へ」・＋）にTabで来たとき、はっきり見える
/// フォーカスの印（ボタンの外側の輪）を出す。以前は塗りが少し暗くなる
/// だけ（約1.15:1）で、どこにフォーカスがあるか分からなかった。輪の色は
/// テーマの色（地の上の文字の色）。
///
/// PC幅では浮かぶボタンは「一番上へ」だけで、追加はヘッダーのボタンに置く。
/// 「一番上へ」の輪と、ヘッダーの追加ボタンにTabで来られることを確かめる。
void main() {
  // 暗いテーマ（地も塗りも暗い・明るい文字）でも同じく見える。
  final dark = jsonEncode({
    'id': 'default_dark',
    'name': 'Dark',
    'accentColor': 0xFFFF5C7A,
    'textColor': 0xFFF5F1F0,
    'buttonTextColor': 0xFFFFFFFF,
    'menuTextColor': 0xFFF5F1F0,
    'selectionTextColor': 0xFFFFFFFF,
    'panelBgColor': 0xFF17161C,
    'menuBgColor': 0xFF201F27,
    'selectionColor': 0xFFFF5C7A,
    'updateMarkColor': 0xFFFFB020,
    'isFavorite': false,
  });
  for (final (size, theme) in [
    (const Size(360, 740), null),
    (const Size(1280, 800), null),
    (const Size(360, 740), dark),
  ]) {
    testWidgets('the floating buttons show a focus ring '
        '(${size.width}${theme == null ? '' : ', dark'})', (tester) async {
      final home = await HomeKeyboardHarness.open(
        tester,
        size: size,
        works: 24,
        prefs: {'theme_current_json': ?theme},
      );
      final l10n = home.l10n;
      // 「一番上へ」は一覧を上へ戻せるときだけ出るので、一覧を一番下まで送り、
      // 一覧の最後の作品の︙にフォーカスを置いてから（そこからTabで浮かぶ
      // ボタンへ進む。一番上からTabで回ると、一覧が一番上へ戻って「一番上へ」
      // が消える）。
      final list = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(ProjectListWidget),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      list.position.jumpTo(list.position.maxScrollExtent);
      await home.settle();
      final last = home.projects.projects.firstWhere((p) => p.name == 'Work 0');
      Focus.of(
        tester.element(
          find.descendant(
            of: find.byKey(Key('collectionMenu_${last.id}')),
            matching: find.byIcon(Icons.more_vert),
          ),
        ),
      ).requestFocus();
      await home.settle();
      // PC幅で浮かぶのは「一番上へ」だけ（追加はヘッダーのボタン）。
      final fabs = {
        l10n.communityScrollToTop: find.byKey(const Key('homeScrollToTopFab')),
        if (size.width < 1024)
          l10n.commonAdd: find.byWidgetPredicate(
            (w) => w is FloatingActionButton && w.heroTag == 'home-add-project',
          ),
      };
      expect(
        find.byType(FloatingActionButton),
        findsNWidgets(fabs.length),
        reason: 'unexpected floating buttons',
      );
      // 輪を描く所：ボタンの円の上端のすぐ外側。PC密度では円（40px）が
      // 押せる所（48px）より小さく中央に置かれるので、円の上端から測る。
      Offset ringPoint(Finder fab) {
        final rect = tester.getRect(fab);
        final diameter =
            Theme.of(
              tester.element(fab),
            ).floatingActionButtonTheme.sizeConstraints?.minHeight ??
            rect.height;
        final visual = diameter < rect.height ? diameter : rect.height;
        return Offset(rect.center.dx, rect.center.dy - visual / 2 - 1.5);
      }

      final unfocused = await home.shot();
      final ring = Theme.of(
        tester.element(find.byType(HomeScreen)),
      ).colorScheme.onSurface;
      for (final MapEntry(key: name, value: fab) in fabs.entries) {
        expect(fab, findsOneWidget, reason: name);
        // その浮かぶボタンへTabで進む。
        for (var i = 0; i < 80 && !home.focusIsIn(fab); i++) {
          await home.tab();
        }
        expect(home.focusIsIn(fab), isTrue, reason: '$name is never focused');
        await home.settle();
        final focused = await home.shot();
        final before = unfocused.at(ringPoint(fab));
        final after = focused.at(ringPoint(fab));
        expect(
          contrastRatio(before, after),
          greaterThanOrEqualTo(3),
          reason: '$name: the focus changes $before to $after only',
        );
        expect(
          (after.red8 - ring.red8).abs() <= 8 &&
              (after.green8 - ring.green8).abs() <= 8 &&
              (after.blue8 - ring.blue8).abs() <= 8,
          isTrue,
          reason: '$name: the ring $after is not the theme colour $ring',
        );
        // ほかの浮かぶボタンには輪を出さない。
        for (final other in fabs.values.where((f) => f != fab)) {
          expect(
            focused.at(ringPoint(other)),
            unfocused.at(ringPoint(other)),
            reason: '$name: another button also shows a ring',
          );
        }
      }
      if (size.width >= 1024) {
        // PCの追加はヘッダーのボタンで、Tabで来られる。
        final add = find.byKey(const Key('homeAddButton'));
        expect(add, findsOneWidget);
        for (var i = 0; i < 200 && !home.focusIsIn(add); i++) {
          await home.tab();
        }
        expect(home.focusIsIn(add), isTrue, reason: 'add is never focused');
      }
      expect(tester.takeException(), isNull);
      await home.close();
    });
  }
}
