import 'dart:math';

import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../utils/work_time_label.dart';

/// この画面には実際のログイン・ユーザー識別基盤（バックエンド未実装、
/// `29_動画投稿・ランキング機能仕様.md`4章のNIARIM User ID）が無いため、
/// 「投稿者のみタグをロックできる」という挙動をUI上で確認するための
/// 仮の自分自身の投稿者IDとして扱う。実際のログイン機能実装後は、
/// 認証済みのNIARIM User IDと`work.authorId`を比較する形に置き換える。
const String kDummySelfAuthorId = 'author_01';

/// 作品広場画面で表示する投稿作品1件分のデータ。
class CommunityWork {
  final String id;
  final String title;
  final String authorId;
  final String authorName;

  /// YouTube の再生回数・高評価数・コメント数。30 日以内に取り直せなかった
  /// 場合はサーバー側で属性ごと削除されるため、無いことがある。
  /// 無いときはハイフンで表示する（実際の 0 件とは区別する）。
  final int? viewCount;
  final int? likeCount;
  final int? commentCount;
  final int bookmarkCount;
  final int repostCount;
  final DateTime postedAt;
  final int durationSeconds;

  /// 投稿元NIARIMプロジェクト由来の制作情報。
  ///
  /// 作品広場を単なるYouTube動画一覧にせず、NIARIM固有の「どう作られた
  /// 作品か」を横画面詳細・縦画面の両方で同じように表示するために保持する。
  /// 本番APIで値がまだ無い古い作品は0/nullになり、UI側では項目自体を隠す。
  final int projectFps;
  final int projectFrameCount;
  final int projectWorkSeconds;
  final DateTime? projectCreatedAt;
  final int projectCanvasWidth;
  final int projectCanvasHeight;

  // サムネイル画像の代わりに表示するプレースホルダーの配色を選ぶための
  // インデックス（実際のサムネイル取得はバックエンド実装後に対応）。
  final int thumbnailColorIndex;

  /// Remote YouTube artwork; empty for dummy/local-only cards.
  final String thumbnailUrl;
  // ユーザーが自由に追加・削除できるタグ（誰でも編集可能）。
  final List<String> tags;
  // tagsのうち、投稿者がロックして他ユーザーが削除できないようにした
  // タグの集合（tagsの部分集合）。
  final Set<String> lockedTags;

  /// 投稿者が自分の作品に登録したタグNGワード。この語を含むタグは
  /// 誰も付けられず、改名でその形に変えることもできない。一覧は
  /// 投稿者本人にだけサーバーから返るため、他者の作品や公開一覧の
  /// コピーでは空（[tagNgWordsKnown] が false）のことがある。
  final List<String> tagNgWords;

  /// [tagNgWords] がサーバーから受け取った本物の一覧かどうか。公開
  /// 応答には一覧が入らないので、そのコピーで自分の作品の既知の
  /// 一覧を空に上書きしないための印。
  final bool tagNgWordsKnown;
  // 作品広場独自の公開/非公開設定。
  final bool isNiarimPublished;

  /// True for a redacted entry kept only in bookmarks/ranking.
  final bool isUnavailable;
  // ショート動画（縦長）かどうか。
  final bool isShort;

  /// 投稿者申告: 生成AIによる画像・動画を含む。
  final bool containsGenerativeAiImageOrVideo;

  /// YouTube側の「子ども向け」判定（`status.madeForKids`）。サーバーが
  /// 投稿時・開くときの更新・日次チェックで取り直す。キッズ向けの作品は
  /// ミニプレイヤーへ送らず、コメント欄にキッズ向けの説明を出す。
  final bool youtubeMadeForKids;

  /// YouTube側の年齢制限（`contentDetails.contentRating.ytRating` が
  /// `ytAgeRestricted`）。投稿後に YouTube が制限を付けた作品は広場に
  /// 残る。埋め込みでは再生できないため、アプリは「YouTubeで見る」
  /// ボタンを出し、外部で開く。
  final bool youtubeAgeRestricted;

