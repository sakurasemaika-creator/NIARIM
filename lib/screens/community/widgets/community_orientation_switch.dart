import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/community_orientation.dart';
import '../../../widgets/first_that_fits.dart';
import '../../../widgets/keep_together_text.dart' show wordsText;

extension CommunityOrientationLabels on CommunityOrientation {
  /// 側の名前（作品のカードの「横画面」「縦画面」と同じ文）。
  String label(AppLocalizations l10n) =>
      isPortrait ? l10n.communityShortsBadge : l10n.communityLandscapeBadge;

  IconData get icon => isPortrait ? Icons.crop_portrait : Icons.crop_16_9;

  /// この側の作品へ切り替えるボタンの文（「縦画面の作品を見る」）。
  String showLabel(AppLocalizations l10n) => isPortrait
      ? l10n.communityShowPortraitWorks
      : l10n.communityShowLandscapeWorks;

  /// この側に作品が無いときの文（「この一覧に縦画面の作品はありません」）。
  String emptyLabel(AppLocalizations l10n) => isPortrait
      ? l10n.communityNoPortraitWorksHere
      : l10n.communityNoLandscapeWorksHere;
}

/// 作品広場の一覧の側（横画面・縦画面）を1回押して切り替える。一覧の上
/// （タブの列のすぐ下）に固定して、どこまで送っても見えるようにする：
/// 切り替えられることに気づかないと、作品が実際より少なく見え、投稿した
/// 作品が見えないこともある（所有者の指摘、2026-12-01）。両方の側の名前と
/// 印を並べて、いまどちらを見ているか・もう一方があることが一目で分かる
/// ようにする。作品の上に浮かべないので、一覧を隠さない。
///
/// 投稿の画面と作品の設定でも、作品をどちらの側に出すかを選ぶのに同じ
/// 切り替えを使う（[keyPrefix]で部品のキーを分ける）。
class CommunityOrientationSwitch extends StatelessWidget {
  const CommunityOrientationSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.keyPrefix = 'communityOrientation',
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
    this.compact = false,
  });

  /// 上下の空きを含めた高さ（見える切り替えは40px。上下の4pxずつも押せる所）。
  static const double height = 48;

  /// 横向きで高さが足りない画面用の高さ。
  static const double compactHeight = 40;

  final CommunityOrientation value;

  /// nullなら押せない（保存中など）。
  final ValueChanged<CommunityOrientation>? onChanged;

  /// 切り替え（`<keyPrefix>Switch`）と各側の印（`<keyPrefix>-<側>`）のキー。
  final String keyPrefix;

  final EdgeInsetsGeometry padding;

  /// 横向きで高さが足りない画面では帯を薄くする。
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SizedBox(
      height: compact ? compactHeight : height,
      child: Padding(
        padding: padding,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SegmentedButton<CommunityOrientation>(
              key: Key('${keyPrefix}Switch'),
              showSelectedIcon: false,
              expandedInsets: EdgeInsets.zero,
              // 見える形は40pxのまま、押せる所は上下の空きまで含めて48px
              // （shrinkWrapでは40pxしか押せなかった）。
              style: ButtonStyle(
                visualDensity: compact
                    ? VisualDensity.compact
                    : VisualDensity.standard,
                tapTargetSize: compact
                    ? MaterialTapTargetSize.shrinkWrap
                    : MaterialTapTargetSize.padded,
              ),
              segments: [
                for (final side in CommunityOrientation.values)
                  ButtonSegment(
                    value: side,
                    tooltip: side.label(l10n),
                    icon: Icon(side.icon, key: Key('$keyPrefix-${side.name}')),
                    // 入らない幅では字を縮めず、印だけにする（名前は吹き出しと
                    // 読み上げ）。
                    label: FirstThatFits(
                      children: [
                        Text(side.label(l10n), maxLines: 1, softWrap: false),
                        const SizedBox.shrink(),
                      ],
                    ),
                  ),
              ],
              selected: {value},
              onSelectionChanged: onChanged == null
                  ? null
                  : (selection) => onChanged!(selection.first),
            ),
          ),
        ),
      ),
    );
  }
}

/// もう一方の側の作品へ切り替えるボタン（一覧の終わりと、空の一覧の下）。
class CommunityOtherOrientationButton extends StatelessWidget {
  const CommunityOtherOrientationButton({
    super.key,
    required this.current,
    required this.onPressed,
  });

  final CommunityOrientation current;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final other = current.other;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Center(
        child: OutlinedButton.icon(
          key: const Key('communityShowOtherOrientation'),
          onPressed: onPressed,
          icon: Icon(other.icon),
          label: wordsText(
            context,
            other.showLabel(l10n),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
