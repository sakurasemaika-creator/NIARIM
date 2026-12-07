import 'community_work.dart';

/// 作品広場の一覧の側：横画面の作品と縦画面の作品。
///
/// 作品広場のどの一覧（新着・ランキング・フォロー中・検索・ブックマーク・
/// 投稿者のページ）も、どちらか一方の側だけを出す（所有者の判断、2026-12-01
/// 「有名SNSに倣って横画面のみと縦画面のみを完全に分けちゃう」）。作品が
/// どちらの側かは[CommunityWork.isShort]（投稿のときに動画の縦横比で決まる）。
enum CommunityOrientation { landscape, portrait }

extension CommunityOrientationX on CommunityOrientation {
  bool get isPortrait => this == CommunityOrientation.portrait;

  /// もう一方の側。
  CommunityOrientation get other => isPortrait
      ? CommunityOrientation.landscape
      : CommunityOrientation.portrait;

  bool includes(CommunityWork work) => work.isShort == isPortrait;

  List<CommunityWork> apply(Iterable<CommunityWork> works) =>
      works.where(includes).toList();

  /// 保存した名前（[CommunityOrientation.name]）から読む。読めなければnull。
  static CommunityOrientation? fromName(Object? name) {
    for (final value in CommunityOrientation.values) {
      if (value.name == name) return value;
    }
    return null;
  }

  /// 以前の保存した検索条件の「動画の種類」（0＝総合・1＝縦画面のみ・
  /// 2＝横画面のみ）から読む。総合・読めない値はnull（今の側のまま）。
  static CommunityOrientation? fromLegacyVideoType(Object? index) =>
      switch (index) {
        1 => CommunityOrientation.portrait,
        2 => CommunityOrientation.landscape,
        _ => null,
      };
}
