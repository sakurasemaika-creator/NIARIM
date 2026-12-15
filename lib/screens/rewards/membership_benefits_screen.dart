import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../config/accent_text_theme.dart';
import '../../config/signal_colors.dart';
import '../../l10n/reward_navigation_labels.dart';
import '../../l10n/reward_unlock_labels.dart';
import '../../services/api/community_api.dart';
import '../../services/community_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/premium_service.dart';
import '../../utils/app_locale.dart';
import '../../widgets/menu_surface.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/responsive.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/grouped_sheet.dart';
import 'account_deletion_confirm_dialog.dart';
import 'rewards_sign_in_button.dart';

/// Current entitlements are read from the authenticated server; plan details
/// are shown only when Google Play verification is still valid.
class MembershipBenefitsScreen extends StatefulWidget {
  const MembershipBenefitsScreen({super.key});

  @override
  State<MembershipBenefitsScreen> createState() =>
      _MembershipBenefitsScreenState();
}

class _MembershipBenefitsScreenState extends State<MembershipBenefitsScreen> {
  bool _accountActionBusy = false;
  bool _premiumPushOpen = false;
  String? _owner;
  CommunityApi? _api;
  Future<Map<String, dynamic>>? _state;

  Future<Map<String, dynamic>> _fetch(CommunityApi api, String owner) async {
    final result = await api.myRewardState();
    if (!mounted ||
        _owner != owner ||
        !identical(_api, api) ||
        context.read<GoogleAuthService>().account?.id != owner) {
      return result;
    }
    // Refresh coin-purchased Premium from the authenticated entitlement list,
    // even if the user has never opened the separate exchange screen.
    DateTime? activeUntil;
    DateTime? activeSince;
    for (final row in (result['entitlements'] as List? ?? const [])) {
      if (row is! Map ||
          row['feature'] != 'fullPremium' ||
          row['status'] != 'active' ||
          row['expiresAtEpochMs'] is! num) {
        continue;
      }
      final date = DateTime.fromMillisecondsSinceEpoch(
        (row['expiresAtEpochMs'] as num).toInt(),
      );
      if (date.isAfter(DateTime.now())) {
        activeUntil = date;
        final since = row['activeSinceEpochMs'];
        activeSince = since is num
            ? DateTime.fromMillisecondsSinceEpoch(since.toInt())
            : null;
      }
    }
    final premium = context.read<PremiumService>();
    premium.applyServerCoinPremiumExpiry(
      activeUntil,
      accountId: owner,
      startsAt: activeSince,
    );
    // The single benefits too, like the exchange screen: listing them
    // here without applying them left the features themselves stale
    // until another screen happened to refresh them.
    premium.applyServerCoinBenefitEntitlements(
      result['entitlements'] as List<dynamic>?,
      accountId: owner,
    );
    return result;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final owner = context.watch<GoogleAuthService>().account?.id;
    final api = context.read<CommunityService>().api;
    if (_owner != owner || !identical(_api, api)) {
      _owner = owner;
      _api = api;
      _state = owner != null && api != null ? _fetch(api, owner) : null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = RewardNavigationLabels.of(context);
    final reward = RewardUnlockLabels.of(context);
    // 期限の日時はその言語の日付の書き方でARBの文に入れる（以前は「年月日
    // 時分」を組み立てて語とつないでいて、どの言語でも日本語の日付だった）。
    final l10n = appLocalizationsOf(context);
    final premium = context.watch<PremiumService>();
    final isPlayMember = premium.hasVerifiedPlayPremium;
    final plan = premium.verifiedSubscriptionProductId;
    final tier = isPlayMember
        ? (plan == PremiumService.yearlyProductId
              ? t['membershipYearly']
              : plan == PremiumService.monthlyProductId
              ? t['membershipMonthly']
              : t['membershipPlay'])
        : premium.releaseCampaignActive
        ? t['membershipCampaign']
        : premium.hasCoinPremium
        ? t['membershipCoin']
        : t['membershipFree'];
    final coinExpiry = premium.activeCoinPremiumExpiry;
    return Scaffold(
      appBar: AppBar(title: FitOrHideTitle(t['membership'])),
      body: desktopCentered(
        context,
        ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 下の見出し・本文・ボタンと同じ左右の端にそろえる（カードの既定の
            // 外側の余白で、カードだけ4px内側に寄っていた）。プレミアムか
            // 無料かは見出しの文で分かるので、前に印を置かない（印は見出しの
            // 幅を取り、大きな文字で「Unlocke / d with opals」と語の途中で
            // 折れる元にもなっていた）。
            GroupedSheet(
              key: const Key('membershipStatusCard'),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tier,
                          // On the sheet (the menu background).
                          style: menuSurfaceThemeData(
                            context,
                          ).textTheme.titleLarge,
                        ),
                        if (isPlayMember && premium.verifiedExpiryDate != null)
                          Text(
                            l10n.rewardNavigationMembershipExpiresAt(
                              premium.verifiedExpiryDate!.toLocal(),
                            ),
                          ),
                        // 見出しがすでに「オパールで解放中」のときは期限だけを出す
                        // （同じ語を2行続けない）。
                        if (coinExpiry != null)
                          Text(
                            isPlayMember
                                ? l10n.rewardNavigationMembershipCoinExpiresAt(
                                    coinExpiry.toLocal(),
                                  )
                                : l10n.rewardNavigationMembershipExpiresAt(
                                    coinExpiry.toLocal(),
                                  ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              t['membershipBenefit'],
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (_owner == null) ...[
              messageText(t['membershipLogin']),
              const SizedBox(height: 12),
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: RewardsSignInButton(filled: false),
              ),
            ] else if (_api == null)
              Text(t['membershipUnavailable'])
            else
              FutureBuilder<Map<String, dynamic>>(
                future: _state,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError || !snapshot.hasData) {
                    return Text(t['membershipUnavailable']);
                  }
                  final entries =
                      (snapshot.data!['entitlements'] as List? ?? const [])
                          .whereType<Map>()
                          .toList();
                  if (entries.isEmpty) {
                    return Text(t['membershipNoBenefit']);
                  }
                  final now = DateTime.now();
                  // 利用中の特典は1枚の面に行を並べる。行ごとに、その特典が
                  // 始まった（始まる）日時と期限を分まで出す（交換した日が
                  // 特典ごとに違えば、それぞれの日時）。
                  final sheet = GroupedSheet(
                    children: entries.map((item) {
                      final feature = item['feature'] as String? ?? '';
                      final paused = item['status'] == 'paused';
                      final end = item['expiresAtEpochMs'];
                      final date = end is num
                          ? DateTime.fromMillisecondsSinceEpoch(end.toInt())
                          : null;
                      final since = item['activeSinceEpochMs'];
                      final start = since is num
                          ? DateTime.fromMillisecondsSinceEpoch(since.toInt())
                          : null;
                      return ConstrainedBox(
                        // 特典の行は 72px にする。ListTile は題と補足の
                        // 位置が上下の余白に収まらないと「compat mode」に
                        // なり、高さが「題＋補足＋上下の余白」になる
                        // （minVerticalPadding 16 だけだと実測 69px）。
                        // 最低 72px を指定して行を 72px に固定しつつ、
                        // 文字が大きくなればそれに合わせて伸びる。
                        constraints: const BoxConstraints(minHeight: 72),
                        child: ListTile(
                          // 上下の余白は 16（テーマの 12 では実機で 64px と
                          // 測れている。上下に 4px ずつ足す）。
                          minVerticalPadding: 16,
                          leading: Icon(
                            Icons.verified_outlined,
                            color: AccentTextTheme.of(context),
                          ),
                          // 特典の名前は日本語・韓国語の語の途中で折らない。
                          title: keepTogetherWords(
                            reward[feature],
                            keep: const [],
                            japaneseWords:
                                Localizations.localeOf(context).languageCode ==
                                'ja',
                          ),
                          subtitle: Text(
                            paused
                                ? reward['paused']
                                : date == null
                                ? t['membershipUnavailable']
                                : start == null
                                ? l10n.rewardNavigationMembershipExpiresAt(
                                    date.toLocal(),
                                  )
                                : start.isAfter(now)
                                ? l10n.rewardNavigationMembershipWaiting(
                                    start.toLocal(),
                                    date.toLocal(),
                                  )
                                : l10n.rewardNavigationMembershipPeriod(
                                    start.toLocal(),
                                    date.toLocal(),
                                  ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                  if (!isPlayMember) return sheet;
                  // Google Playの会員の間、オパールの特典は進まない（所有者の
                  // 判断、2026-12-01）。
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      messageText(
                        l10n.rewardNavigationMembershipPausedByPlay,
                        key: const Key('membershipPausedByPlay'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      sheet,
                    ],
                  );
                },
              ),
            if (!isPlayMember) ...[
              const SizedBox(height: 28),
              Text(
                // キャンペーン中は料金の案内ではなく、キャンペーンの期限を
                // 出す（購入はできない）。ボタンはキャンペーン案内へ進む。
                premium.releaseCampaignActive
                    ? l10n.releaseCampaignEndsNote
                    : t['membershipUpsell'],
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('membershipLearnPremiumButton'),
                // プレミアムへ進むボタンの印は、プレミアムの画面・案内の
                // ダイアログと同じ（以前は「情報」の印だった）。
                icon: const Icon(Icons.workspace_premium_outlined),
                // Once per opening: a second activation in the same
                // frame must not stack a second premium screen.
                onPressed: () async {
                  if (_premiumPushOpen) return;
                  _premiumPushOpen = true;
                  try {
                    await context.push('/premium');
                  } finally {
                    _premiumPushOpen = false;
                  }
                },
                // 1字だけの行を作らない：日本語は最後の語（「詳しく見る」）を
                // 途中で折らず（320pxで「…詳しく見 / る」と折れた）、韓国語の
                // 語も途中で折らない（「보 / 기」）。
                label: messageText(t['membershipDetail'], keepLastPhrase: true),
              ),
            ],
            // ログイン中は、アカウントの操作をここに置く。ログアウトは
            // 元に戻せるのでそのまま行い、アカウント削除は戻せないので
            // 手打ちの確かめと赤文字で念入りに確かめてから、公式サイトの
            // 手続きページを開く。
            if (_owner != null) ...[
              const SizedBox(height: 28),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  key: const Key('membershipSignOutButton'),
                  icon: const Icon(Icons.logout_outlined),
                  // Disabled while an account action runs: a double
                  // tap used to start a second sign-out, which the
                  // auth service refuses with an unhandled error.
                  onPressed: _accountActionBusy
                      ? null
                      : () async {
                          // Checked synchronously, not only through
                          // the disabled state: a second tap can be
                          // delivered before the rebuild that
                          // disables the button.
                          if (_accountActionBusy) return;
                          _accountActionBusy = true;
                          setState(() {});
                          final auth = context.read<GoogleAuthService>();
                          final messenger = ScaffoldMessenger.of(context);
                          final busyText = l10n.communityGoogleAccountBusy;
                          try {
                            await auth.signOut();
                          } catch (error) {
                            debugPrint('Sign-out failed: $error');
                            messenger.showSnackBar(
                              SnackBar(content: Text(busyText)),
                            );
                          } finally {
                            _accountActionBusy = false;
                            if (mounted) setState(() {});
                          }
                        },
                  label: messageText(l10n.membershipSignOut),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                // アカウント削除は取り消せない操作なので、警告色の塗りの
                // ボタンで出す（素の error 色の縁取りボタンではない）。
                child: FilledButton.icon(
                  key: const Key('membershipDeleteAccountButton'),
                  icon: const Icon(Icons.person_remove_outlined),
                  style: warningFilledButtonStyle(context),
                  // Disabled while an account action runs, so a
                  // double tap cannot stack two deletion dialogs
                  // (confirming both would open the page twice).
                  onPressed: _accountActionBusy
                      ? null
                      : () async {
                          if (_accountActionBusy) return;
                          _accountActionBusy = true;
                          setState(() {});
                          try {
                            final deletionOwner = _owner;
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (_) => AccountDeletionConfirmDialog(
                                owner: deletionOwner,
                              ),
                            );
                            if (confirmed == true &&
                                context.mounted &&
                                context.read<GoogleAuthService>().account?.id ==
                                    deletionOwner) {
                              await openAccountDeletionPage(context);
                            }
                          } finally {
                            _accountActionBusy = false;
                            if (mounted) setState(() {});
                          }
                        },
                  label: messageText(l10n.membershipDeleteAccount),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
