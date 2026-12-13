import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../../../l10n/community_plaza_labels.dart';
import '../../../l10n/reward_navigation_labels.dart';
import '../../../services/community_service.dart';
import '../../../services/google_auth_service.dart';
import '../../../services/premium_service.dart';
import '../google_account_connect.dart';

/// 作品広場の右上ハンバーガーメニュー。
///
/// オパール・特典、プレミアム、アカウント・契約状態は広場に入っても
/// 見たくなるので、ホームへ戻らなくても開けるようにする。ヘルプも
/// ここへ移し、ヘッダーはベル／目／ハンバーガーの3つに保つ。
class CommunityPlazaMenuButton extends StatelessWidget {
  const CommunityPlazaMenuButton({
    super.key,
    required this.onMyWorks,
    required this.onMuteSettings,
    required this.onBlockedUsers,
  });

  final VoidCallback onMyWorks;
  final VoidCallback onMuteSettings;
  final VoidCallback onBlockedUsers;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return IconButton(
      key: const Key('communityPlazaMenuButton'),
      icon: const Icon(Icons.menu),
      tooltip: l10n.communityPlazaMenuTooltip,
      onPressed: () => showCommunityPlazaMenu(
        context,
        onMyWorks: onMyWorks,
        onMuteSettings: onMuteSettings,
        onBlockedUsers: onBlockedUsers,
      ),
    );
  }
}

bool _plazaMenuOpen = false;

Future<void> showCommunityPlazaMenu(
  BuildContext context, {
  required VoidCallback onMyWorks,
  required VoidCallback onMuteSettings,
  required VoidCallback onBlockedUsers,
}) async {
  // A double tap on the menu button must not stack two menus (closing
  // one would reveal the other, possibly showing the previous
  // account after a switch).
  if (_plazaMenuOpen) return;
  _plazaMenuOpen = true;
  try {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: EdgeInsets.only(
            top: MediaQuery.paddingOf(dialogContext).top + 52,
            right: 12,
            left: 12,
            bottom: 12,
          ),
          child: Material(
            key: const Key('communityPlazaMenu'),
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 340,
                // 高さの小さい画面（分割表示など）でも負にならないようにする。
                // 負のmaxHeightは非正規化の制約として例外になる。
                maxHeight:
                    (MediaQuery.sizeOf(dialogContext).height -
                            MediaQuery.paddingOf(dialogContext).top -
                            76)
                        .clamp(0.0, double.infinity),
              ),
              child: _PlazaMenuBody(
                parentContext: context,
                onMyWorks: onMyWorks,
                onMuteSettings: onMuteSettings,
                onBlockedUsers: onBlockedUsers,
              ),
            ),
          ),
        ),
      ),
    );
  } finally {
    _plazaMenuOpen = false;
  }
}

class _PlazaMenuBody extends StatefulWidget {
  const _PlazaMenuBody({
    required this.parentContext,
    required this.onMyWorks,
    required this.onMuteSettings,
    required this.onBlockedUsers,
  });

  final BuildContext parentContext;
  final VoidCallback onMyWorks;
  final VoidCallback onMuteSettings;
  final VoidCallback onBlockedUsers;

  @override
  State<_PlazaMenuBody> createState() => _PlazaMenuBodyState();
}

class _PlazaMenuBodyState extends State<_PlazaMenuBody> {
  bool _switchDialogOpen = false;
  int? _balance;
  String? _balanceAccountId;

  void _loadBalance(String? accountId) {
    if (_balanceAccountId == accountId) return;
    _balanceAccountId = accountId;
    _balance = null;
    final api = context.read<CommunityService>().api;
    if (accountId == null || api == null) return;
    unawaited(
      api
          .myRewardState()
          .then((state) {
            if (!mounted || _balanceAccountId != accountId) return;
            final balance = state['balanceCoins'];
            if (balance is int) setState(() => _balance = balance);
          })
          .catchError((Object _) {}),
    );
  }

