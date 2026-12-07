/// リポスト（他ユーザーの作品を自分をフォローしているユーザーへ広める
/// 再共有）の記録。X（旧Twitter）の「リポスト」と同じ考え方：ある作品を
/// リポストすると、フォロー中の作者タブでは元の投稿者をフォローしていない
/// 場合でも、リポストした作者をフォローしていればその作品が新着順の
/// 一覧に混ざって表示される（`CommunityService.favoriteAuthorFeed`）。
///
/// バックエンド（`backend/src/api/routes/reposts.ts`）にも永続化され、
/// 本人のリポスト一覧とフォロー中フィードはページ単位で同期される。
class CommunityRepost {
  final String workId;
  final String reposterId;
  final String reposterName;
  final DateTime repostedAt;

  const CommunityRepost({
    required this.workId,
    required this.reposterId,
    required this.reposterName,
    required this.repostedAt,
  });
}
