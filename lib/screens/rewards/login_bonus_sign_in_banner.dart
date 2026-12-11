import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../services/google_auth_service.dart';
import '../../widgets/menu_surface.dart';
import 'rewards_sign_in_button.dart';

/// 未ログインのときだけホーム・作品広場の上に細く出す、ログインボーナスへの
/// 案内。閲覧・作成そのものはログイン不要のため、画面をふさがず、閉じる
/// 操作も要らない（ログインすれば消える）。押すとその場でGoogleアカウント
/// にログインし、ログイン後に当日の訪問が記録されてボーナスの知らせが出る。
///
/// ただし、低い画面や、大きな文字で狭い画面では案内だけで一覧をふさいで
/// しまうので出さない。低い画面では本文の高さより案内が高くなってはみ出し、
/// 大きな文字の狭い画面では一覧の行や空の表示が浮かぶボタンの下へ押し出さ
/// れた（2026-12-07のフルテスト #1060）。案内はあくまで任意のお知らせで、
/// 一覧そのものが優先。
class LoginBonusSignInBanner extends StatelessWidget {
  const LoginBonusSignInBanner({super.key});

  /// Test seam: captures of the signed-in plaza look (store screenshots)
  /// hide the banner without a real sign-in, the same pattern as
  /// CommunityYoutubePlayer.debugPlayerBuilder. False in production.
  /// A notifier so flipping it rebuilds the banner in place.
  static final ValueNotifier<bool> debugForceSignedIn = ValueNotifier(false);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: debugForceSignedIn,
      builder: (context, forced, _) => _build(context, forced),
    );
  }

  Widget _build(BuildContext context, bool forcedSignedIn) {
    final signedIn =
        forcedSignedIn || context.watch<GoogleAuthService?>()?.account != null;
    if (signedIn) return const SizedBox.shrink();
    final media = MediaQuery.of(context);
    // 低い画面（高さ380未満：220・260・300・360の低い画面ではみ出した。
    // 390の横向きでは出す）と、大きな文字で狭い画面（文字2倍・幅400未満：
    // 320〜390幅で一覧が押し出された）。どちらも一覧を優先して出さない。
    // 横向きで高さが足りない画面でも出さない（ヘッダーの段が画面の
    // 半分近くを占め、一覧が数行しか見えなかった）。
    if (media.size.height < 380 ||
        (media.size.width > media.size.height && media.size.height < 500) ||
        (media.textScaler.scale(1) >= 2.0 && media.size.width < 400)) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context)!;
    final sheet = menuSurfaceScheme(context);
    return Container(
      key: const Key('loginBonusSignInBanner'),
      width: double.infinity,
      color: sheet.surface,
      // 文とボタンを1行に並べて約48pxに圧縮する（以前は文の下にボタンが
      // 回り、ホーム・広場の一覧を約50px押し下げていた）。
      padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
      // 左右の安全な領域（切り欠き・3ボタンの帯）の下に文やボタンが出ない
      // よう、中身だけ内側へ置く（色は端まで塗る）。
      child: SafeArea(
        top: false,
        bottom: false,
        child: Row(
          children: [
            Expanded(
              child: Text(
                l10n.loginBonusSignInPrompt,
                style: TextStyle(color: sheet.onSurface),
                // 収まらない言語・大きな文字では2行まで許容し、あふれさせない。
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            // ボタンは自分の幅で出し、文の方が折り返す。ただし大きな文字で
            // ボタンだけで画面を超えないよう、幅の上限を付ける。
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: media.size.width * 0.62),
              child: const RewardsSignInButton(filled: false, compact: true),
            ),
          ],
        ),
      ),
    );
  }
}
