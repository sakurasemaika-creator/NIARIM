import 'package:flutter/material.dart';

import '../../utils/app_locale.dart';
import '../../widgets/keep_together_text.dart';
import '../community/google_account_connect.dart';

/// ログインしていないときに出す「Googleアカウントを連携」（オパール・
/// ミッション・契約状態の画面、作品広場の通知の画面）。押すと、その画面の
/// ままGoogleアカウントでログインする（[connectGoogleAccount]）。以前は
/// 「自分の投稿」の画面へ移るだけで、そこの「Googleアカウントを追加」を
/// もう一度押す必要があり、押したボタンの名前と行き先が食い違っていた。
/// ログインの途中は押せない。
///
/// [filled]なら塗りのボタン（その画面でいちばんの操作のとき）、そうでなければ
/// 枠のボタン（ほかに主な操作がある画面）。
class RewardsSignInButton extends StatefulWidget {
  const RewardsSignInButton({
    super.key,
    this.filled = true,
    this.compact = false,
    this.iconOnly = false,
    this.foregroundColor,
  });

  final bool filled;

  /// 1行のバナーに収めるためのボタン（高さは押せる大きさの48px。
  /// 以前は40pxで、押せる大きさの確かめに引っかかった）。
  final bool compact;

  /// 狭いバナーでは文字を出さず印だけにする（文の方が切れないように。
  /// 名前はツールチップと読み上げで伝える）。
  final bool iconOnly;

  /// 印だけのボタンの色。置く面（ログインボーナスの案内の帯はメニューの
  /// 背景色）に合わせる。渡さないと本文の文字色になり、メニューを暗く・
  /// 本文の文字を暗くしたテーマで印が見えなかった。
  final Color? foregroundColor;

  @override
  State<RewardsSignInButton> createState() => _RewardsSignInButtonState();
}

class _RewardsSignInButtonState extends State<RewardsSignInButton> {
  bool _connecting = false;

  Future<void> _connect() async {
    setState(() => _connecting = true);
    try {
      await connectGoogleAccount(context);
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appLocalizationsOf(context);
    final onPressed = _connecting ? null : _connect;
    final icon = Icon(
      Icons.account_circle_outlined,
      color: widget.iconOnly ? widget.foregroundColor : null,
    );
    final label = messageText(
      l10n.communitySignInPromptConnect,
      textAlign: TextAlign.center,
    );
    if (widget.iconOnly) {
      return IconButton.outlined(
        key: const Key('rewardsSignInButton'),
        onPressed: onPressed,
        icon: icon,
        tooltip: l10n.communitySignInPromptConnect,
        color: widget.foregroundColor,
        style: widget.foregroundColor == null
            ? null
            : IconButton.styleFrom(
                foregroundColor: widget.foregroundColor,
                side: BorderSide(
                  color: widget.foregroundColor!.withValues(alpha: 0.5),
                ),
              ),
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      );
    }
    final style = widget.compact
        ? OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 12),
          )
        : null;
    return widget.filled
        ? FilledButton.icon(
            key: const Key('rewardsSignInButton'),
            onPressed: onPressed,
            icon: icon,
            label: label,
            style: style,
          )
        : OutlinedButton.icon(
            key: const Key('rewardsSignInButton'),
            onPressed: onPressed,
            icon: icon,
            label: label,
            style: style,
          );
  }
}
