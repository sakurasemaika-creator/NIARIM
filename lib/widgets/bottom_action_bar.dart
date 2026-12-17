import 'package:flutter/material.dart';

import 'pc_density.dart';
import 'responsive.dart';

/// 設定を並べて最後に1つの操作で決める画面（書き出し・設定の引き継ぎ・
/// 新規プロジェクト）の、画面の下の段（`Scaffold.bottomNavigationBar`）。
///
/// 決める操作を本文のスクロールの外に置くので、どこまで読んでいても押せる。
/// 浮かぶ知らせ（SnackBar）はScaffoldがこの段の上へ浮かべるので、知らせが
/// 出ている間も押せる（本文の最後に置いていた頃は知らせが重なった）。
/// 広い画面では本文と同じ幅（[desktopCenteredMaxWidth]、1440px以上で
/// 880px）に収める。本文の上限が違う画面は[maxWidth]で揃える。
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({
    super.key,
    required this.child,
    this.bottomPadding = 8,
    this.maxWidth,
  });

  /// 本文と揃える最大幅。nullなら[desktopCenteredMaxWidth]。
  final double? maxWidth;

  /// 段に置く操作（ボタン1つか、ボタンを並べた`Wrap`）。
  final Widget child;

  /// 下端の余白。既定は8px。書き出し画面だけ24pxにする（1280×1000で
  /// 「書き出し開始」ボタンが画面の下端に接して見えたため）。引き継ぎ・
  /// 新規プロジェクトは従来の8pxのまま（横向きの短い画面で一覧の項目が
  /// 隠れるため、そちらは変えない）。
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // PC幅では段の上下・左右の余白を詰める（スマホは従来の16/8px）。
    // 下端の余白は画面ごとの指定（bottomPadding）を尊重し、PCでは
    // その半分まで詰める（書き出しの24px→12px）。
    final pc = isPcDensityContext(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Align(
          heightFactor: 1,
          child: SizedBox(
            width: maxWidth ?? desktopCenteredMaxWidth(context),
            child: Padding(
              // システムの下端の余白は外側のSafeAreaが足す。
              padding: pc
                  ? EdgeInsets.fromLTRB(10, 5, 10, bottomPadding / 2)
                  : EdgeInsets.fromLTRB(16, 8, 16, bottomPadding),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