  const CommunityWork({
    required this.id,
    required this.title,
    required this.authorId,
    required this.authorName,
    this.viewCount,
    this.likeCount,
    this.commentCount,
    required this.bookmarkCount,
    this.repostCount = 0,
    required this.postedAt,
    required this.durationSeconds,
    required this.thumbnailColorIndex,
    this.thumbnailUrl = '',
    this.projectFps = 0,
    this.projectFrameCount = 0,
    this.projectWorkSeconds = 0,
    this.projectCreatedAt,
    this.projectCanvasWidth = 0,
    this.projectCanvasHeight = 0,
    this.tags = const [],
    this.lockedTags = const {},
    this.tagNgWords = const [],
    this.tagNgWordsKnown = false,
    this.isNiarimPublished = true,
    this.isUnavailable = false,
    this.isShort = false,
    this.containsGenerativeAiImageOrVideo = false,
    this.youtubeMadeForKids = false,
    this.youtubeAgeRestricted = false,
  });

  /// A deliberately metadata-free stub: no private title, tags or author leak.
  /// [isShort] keeps a ranking slot on its side of the plaza (landscape or
  /// portrait); it says nothing else about the work.
  factory CommunityWork.unavailable(String id, {bool isShort = false}) =>
      CommunityWork(
        id: id,
        title: '',
        authorId: '',
        authorName: '',
        bookmarkCount: 0,
        postedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        durationSeconds: 0,
        thumbnailColorIndex: 0,
        isNiarimPublished: false,
        isUnavailable: true,
        isShort: isShort,
      );

  CommunityWork copyWith({
    String? title,
    String? authorName,
    List<String>? tags,
    Set<String>? lockedTags,
    List<String>? tagNgWords,
    bool? tagNgWordsKnown,
    String? thumbnailUrl,
    bool? isNiarimPublished,
    bool? isUnavailable,
    bool? isShort,
    bool? containsGenerativeAiImageOrVideo,
    bool? youtubeMadeForKids,
    bool? youtubeAgeRestricted,
    int? projectFps,
    int? projectFrameCount,
    int? projectWorkSeconds,
    DateTime? projectCreatedAt,
    int? projectCanvasWidth,
    int? projectCanvasHeight,
    int? bookmarkCount,
    int? repostCount,
    int? viewCount,
    int? likeCount,
    int? commentCount,
  }) {
    return CommunityWork(
      id: id,
      title: title ?? this.title,
      authorId: authorId,
      authorName: authorName ?? this.authorName,
      viewCount: viewCount ?? this.viewCount,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      bookmarkCount: bookmarkCount ?? this.bookmarkCount,
      repostCount: repostCount ?? this.repostCount,
      postedAt: postedAt,
      durationSeconds: durationSeconds,
      thumbnailColorIndex: thumbnailColorIndex,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      projectFps: projectFps ?? this.projectFps,
      projectFrameCount: projectFrameCount ?? this.projectFrameCount,
      projectWorkSeconds: projectWorkSeconds ?? this.projectWorkSeconds,
      projectCreatedAt: projectCreatedAt ?? this.projectCreatedAt,
      projectCanvasWidth: projectCanvasWidth ?? this.projectCanvasWidth,
      projectCanvasHeight: projectCanvasHeight ?? this.projectCanvasHeight,
      tags: tags ?? this.tags,
      lockedTags: lockedTags ?? this.lockedTags,
      tagNgWords: tagNgWords ?? this.tagNgWords,
      tagNgWordsKnown: tagNgWordsKnown ?? this.tagNgWordsKnown,
      isNiarimPublished: isNiarimPublished ?? this.isNiarimPublished,
      isUnavailable: isUnavailable ?? this.isUnavailable,
      isShort: isShort ?? this.isShort,
      containsGenerativeAiImageOrVideo:
          containsGenerativeAiImageOrVideo ??
          this.containsGenerativeAiImageOrVideo,
      youtubeMadeForKids: youtubeMadeForKids ?? this.youtubeMadeForKids,
      youtubeAgeRestricted: youtubeAgeRestricted ?? this.youtubeAgeRestricted,
    );
  }
}

