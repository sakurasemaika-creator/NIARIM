import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../models/community_work.dart';

/// コミュニティ画面のフローティング動画プレビューウィンドウの表示状態
/// （どの作品を表示中か・ウィンドウの位置とサイズ）を保持するサービス。
///
/// 「動画を再生しながら他の画面を閲覧し続けられる」という要件を満たす
/// ため、この状態は特定の画面（`CommunityScreen`等）のStateではなく
/// アプリ全体で共有されるProviderとして持ち、`app.dart`の
/// `MaterialApp.router`の`builder`（ルーティングされる画面の外側、
/// 常に生き続ける層）でこの状態を監視してウィンドウを描画する。
/// これにより、コミュニティ画面から他の画面へ遷移してもウィンドウは
/// 消えない。
class CommunityPreviewService extends ChangeNotifier {
  CommunityWork? _work;
  CommunityWork? get work => _work;

  Offset? _position;
  Offset? get position => _position;

  /// YouTube requires a player viewport of at least 200 × 200.
  /// https://developers.google.com/youtube/iframe_api_reference#Requirements
  static const double minSide = 200;

  /// 動画エリアの長い辺の上限。画面に入らないときは、呼び出し側でさらに絞る。
  static const double maxSide = 640;

  /// Minimum height of one controls row, outside the player rectangle.
  /// The view may use taller or multiple rows for localized, scaled text.
  static const double controlBarHeight = 48;

  /// 動画の形（幅÷高さ）。浮かぶプレビューは動画と同じ形にする（所有者の
  /// 依頼、2026-12-02「フローティングプレビューの縦横比は再生する動画に
  /// 比例するようにしてほしい」）。作品を作ったキャンバスの大きさから求め、
  /// 分からなければ縦画面の作品は9:16、横画面は16:9。
  static double aspectOf(CommunityWork work) {
    final w = work.projectCanvasWidth;
    final h = work.projectCanvasHeight;
    final aspect = w > 0 && h > 0 ? w / h : (work.isShort ? 9 / 16 : 16 / 9);
    return aspect.clamp(1 / 4, 4).toDouble();
  }

  /// 動画と同じ形でいちばん小さい動画エリア（短い辺がYouTubeの要件の200）。
  /// 横長の16:9は356×200、縦長の9:16は200×356。
  static Size smallestPlayerFor(double aspect) => aspect >= 1
      ? Size(minSide * aspect, minSide)
      : Size(minSide, minSide / aspect);

  /// その形で、長い辺が[maxSide]になる倍率（いちばん小さい形より狭くはしない）。
  static double largestScaleFor(double aspect) =>
      math.max(1, maxSide / smallestPlayerFor(aspect).longestSide);

  /// 倍率[scale]のときの動画エリア（画面に収める前）。
  static Size playerSizeAt(double aspect, double scale) =>
      smallestPlayerFor(aspect) *
      scale.clamp(1.0, largestScaleFor(aspect)).toDouble();

  // The desired size survives viewport changes and videos of another shape:
  // it is a scale over the smallest player of the video's shape. The view
  // fits it on the screen without mutating this state during layout.
  double _scale = 1;

  /// 利用者が選んだ大きさ（いちばん小さい形に対する倍率、1以上）。
  /// 最初はいちばん小さい形（所有者の依頼「デフォルトサイズもっと小さく」）。
  double get scale => _scale;

  /// 動画エリアの大きさ（この矩形の上には何も重ねてはいけない）。
  Size playerSizeFor(double aspect) => playerSizeAt(aspect, _scale);

  /// ウィンドウ全体の大きさ（動画エリア＋コントロールバー）。
  Size sizeFor(double aspect) {
    final player = playerSizeFor(aspect);
    return Size(player.width, player.height + controlBarHeight);
  }

  double? _startSeconds;

  /// どこから再生を始めるか（作品の詳細の再生欄から下へ送って小さくした
  /// ときの、その時点の再生位置）。nullなら先頭から。
  double? get startSeconds => _startSeconds;

  bool _startPlaying = true;

  /// 開いたときに再生するか（詳細で止めていた動画は止めたまま小さくする）。
  bool get startPlaying => _startPlaying;

  void show(CommunityWork work, {double? startSeconds, bool playing = true}) {
    // Made-for-kids works never enter the floating preview (the same
    // restriction as the detail screen's swipe-to-miniplayer): they play
    // on the detail screen, where the comments-disabled explanation is.
    if (work.youtubeMadeForKids) return;
    _work = work;
    _startSeconds = startSeconds;
    _startPlaying = playing;
    notifyListeners();
  }

  void close() {
    _work = null;
    notifyListeners();
  }

  void updatePosition(Offset position) {
    _position = position;
    notifyListeners();
  }

  /// Resize within player limits. The view never shows a player under
  /// 200 × 200; where that does not fit it presents controls and a details
  /// link without mounting a player.
  void updateScale(double scale) {
    _scale = scale.clamp(1.0, maxSide / minSide).toDouble();
    notifyListeners();
  }
}
