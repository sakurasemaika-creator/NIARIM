import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'menu_surface.dart';

/// 浮かぶパネルの幅。[base]はスマホ（幅360px・文字1倍）での幅で、そこでは
/// そのまま。文字を大きくした分（文字2倍で2倍）と、画面が360pxより広い分の
/// 4分の1（最大120px）のうち大きい方まで広げ、画面の左右に16pxずつ残す
/// （以前はタブレットでも文字2倍でも280pxのままで、レイヤー・ブラシ・
/// スタンプの名前が「…」で切れた）。
double floatingPanelWidth(BuildContext context, double base) {
  final screen = MediaQuery.sizeOf(context).width;
  final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
  final forText = base * scale;
  final forRoom = base + ((screen - 360) / 4).clamp(0.0, 120.0);
  final desired = math.max(forText, forRoom);
  return math.min(desired, math.max(base, screen - 32));
}

/// パネルがPC/DeXモードの作業画面のドックに入っていることを伝える。
/// ドックのペインは自分で見出し・閉じるボタンを持つので、パネルは
/// スマホ用の浮かぶカード・閉じるボタン・固定の大きさをやめて、ペインを
/// いっぱいに使う（[PanelSurface]・`PanelCenterCloseBar`が読む）。
class DockedPanelScope extends InheritedWidget {
  const DockedPanelScope({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DockedPanelScope>() != null;

  @override
  bool updateShouldNotify(DockedPanelScope oldWidget) => false;
}

/// Shared control sizing for canvas palettes:
/// - Docked PC/DeX panels use a 36px pointer/stylus target to fit more controls.
/// - Floating phone panels retain the 48px touch target.
/// Keep the distinction here so every asset and tool panel follows one scale.
double dockedControlExtent(
  BuildContext context, {
  double desktop = 36,
  double touch = 48,
}) => DockedPanelScope.of(context) ? desktop : touch;

/// Matching square constraints for an icon button in a canvas panel.
/// Do not pass these to `PopupMenuButton.constraints`: that parameter
/// constrains the opened menu's width, not the button, so the menu would
/// be squeezed to the button's 36/48px width.
BoxConstraints dockedControlConstraints(
  BuildContext context, {
  double desktop = 36,
  double touch = 48,
}) {
  final extent = dockedControlExtent(context, desktop: desktop, touch: touch);
  return BoxConstraints.tightFor(width: extent, height: extent);
}

/// ツールのパネルの下地。スマホでは[width]×[height]の浮かぶカード、
/// PC/DeXモードのドックではペインいっぱいの平らな面になる。
///
/// [height]を持つパネル（一覧を`Expanded`で伸ばす作り）はペインの高さに
/// 合わせて並べ、持たないパネル（中身の高さで決まる作り）はペインより
/// 高いときだけスクロールする。浮かぶカードにも影は付けない（明るい
/// テーマで影が黒い縁取りのように見えた）。
class PanelSurface extends StatelessWidget {
  const PanelSurface({
    super.key,
    required this.width,
    this.height,
    this.maxHeight,
    this.elevation = 0,
    this.surfaceTintColor,
    this.color,
    this.borderRadius,
    this.selfScrolling = false,
    this.embedded = false,
    required this.child,
  });

  final double width;
  final double? height;
  final double? maxHeight;
  final double elevation;
  final Color? surfaceTintColor;

  /// 浮かぶときの面の色と角（指定するとカードではなく[Material]で描く）。
  final Color? color;
  final BorderRadius? borderRadius;

  /// 中身が自分でスクロールする（ドックではペインの高さをそのまま渡す）。
  final bool selfScrolling;

  /// Already hosted inside another PanelSurface; do not draw a second card.
  final bool embedded;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (embedded) {
      return height == null ? child : SizedBox(height: height, child: child);
    }
    if (DockedPanelScope.of(context)) {
      // An unframed Material belongs to the PC dock content itself. It keeps
      // ListTile ink and selected backgrounds above the outer dock decoration
      // instead of being obscured, without introducing another card/window.
      final theme = Theme.of(context);
      // ドックの面は用紙の色（colorScheme.surface）。テーマのタブの色は上部バー
      // （メニューの背景色）に合わせてあるので、ドックの中のタブの選んでいない
      // 名前は本文の文字色から作る。
      return Theme(
        data: theme.copyWith(
          // Desktop painting palettes are cursor/stylus-first: use the compact
          // control rhythm found in desktop art apps, without changing the
          // phone's touch targets outside this dock.
          visualDensity: VisualDensity.compact,
          listTileTheme: theme.listTileTheme.copyWith(
            dense: true,
            visualDensity: VisualDensity.compact,
            minVerticalPadding: 2,
          ),
          tabBarTheme: theme.tabBarTheme.copyWith(
            unselectedLabelColor: theme.colorScheme.onSurface.withValues(
              alpha: 0.6,
            ),
          ),
        ),
        child: Material(
          color: theme.colorScheme.surface,
          child: height != null || selfScrolling
              ? SizedBox.expand(child: child)
              : SingleChildScrollView(child: child),
        ),
      );
    }
    final sized = ConstrainedBox(
      constraints: BoxConstraints.tightFor(
        width: floatingPanelWidth(context, width),
        height: height,
      ).copyWith(maxHeight: height ?? maxHeight),
      child: child,
    );
    if (color != null || borderRadius != null) {
      return Material(
        elevation: elevation,
        borderRadius: borderRadius,
        color: color,
        child: sized,
      );
    }
    // 浮かぶカードの下地はメニューの背景色（cardTheme）なので、中身は
    // ダイアログ・シートと同じメニューの面のテーマで描く（本文の文字色の
    // ままだと、メニューを暗く・本文の文字を暗くしたテーマで読めなかった）。
    return Card(
      elevation: elevation,
      surfaceTintColor: surfaceTintColor,
      child: MenuSurface(child: sized),
    );
  }
}
