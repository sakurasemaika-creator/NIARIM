import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'typing_aware_shortcuts.dart';

/// モニター操作の「戻る」：マウスの戻るボタンとEscキー。
///
/// - マウスの戻るボタン（サイドボタン）はどの画面でも前の画面へ戻る。
///   ダイアログが開いていればまずそれを閉じる（[onBack]側の判断）。
/// - Escは[canEscapeBack]がtrueの画面でだけ戻る。キャンバス・
///   タイムライン・ホーム・広場のようにEscへ別の意味（選択解除・
///   検索を閉じる等）を持たせている画面と、文字入力中は効かせない。
///
/// Escはフォーカス経由で受ける（画面側のEsc処理を先に効かせるため）。
/// 何にもフォーカスが無いとき（起動直後・入力欄を閉じた後等）は
/// この包み自身がフォーカスを持ち、Escを受け取れるようにする。
class PointerBackAndEscape extends StatefulWidget {
  const PointerBackAndEscape({
    super.key,
    required this.canEscapeBack,
    required this.onBack,
    this.routeListenable,
    required this.child,
  });

  /// いまEscで戻ってよいか（画面・ダイアログの状態で決める）。
  final bool Function() canEscapeBack;

  /// 前の画面へ戻る（戻れなければ何もしないこと）。
  final VoidCallback onBack;

  /// 画面が変わったことを知らせるもの（ルーター）。変わった先が
  /// Escで戻れる画面なら、フォーカスが無いときに確保し直す。
  final Listenable? routeListenable;

  final Widget child;

  @override
  State<PointerBackAndEscape> createState() => _PointerBackAndEscapeState();
}

class _PointerBackAndEscapeState extends State<PointerBackAndEscape> {
  final _focusNode = FocusNode(skipTraversal: true);

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_reclaimFocus);
    widget.routeListenable?.addListener(_reclaimFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reclaimFocus());
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_reclaimFocus);
    widget.routeListenable?.removeListener(_reclaimFocus);
    _focusNode.dispose();
    super.dispose();
  }

  // フォーカスが範囲そのものへ落ちたら（何も選ばれていない状態）、
  // Escを受け取れるようこの包みへ戻す。入力欄・ボタン等が持っている
  // 間は触らない。
  void _reclaimFocus() {
    final primary = FocusManager.instance.primaryFocus;
    if (primary != null && primary is! FocusScopeNode) return;
    if (!widget.canEscapeBack()) return;
    scheduleMicrotask(() {
      if (!mounted) return;
      final current = FocusManager.instance.primaryFocus;
      if ((current == null || current is FocusScopeNode) &&
          widget.canEscapeBack()) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        if (event.kind == PointerDeviceKind.mouse &&
            event.buttons & kBackMouseButton != 0) {
          widget.onBack();
        }
      },
      child: Focus(
        focusNode: _focusNode,
        skipTraversal: true,
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent ||
              event.logicalKey != LogicalKeyboardKey.escape ||
              TypingAwareShortcuts.isTyping ||
              !widget.canEscapeBack()) {
            return KeyEventResult.ignored;
          }
          widget.onBack();
          return KeyEventResult.handled;
        },
        child: widget.child,
      ),
    );
  }
}
