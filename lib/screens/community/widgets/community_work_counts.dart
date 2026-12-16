import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../../../l10n/community_ranking_layout_labels.dart';
import '../../../models/community_work.dart';
import '../../../services/community_service.dart';

/// Public totals for the work, with an optional separate ranking-period score.
class CommunityWorkCounts extends StatelessWidget {
  const CommunityWorkCounts({
    super.key,
    required this.work,
    this.periodBookmarks,
    this.periodReposts = false,
    this.compact = false,
    this.fontSize = 12,
    this.postedLabel,
    this.room = false,
  });

  /// Lays out the room of any work's counts instead of [work]'s: every count
  /// as wide as the loading label or a large number (whichever is wider), so
  /// the counts break into lines no later than a work's own. For the room a
  /// hidden work's card keeps (see `LayoutRoom`); nothing in it is read
  /// aloud.
  final bool room;

  final CommunityWork work;
  final int? periodBookmarks;

  /// The period score counts recommendations, not bookmarks.
  final bool periodReposts;
  final bool compact;
  final double fontSize;
  final String? postedLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    final language = Localizations.localeOf(context).languageCode;
    final service = context.watch<CommunityService?>();
    final reposts =
        service?.repostCountOf(work.id, fallback: work.repostCount) ??
        work.repostCount;

    Widget roomMetric(IconData icon) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: fontSize + 2, color: color),
        const SizedBox(width: 3),
        Flexible(
          child: Stack(
            children: [
              for (final words in [
                l10n.communityCountsFetching,
                formatCompactCount(999999, language),
              ])
                Text(
                  words,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: fontSize, color: color),
                ),
            ],
          ),
        ),
      ],
    );

    Widget metric(String key, IconData icon, String label, int value) {
      if (room) return roomMetric(icon);
      final full = formatCompactCount(value, language);
      final short = compact && value >= 1000 && value < 10000
          ? '${(value ~/ 100) / 10}K'
          : full;
      return Semantics(
        key: ValueKey('community-$key-count-${work.id}'),
        label: '$label: $full',
        child: ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: fontSize + 2, color: color),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  short,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: fontSize, color: color),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 数がまだ取れていないときはハイフンを表示する。実際に取得した結果が
    // 0 のときだけ 0 と出す。未取得・取得対象外と、実際の 0 件を区別する。
    Widget fetchingMetric(String key, IconData icon, String label) {
      if (room) return roomMetric(icon);
      return Semantics(
        key: ValueKey('community-$key-count-${work.id}'),
        label: '$label: ${l10n.communityCountsFetching}',
        child: ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: fontSize + 2, color: color),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  '-',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: fontSize, color: color),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final viewGroup = <Widget>[
      if (work.viewCount case final views? when !room)
        metric('view', Icons.play_arrow_rounded, l10n.communityViewCount, views)
      else
        fetchingMetric(
          'view',
          Icons.play_arrow_rounded,
          l10n.communityViewCount,
        ),
    ];
    final likeComment = <Widget>[
      if (work.likeCount case final likes? when !room)
        metric('like', Icons.thumb_up_outlined, l10n.communityLikeCount, likes)
      else
        fetchingMetric(
          'like',
          Icons.thumb_up_outlined,
          l10n.communityLikeCount,
        ),
      if (work.commentCount case final comments? when !room)
        metric(
          'comment',
          Icons.comment_outlined,
          l10n.communityCommentCount,
          comments,
        )
      else
        fetchingMetric(
          'comment',
          Icons.comment_outlined,
          l10n.communityCommentCount,
        ),
    ];
    final bookmarkGroup = <Widget>[
      metric(
        'bookmark',
        Icons.bookmarks_outlined,
        l10n.communityRankingSortBookmarks,
        work.bookmarkCount,
      ),
      metric('repost', Icons.repeat, l10n.communityRepostCount, reposts),
      if (periodBookmarks case final score?)
        metric(
          'period-bookmark',
          Icons.date_range_outlined,
          periodReposts
              ? CommunityRankingLayoutLabels.of(context).periodReposts
              : CommunityRankingLayoutLabels.of(context).periodBookmarks,
          score,
        ),
    ];

    // Metrics flow in groups so a narrow width (320dp at 200% text
    // scale) never overflows: the view group, the like/comment group and
    // the bookmark/repost group each stay on one line, and the whole group
    // moves to the next line instead of leaving a single count stranded
    // on a line of its own. A group wider than the whole line (the ranking
    // card's narrow column at 200% text scale) wraps inside itself rather
    // than running past the edge.
    Widget group(List<Widget> items) => Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 2,
      children: items,
    );

    final counts = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 2,
      children: [
        if (postedLabel case final label?)
          Text(
            label,
            key: const Key('communityDetailPostedAt'),
            style: TextStyle(fontSize: fontSize, color: color),
          ),
        group(viewGroup),
        group(likeComment),
        group(bookmarkGroup),
      ],
    );
    return room ? ExcludeSemantics(child: counts) : counts;
  }
}

/// 投稿日時の言い方。作品詳細と同じ文・同じ日付の書き方。
String communityPostedAtLabel(BuildContext context, CommunityWork work) {
  final l10n = AppLocalizations.of(context)!;
  return l10n.communityWorkDetailPostedLabel(
    DateFormat.yMd(l10n.localeName).add_Hm().format(work.postedAt.toLocal()),
  );
}

/// 投稿日時（作者名の下）。一覧のカードでもいつ投稿された作品か分かる
/// ようにする。
class CommunityWorkPostedAt extends StatelessWidget {
  const CommunityWorkPostedAt({
    super.key,
    required this.work,
    this.fontSize = 11,
    this.color,
  });

  final CommunityWork work;
  final double fontSize;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      communityPostedAtLabel(context, work),
      key: ValueKey('community-posted-at-${work.id}'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: fontSize,
        color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}
