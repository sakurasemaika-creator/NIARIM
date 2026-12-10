import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// 戻るボタン。履歴があれば通常の戻る、無ければ（ディープリンク等で
/// 直接開いた場合）[fallbackPath] へ行く。Router が無い文脈では
/// 履歴があるときだけ出す。
class FallbackBackButton extends StatelessWidget {
  const FallbackBackButton({super.key, required this.fallbackPath});

  final String fallbackPath;

  @override
  Widget build(BuildContext context) {
    final hasPreviousRoute = ModalRoute.of(context)?.canPop ?? false;
    if (hasPreviousRoute) return const BackButton();
    final router = GoRouter.maybeOf(context);
    if (router == null) return const SizedBox.shrink();
    return BackButton(onPressed: () => router.go(fallbackPath));
  }
}
