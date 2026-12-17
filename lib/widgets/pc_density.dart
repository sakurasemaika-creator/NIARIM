import 'package:flutter/material.dart';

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
  static const double controlExtent = 26;

  /// 上部コマンドバーの高さと、その中のボタン（従来36px・30px/18px）。
  static const double commandBarHeight = 30;
  static const double toolButtonExtent = 26;

  /// ドックのペイン見出し（従来28px）とステータスバー（従来24px）。
  static const double paneHeaderHeight = 24;
  static const double statusBarHeight = 20;

  /// ペイン／ドックの境目のつまみ（従来10px）。つかむ所は残しつつ細く。
  static const double splitterExtent = 6;

  /// 全部たたんだドック列の細い帯（従来52px）。
  static const double foldedDockWidth = 40;

  /// 文字つきボタンの高さ（スマホ48/44px）。
  static const double buttonHeight = 32;
  static const double textButtonHeight = 30;

  /// 一覧の行の上下余白（スマホ12px）。
  static const double listRowVerticalPadding = 2;

  /// PCの縦ツールレールの幅とボタンのピッチ（従来52px・32〜40px）。
  static const double toolRailWidth = 38;
  static const double toolRailPitchMin = 26;
  static const double toolRailPitchMax = 30;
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
    return Theme(data: pcDensityTheme(theme), child: child);
  }
}

/// [theme]の大きさだけをPC密度へ寄せたテーマ。
ThemeData pcDensityTheme(ThemeData theme) {
  TextStyle? sized(TextStyle? style, double size) =>
      style?.copyWith(fontSize: size);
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
    if (style == null) return null;
    return style.copyWith(
      minimumSize: WidgetStatePropertyAll(Size(0, height)),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 4),
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      textStyle: WidgetStateProperty.resolveWith<TextStyle?>((states) {
        final base = style.textStyle?.resolve(states);
        return base?.copyWith(fontSize: PcDensity.fontBody);
      }),
      iconSize: const WidgetStatePropertyAll(PcDensity.iconSize),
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
      toolbarHeight: 40,
      titleSpacing: 12,
      titleTextStyle: theme.appBarTheme.titleTextStyle?.copyWith(fontSize: 15),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: denseButton(
        theme.filledButtonTheme.style,
        height: PcDensity.buttonHeight,
        horizontalPadding: 14,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: denseButton(
        theme.elevatedButtonTheme.style,
        height: PcDensity.buttonHeight,
        horizontalPadding: 14,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: denseButton(
        theme.outlinedButtonTheme.style,
        height: PcDensity.buttonHeight,
        horizontalPadding: 14,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: denseButton(
        theme.textButtonTheme.style,
        height: PcDensity.textButtonHeight,
        horizontalPadding: 10,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: (theme.iconButtonTheme.style ?? const ButtonStyle()).copyWith(
        minimumSize: const WidgetStatePropertyAll(
          Size(PcDensity.controlExtent, PcDensity.controlExtent),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(4)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        iconSize: const WidgetStatePropertyAll(PcDensity.iconSizeLarge),
      ),
    ),
    listTileTheme: listTile.copyWith(
      dense: true,
      visualDensity: VisualDensity.compact,
      minVerticalPadding: PcDensity.listRowVerticalPadding,
      // 1行の行は32px（スマホ56px・denseでも48px）。補足つきは
      // 文字の高さで決まる。
      minTileHeight: 32,
      minLeadingWidth: 24,
      horizontalTitleGap: 8,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    chipTheme: chip.copyWith(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      labelStyle: chip.labelStyle?.copyWith(fontSize: PcDensity.fontBody),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: (segmented.style ?? const ButtonStyle()).copyWith(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        iconSize: const WidgetStatePropertyAll(PcDensity.iconSize),
        textStyle: WidgetStateProperty.resolveWith<TextStyle?>((states) {
          final base = segmented.style?.textStyle?.resolve(states);
          return base?.copyWith(fontSize: PcDensity.fontBody);
        }),
      ),
    ),
    popupMenuTheme: popup.copyWith(
      textStyle: popup.textStyle?.copyWith(fontSize: PcDensity.fontBody),
      labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>((states) {
        final base = popup.labelTextStyle?.resolve(states);
        return base?.copyWith(fontSize: PcDensity.fontBody);
      }),
      iconSize: PcDensity.iconSize,
    ),
    tabBarTheme: tabBar.copyWith(
      labelStyle: tabBar.labelStyle?.copyWith(fontSize: PcDensity.fontBody),
      unselectedLabelStyle: tabBar.unselectedLabelStyle?.copyWith(
        fontSize: PcDensity.fontBody,
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: 10),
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
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    ),
    expansionTileTheme: theme.expansionTileTheme.copyWith(
      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
      childrenPadding: const EdgeInsets.symmetric(horizontal: 12),
    ),
  );
}
