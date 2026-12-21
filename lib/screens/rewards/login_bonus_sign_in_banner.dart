import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../services/google_auth_service.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/menu_surface.dart';
import 'rewards_sign_in_button.dart';

/// 未ログインのときだけホーム・作品広場の上に細く出す、ログインボーナスへの
/// 案内。閲覧・作成そのものはログイン不要のため画面をふさがない。毎画面に
/// 繰り返すので、その起動の間だけ閉じられる（次回起動でまた出る）。
/// 押すとその場でGoogleアカウントにログインし、ログイン後に当日の訪問が
/// 記録されてボーナスの知らせが出る。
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

  /// この起動で閉じたか（ホームと広場で共通。次回起動で戻る）。
  static final ValueNotifier<bool> dismissed = ValueNotifier(false);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: dismissed,
      builder: (context, isDismissed, _) => isDismissed
          ? const SizedBox.shrink()
          : ValueListenableBuilder<bool>(
              valueListenable: debugForceSignedIn,
              builder: (context, forced, _) => _build(context, forced),
            ),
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
      // 文とボタンを1行に並べて48pxに圧縮する（以前は文の下にボタンが
      // 回り、ホーム・広場の一覧を約50px押し下げていた）。
      padding: const EdgeInsets.fromLTRB(16, 0, 6, 0),
      // 左右の安全な領域（切り欠き・3ボタンの帯）の下に文やボタンが出ない
      // よう、中身だけ内側へ置く（色は端まで塗る）。
      child: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 文字のボタンを出すと文が2行に収まらず「…」で切れる幅では、
            // ボタンを印だけにして文の幅を確保する（320〜430pxの多くの
            // 言語で切れていた。ボタンの名前はツールチップ・読み上げで
            // 伝わる）。文は切らず、必要な行数だけ折り返す。
            // 閉じるボタンが付いて文の幅が狭くなった分、文は少し小さくして
            // 帯が伸びないようにする（14pxでは390px幅の西・仏語で文が
            // 4行になり、帯が72pxに伸びて一覧を押し下げた。13pxなら3行）。
            final promptStyle = DefaultTextStyle.of(context).style.merge(
              TextStyle(color: sheet.onSurface, fontSize: 13, height: 1.3),
            );
            final promptWidth = _textWidth(
              context,
              l10n.loginBonusSignInPrompt,
              promptStyle,
            );
            // ボタンの文字は見出し書体・太字で描かれる（テーマの
            // outlinedButtonTheme）。labelLarge（本文書体）のまま測ると
            // 実幅よりずっと狭く出て、320〜360pxで文字入りのボタンを
            // 出してしまい、ボタンの名前が2行に折れて帯が62pxに伸び、
            // 文も3行に潰れていた（2026-12-15全画面撮影で確認）。
            final buttonLabelStyle =
                Theme.of(context).outlinedButtonTheme.style?.textStyle?.resolve(
                  const <WidgetState>{},
                ) ??
                Theme.of(context).textTheme.labelLarge;
            final buttonWidth =
                _textWidth(
                  context,
                  l10n.communitySignInPromptConnect,
                  buttonLabelStyle,
                ) +
                // 印24＋間8＋左右の余白24＋枠2。
                58;
            final lineWidth = constraints.maxWidth - buttonWidth - 8 - 48;
            // 下の幅の上限（画面幅の62%）でボタンを潰すと名前が折れる
            // ので、上限に収まることも文字入りの条件にする。
            final labelled =
                lineWidth >= 72 &&
                promptWidth <= lineWidth * 2 * 0.94 &&
                buttonWidth <= media.size.width * 0.62;
            return Row(
              children: [
                Expanded(
                  // 韓国語の語の途中で行を変えない（「받 / 을」と切れた）。
                  child: messageText(
                    l10n.loginBonusSignInPrompt,
                    style: promptStyle,
                  ),
                ),
                const SizedBox(width: 8),
                if (labelled)
                  // ボタンは自分の幅で出し、文の方が折り返す。ただし大きな
                  // 文字でボタンだけで画面を超えないよう、幅の上限を付ける。
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: media.size.width * 0.62,
                    ),
                    child: const RewardsSignInButton(
                      filled: false,
                      compact: true,
                    ),
                  )
                else
                  RewardsSignInButton(
                    filled: false,
                    compact: true,
                    iconOnly: true,
                    foregroundColor: sheet.onSurface,
                  ),
                IconButton(
                  key: const Key('loginBonusSignInBannerClose'),
                  // 印は18pxのまま、押せる所は48×48にする（36pxでは
                  // スマホの48px基準に足りなかった）。帯の高さは隣の
                  // ログインボタンで既に48pxあり、幅の増分は右の余白を
                  // 詰めて半分に抑える（文の幅の判定も48pxで数える）。
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: AppLocalizations.of(context)!.commonClose,
                  color: sheet.onSurfaceVariant,
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: () => dismissed.value = true,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  double _textWidth(BuildContext context, String text, TextStyle? style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.localeOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}
