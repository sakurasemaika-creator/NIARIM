import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../l10n/app_localizations.dart';
import '../l10n/reward_navigation_labels.dart';
import '../config/accent_text_theme.dart';
import '../config/font_fallback.dart';
import 'ad_banner_mock_widget.dart' show PcRailBannerSlot;
import 'list_ink_clip.dart';
import 'pc_density.dart';
import 'responsive.dart';

/// PC幅の画面かどうか（左の常設ナビレール・2カラム・検索欄の常設など、
/// 作業画面ではない一覧・設定系の画面のPCレイアウトの境目）。
/// キャンバス／タイムラインの作業画面の判定（isWideScreen）とは別で、
/// こちらは窓の幅だけで決める（タブレット横向きでも一覧は広く使える）。
const double kPcLayoutMinWidth = kMinDualDockWidth;

bool isPcLayout(BuildContext context) => isPcDensityWidth(context);

/// 左レールの幅。72pxでは「プロジェクト」が2行・「新規プロジェクト」が
/// 3行に割れて行高が不揃いだった（Windows版UI監査2026-12-21）ため
/// 92pxにする。文字を大きくしている端末では、その分だけ広げる。
/// キャンバス左のツールレール（PcDensity.toolRailWidth）とは別物。
double pcNavRailWidth(BuildContext context) {
  final scale = MediaQuery.textScalerOf(context).scale(1);
  return 92 * scale.clamp(1.0, 2.0);
}

/// 左レールの行き先（主要画面）。
enum PcDestination {
  home,
  community,
  newProject,
  premium,
  rewards,
  settings,
  help,
}

/// PC幅のときだけ左に常設するナビゲーションレールで[child]を包む。
/// スマホ幅では[child]をそのまま返すので、既存の画面は変わらない。
/// レールは画面の全高を取り、AppBarは右側の本文の上だけに付く。
class PcRailShell extends StatelessWidget {
  const PcRailShell({
    super.key,
    required this.current,
    required this.child,
    this.onNavigate,
  });

  final PcDestination current;
  final Widget child;

  /// レールで離れる前の確認（未保存の入力がある画面用）。
  /// falseを返すと移動しない。
  final FutureOr<bool> Function()? onNavigate;

