import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/tolerant_preferences.dart';

/// アプリの評価依頼（所有者の決定、2026-12-24）。
///
/// 依頼の機会は3つだけ。
/// - 書き出しが完了するたびに毎回、Google Play の In-App Review API を
///   呼ぶ（表示されるかどうかは Google 側の表示制限に委ねる）。
/// - 作品広場の視聴時間が累計30分たまるごとに1回。ただし暦月で月1回
///   まで（[recordPlazaViewing]）。
/// - 設定画面の「アプリを評価する」常設導線から、ストアの掲載ページを
///   開く（[openStoreListing]）。こちらは表示制限を受けない。
///
/// 初回起動時・作業中・課金直後には出さない（呼び出し側がその場面で
/// 呼ばないことで守る）。事前に満足度を聞いて選別したり、報酬と引き
/// 換えにしたり、高評価を依頼したりはしない。文言も中立に保つ。
///
/// In-App Review のポップアップは Android だけ有効にする。Windows 版
/// にはこのプラグインのネイティブ実装が無く、呼ぶと例外になるため、
/// 書き出し完了・広場視聴では何もしない（クラッシュさせない）。設定の
/// 常設導線だけは Windows でも Microsoft Store のレビュー画面を開ける
/// ので、そちらは有効にする。
class ReviewPromptService {
  ReviewPromptService({
    bool? isAndroid,
    bool? isWindows,
    Future<bool> Function()? requestReview,
    Future<void> Function()? openStoreListing,
    DateTime Function()? now,
  }) : _isAndroid = isAndroid ?? (!kIsWeb && Platform.isAndroid),
       _isWindows = isWindows ?? (!kIsWeb && Platform.isWindows),
       _requestReview = requestReview ?? _requestReviewFromPlugin,
       _openStoreListing = openStoreListing ?? _openStoreListingFromPlugin,
       _now = now ?? DateTime.now;

  /// アプリ全体で使う1つ。テストでは差し替えたものを渡す。
  static final ReviewPromptService instance = ReviewPromptService();

  /// 作品広場で依頼するまでの累計視聴時間。
  static const Duration plazaViewingThreshold = Duration(minutes: 30);

  /// Microsoft Store の製品ID（Partner Center で予約した NIARIM）。
  /// 設定の常設導線を Windows で開くために使う。
  static const String microsoftStoreId = '9N1M29B6ZLPQ';

  static const String _plazaMillisKey = 'reviewPrompt.plazaViewingMillis.v1';
  static const String _plazaMonthKey = 'reviewPrompt.plazaLastRequestMonth.v1';

  final bool _isAndroid;
  final bool _isWindows;
  final Future<bool> Function() _requestReview;
  final Future<void> Function() _openStoreListing;
  final DateTime Function() _now;

  /// 広場視聴の記録を直列化する。複数の広場画面が重なっていても、
  /// 累計の読み書きが競合して二重に依頼しないようにする。
  Future<void> _plazaQueue = Future<void>.value();

  static Future<bool> _requestReviewFromPlugin() async {
    final inAppReview = InAppReview.instance;
    if (!await inAppReview.isAvailable()) return false;
    await inAppReview.requestReview();
    return true;
  }

  static Future<void> _openStoreListingFromPlugin() {
    return InAppReview.instance.openStoreListing(
      microsoftStoreId: microsoftStoreId,
    );
  }

  /// 書き出し完了のたびに呼ぶ。Android 以外では何もしない。
  /// 依頼を試みたら true。失敗しても書き出しの完了表示を妨げないよう、
  /// 例外はここで吸収する。
  Future<bool> requestAfterExport() async {
    if (!_isAndroid) return false;
    try {
      return await _requestReview();
    } catch (error) {
      debugPrint('In-app review request after export failed: $error');
      return false;
    }
  }

  /// 設定画面の常設導線。Android は Google Play、Windows は
  /// Microsoft Store のレビュー画面を開く。それ以外の環境では開けず
  /// false を返す（呼び出し側が知らせを出す）。
  Future<bool> openStoreListing() async {
    if (!_isAndroid && !_isWindows) return false;
    try {
      await _openStoreListing();
      return true;
    } catch (error) {
      debugPrint('Opening the store listing for a review failed: $error');
      return false;
    }
  }

  /// 作品広場を見ていた時間 [elapsed] を累計へ足す。累計が
  /// [plazaViewingThreshold] に達したら1回だけ依頼し、その月の
  /// 依頼済みとして記録する。同じ暦月に既に依頼していたら依頼せず、
  /// たまった分は消費して次はまた30分見てからにする（月1回まで）。
  /// 依頼を試みたら true。
  Future<bool> recordPlazaViewing(Duration elapsed) {
    final result = _plazaQueue.then((_) => _recordPlazaViewing(elapsed));
    // 次の記録が前の失敗で止まらないよう、待ち行列は常に成功でつなぐ。
    _plazaQueue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<bool> _recordPlazaViewing(Duration elapsed) async {
    if (!_isAndroid || elapsed <= Duration.zero) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final thresholdMillis = plazaViewingThreshold.inMilliseconds;
      var accumulated =
          (prefs.readInt(_plazaMillisKey) ?? 0) + elapsed.inMilliseconds;
      if (accumulated < thresholdMillis) {
        await prefs.setInt(_plazaMillisKey, accumulated);
        return false;
      }
      // 30分を超えた端数は次の累計へ残し、たまった30分ぶんは消費する。
      // 一度に何時間ぶんが来ても依頼は1回だけ（月1回までの上限もある）。
      accumulated %= thresholdMillis;
      final month = _monthKey(_now());
      if (prefs.readString(_plazaMonthKey) == month) {
        await prefs.setInt(_plazaMillisKey, accumulated);
        return false;
      }
      // 依頼の前に記録する。表示されなかった・失敗したときも今月は
      // 依頼済みとして扱い、短い間隔で繰り返し呼ばない。
      await prefs.setInt(_plazaMillisKey, accumulated);
      await prefs.setString(_plazaMonthKey, month);
      try {
        await _requestReview();
      } catch (error) {
        debugPrint('In-app review request from the plaza failed: $error');
      }
      return true;
    } catch (error) {
      // 保存領域が使えなくても広場の視聴を妨げない。
      debugPrint('Recording plaza viewing time failed: $error');
      return false;
    }
  }

  static String _monthKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';
}
