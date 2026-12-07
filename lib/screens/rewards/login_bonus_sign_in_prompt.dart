import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../../services/google_auth_service.dart';
import '../../utils/tolerant_preferences.dart';
import '../community/google_account_connect.dart';

/// 初回起動のログインボーナスのお誘いを出したかどうか（この端末だけ）。
const String kLoginBonusSignInInviteShownKey =
    'login_bonus.sign_in_invite.shown';

/// 「Googleアカウントでログインしてログインボーナスを受け取りますか？」
/// のお誘い。真なら「Googleでログイン」、偽なら「ログインしない」
/// （閉じたときも偽）。ログイン自体はここでは行わない。呼び出し側が
/// [connectGoogleAccount]へ進む。
Future<bool> showLoginBonusSignInInvite(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          key: const Key('loginBonusSignInInviteDialog'),
          title: Text(l10n.loginBonusSignInInviteTitle),
          content: Text(l10n.loginBonusSignInInviteBody),
          actions: [
            TextButton(
              key: const Key('loginBonusSignInInviteSkip'),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n.loginBonusSignInInviteSkip),
            ),
            FilledButton(
              key: const Key('loginBonusSignInInviteSignIn'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l10n.loginBonusSignInInviteSignIn),
            ),
          ],
        ),
      ) ??
      false;
}

/// 初回起動のチュートリアルのあとに1度だけ、ログインボーナスの
/// ログインのお誘いを出す。ログイン済みのとき・すでに出したときは
/// 何もしない。「ログインしない」を選んでも、引き出しの
/// 「ログインボーナス」やオパール画面のボタンからあとでログインできる。
/// （初回起動に規約同意の画面は無いため、初回起動の流れの終わりである
/// チュートリアルのあとを合図にする。）
Future<void> maybeShowFirstLaunchLoginBonusInvite(BuildContext context) async {
  if (context.read<GoogleAuthService?>()?.account != null) return;
  final preferences = await SharedPreferences.getInstance();
  if (preferences.readBool(kLoginBonusSignInInviteShownKey) == true) {
    return;
  }
  await preferences.setBool(kLoginBonusSignInInviteShownKey, true);
  if (!context.mounted) return;
  if (await showLoginBonusSignInInvite(context) && context.mounted) {
    await connectGoogleAccount(context);
  }
}