/// 表示確認用のダミー作品一覧を生成する。
List<CommunityWork> buildDummyCommunityWorks() {
  final random = Random(42);
  final authors = [
    ('author_01', 'あにめ工房ミラ'),
    ('author_02', 'sakura_draws'),
    ('author_03', 'ペン先ラボ'),
    ('author_04', 'コマ撮り部'),
    ('author_05', 'inkdrop'),
    ('author_06', 'よあけスタジオ'),
  ];
  final titleParts1 = [
    '夜明けの',
    '小さな',
    '静かな',
    '走れ',
    '約束の',
    '君だけの',
    '雨上がりの',
    '最後の',
  ];
  final titleParts2 = ['冒険', '手紙', '約束', '街', '夏休み', 'メロディ', '記憶', '交差点'];
  final tagPool = [
    'オリジナル',
    '手描き',
    'コマ撮り風',
    'ループ',
    'BGMあり',
    '実験的',
    '風景',
    'キャラクター',
  ];

  return List.generate(24, (i) {
    final author = authors[i % authors.length];
    final title =
        '${titleParts1[i % titleParts1.length]}${titleParts2[(i * 3) % titleParts2.length]}';
    // 乱数は以前と同じ順に同じ回数だけ引く（再生回数→タグ…→高評価の割合
    // →ブックマーク数）。順や回数を変えると後のタグ・画面の向き・尺が
    // ずれ、見本の作品を使う画面のtestが別の作品を見ることになる。
    // コメント数は乱数を新しく引かず、引いた値から決める。
    final views = 50 + random.nextInt(200000);
    final tagCount = 2 + random.nextInt(2);
    final tags = <String>{};
    while (tags.length < tagCount) {
      tags.add(tagPool[random.nextInt(tagPool.length)]);
    }
    final tagList = tags.toList();
    final lockedTags = {tagList[random.nextInt(tagList.length)]};
    final isShort = random.nextDouble() < 0.35;
    final durationSeconds = isShort
        ? 3 + random.nextInt(58)
        : 15 + random.nextInt(105);
    final fps = [12, 24, 30][random.nextInt(3)];
    final postedAt = DateTime.now().subtract(
      Duration(days: random.nextInt(400), hours: random.nextInt(24)),
    );
    final projectCreatedAt = postedAt.subtract(
      Duration(days: 1 + random.nextInt(45), hours: random.nextInt(24)),
    );
    final projectWorkSeconds = 900 + random.nextInt(18 * 60 * 60);
    final likes = (views * (0.02 + random.nextDouble() * 0.08)).round();
    final comments = (likes * 0.15).round();

    return CommunityWork(
      id: 'work_${i.toString().padLeft(3, '0')}',
      title: title,
      authorId: author.$1,
      authorName: author.$2,
      likeCount: likes,
      commentCount: comments,
      viewCount: views,
      bookmarkCount: 5 + random.nextInt(3000),
      postedAt: postedAt,
      durationSeconds: durationSeconds,
      thumbnailColorIndex: i % 6,
      projectFps: fps,
      projectFrameCount: fps * durationSeconds,
      projectWorkSeconds: projectWorkSeconds,
      projectCreatedAt: projectCreatedAt,
      projectCanvasWidth: isShort ? 1080 : 1920,
      projectCanvasHeight: isShort ? 1920 : 1080,
      tags: tagList,
      lockedTags: lockedTags,
      isShort: isShort,
    );
  });
}

/// 再生数・ブックマーク数等の統計を表示用に整形する。
String formatCompactCount(int value, String languageCode) {
  if (languageCode == 'ja') {
    return NumberFormat.decimalPattern('ja').format(value);
  }
  if (value >= 1000000) {
    return '${(value / 1000000).toStringAsFixed(1)}M';
  }
  if (value >= 1000) {
    return '${(value / 1000).toStringAsFixed(1)}K';
  }
  return '$value';
}

/// 制作時間を作品広場用の短い表記へ、表示言語の書き方で整形する
/// （プロジェクト詳細と同じ文：「6時間40分」「6h 40m」。ちょうどの時間は
/// 「1時間」）。0以下なら空。
String formatProjectWorkTime(AppLocalizations l10n, int totalSeconds) {
  if (totalSeconds <= 0) return '';
  return workTimeLabel(l10n, totalSeconds);
}
