import 'package:flutter/material.dart';

import '../../../config/accent_text_theme.dart';

/// ブックマーク／おすすめ（リポスト）の済・未の色。
///
/// 未はテーマのメニュー背景色（カードの色。`AppThemePreset.menuBgColor`を
/// パネル背景の上で不透明にした色がテーマのカード色に入る）に、アクセントの
/// 文字・アイコン色（`AppThemePreset.effectiveAccentTextColor`。未指定なら
/// `AppThemePreset.accentColor`そのもの）の文字・アイコン・枠。済はその反転で、
/// アクセント色（`AppThemePreset.accentColor`）の背景にボタンの文字色
/// （`AppThemePreset.buttonTextColor`）の文字・アイコン、枠もアクセント色。
/// 固定のピンクは直書きせず、すべて現在のテーマから引くので、カスタムテーマ
/// でもそのテーマの色で反転する。
///
/// 作品詳細のボタン（フル／短縮／アイコンのみ、スマホ横並び・大きな画面
/// 縦積み）と、タイル・ランキングの丸アイコンで同じ色を使う。タイルの
/// 三点リーダも未の色にそろえる（並ぶ丸の中でそこだけ黒っぽくならない）。
class CommunityToggleColors {
  const CommunityToggleColors({
    required this.background,
    required this.foreground,
    required this.border,
  });

  final Color background;
  final Color foreground;
  final Color border;
}

/// [done]（ブックマーク済／おすすめ済）かどうかで反転する色の組。
CommunityToggleColors communityToggleColors(
  BuildContext context, {
  required bool done,
}) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  // colorScheme.primary = accentColor、onPrimary = buttonTextColor、
  // cardTheme.color = menuBgColor（いずれもThemeServiceが不透明化して入れる）。
  final accent = scheme.primary;
  final accentInk = AccentTextTheme.of(context);
  final menuBackground = theme.cardTheme.color ?? scheme.surface;
  return done
      ? CommunityToggleColors(
          background: accent,
          foreground: scheme.onPrimary,
          border: accent,
        )
      : CommunityToggleColors(
          background: menuBackground,
          foreground: accentInk,
          border: accentInk,
        );
}

/// 作品詳細のブックマーク／おすすめボタンの形。文字の段階（フル／短縮／
/// アイコンのみ）や並び（横並び／縦積み）によらず同じ反転にする。
ButtonStyle communityToggleButtonStyle(
  BuildContext context, {
  required bool done,
}) {
  final colors = communityToggleColors(context, done: done);
  return OutlinedButton.styleFrom(
    backgroundColor: colors.background,
    foregroundColor: colors.foreground,
    side: BorderSide(color: colors.border, width: 1.5),
  );
}
