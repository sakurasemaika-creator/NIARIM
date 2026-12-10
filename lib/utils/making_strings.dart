import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';

/// メイキング・読み上げの画面の文言（ARBの`making…`のキー）。
abstract final class MakingStrings {
  static AppLocalizations _l(BuildContext context) =>
      AppLocalizations.of(context)!;

  static String recordProject(BuildContext context) =>
      _l(context).makingRecordProject;

  static String recordProjectHint(BuildContext context) =>
      _l(context).makingRecordProjectHint;

  static String startFrame(BuildContext context) =>
      _l(context).makingStartFrame;

  static String playMaking(BuildContext context) => _l(context).makingPlay;

  static String makingTitle(BuildContext context) => _l(context).makingTitle;

  static String makingEmpty(BuildContext context) => _l(context).makingEmpty;

  /// 記録はオンだがまだ何も記録していないとき（以前は記録がオンでも「記録を
  /// ONにしてください」と言った）。
  static String makingEmptyRecordingOn(BuildContext context) =>
      _l(context).makingEmptyRecordingOn;
  static String loadFailed(BuildContext context) =>
      _l(context).makingLoadFailed;

  static String storageLimit(BuildContext context) =>
      _l(context).makingStorageLimit;

  static String formatWebm(BuildContext context) =>
      _l(context).makingFormatWebm;

  static String exportLabel(BuildContext context) =>
      _l(context).makingExportLabel;

  static String exportComplete(BuildContext context) =>
      _l(context).makingExportComplete;

  static String exportFailed(BuildContext context) =>
      _l(context).makingExportFailed;

  static String deleteHistory(BuildContext context) =>
      _l(context).makingDeleteHistory;

  static String deleteHistoryConfirm(BuildContext context) =>
      _l(context).makingDeleteHistoryConfirm;

  static String deleteFailed(BuildContext context) =>
      _l(context).makingDeleteFailed;

  static String historyDeleted(BuildContext context) =>
      _l(context).makingHistoryDeleted;

  static String frameCounter(BuildContext context, int current, int total) =>
      _l(context).makingFrameCounter(current, total);

}
