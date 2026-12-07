import 'package:flutter/material.dart';

import '../../../config/accent_text_theme.dart';
import '../../../l10n/app_localizations.dart';

/// キャンバス・タイムラインから「保存して戻る」で開いた保存の画面の印。
///
/// この下の保存のダイアログは「保存」（この画面に残る）と「保存して戻る」
/// （保存したらこの画面を閉じて作品の一覧へ戻る）の2つを出す（所有者の判断、
/// 2026-11-30。以前は保存した後も保存の画面に残り、戻るを押してやっと一覧へ
/// 戻った）。保存の画面をほかの所（キャンバスの保存ボタン等）から開いたときは
/// 今までどおり「保存」だけ。
class SaveThenReturnScope extends InheritedWidget {
  const SaveThenReturnScope({super.key, required super.child});

  /// [context]の保存の画面が「保存して戻る」から開いたものか。
  static bool of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SaveThenReturnScope>() != null;

  @override
  bool updateShouldNotify(SaveThenReturnScope oldWidget) => false;
}

/// 「保存して戻る」を出すときの「保存」ボタンの見た目（文字のボタン。主の
/// 操作は「保存して戻る」）。
ButtonStyle quietSaveButtonStyle(BuildContext context) =>
    FilledButton.styleFrom(
      backgroundColor: Colors.transparent,
      foregroundColor: AccentTextTheme.of(context),
      elevation: 0,
    );

/// 保存のダイアログの「保存して戻る」ボタン。[onPressed]がnullなら押せない
/// （保存中）。
Widget saveAndReturnButton(
  BuildContext context, {
  required VoidCallback? onPressed,
}) => FilledButton(
  key: const Key('saveDialogSaveAndReturn'),
  onPressed: onPressed,
  child: Text(
    AppLocalizations.of(context)!.timelineBackToProjectListSaveButton,
  ),
);
