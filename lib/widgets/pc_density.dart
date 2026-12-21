import 'package:flutter/material.dart';

import '../utils/runtime_platform.dart';
import 'button_label_room.dart';

/// PC版の密度トークン（所有者の依頼、2026-12-17）。
///
/// スマホ基準（押せる所48px・本文14px・アイコン24px）をそのままPCへ
/// 持ち込むと、大きな画面なのに一覧で見える情報が少なかった。基準は
/// CLIP STUDIO PAINT級の細かさ：メニュー文字12px前後、ツールアイコン
/// 16〜18pxを26px前後のピッチで並べ、行高さは文字＋数pxの余白だけに
/// する。マウス／スタイラス前提なので押せる所は26pxまで詰めるが、
/// 文字は11pxを下限にして可読性を落とさない。
///
/// ここにある数値はPCレイアウト（ドック・コマンドバー・PC幅の画面）
/// だけに使う。スマホ版の数値は各部品の従来値のまま変えない。
///
/// 2026-12-17の2回目の圧縮（所有者「まだまだ無駄な余白が多いので
/// 全体的に直して」）：文字の大きさ（12/11px）とアイコンの印（16px）は
/// 可読性の下限として据え置き、押せる所・行高・見出し・ボタン・入力欄・
/// カード等の余白だけをさらに詰めた。左端ツールレールの幅・ピッチ
/// （toolRail*）は別担当の範囲なので変えていない。
abstract final class PcDensity {
  /// 本文・項目名（スマホ14/16px）。
  static const double fontBody = 12;
  static const double fontTitle = 13;
  static const double fontSmall = 11;
  static const double fontCaption = 10;

  /// アイコンの印（スマホ24px）。
  static const double iconSize = 16;
  static const double iconSizeLarge = 18;

  /// アイコンボタンの押せる所（スマホ48px、従来のPCドック36px）。
  static const double controlExtent = 24;

  /// 上部コマンドバーの高さと、その中のボタン（従来36px・30px/18px）。
  static const double commandBarHeight = 28;
  static const double toolButtonExtent = 24;

  /// ドックのペイン見出し（従来28px）とステータスバー（従来24px）。
  static const double paneHeaderHeight = 22;
  static const double statusBarHeight = 18;

  /// ペイン／ドックの境目のつまみ（従来10px）。つかむ所は残しつつ細く。
  static const double splitterExtent = 5;

  /// 全部たたんだドック列の細い帯（従来52px）。
  static const double foldedDockWidth = 34;

  /// 文字つきボタンの高さ（スマホ48/44px）。見出し書体12pxの行高
  /// （12×1.4=16.8px）に字の上下のはみ出しと余白を足しても切れない
  /// 高さにする（28pxでは上下が見切れた。2026-12-21 Windows監査M1）。
  static const double buttonHeight = 32;
  static const double textButtonHeight = 30;

  /// 一覧の行の上下余白（スマホ12px）。
  static const double listRowVerticalPadding = 1;

  /// 画面上部のAppBar（スマホ56px・前回40px）と一覧1行の高さ
  /// （スマホ56px・前回32px）。補足つきの行は文字の高さで決まる。
  static const double appBarHeight = 34;
  static const double listTileHeight = 28;

  /// PCの縦ツールレールの幅とボタンのピッチ（従来52px・32〜40px、
  /// 前回38px・26〜30px）。印は14〜15pxまで小さくするが、押せる所は
  /// 幅32px×ピッチ24〜26pxを残す（所有者の依頼、2026-12-17）。
  static const double toolRailWidth = 32;
  static const double toolRailPitchMin = 24;
  static const double toolRailPitchMax = 26;
}

/// [child]以下をPC密度のテーマで描く。色・書体は元のテーマのまま、
/// 文字・アイコン・ボタン・行・入力欄の大きさだけをPC基準へ寄せる。
/// スマホ幅の画面には使わない（呼び出し側でPCレイアウトのときだけ包む）。
class PcDensityScope extends StatelessWidget {
  const PcDensityScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: pcDensityTheme(theme),
      child: _PcDensityMarker(child: child),
    );
  }
}

