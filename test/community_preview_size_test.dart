import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/services/community_preview_service.dart';

CommunityWork _work({int width = 0, int height = 0, bool isShort = false}) =>
    CommunityWork(
      id: 'abcdefghijk',
      title: 'Preview',
      authorId: 'author',
      authorName: 'Author',
      viewCount: 0,
      likeCount: 0,
      bookmarkCount: 0,
      postedAt: DateTime.utc(2026),
      durationSeconds: 10,
      thumbnailColorIndex: 0,
      projectCanvasWidth: width,
      projectCanvasHeight: height,
      isShort: isShort,
    );

void main() {
  // YouTubeの埋め込みプレーヤーには最小200×200pxの要件がある。
  // 動画エリアがこれを割ると規約を満たせないため、利用者がリサイズ
  // ハンドルをどう動かしても割れないことを機械的に確かめる。
  const minPlayerSide = 200.0;

  // 所有者の依頼（2026-12-02）：「フローティングプレビューの縦横比は再生する
  // 動画に比例するようにしてほしい」。動画の形は作品を作ったキャンバスの
  // 大きさ、分からなければ縦画面は9:16・横画面は16:9。
  test('the shape follows the video', () {
    expect(
      CommunityPreviewService.aspectOf(_work(width: 1920, height: 1080)),
      closeTo(16 / 9, 1e-9),
    );
    expect(
      CommunityPreviewService.aspectOf(_work(width: 1080, height: 1920)),
      closeTo(9 / 16, 1e-9),
    );
    expect(
      CommunityPreviewService.aspectOf(_work(width: 1080, height: 1080)),
      1,
    );
    expect(
      CommunityPreviewService.aspectOf(_work(isShort: true)),
      closeTo(9 / 16, 1e-9),
    );
    expect(CommunityPreviewService.aspectOf(_work()), closeTo(16 / 9, 1e-9));
  });

  test('the smallest window keeps the shape with a 200px short side', () {
    // 所有者の依頼「デフォルトサイズもっと小さく」：最初はいちばん小さい形。
    final s = CommunityPreviewService();
    expect(s.scale, 1);
    expect(s.playerSizeFor(16 / 9).width, closeTo(355.56, .01));
    expect(s.playerSizeFor(16 / 9).height, minPlayerSide);
    expect(s.playerSizeFor(9 / 16).width, minPlayerSide);
    expect(s.playerSizeFor(9 / 16).height, closeTo(355.56, .01));
    expect(s.playerSizeFor(1), const Size(200, 200));
  });

  test('どこまで縮めても動画エリアは200×200を割らない', () {
    final s = CommunityPreviewService();
    for (final scale in [-9999.0, 0.0, 0.1, 0.5, 1.0]) {
      s.updateScale(scale);
      for (final aspect in [16 / 9, 9 / 16, 1.0, 4.0, 0.25]) {
        final player = s.playerSizeFor(aspect);
        expect(player.shortestSide, greaterThanOrEqualTo(minPlayerSide));
      }
    }
  });

  test('the long side stops at 640 and the shape is kept', () {
    final s = CommunityPreviewService();
    s.updateScale(9999);
    for (final aspect in [16 / 9, 9 / 16, 1.0, 4 / 3]) {
      final player = s.playerSizeFor(aspect);
      expect(player.longestSide, closeTo(CommunityPreviewService.maxSide, .01));
      expect(player.width / player.height, closeTo(aspect, 1e-9));
    }
  });

  test('ウィンドウ高さ＝動画エリア＋コントロールバー', () {
    // コントロールバーは動画エリアの「外側」にある。ここにボタンを置く
    // ことで、プレーヤーの上に何も重ねずに「詳細へ」等を出せる。
    final s = CommunityPreviewService();
    final size = s.sizeFor(16 / 9);
    expect(
      size.height,
      closeTo(
        s.playerSizeFor(16 / 9).height +
            CommunityPreviewService.controlBarHeight,
        0.001,
      ),
    );
    expect(size.width, s.playerSizeFor(16 / 9).width);
  });

  test('リサイズすると通知が飛ぶ', () {
    final s = CommunityPreviewService();
    var notified = 0;
    s.addListener(() => notified++);
    s.updateScale(1.5);
    expect(notified, 1);
    expect(s.scale, 1.5);
  });
}
