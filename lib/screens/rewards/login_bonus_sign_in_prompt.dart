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
///
/// 連打で重ならないよう、開いている間は次を開かない。ただしダイアログが
/// 答えられないまま画面ごと取り除かれると[showDialog]のFutureは完了
/// しないため、Futureの完了だけに頼るとガードが解けず、その後二度と
/// 出せなくなる。ダイアログ自身の破棄でもガードを解く（古いダイアログの
/// 破棄で新しく開いたもののガードを解かないよう、印を照合する）。
Object? _loginBonusInviteOpenToken;

Future<bool> showLoginBonusSignInInvite(BuildContext context) async {
  if (_loginBonusInviteOpenToken != null) return false;
  final token = Object();
  _loginBonusInviteOpenToken = token;
  void release() {
    if (identical(_loginBonusInviteOpenToken, token)) {
      _loginBonusInviteOpenToken = null;
    }
  }

  try {
    return await _showLoginBonusSignInInvite(context, onDispose: release);
  } finally {
    release();
  }
}

Future<bool> _showLoginBonusSignInInvite(
  BuildContext context, {
  required VoidCallback onDispose,
}) async {
  var answered = false;
  void answer(BuildContext dialogContext, bool value) {
    if (answered) return;
    answered = true;
    Navigator.pop(dialogContext, value);
  }

  return await showDialog<bool>(
        context: context,
        builder: (_) =>
            _LoginBonusInviteDialog(onDispose: onDispose, onAnswer: answer),
      ) ??
      false;
}

class _LoginBonusInviteDialog extends StatefulWidget {
  const _LoginBonusInviteDialog({
    required this.onDispose,
    required this.onAnswer,
  });

  final VoidCallback onDispose;
  final void Function(BuildContext dialogContext, bool value) onAnswer;

  @override
  State<_LoginBonusInviteDialog> createState() =>
      _LoginBonusInviteDialogState();
}

class _LoginBonusInviteDialogState extends State<_LoginBonusInviteDialog> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      key: const Key('loginBonusSignInInviteDialog'),
      title: Text(l10n.loginBonusSignInInviteTitle),
      content: Text(l10n.loginBonusSignInInviteBody),
      actions: [
        TextButton(
          key: const Key('loginBonusSignInInviteSkip'),
          onPressed: () => widget.onAnswer(context, false),
          child: Text(l10n.loginBonusSignInInviteSkip),
        ),
        FilledButton(
          key: const Key('loginBonusSignInInviteSignIn'),
          onPressed: () => widget.onAnswer(context, true),
          child: Text(l10n.loginBonusSignInInviteSignIn),
        ),
      ],
    );
  }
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