class _PcDensityMarker extends InheritedWidget {
  const _PcDensityMarker({required super.child});

  @override
  bool updateShouldNotify(_PcDensityMarker oldWidget) => false;
}

/// いまPC密度で描く場所か。テーマだけでは届かない明示の余白・行高を
/// 持つ共有部品（設定の行・並び替え等）が、スマホ版を変えずにPCだけ
/// 詰めるための判定。PC密度の範囲内か、PCレイアウトの幅（1024px以上、
/// pc_layout.dartのkPcLayoutMinWidthと同じ境目）のとき真。ダイアログ・
/// シートのように範囲の外へ出る部品でも幅で拾える。
/// PCレイアウト／PC密度で描く幅か。Windows版は狭い窓（840px以上）でも
/// スマホレイアウトへ急に落ちないよう、境目を840pxにする（1023↔1024pxで
/// 骨格が変わる指摘への対応。スマホ／タブレットは従来どおり1024px）。
bool isPcDensityWidth(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  return width >= 1024 || (isWindowsDesktop && width >= 840);
}

bool isPcDensityContext(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<_PcDensityMarker>() != null ||
    isPcDensityWidth(context);

/// アプリ全体のボタン説明の出し方をそろえる（所有者の依頼、2026-12-18）。
///
/// スマホ版は長押しで説明を出す（テーマ既定）。PC版（Windows版と、
/// スマホアプリ版のPCモード）は長押しではなくマウスのホバーで出す。
/// 判定は作業画面の並び（responsive.dartのworkspaceLayout）とそろえ、
/// 幅1024px未満の片側ドックでもPCモードならホバーにする。以前は
/// 幅1024px以上だけが対象で、スマホアプリ版のPCモード（600〜1023px）
/// だけ長押しのままになり、PCソフト版と食い違っていた。
/// Flutterの[Tooltip]はホバーでも出るが、テーマのtriggerModeが長押しの
/// ままだとタッチ・ペンの長押しでも出てしまい、PCの操作体系（長押しは
/// メニュー・ドラッグ開始等）とぶつかる。PCではmanualにして、ホバー
/// （とプログラムからの表示）だけで出す。
///
/// 画面ごとの[PcDensityScope]が届かないダイアログ・シート・メニューにも
/// 効くよう、アプリの一番外側で包む。作業画面（キャンバス・タイム
/// ライン）の片側ドック等、幅1024px未満のPC密度の範囲は
/// [pcDensityTheme]側の同じ設定でまかなう。
class PcHoverTooltipScope extends StatelessWidget {
  const PcHoverTooltipScope({super.key, required this.child, this.pcMode});

  final Widget child;

  /// スマホアプリ版がPCモードかどうか（作業画面の並び判定の結果を
  /// アプリの一番外側から渡す）。省略時はWindows版・幅1024px以上だけ。
  final bool? pcMode;

  @override
  Widget build(BuildContext context) {
    final pc =
        isWindowsDesktop || isPcDensityWidth(context) || (pcMode ?? false);
    if (!pc) return child;
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        tooltipTheme: theme.tooltipTheme.copyWith(
          triggerMode: TooltipTriggerMode.manual,
          waitDuration: Duration.zero,
        ),
      ),
      child: child,
    );
  }
}

