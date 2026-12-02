import 'package:flutter/material.dart';

/// 設定を並べて最後に1つの操作で決める画面（書き出し・設定の引き継ぎ・
/// 新規プロジェクト）の、画面の下の段（`Scaffold.bottomNavigationBar`）。
///
/// 決める操作を本文のスクロールの外に置くので、どこまで読んでいても押せる。
/// 浮かぶ知らせ（SnackBar）はScaffoldがこの段の上へ浮かべるので、知らせが
/// 出ている間も押せる（本文の最後に置いていた頃は知らせが重なった）。
/// 広い画面では本文と同じ720pxの幅に収める。
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.child});

  /// 段に置く操作（ボタン1つか、ボタンを並べた`Wrap`）。
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
            width: 720,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
