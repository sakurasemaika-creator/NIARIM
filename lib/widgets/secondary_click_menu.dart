import 'package:flutter/material.dart';

/// 一覧の行・カードを右クリック（マウスの副ボタン）したとき、その行の︙と
/// 同じメニューを開く。
///
/// 行の中の︙（`PopupMenuButton<String>`）を探し、同じ項目のメニューを押した所に
/// 出して、選んだ項目を︙と同じ処理へ渡す。︙が下から出るシートを開くボタン
/// （`Icons.more_vert`の[IconButton]）なら、そのボタンを押したのと同じにする。
/// ︙が無い（選んでいる間・選ぶ専用の画面）・押せない（保存中）ときは何もしない。
///
/// 右クリックを自分で使う行（作品の書き出したファイルの「選ぶ」）は、その行の
/// 中の処理が先に受け取るので変わらない（離したときに開くので、長く押しても
/// 両方は動かない）。
///
/// ︙が下から出るシートを開く行は、[openMenuAt]で同じ項目のメニューを押した
/// 所に出す（シートは画面の下から出るので、上の方の行では押した所から離れる）。
///
/// ︙が`IconButton`ではなく`GestureDetector`＋`Icons.more_vert`の行
/// （レイヤーパネル等）も、その︙を押したのと同じにする。行全体を包む
/// 外側の`GestureDetector`ではなく、︙に一番近い内側のものを選ぶ。
class SecondaryClickMenu extends StatelessWidget {
  const SecondaryClickMenu({
    super.key,
    required this.child,
    this.openMenuAt,
    this.onNoMenu,
  });

  final Widget child;

  /// 右クリックで、︙と同じ項目のメニューを押した所（画面の座標）に出す。
  /// nullなら行の中の︙を探して開く。
  final void Function(Offset globalPosition)? openMenuAt;

  /// 行の中に︙が無い（選択モード等）ときに右クリックで呼ぶもの。
  /// 長押しと同じ動作（選択の開始・編集シート等）を渡す。
  final VoidCallback? onNoMenu;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onSecondaryTapUp: (details) {
        final open = openMenuAt;
        if (open != null) {
          open(details.globalPosition);
        } else if (!openAt(context, details.globalPosition)) {
          onNoMenu?.call();
        }
      },
      child: child,
    );
  }

  /// [items]のメニューを[globalPosition]（画面の座標）に出し、選んだ項目を
  /// 返す（選ばずに閉じたらnull）。
  static Future<T?> showItemsAt<T>(
    BuildContext context,
    Offset globalPosition,
    List<PopupMenuEntry<T>> items, {
    T? initialValue,
  }) {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final local = overlay.globalToLocal(globalPosition);
    return showMenu<T>(
      context: context,
      // 左右の距離を同じにすると、showMenuは押した所を左上にして右へ開く
      // （画面の右半分を押すと右端を押した所に合わせて左へ開いていた。
      // 右端に近いときは画面内へ寄せられる）。
      position: RelativeRect.fromLTRB(
        local.dx,
        local.dy,
        local.dx,
        overlay.size.height - local.dy,
      ),
      items: items,
      initialValue: initialValue,
    );
  }

  /// [context]の中の︙のメニューを[globalPosition]で開く。開いたらtrue。
  static bool openAt(BuildContext context, Offset globalPosition) {
    Element? found;
    // GestureDetector方式の︙の候補。後から見つかる（より内側の）ものを
    // 優先するので、行全体のGestureDetectorではなく︙自身が選ばれる。
    GestureDetector? gestureMenu;
    void visit(Element element) {
      if (found != null) return;
      final widget = element.widget;
      if (widget is PopupMenuButton<String> ||
          (widget is IconButton &&
              widget.icon is Icon &&
              (widget.icon as Icon).icon == Icons.more_vert)) {
        found = element;
        return;
      }
      if (widget is GestureDetector &&
          widget.onTap != null &&
          _containsMoreVert(element)) {
        gestureMenu = widget;
      }
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    final element = found;
    if (element == null) {
      final onTap = gestureMenu?.onTap;
      if (onTap == null) return false;
      onTap();
      return true;
    }
    final widget = element.widget;
    if (widget is PopupMenuButton<String>) {
      if (!widget.enabled) return false;
      _showPopup(element, widget, globalPosition);
      return true;
    }
    final onPressed = (widget as IconButton).onPressed;
    if (onPressed == null) return false;
    onPressed();
    return true;
  }

  /// [element]の子孫に︙（`Icons.more_vert`）があるか。別の︙ボタン
  /// （PopupMenuButton・IconButton）の中のアイコンは数えない：そちらは
  /// 上の探索で先に見つかるため、ここへ来るのはそれらが無い行だけ。
  static bool _containsMoreVert(Element element) {
    var found = false;
    void visit(Element child) {
      if (found) return;
      final widget = child.widget;
      if (widget is Icon && widget.icon == Icons.more_vert) {
        found = true;
        return;
      }
      child.visitChildren(visit);
    }

    element.visitChildren(visit);
    return found;
  }

  static Future<void> _showPopup(
    BuildContext context,
    PopupMenuButton<String> button,
    Offset globalPosition,
  ) async {
    final entries = button.itemBuilder(context);
    if (entries.isEmpty) return;
    final result = await showItemsAt<String>(
      context,
      globalPosition,
      entries,
      initialValue: button.initialValue,
    );
    if (!context.mounted) return;
    if (result == null) {
      button.onCanceled?.call();
    } else {
      button.onSelected?.call(result);
    }
  }
}