  @override
  Widget build(BuildContext context) {
    if (!isPcLayout(context)) return child;
    // PC幅の画面（ホーム・作品広場・設定など）もスマホ基準の文字・
    // ボタン・行高さのままにせず、PC密度で一覧の情報量を増やす。
    return PcDensityScope(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PcNavRail(current: current, onNavigate: onNavigate),
          const VerticalDivider(width: 1),
          Expanded(
            child: Column(
              children: [
                // 上部バナー（Windows版ハウス／Android版AdMob）は
                // レールの右の本文側の固定枠に入れる。画面全体の上に
                // 置くと、バナーの有無でレールの開始位置が約110px
                // 跳ねて画面遷移のたびにずれた。
                const _PcRailHouseBanner(),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PcNavRail extends StatelessWidget {
  const PcNavRail({super.key, required this.current, this.onNavigate});

  final PcDestination current;
  final FutureOr<bool> Function()? onNavigate;

  Future<void> _go(BuildContext context, String path) async {
    final guard = onNavigate;
    if (guard != null && !await guard()) return;
    if (context.mounted) context.go(path);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final destinations = <(PcDestination, IconData, String, String)>[
      (
        PcDestination.home,
        Icons.movie_creation_outlined,
        l10n.homeTabProjects,
        '/home',
      ),
      (
        PcDestination.community,
        Icons.people_outline,
        l10n.communityScreenTitle,
        '/community',
      ),
      (
        PcDestination.newProject,
        Icons.add_circle_outline,
        l10n.newProjectScreenTitle,
        '/new-project',
      ),
      (
        PcDestination.premium,
        Icons.workspace_premium_outlined,
        l10n.premiumScreenTitle,
        '/premium',
      ),
      (
        PcDestination.rewards,
        Icons.toll_outlined,
        RewardNavigationLabels.of(context)['hub'],
        '/rewards',
      ),
      (
        PcDestination.settings,
        Icons.settings_outlined,
        l10n.settingsScreenTitle,
        '/settings',
      ),
      (PcDestination.help, Icons.help_outline, l10n.helpScreenTitle, '/help'),
    ];
    return Material(
      key: const Key('pcNavRail'),
      color: scheme.surface,
      child: SafeArea(
        right: false,
        child: SizedBox(
          width: pcNavRailWidth(context),
          child: Column(
            children: [
              const SizedBox(height: 2),
              // アプリ名。押すと起動画面へ（ホームの左上の矢印と同じ行き先）。
              InkWell(
                key: const Key('pcNavRailLogo'),
                onTap: () => _go(context, '/'),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  child: Text(
                    'NIARIM',
                    maxLines: 1,
                    style: localizedHeadingStyle(
                      context,
                      TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AccentTextTheme.of(context),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Expanded(
                // 行の押した色・重ねた色が一覧の外（アプリ名の所）へ
                // はみ出さないよう、一覧の大きさで切り抜く。
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final (destination, icon, label, path)
                          in destinations)
                        _PcRailItem(
                          key: Key('pcNavRail-${destination.name}'),
                          icon: icon,
                          label: label,
                          selected: destination == current,
                          onTap: destination == current
                              ? null
                              : () => _go(context, path),
                        ),
                    ],
                  ),
                ).clipListInk(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PcRailItem extends StatelessWidget {
  const _PcRailItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = selected
        ? AccentTextTheme.of(context)
        : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            decoration: BoxDecoration(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.14)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: foreground),
                const SizedBox(height: 2),
                // 行き先名は1行に保つ。入らない言語・文字倍率では
                // 語の途中で折らず、字をわずかに縮めて収める
                // （折り返すと項目ごとに行高が変わって揃わない）。
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    style: localizedHeadingStyle(
                      context,
                      TextStyle(
                        fontSize: 11,
                        height: 1.25,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// PC幅では左右2カラム、それ以外では縦1カラムに並べる。
/// [left]と[right]の間隔は、縦並びのときは[verticalGap]、
/// 横並びのときは[columnGap]。
class PcTwoColumn extends StatelessWidget {
  const PcTwoColumn({
    super.key,
    required this.left,
    required this.right,
    this.leftFlex = 1,
    this.rightFlex = 1,
    this.columnGap = 12,
    this.verticalGap = 24,
    this.verticalGapKey,
    this.stackedChildren,
  });

  final List<Widget> left;
  final List<Widget> right;
  final int leftFlex;
  final int rightFlex;
  final double columnGap;
  final double verticalGap;

  /// 縦1カラムのとき左右の列の間に入る空きのキー（区切りの間隔を
  /// 確かめる試験用。2カラムでは出ない）。
  final Key? verticalGapKey;

  /// 縦1カラムのときの並び（左右の順と変えたい画面用）。
  /// nullなら左→右の順に積む。
  final List<Widget>? stackedChildren;

  @override
  Widget build(BuildContext context) {
    if (!isPcLayout(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...left,
          SizedBox(key: verticalGapKey, height: verticalGap),
          ...right,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: leftFlex,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: left,
          ),
        ),
        SizedBox(width: columnGap),
        Expanded(
          flex: rightFlex,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: right,
          ),
        ),
      ],
    );
  }
}

/// レール右の本文側に入る上部バナーの固定枠（実体は
/// [PcRailBannerSlot]）。出す画面・可否はルート側フレームの判定どおり。
/// バナーの無い画面（設定・プレミアム等）でもレールは全高のままなので、
/// 画面遷移でレールの位置は跳ねない。
class _PcRailHouseBanner extends StatelessWidget {
  const _PcRailHouseBanner();

  @override
  Widget build(BuildContext context) {
    // 覆われている画面（詳細を重ねた下のホーム等）では枠を出さない。
    // 出すとバナーが2つ並び、AdMobでは実広告が二重になる。
    final modal = ModalRoute.of(context);
    if (modal != null && !modal.isCurrent) return const SizedBox.shrink();
    // ルートはGoRouterの現在地だけを見る（MaterialAppの既定ルート名
    // 「/」等を拾うと判定を外す）。無ければルート側フレームの判定へ。
    final route = GoRouter.maybeOf(
      context,
    )?.routerDelegate.currentConfiguration.uri.path;
    return PcRailBannerSlot(route: route);
  }
}

/// PC2カラムの画面の本文の最大幅（レールを引いた残りで中央に置く）。
/// スマホ幅では従来のdesktopCenteredの幅を使う呼び出し側が多いので、
/// ここではPC幅のときだけ効く上限を返す。
double pcContentMaxWidth(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 1600 ? 1400 : 1200;