  void _closeThen(VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  Future<void> _switchAccount() async {
    // A double tap on the account row must not stack two switch
    // dialogs: the lower one would still name the previous account
    // after a switch, and answering it could switch again.
    if (_switchDialogOpen) return;
    _switchDialogOpen = true;
    try {
      await _switchAccountOnce();
    } finally {
      _switchDialogOpen = false;
    }
  }

  Future<void> _switchAccountOnce() async {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.read<GoogleAuthService?>();
    final account = auth?.account;
    final premium = context.read<PremiumService?>()?.isPremium ?? false;
    final plan = premium
        ? l10n.communityPlazaMenuPremiumPlan
        : l10n.communityPlazaMenuFreePlan;
    final name = account?.displayName?.trim().isNotEmpty == true
        ? account!.displayName!.trim()
        : (account?.email ?? '');
    var answered = false;
    final add = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('communityPlazaAccountSwitchDialog'),
        title: Text(l10n.communityPlazaMenuSwitchAccount),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(child: Text(_initial(name))),
              title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(plan),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.communityPlazaMenuInUse,
                    style: TextStyle(
                      color: Theme.of(dialogContext).colorScheme.primary,
                    ),
                  ),
                  Icon(
                    Icons.check,
                    color: Theme.of(dialogContext).colorScheme.primary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('communityPlazaAddAccountButton'),
              onPressed: () {
                // One answer only: a double tap while the dialog is
                // closing must not also pop the menu underneath (the
                // code below pops it once, on purpose).
                if (answered) return;
                answered = true;
                Navigator.of(dialogContext).pop(true);
              },
              icon: const Icon(Icons.add),
              label: Text(l10n.communityPlazaMenuAddAccount),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.communityPlazaMenuSwitchNote,
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
    if (add != true || !mounted) return;
    final parentContext = widget.parentContext;
    Navigator.of(context).pop();
    // 既にログインしていてもアカウント選択が出る（作品管理の切替と同じ）。
    // 選択画面で別のアカウントを選ぶ／追加すると、そのアカウントに変わる。
    if (parentContext.mounted) {
      await connectGoogleAccount(parentContext);
    }
  }

  String _initial(String name) =>
      name.isEmpty ? '?' : String.fromCharCode(name.runes.first);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final account = context.watch<GoogleAuthService?>()?.account;
    _loadBalance(account?.id);
    final premium = context.watch<PremiumService?>()?.isPremium ?? false;
    final plan = premium
        ? l10n.communityPlazaMenuPremiumPlan
        : l10n.communityPlazaMenuFreePlan;
    final name = account?.displayName?.trim().isNotEmpty == true
        ? account!.displayName!.trim()
        : (account?.email ?? l10n.communitySignInPromptConnect);
    final primary = Theme.of(context).colorScheme.primary;

    Widget item({
      required Key key,
      required IconData icon,
      required String title,
      String? subtitle,
      required VoidCallback onTap,
    }) => ListTile(
      key: key,
      leading: Icon(icon, color: primary),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            key: const Key('communityPlazaMenuAccount'),
            leading: CircleAvatar(child: Text(_initial(name))),
            title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              account == null ? plan : l10n.communityPlazaMenuTapToSwitch(plan),
            ),
            trailing: account == null
                ? const Icon(Icons.chevron_right)
                : const Icon(Icons.unfold_more),
            onTap: account == null
                ? () => _closeThen(
                    () => unawaited(connectGoogleAccount(widget.parentContext)),
                  )
                : _switchAccount,
          ),
          const Divider(height: 1),
          item(
            key: const Key('communityPlazaMenuMyWorks'),
            icon: Icons.play_arrow,
            title: l10n.communityMyWorksTitle,
            onTap: () => _closeThen(widget.onMyWorks),
          ),
          item(
            key: const Key('communityPlazaMenuRewards'),
            icon: Icons.diamond_outlined,
            title: RewardNavigationLabels.of(context)['hub'],
            subtitle: _balance == null
                ? null
                : l10n.communityPlazaMenuBalance(_balance!),
            onTap: () =>
                _closeThen(() => widget.parentContext.push('/rewards')),
          ),
          item(
            key: const Key('communityPlazaMenuPremium'),
            icon: Icons.star_outline,
            title: l10n.premiumScreenTitle,
            subtitle: l10n.communityPlazaMenuPremiumCheck,
            onTap: () =>
                _closeThen(() => widget.parentContext.push('/premium')),
          ),
          item(
            key: const Key('communityPlazaMenuMembership'),
            icon: Icons.account_circle_outlined,
            title: RewardNavigationLabels.of(context)['membership'],
            onTap: () =>
                _closeThen(() => widget.parentContext.push('/membership')),
          ),
          item(
            key: const Key('communityPlazaMenuMuteSettings'),
            icon: Icons.visibility_off_outlined,
            title: CommunityPlazaLabels.of(context).muteSettings,
            subtitle: l10n.communityPlazaMenuMuteSettingsSub,
            onTap: () => _closeThen(widget.onMuteSettings),
          ),
          item(
            key: const Key('communityPlazaMenuBlockedUsers'),
            icon: Icons.block,
            title: l10n.communityBlockedUsers,
            onTap: () => _closeThen(widget.onBlockedUsers),
          ),
          item(
            key: const Key('communityPlazaMenuHelp'),
            icon: Icons.help_outline,
            title: l10n.layerPanelHelpTooltip,
            onTap: () => _closeThen(
              () => widget.parentContext.push(
                '/help?topic=${Uri.encodeComponent('作品広場')}',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
