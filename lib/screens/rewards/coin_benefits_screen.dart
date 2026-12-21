import 'package:flutter/material.dart';

import '../../l10n/reward_navigation_labels.dart';
import 'reward_unlock_screen.dart';
import 'creator_missions_screen.dart';
import 'opal_credit_catch_up.dart';
import '../../utils/runtime_platform.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/fit_or_icon_tab_bar.dart';
import '../../widgets/fallback_back_button.dart';
import '../../widgets/pc_layout.dart';
import '../../widgets/responsive.dart';

/// Unifies redemption, missions and rewarded ads without mixing their state.
///
/// Windows版 has no rewarded ads for now, so the earn (ads) tab is not
/// shown there at all; missions (login bonus, linkage, …) and the opal
/// exchange remain, since opals earned on the phone or by logging in
/// are spent the same way.
class CoinBenefitsScreen extends StatelessWidget {
  const CoinBenefitsScreen({
    super.key,
    this.initialTab = 2,
    this.workId,
    this.windowsDesktop,
  });

  /// 0 missions, 1 earn (ads), 2 exchange — in the full three-tab form.
  final int initialTab;
  final String? workId;

  /// Test override; defaults to the real platform.
  final bool? windowsDesktop;

  @override
  Widget build(BuildContext context) {
    final nav = RewardNavigationLabels.of(context);
    final windows = windowsDesktop ?? isWindowsDesktop;
    // Without the earn tab, exchange moves from 2 to 1 and an earn
    // request lands on the missions instead.
    final index = windows ? (initialTab >= 2 ? 1 : 0) : initialTab.clamp(0, 2);
    // PC幅では他画面と同じ左ナビレールの枠に入れる（オパールだけ
    // レールもバナー枠も無く別アプリのように見えた）。
    return PcRailShell(
      current: PcDestination.rewards,
      child: DefaultTabController(
        length: windows ? 2 : 3,
        initialIndex: index,
        child: Scaffold(
          appBar: AppBar(
            leading: const FallbackBackButton(fallbackPath: '/home'),
            titleSpacing: desktopCenteredTitleSpacing(context),
            title: FitOrHideTitle(nav['hub']),
            // 名前が全部入る幅では名前、入らない幅ではどのタブもアイコン（名前は
            // 長押し・ホバーの吹き出しと読み上げ）。名前の幅のまま横に並べて
            // スクロールしていた頃は、仏語・大きな文字で端のタブが画面の外へ
            // 切れた。
            bottom: FitOrIconTabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.center,
              tabs: [
                FitOrIconTab(icon: Icons.flag_outlined, label: nav['missions']),
                if (!windows)
                  FitOrIconTab(
                    icon: Icons.smart_display_outlined,
                    label: nav['earnTab'],
                  ),
                FitOrIconTab(
                  icon: Icons.redeem_outlined,
                  label: nav['exchange'],
                ),
              ],
            ),
          ),
          // Opals that reached the wallet without an answer shown at once are
          // announced here with their reason, on whichever tab is open.
          body: OpalCreditCatchUp(
            child: TabBarView(
              children: [
                CreatorMissionsScreen(embedded: true, workId: workId),
                if (!windows)
                  const RewardUnlockScreen(
                    embedded: true,
                    mode: RewardPageMode.earnCoins,
                  ),
                const RewardUnlockScreen(embedded: true, tabIndex: 2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
