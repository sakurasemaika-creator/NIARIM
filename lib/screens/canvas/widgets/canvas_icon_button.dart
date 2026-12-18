import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/accent_text_theme.dart';
import '../../../services/theme_service.dart';
import '../../../utils/color_contrast.dart';
import '../../../widgets/pc_workspace.dart';

/// Visual-size control for the main canvas toolbar. Phone targets remain
/// 44dp; the PC's vertical rail uses 40dp down to 32dp as room requires.
/// Only the glyph scales with the icon preference, not the target itself.
class CanvasToolbarMetrics extends InheritedWidget {
  const CanvasToolbarMetrics({
    super.key,
    required this.iconScale,
    this.targetSize = 48,
    this.targetWidth,
    required super.child,
  });

  final double iconScale;

  /// Optional horizontal target for wide desktop rails. [targetSize] remains
  /// the vertical pitch so desktop targets can stay short without shrinking
  /// the usable pointer area across the rail.
  final double targetSize;
  final double? targetWidth;

  static CanvasToolbarMetrics? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CanvasToolbarMetrics>();

  @override
  bool updateShouldNotify(CanvasToolbarMetrics oldWidget) =>
      iconScale != oldWidget.iconScale ||
      targetSize != oldWidget.targetSize ||
      targetWidth != oldWidget.targetWidth;
}

/// キャンバスモード内の常設ボタン共通スタイル：
/// 背景は一切持たせず、キャンバス上にアイコンだけが浮かんでいる状態にした
/// うえで、そのアイコンの形にぴったり沿う縁取りを付ける。
/// IconButtonのデフォルト背景・円形ボーダーのようにアイコンの周囲を
/// 大きな円で囲う方式は、マークの形に沿わず視認性が悪い。
///
/// 縁取りは、アイコンを縁取り色で8方向へわずかにずらして重ねる。
/// アイコン本体はユーザー設定のテーマ色のままとし、縁取りは現在の
/// ColorScheme.surface / onSurface のうち本体との明暗差が大きい色を使う。
/// 白や黒への固定はせず、背景なしのデザインも維持する。
class CanvasIconButton extends StatelessWidget {
  final IconData? icon;
  // Material Iconsに適切なグリフがないツール（消しゴム等）や、
  // モード切替のように複数グリフを1つのボタンとして見せたい箇所向け。
  // 指定時は[icon]より優先される。
  final Widget Function(Color color)? iconBuilder;
  // Composite icons can paint an outline on each glyph at its exact position.
  // Unlike displaced FittedBox copies, shadows stay aligned after scaling.
  final Widget Function(Color foreground, Color outline)? outlinedIconBuilder;
  final double? iconWidth;
  final VoidCallback? onPressed;
  final String tooltip;
  final bool selected;
  final double iconSize;

  /// アイコンの周りの余白。押せる範囲はアイコン＋この余白の四方。
  final double padding;

  /// 上下だけ別の余白にするとき（横は[padding]のまま）。nullなら[padding]。
  final double? verticalPadding;

  /// 長押しでツールチップを出すかどうか。
  final bool longPressTooltip;
  final VoidCallback? onTooltipLongPress;

  const CanvasIconButton({
    super.key,
    this.icon,
    this.iconBuilder,
    this.outlinedIconBuilder,
    this.iconWidth,
    required this.onPressed,
    required this.tooltip,
    this.selected = false,
    this.iconSize = 20,
    this.padding = 6,
    this.verticalPadding,
    this.longPressTooltip = true,
    this.onTooltipLongPress,
  }) : assert(
         icon != null || iconBuilder != null || outlinedIconBuilder != null,
         'iconかiconBuilderのどちらかを指定してください',
       );

  /// 縁取りを作るための8方向のずらし量（上下左右＋斜め、1px）。
  static const _offsets = [
    Offset(-1, -1),
    Offset(0, -1),
    Offset(1, -1),
    Offset(-1, 0),
    Offset(1, 0),
    Offset(-1, 1),
    Offset(0, 1),
    Offset(1, 1),
  ];

  /// [color]の1px縁取り（文字やアイコンの`shadows`に渡す）。キャンバスの
  /// 上へ背景なしで浮かべる文字・アイコンを、絵柄に関係なく読めるようにする。
  static List<Shadow> outlineShadows(Color color) => [
    for (final o in _offsets) Shadow(color: color, offset: o, blurRadius: 0),
  ];

  /// Readable on either light or dark artwork: draw an opaque outline
  /// chosen from the currently selected theme (never a hard-coded UI color).
  /// The foreground itself remains exactly the user-configured theme color.
  static Color outlineColor(Color foreground, ColorScheme scheme) {
    final surface = scheme.surface;
    final ink = scheme.onSurface;
    return contrastRatio(foreground, surface) >= contrastRatio(foreground, ink)
        ? surface
        : ink;
  }

  /// Shared by free-floating text, indicators and handles as well as icons.
  static List<Shadow> foregroundShadows(Color foreground, ColorScheme scheme) =>
      outlineShadows(outlineColor(foreground, scheme));