/// [theme]の大きさだけをPC密度へ寄せたテーマ。
ThemeData pcDensityTheme(ThemeData theme) {
  // 行間は見出し書体（くらむぼん）の下限1.4（kHeadingLineHeight）まで
  // 詰める。それ未満にはしない（アクセント・下に伸びる字が重なる）。
  TextStyle? sized(TextStyle? style, double size) => style?.copyWith(
    fontSize: size,
    height: style.height == null || style.height! < 1.4 ? style.height : 1.4,
  );

  // 元がnullのプロパティはnullのまま残す。「非nullだがnullを返す」
  // プロパティにすると、PopupMenuItemのようにresolve結果を強制
  // アンラップする部品が落ちる（素のテーマで顕在化した）。
  WidgetStateProperty<TextStyle?>? sizedProperty(
    WidgetStateProperty<TextStyle?>? property,
  ) {
    if (property == null) return null;
    return WidgetStateProperty.resolveWith<TextStyle?>((states) {
      final base = property.resolve(states);
      return base?.copyWith(fontSize: PcDensity.fontBody);
    });
  }

  final text = theme.textTheme;
  final denseText = text.copyWith(
    displayLarge: sized(text.displayLarge, 40),
    displayMedium: sized(text.displayMedium, 32),
    displaySmall: sized(text.displaySmall, 28),
    headlineLarge: sized(text.headlineLarge, 26),
    headlineMedium: sized(text.headlineMedium, 22),
    headlineSmall: sized(text.headlineSmall, 18),
    titleLarge: sized(text.titleLarge, 16),
    titleMedium: sized(text.titleMedium, PcDensity.fontTitle),
    titleSmall: sized(text.titleSmall, PcDensity.fontBody),
    bodyLarge: sized(text.bodyLarge, PcDensity.fontTitle),
    bodyMedium: sized(text.bodyMedium, PcDensity.fontBody),
    bodySmall: sized(text.bodySmall, PcDensity.fontSmall),
    labelLarge: sized(text.labelLarge, PcDensity.fontBody),
    labelMedium: sized(text.labelMedium, PcDensity.fontSmall),
    labelSmall: sized(text.labelSmall, PcDensity.fontCaption),
  );

  ButtonStyle? denseButton(
    ButtonStyle? style, {
    required double height,
    required double horizontalPadding,
  }) {
    return (style ?? const ButtonStyle()).copyWith(
      minimumSize: WidgetStatePropertyAll(Size(0, height)),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 4),
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      // compactにするとminimumSizeから8px引かれ、32px指定が24pxになって
      // 字が上下に見切れた（アイコンボタンと同じ理由で標準にする）。
      visualDensity: VisualDensity.standard,
      textStyle: sizedProperty(style?.textStyle),
      iconSize: const WidgetStatePropertyAll(PcDensity.iconSize),
      // 元テーマのforegroundBuilderはスマホの最小高（48px等）を前提に
      // していて、PCの高さでは1行ラベルの字の上下が枠に接した。PCの
      // 高さを渡し直し、余白は字のはみ出し分＋2pxだけ取る。
      foregroundBuilder: buttonLabelRoomBuilder(minHeight: height, room: 2),
      // 無効表示の灰色が薄すぎて背景と見分けにくかったので、PCでは
      // 少し濃くする（色そのものはテーマのonSurface由来）。
      foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (!states.contains(WidgetState.disabled)) {
          return style?.foregroundColor?.resolve(states);
        }
        return theme.colorScheme.onSurface.withValues(alpha: 0.55);
      }),
    );
  }

  final listTile = theme.listTileTheme;
  final input = theme.inputDecorationTheme;
  final chip = theme.chipTheme;
  final segmented = theme.segmentedButtonTheme;
  final popup = theme.popupMenuTheme;
  final tabBar = theme.tabBarTheme;

  return theme.copyWith(
    visualDensity: VisualDensity.compact,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    textTheme: denseText,
    primaryTextTheme: denseText,
    iconTheme: theme.iconTheme.copyWith(size: PcDensity.iconSize),
    appBarTheme: theme.appBarTheme.copyWith(
      toolbarHeight: PcDensity.appBarHeight,
      titleSpacing: 8,
      titleTextStyle: theme.appBarTheme.titleTextStyle?.copyWith(fontSize: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: denseButton(
        theme.filledButtonTheme.style,
        height: PcDensity.buttonHeight,
        horizontalPadding: 10,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: denseButton(
        theme.elevatedButtonTheme.style,
        height: PcDensity.buttonHeight,
        horizontalPadding: 10,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: denseButton(
        theme.outlinedButtonTheme.style,
        height: PcDensity.buttonHeight,
        horizontalPadding: 10,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: denseButton(
        theme.textButtonTheme.style,
        height: PcDensity.textButtonHeight,
        horizontalPadding: 8,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: (theme.iconButtonTheme.style ?? const ButtonStyle()).copyWith(
        minimumSize: const WidgetStatePropertyAll(
          Size(PcDensity.controlExtent, PcDensity.controlExtent),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(2)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        // 密度は標準のままにする。compactにすると、明示した押せる所
        // （constraintsの24px等）の最小値が8px引かれて16pxに縮み、
        // 指定どおりの大きさにならなかった（カラーピッカーのタブ
        // 切り替え等）。細かさは上の最小24px・余白2px・印18pxで作る。
        visualDensity: VisualDensity.standard,
        iconSize: const WidgetStatePropertyAll(PcDensity.iconSizeLarge),
      ),
    ),
    listTileTheme: listTile.copyWith(
      dense: true,
      visualDensity: VisualDensity.compact,
      minVerticalPadding: PcDensity.listRowVerticalPadding,
      // 1行の行は28px（スマホ56px・denseでも48px・前回32px）。
      // 補足つきは文字の高さで決まる。
      minTileHeight: PcDensity.listTileHeight,
      minLeadingWidth: 20,
      horizontalTitleGap: 6,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      titleTextStyle: listTile.titleTextStyle?.copyWith(
        fontSize: PcDensity.fontTitle,
      ),
      subtitleTextStyle: listTile.subtitleTextStyle?.copyWith(
        fontSize: PcDensity.fontSmall,
      ),
      leadingAndTrailingTextStyle: listTile.leadingAndTrailingTextStyle
          ?.copyWith(fontSize: PcDensity.fontSmall),
    ),
    inputDecorationTheme: input.copyWith(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      // 欄の中の印の欄は既定48px四方で、欄そのものより背が高かった。
      prefixIconConstraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      suffixIconConstraints: const BoxConstraints(minWidth: 30, minHeight: 30),
    ),
    chipTheme: chip.copyWith(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      labelStyle: chip.labelStyle?.copyWith(
        fontSize: PcDensity.fontBody,
        height: 1.4,
      ),
      iconTheme: chip.iconTheme?.copyWith(size: 14),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: (segmented.style ?? const ButtonStyle()).copyWith(
        minimumSize: const WidgetStatePropertyAll(
          Size(0, PcDensity.buttonHeight),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        iconSize: const WidgetStatePropertyAll(PcDensity.iconSize),
        textStyle: sizedProperty(segmented.style?.textStyle),
        foregroundBuilder: buttonLabelRoomBuilder(
          minHeight: PcDensity.buttonHeight,
          room: 2,
        ),
      ),
    ),
    popupMenuTheme: popup.copyWith(
      // メニューの上下の余白は既定8pxずつ。項目自体の高さは
      // PopupMenuItem.heightの既定48pxでテーマでは変えられないので、
      // 共通の項目部品（checkedMenuItem）側でPCだけ30pxにしている。
      menuPadding: const EdgeInsets.symmetric(vertical: 4),
      textStyle: popup.textStyle?.copyWith(fontSize: PcDensity.fontBody),
      labelTextStyle: sizedProperty(popup.labelTextStyle),
      iconSize: PcDensity.iconSize,
    ),
    tabBarTheme: tabBar.copyWith(
      labelStyle: tabBar.labelStyle?.copyWith(fontSize: PcDensity.fontBody),
      unselectedLabelStyle: tabBar.unselectedLabelStyle?.copyWith(
        fontSize: PcDensity.fontBody,
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: 8),
    ),
    sliderTheme: theme.sliderTheme.copyWith(
      trackHeight: 3,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
    ),
    checkboxTheme: theme.checkboxTheme.copyWith(
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    radioTheme: theme.radioTheme.copyWith(
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    switchTheme: theme.switchTheme.copyWith(
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    cardTheme: theme.cardTheme.copyWith(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    ),
    expansionTileTheme: theme.expansionTileTheme.copyWith(
      tilePadding: const EdgeInsets.symmetric(horizontal: 8),
      childrenPadding: const EdgeInsets.symmetric(horizontal: 8),
    ),
    // 区切り線は既定で上下に16pxの空きを持つ（Dividerのheight既定）。
    // 一覧の行の間ではその空きがそのまま無駄な余白になっていた。
    dividerTheme: theme.dividerTheme.copyWith(space: 8),
    dialogTheme: theme.dialogTheme.copyWith(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      actionsPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      titleTextStyle: theme.dialogTheme.titleTextStyle?.copyWith(fontSize: 15),
      contentTextStyle: theme.dialogTheme.contentTextStyle?.copyWith(
        fontSize: PcDensity.fontBody,
      ),
    ),
    bottomSheetTheme: theme.bottomSheetTheme.copyWith(
      dragHandleSize: const Size(28, 3),
    ),
    // PC版のボタン説明は長押しではなくホバーで出す（所有者の依頼、
    // 2026-12-18。アプリ全体の決まりはPcHoverTooltipScope参照）。
    // manualでもマウスのホバーでは出る。タッチ・ペンの長押しでは
    // 出さず、長押しはメニュー・ドラッグ開始等の操作に明け渡す。
    tooltipTheme: theme.tooltipTheme.copyWith(
      triggerMode: TooltipTriggerMode.manual,
      waitDuration: Duration.zero,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      textStyle: theme.tooltipTheme.textStyle?.copyWith(
        fontSize: PcDensity.fontBody,
      ),
    ),
    scrollbarTheme: theme.scrollbarTheme.copyWith(
      // 太く濃い灰色で区切り線と重なって見えたので細く薄くする。
      thickness: const WidgetStatePropertyAll(5),
      radius: const Radius.circular(3),
      thumbColor: WidgetStatePropertyAll(
        theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
      ),
      trackColor: const WidgetStatePropertyAll(Colors.transparent),
      crossAxisMargin: 2,
      mainAxisMargin: 2,
    ),
    searchBarTheme: theme.searchBarTheme.copyWith(
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 10),
      ),
      constraints: const BoxConstraints(minHeight: 36, maxHeight: 36),
      textStyle: WidgetStatePropertyAll(
        theme.searchBarTheme.textStyle
            ?.resolve(const {})
            ?.copyWith(fontSize: PcDensity.fontBody),
      ),
    ),
    dropdownMenuTheme: theme.dropdownMenuTheme.copyWith(
      textStyle: theme.dropdownMenuTheme.textStyle?.copyWith(
        fontSize: PcDensity.fontBody,
      ),
      inputDecorationTheme: theme.dropdownMenuTheme.inputDecorationTheme
          ?.copyWith(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 6,
            ),
          ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: (theme.menuButtonTheme.style ?? const ButtonStyle()).copyWith(
        minimumSize: const WidgetStatePropertyAll(
          Size(0, PcDensity.buttonHeight),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        textStyle: sizedProperty(theme.menuButtonTheme.style?.textStyle),
        iconSize: const WidgetStatePropertyAll(PcDensity.iconSize),
      ),
    ),
    dataTableTheme: theme.dataTableTheme.copyWith(
      headingRowHeight: 36,
      dataRowMinHeight: 32,
      dataRowMaxHeight: 40,
      columnSpacing: 16,
      horizontalMargin: 12,
    ),
    floatingActionButtonTheme: theme.floatingActionButtonTheme.copyWith(
      sizeConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      extendedSizeConstraints: const BoxConstraints(minHeight: 40),
      extendedPadding: const EdgeInsets.symmetric(horizontal: 14),
      iconSize: PcDensity.iconSizeLarge,
      // 土台は元テーマのFABラベル書体（見出し書体）。labelLargeから
      // 作ると書体が本文へ戻るうえ、inheritの有無が元テーマと食い違い、
      // 幅の境目をまたいでテーマが補間されるときに落ちた。
      extendedTextStyle: theme.floatingActionButtonTheme.extendedTextStyle
          ?.copyWith(fontSize: 12, height: 1.2),
    ),
    badgeTheme: theme.badgeTheme.copyWith(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      textStyle: theme.badgeTheme.textStyle?.copyWith(fontSize: 10),
    ),
  );
}
