import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../services/google_auth_service.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/menu_surface.dart';
import 'rewards_sign_in_button.dart';

/// 未ログインのときだけホーム・作品広場の上に細く出す、ログインボーナスへの
/// 案内。閲覧・作成そのものはログイン不要のため、画面をふさがず、閉じる
/// 操作も要らない（ログインすれば消える）。押すとその場でGoogleアカウント
/// にログインし、ログイン後に当日の訪問が記録されてボーナスの知らせが出る。
class LoginBonusSignInBanner extends StatelessWidget {
  const LoginBonusSignInBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final signedIn = context.watch<GoogleAuthService?>()?.account != null;
    if (signedIn) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final sheet = menuSurfaceScheme(context);
    return Container(
      key: const Key('loginBonusSignInBanner'),
      width: double.infinity,
      color: sheet.surface,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: ActionBesideOrBelow(
        text: messageText(
          l10n.loginBonusSignInPrompt,
          style: TextStyle(color: sheet.onSurface),
        ),
        action: const RewardsSignInButton(filled: false),
      ),
    );
  }
}