  /// Ordinary action buttons sit on a known theme background, unlike the
  /// tools floating over arbitrary canvas artwork. A permanent 1px dark
  /// outline visually turns small Kuramubon accent labels burgundy even
  /// though their actual fill is the chosen pink. Keep the true accent
  /// appearance when it is already distinguishable; use the same theme-
  /// derived outline only if the chosen colors nearly merge.
  ///
  /// This does not change the button's foreground or the saved theme colors.
  static List<Shadow>? actionShadows(
    Color foreground,
    Color background,
    ColorScheme scheme,
  ) {
    if (contrastRatio(foreground, background) >= 2.5) return null;
    return foregroundShadows(foreground, scheme);
  }

  /// アイコン本体＋縁取りを描く。
  Widget _renderIcon(Color iconColor, Color outlineColor) {
    if (outlinedIconBuilder != null) {
      return outlinedIconBuilder!(iconColor, outlineColor);
    }
    if (iconBuilder != null) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          for (final o in _offsets)
            Positioned(
              left: o.dx,
              top: o.dy,
              child: iconBuilder!(outlineColor),
            ),
          iconBuilder!(iconColor),
        ],
      );
    }
    return Icon(
      icon,
      size: iconSize,
      color: iconColor,
      shadows: outlineShadows(outlineColor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Subscribe so changing the appearance preset repaints the outline.
    context.watch<ThemeService>();
    // PC/DeXモードのツールパレットはパネルの面の上なので、選択中は
    // 背景の上の差し色（案A）の文字・アイコン色と淡い下地で示す。
    final inPalette = PcPaletteScope.of(context);
    final activeColor = selected
        ? (inPalette ? AccentTextTheme.of(context) : scheme.primary)
        : scheme.onSurface;
    final outline = outlineColor(activeColor, scheme);
    // 押せないとき（取り消す物が無い取り消し等）は、印を縁取りの色へ6割
    // 寄せた不透明な色で描く（以前は押せるときと同じ濃さで、何も起きない
    // ボタンが押せるように見えた）。半透明にすると縁取りが印の中に透けて
    // 濁るので、不透明な中間の色にする。
    final enabled = onPressed != null || onTooltipLongPress != null;
    final iconColor = enabled
        ? activeColor
        : Color.lerp(activeColor, outline, 0.6)!;
    final toolbarMetrics = CanvasToolbarMetrics.maybeOf(context);
    final toolbarTarget = toolbarMetrics?.targetSize;
    final toolbarTargetWidth = toolbarMetrics?.targetWidth ?? toolbarTarget;
    final icon = _renderIcon(iconColor, outline);
    final insets = EdgeInsets.symmetric(
      horizontal: padding,
      vertical: verticalPadding ?? padding,
    );
    final buttonChild = toolbarMetrics == null
        ? Padding(
            padding: insets,
            child: SizedBox(
              width: iconWidth ?? iconSize,
              height: iconSize,
              child: icon,
            ),
          )
        : SizedBox(
            width: toolbarTargetWidth,
            height: toolbarTarget,
            child: Center(
              child: Transform.scale(
                scale: toolbarMetrics.iconScale,
                child: Padding(
                  padding: insets,
                  child: SizedBox(
                    width: iconWidth ?? iconSize,
                    height: iconSize,
                    child: icon,
                  ),
                ),
              ),
            ),
          );
    // 長押しで開く物があるときは、ボタン自身が長押し（マウスでも効く）と
    // 右クリックで開く。吹き出しの長押しはタッチ・ペンでしか起きず、マウスでは
    // 開けなかった（早替えツールの編集）。
    final longPress = onTooltipLongPress;
    final button = Tooltip(
      message: tooltip,
      // 説明の出し方はテーマに任せる（スマホ版は長押し、PC版はホバー。
      // pc_density.dartのPcHoverTooltipScope／pcDensityTheme）。
      // 長押しで開く物がある・外側が長押しを持つボタンだけmanualにして、
      // 長押しをそちらへ明け渡す（ホバーでは説明が出る）。
      triggerMode: longPressTooltip && longPress == null
          ? null
          : TooltipTriggerMode.manual,
      // 押した波紋・重ねた色はボタンの形（正方形のボタンは円、横長のボタンは
      // 角の丸い長方形）の中に描く。以前は円の半径（24）より5px大きく広がる
      // 波紋を、ツールバーの面（高さ48px）が上下で切り、キャンバスの紙の上に
      // 四角い形で出ていた（ツールバーが一覧の面に描くようになってから）。
      child: InkResponse(
        onTap: onPressed,
        onLongPress: longPress,
        onSecondaryTap: longPress,
        containedInkWell: true,
        customBorder: const StadiumBorder(),
        // Tabキーで移動したときのフォーカスは、テーマ既定の薄い塗りでは
        // 紙の上では見えなかったため、差し色の濃い塗りにする。
        focusColor: scheme.primary.withValues(alpha: 0.25),
        child: buttonChild,
      ),
    );
    if (!inPalette || !selected) return button;
    final colors = PcWorkspaceColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.selectedOn(colors.pane),
        borderRadius: BorderRadius.circular(6),
      ),
      child: button,
    );
  }
}
