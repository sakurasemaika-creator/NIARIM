import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../config/font_fallback.dart';
import '../../../l10n/app_localizations.dart';
import '../../../l10n/community_plaza_labels.dart';
import '../../../services/community_service.dart';
import '../../../widgets/collection_action_controls.dart';
import '../../../widgets/collection_tile_layout.dart';
import '../../../widgets/first_block_that_fits.dart';
import '../../../widgets/first_that_fits.dart';
import '../../../widgets/keep_together_text.dart';
import '../../../widgets/korean_words_text.dart';
import '../../../widgets/menu_surface.dart';
import '../../../widgets/secondary_click_menu.dart';
import '../community_edit_feedback.dart';
import '../community_moderation.dart' show confirmCommunityBlock;

import 'package:provider/provider.dart';

import '../../../models/community_work.dart';
import 'community_thumbnail_placeholder.dart';
import 'community_toggle_colors.dart';
import 'community_work_counts.dart';
import 'community_ranking_work_list.dart'
    show
        CommunityRankBadge,
        CommunityRankingLayout,
        CommunityRankingWorkCard,
        communityCardRows;

String formatDurationLabel(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

/// The words standing in for a work the viewer cannot see: [message] in the
/// card's title face, and under it, for a slot that cannot be shown at all,
/// a shorter [note] in the body face naming the possible causes (deleted,
/// private or a block) without saying which one. Every such slot reads the
/// same, so a slot hidden by a block cannot be told from a deleted one.
///
/// The words fill a box whose size comes from the card (a hidden card keeps
/// the size of the other cards of its list), centred in it. [styles] are the
/// message's faces, the usual one first: the first in which the whole message
/// and note fit the box without splitting a word is shown (smaller faces for
/// large text on a narrow card). The note is a step smaller than the message.
///
/// A [leading] mark (the rank badge) stays at the box's top start: the words
/// go beside it, or under it when they fit only the whole width.
class CommunityUnavailableSlotText extends StatelessWidget {
  const CommunityUnavailableSlotText({
    super.key,
    required this.message,
    required this.styles,
    required this.noteColor,
    this.note,
    this.leading,
    this.leadingGap = 4,
  }) : assert(styles.length > 0);

  final String message;
  final String? note;
  final List<TextStyle> styles;
  final Color noteColor;
  final Widget? leading;
  final double leadingGap;

  @override
  Widget build(BuildContext context) {
    final noteStyle = Theme.of(context).textTheme.bodySmall;
    final note = this.note;
    // Measured with no limit on its height, laid out with the box's: it
    // fills the box and centres the words.
    Widget words(TextStyle style) => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        wordsText(context, message, style: style, textAlign: TextAlign.center),
        if (note != null) ...[
          const SizedBox(height: 2),
          wordsText(
            context,
            note,
            key: const Key('communityUnavailableNote'),
            textAlign: TextAlign.center,
            style: noteStyle?.copyWith(
              color: noteColor,
              fontSize: math.min(11, (style.fontSize ?? 12) - 1),
              height: 1.3,
            ),
          ),
        ],
      ],
    );
    final leading = this.leading;
    // 小表示の低いカードや大きな文字では、渡された一番小さい字でも
    // 入らないことがある（2026-12-21小表示化で仏語がはみ出した）。
    // 語を切らず全部出すため、最後の字からさらに小さい字を予備に足す。
    // 入る字がある通常のカードでは選ばれない。
    final lastSize = styles.last.fontSize ?? 12;
    final allStyles = [
      ...styles,
      for (final factor in const [0.85, 0.7, 0.55, 0.42])
        styles.last.copyWith(fontSize: lastSize * factor),
    ];
    return FirstBlockThatFits(
      children: [
        if (leading == null)
          for (final style in allStyles) words(style)
        else ...[
          for (final style in allStyles)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                leading,
                SizedBox(width: leadingGap),
                Expanded(child: words(style)),
              ],
            ),
          for (final style in allStyles)
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(alignment: AlignmentDirectional.topStart, child: leading),
                Flexible(child: words(style)),
              ],
            ),
        ],
      ],
    );
  }
}

class CommunityWorkCard extends StatelessWidget {
  final CommunityWork work;
  final bool isBookmarked;
  final bool isReposted;
  final VoidCallback onTap;
  final VoidCallback onBookmarkToggle;
  final VoidCallback onRepostToggle;
  final VoidCallback? onAuthorTap;
  final int? rankNumber;
  final int? periodBookmarks;
  final bool periodReposts;
  final String? repostedByAuthorName;
  final bool isMuted;
  final bool isUnavailable;

  /// A stand-in for a work by an author the viewer blocked (the ranking keeps
  /// its place). Tapping it offers the choices ([onTap]).
  final bool isBlocked;

  /// A work by a blocked author shown for now: its author and bookmark stay
  /// closed.
  final bool blockedRevealed;
  final bool compactActions;
  final VoidCallback? onMuteToggle;

  const CommunityWorkCard({
    super.key,
    required this.work,
    required this.isBookmarked,
    required this.isReposted,
    required this.onTap,
    required this.onBookmarkToggle,
    required this.onRepostToggle,
    this.onAuthorTap,
    this.rankNumber,
    this.periodBookmarks,
    this.periodReposts = false,
    this.repostedByAuthorName,
    this.isMuted = false,
    this.isUnavailable = false,
    this.isBlocked = false,
    this.blockedRevealed = false,
    this.compactActions = false,
    this.onMuteToggle,
  });

  // 作者名・投稿日時・数の3行分（グリッドの高さと、隠れたカードの
  // 場所の高さもこれでそろう）。小表示では投稿日時を省いて2行分にし、
  // カードの高さも幅に比例して下げる（大と同じ224pxの細長いカードに
  // しない）。
  static double _metadataHeight(BuildContext context, {bool compact = false}) =>
      compact
      ? MediaQuery.textScalerOf(context).scale(11).clamp(11.0, 22.0) * 1.6 + 14
      : MediaQuery.textScalerOf(context).scale(11).clamp(11.0, 22.0) * 2.35 +
            29;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final isSample = context.select<CommunityService?, bool>(
      (service) => service?.isBackendConnected == false,
    );
    final cardColor = theme.cardTheme.color ?? scheme.surfaceContainerLow;
    // The card is the menu background: its words take the menu's text
    // colours (the paper's were unreadable in a theme with a dark menu and
    // dark body text).
    final sheet = menuSurfaceScheme(context);
    final textColor = sheet.onSurface;
    final detailColor = sheet.onSurfaceVariant;
    // ブックマーク・おすすめの丸だけ済・未で色を反転する
    // （community_toggle_colors.dart）。三点リーダは数の表示と同じ
    // メニューの面のdetailColorと通常のアクション枠を使う（カードは
    // メニューの背景色なので、用紙の文字色では読めないテーマがある）。
    final bookmarkColors = communityToggleColors(context, done: isBookmarked);
    final repostColors = communityToggleColors(context, done: isReposted);
    final obscured = isUnavailable || isMuted || isBlocked;
    final author = work.authorName.trim().isEmpty
        ? l10n.communityCreatorLabel
        : work.authorName;
    final overlay = cardColor;
    Widget badge(
      String label, {
      IconData? icon,
      bool iconOnly = false,
      double fontSize = 10,
    }) => Tooltip(
      message: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: overlay,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null)
              Icon(icon, size: iconOnly ? 18 : 12, color: textColor),
            if (!iconOnly) ...[
              if (icon != null) const SizedBox(width: 3),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    const contentPadding = EdgeInsets.symmetric(horizontal: 8);
    final titleHeight = collectionTileNameHeight(
      context,
      lines: compactActions ? 1 : kCollectionTileNameLines,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 200;
        final thumbnail = LayoutBuilder(
          key: ValueKey('community-thumbnail-${work.id}'),
          builder: (context, thumbnail) {
            final badgeWidth =
                thumbnail.maxWidth - (rankNumber == null ? 12 : 46);
            final badgeHeight =
                MediaQuery.textScalerOf(context).scale(10) * 1.5 + 6;
            final showThumbnailBadge =
                !obscured && (repostedByAuthorName != null || isSample);
            return Stack(
              children: [
                if (obscured)
                  Positioned.fill(
                    child: ColoredBox(
                      color: scheme.surfaceContainerHighest,
                      child: Center(
                        child: Icon(
                          isBlocked
                              ? Icons.block
                              : Icons.visibility_off_outlined,
                          size: 32,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                if (!obscured)
                  Positioned.fill(
                    child: CommunityThumbnailPlaceholder(
                      // Draw real YouTube artwork whenever the backend
                      // supplies it. The plain paper with a play mark stays
                      // visible while loading or if the URL fails.
                      child: work.thumbnailUrl.startsWith('https://')
                          ? Image.network(
                              work.thumbnailUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stack) =>
                                  const SizedBox.shrink(),
                            )
                          : null,
                    ),
                  ),
                if (rankNumber case final rank?)
                  PositionedDirectional(
                    start: 4,
                    top: 4,
                    child: CommunityRankBadge(rank: rank, small: true),
                  ),
                if (showThumbnailBadge)
                  PositionedDirectional(
                    end: 6,
                    top: 6,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: badgeWidth.clamp(1.0, double.infinity),
                      ),
                      child: badge(
                        repostedByAuthorName != null
                            ? l10n.communityRepostedByBadge(
                                repostedByAuthorName!,
                              )
                            : l10n.communitySampleBadge,
                        icon: repostedByAuthorName == null
                            ? null
                            : Icons.repeat,
                        iconOnly: compact && repostedByAuthorName != null,
                      ),
                    ),
                  ),
                if (!obscured &&
                    thumbnail.maxWidth >= 148 &&
                    thumbnail.maxHeight >=
                        (showThumbnailBadge
                            ? badgeHeight * 2 + 16
                            : badgeHeight + 12))
                  PositionedDirectional(
                    end: 6,
                    bottom: 6,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: (thumbnail.maxWidth - 18) * .48,
                      ),
                      child: badge(formatDurationLabel(work.durationSeconds)),
                    ),
                  ),
              ],
            );
          },
        );
        // ホームの作品のカードと同じ薄い影と角の丸み（所有者の判断、
        // 2026-12-02「薄い影で統一」。以前は細い線の縁だった）。
        return SecondaryClickMenu(
          child: collectionTileShadow(
            context,
            Card(
              margin: EdgeInsets.zero,
              color: cardColor,
              surfaceTintColor: Colors.transparent,
              clipBehavior: Clip.antiAlias,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(collectionTileRadius),
              ),
              // The counts, the author and the menu inherit the card's surface.
              child: MenuSurface(
                // A blocked stand-in answers a tap with its choices.
                child: InkWell(
                  onTap: isMuted || isUnavailable ? null : onTap,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // The thumbnail stays on the screen's paper (a picture's
                      // stand-in), not on the card's surface.
                      if (constraints.hasTightHeight)
                        Expanded(
                          child: Theme(data: theme, child: thumbnail),
                        )
                      else
                        AspectRatio(
                          aspectRatio: 16 / 9,
                          child: Theme(data: theme, child: thumbnail),
                        ),
                      if (obscured)
                        // The words standing in for the title (removed or
                        // private, a blocked creator, hidden) take the room of
                        // the title, the creator and the counts (and of the
                        // actions on a card without them), so the card keeps
                        // the size of the other cards and its cover keeps its
                        // place. They are shown whole, centred, in a smaller
                        // face if the usual one does not fit (large text on a
                        // narrow card), and not split inside a word.
                        SizedBox(
                          key: ValueKey('community-veil-words-${work.id}'),
                          height:
                              5 +
                              titleHeight +
                              _metadataHeight(
                                context,
                                compact: compactActions,
                              ) +
                              (isUnavailable
                                  ? collectionActionBandHeight(context)
                                  : 0),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                            child: CommunityUnavailableSlotText(
                              message: isUnavailable
                                  ? CommunityPlazaLabels.of(
                                      context,
                                    ).unavailablePlaceholder
                                  : isBlocked
                                  ? CommunityPlazaLabels.of(
                                      context,
                                    ).blockedPlaceholder
                                  : CommunityPlazaLabels.of(
                                      context,
                                    ).mutedPlaceholder,
                              note: isUnavailable
                                  ? CommunityPlazaLabels.of(
                                      context,
                                    ).unavailableNote
                                  : null,
                              styles: [
                                for (final size in const [
                                  12.0,
                                  11.0,
                                  10.0,
                                  9.0,
                                  8.0,
                                ])
                                  collectionTileCaptionStyle(
                                    context,
                                  ).copyWith(color: textColor, fontSize: size),
                              ],
                              noteColor: detailColor,
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 5, 8, 0),
                          child: SizedBox(
                            height: titleHeight,
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              // A title does not start a line with a long-vowel
                              // mark or a small kana (「最後のメロデ／ィ」), and a
                              // Korean word that fits the line is not split
                              // (「머 / 리카락」), the same rules as the cards on
                              // Home. Read aloud as written.
                              child: LayoutBuilder(
                                builder: (context, box) {
                                  final titleStyle = localizedUserNameStyle(
                                    context,
                                    work.title,
                                    collectionTileCaptionStyle(
                                      context,
                                    ).copyWith(color: textColor),
                                  );
                                  return Text(
                                    userNameLineText(
                                      context,
                                      work.title,
                                      style: titleStyle,
                                      maxWidth: box.maxWidth,
                                    ),
                                    semanticsLabel: work.title,
                                    maxLines: compactActions
                                        ? 1
                                        : kCollectionTileNameLines,
                                    overflow: TextOverflow.ellipsis,
                                    style: titleStyle,
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      if (!obscured)
                        Padding(
                          padding: contentPadding,
                          child: Semantics(
                            button: onAuthorTap != null && !blockedRevealed,
                            label:
                                '$author, ${communityPostedAtLabel(context, work)}',
                            child: GestureDetector(
                              key: ValueKey('community-author-${work.id}'),
                              onTap: blockedRevealed ? null : onAuthorTap,
                              behavior: HitTestBehavior.opaque,
                              child: SizedBox(
                                height: _metadataHeight(
                                  context,
                                  compact: compactActions,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Flexible(
                                      child: ExcludeSemantics(
                                        child: Text(
                                          author,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: localizedUserNameStyle(
                                            context,
                                            author,
                                            TextStyle(
                                              fontSize: 11,
                                              color: detailColor,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (!compactActions)
                                      Flexible(
                                        child: ExcludeSemantics(
                                          child: CommunityWorkPostedAt(
                                            work: work,
                                            color: detailColor,
                                          ),
                                        ),
                                      ),
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment:
                                            AlignmentDirectional.centerStart,
                                        child: CommunityWorkCounts(
                                          work: work,
                                          periodBookmarks: periodBookmarks,
                                          periodReposts: periodReposts,
                                          compact: constraints.maxWidth < 160,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (!isUnavailable &&
                          (onMuteToggle != null ||
                              (!obscured && !blockedRevealed)))
                        // 縦横の印は出さない：作品広場のどの一覧も横画面か縦画面の
                        // 一方の作品だけを出すので、どのカードも同じ印になる（所有者の
                        // 判断、2026-12-01「横画面／縦画面の印は外していいです」）。
                        CollectionTileActions(
                          key: ValueKey('community-card-actions-${work.id}'),
                          compact: compactActions,
                          children: [
                            // 読み上げの名前は丸の中に置く（丸の外に箱を
                            // 置くと、その箱が丸の外の帯を押しても断る）。
                            if (!obscured && !blockedRevealed)
                              CollectionActionFrame(
                                fillColor: bookmarkColors.background,
                                borderColor: bookmarkColors.border,
                                child: Semantics(
                                  button: true,
                                  label: isBookmarked
                                      ? l10n.communityWorkDetailBookmarkRemove
                                      : l10n.communityWorkDetailBookmarkAdd,
                                  toggled: isBookmarked,
                                  child: IconButton(
                                    key: ValueKey(
                                      'community-bookmark-${work.id}',
                                    ),
                                    tooltip: isBookmarked
                                        ? l10n.communityWorkDetailBookmarkRemove
                                        : l10n.communityWorkDetailBookmarkAdd,
                                    constraints: const BoxConstraints.tightFor(
                                      width: CollectionActionFrame.extent,
                                      height: CollectionActionFrame.extent,
                                    ),
                                    iconSize: CollectionActionFrame.glyphSize,
                                    padding: EdgeInsets.zero,
                                    onPressed: onBookmarkToggle,
                                    icon: Icon(
                                      isBookmarked
                                          ? Icons.bookmark
                                          : Icons.bookmark_border,
                                      color: bookmarkColors.foreground,
                                    ),
                                  ),
                                ),
                              )
                            else
                              // The bookmark's place stays, so the menu is
                              // where it is on the other cards.
                              const CollectionActionGap(),
                            // ブックマークが出るときは、リポストも必ず
                            // 横並びで出す（所有者の指示、2026-12-10）。
                            if (!obscured && !blockedRevealed)
                              CollectionActionFrame(
                                fillColor: repostColors.background,
                                borderColor: repostColors.border,
                                child: Semantics(
                                  button: true,
                                  label: isReposted
                                      ? l10n.communityRepostedButton
                                      : l10n.communityRepostButton,
                                  toggled: isReposted,
                                  child: IconButton(
                                    key: ValueKey(
                                      'community-repost-${work.id}',
                                    ),
                                    tooltip: isReposted
                                        ? l10n.communityRepostedButton
                                        : l10n.communityRepostButton,
                                    constraints: const BoxConstraints.tightFor(
                                      width: CollectionActionFrame.extent,
                                      height: CollectionActionFrame.extent,
                                    ),
                                    iconSize: CollectionActionFrame.glyphSize,
                                    padding: EdgeInsets.zero,
                                    onPressed: onRepostToggle,
                                    icon: Icon(
                                      Icons.repeat,
                                      color: repostColors.foreground,
                                    ),
                                  ),
                                ),
                              )
                            else
                              const CollectionActionGap(),
                            if (onMuteToggle != null)
                              CollectionActionFrame(
                                child: PopupMenuButton<String>(
                                  key: ValueKey('communityMuteMenu-${work.id}'),
                                  padding: EdgeInsets.zero,
                                  iconSize: CollectionActionFrame.glyphSize,
                                  tooltip: isMuted || isBlocked
                                      ? CommunityPlazaLabels.of(
                                          context,
                                        ).unmuteWork
                                      : CommunityPlazaLabels.of(
                                          context,
                                        ).muteWork,
                                  icon: Icon(
                                    Icons.more_vert,
                                    color: detailColor,
                                  ),
                                  onSelected: (_) => onMuteToggle!(),
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: isMuted || isBlocked
                                          ? 'unmute'
                                          : 'mute',
                                      child: Text(
                                        isMuted || isBlocked
                                            ? CommunityPlazaLabels.of(
                                                context,
                                              ).unmuteWork
                                            : CommunityPlazaLabels.of(
                                                context,
                                              ).muteWork,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        )
                      else if (!isUnavailable)
                        CollectionTileActions.selectionSpace,
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class CommunityWorkOrientation extends StatelessWidget {
  const CommunityWorkOrientation({super.key, required this.work});

  final CommunityWork work;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final label = work.isShort
        ? l10n.communityShortsBadge
        : l10n.communityLandscapeBadge;
    final style = Theme.of(context).textTheme.labelSmall;
    // 入らない幅では字を縮めず、縦横の印にする（名前は吹き出しと読み上げ）。
    // 以前は FittedBox で縮めていて、3列のカードでは「Landscape」が
    // 5px ほどの読めない字になっていた。
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4, end: 1),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: FirstThatFits(
            children: [
              Text(
                label,
                key: ValueKey('community-orientation-${work.id}'),
                maxLines: 1,
                softWrap: false,
                style: style,
              ),
              Semantics(
                label: label,
                child: Icon(
                  work.isShort ? Icons.crop_portrait : Icons.crop_16_9,
                  key: ValueKey('community-orientation-icon-${work.id}'),
                  size: 18,
                  color: style?.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The same hide/unhide action is used by grid cards and both ranking
/// layouts. Persisted filters remain unchanged when changing the layout.
Future<void> toggleCommunityWorkVisibility(
  BuildContext context,
  CommunityWork work,
) async {
  final service = context.read<CommunityService>();
  if (!service.isWorkMuted(work)) {
    await service.setWorkMuted(work.id);
    return;
  }
  final texts = CommunityPlazaLabels.of(context);
  final permanent = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(texts.unmuteQuestion),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(texts.unmuteTemporary),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(texts.unmuteAlways),
        ),
      ],
    ),
  );
  if (permanent != null) {
    await service.unmuteWork(work.id, permanently: permanent);
  }
}

/// How a plaza card shows [work] to this viewer. Only one holds at a time:
/// a missing work, a stand-in for a blocked author's work (the ranking keeps
/// its place), a muted work, or a blocked author's work shown for now.
class CommunityCardVeil {
  const CommunityCardVeil._({
    this.unavailable = false,
    this.blocked = false,
    this.muted = false,
    this.blockedRevealed = false,
  });

  factory CommunityCardVeil.of(CommunityService service, CommunityWork work) {
    if (work.isUnavailable || !work.isNiarimPublished) {
      return const CommunityCardVeil._(unavailable: true);
    }
    if (service.isBlockedPlaceholder(work)) {
      return const CommunityCardVeil._(blocked: true);
    }
    // Shown for now: the viewer chose it over their block, so the mute
    // settings step aside too (as a temporary unmute does).
    if (service.isBlockedWorkRevealed(work)) {
      return const CommunityCardVeil._(blockedRevealed: true);
    }
    return CommunityCardVeil._(muted: service.isWorkMuted(work));
  }

  final bool unavailable;
  final bool blocked;
  final bool muted;
  final bool blockedRevealed;
}

/// The card's tap: [open] the work, or for a stand-in of a blocked author's
/// work, the choices (see it for now, unblock, cancel).
VoidCallback communityWorkTapAction(
  BuildContext context,
  CommunityService service,
  CommunityWork work,
  VoidCallback open,
) => service.isBlockedPlaceholder(work)
    ? () => showBlockedCommunityWorkChoices(context, work)
    : open;

/// The card menu's action: hide or show the work again (mute), or for a
/// blocked author's work, the choices or hiding it again. Null for a missing
/// work.
VoidCallback? communityWorkVisibilityAction(
  BuildContext context,
  CommunityService service,
  CommunityWork work,
) {
  if (work.isUnavailable || !work.isNiarimPublished) return null;
  if (service.isBlockedPlaceholder(work)) {
    return () => showBlockedCommunityWorkChoices(context, work);
  }
  if (service.isBlockedWorkRevealed(work)) {
    return () => service.hideBlockedWorkAgain(work.id);
  }
  return () => toggleCommunityWorkVisibility(context, work);
}

enum _BlockedWorkChoice { reveal, unblock }

/// The choices of a stand-in for a work by an author the viewer blocked:
/// see it for now (as long as a temporary unmute: until the viewer leaves
/// the tab or the plaza), unblock the author (with the usual confirmation),
/// or cancel.
Future<void> showBlockedCommunityWorkChoices(
  BuildContext context,
  CommunityWork work,
) async {
  final service = context.read<CommunityService>();
  final texts = CommunityPlazaLabels.of(context);
  final l10n = AppLocalizations.of(context)!;
  final choice = await showDialog<_BlockedWorkChoice>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('communityBlockedWorkChoices'),
      // Narrow side insets: with large text on a phone, the long single
      // word of a label ("temporairement") is wider than the actions of a
      // dialog with the usual 40px insets and was split mid-word.
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: wordsText(dialogContext, texts.blockedRevealQuestion),
      content: wordsText(dialogContext, texts.blockedRevealNote),
      actions: [
        TextButton(
          key: const Key('communityBlockedWorkCancel'),
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: const Key('communityBlockedWorkUnblock'),
          onPressed: () =>
              Navigator.pop(dialogContext, _BlockedWorkChoice.unblock),
          child: Text(l10n.communityUnblockAuthor),
        ),
        FilledButton(
          key: const Key('communityBlockedWorkReveal'),
          onPressed: () =>
              Navigator.pop(dialogContext, _BlockedWorkChoice.reveal),
          child: Text(texts.blockedRevealTemporary),
        ),
      ],
    ),
  );
  if (!context.mounted) return;
  switch (choice) {
    case _BlockedWorkChoice.reveal:
      service.revealBlockedWorkTemporarily(work.id);
    case _BlockedWorkChoice.unblock:
      await confirmCommunityBlock(context, work.authorId, blocked: false);
    case null:
      break;
  }
}

class CommunityWorkGrid extends StatelessWidget {
  final List<CommunityWork> works;
  final Set<String> bookmarkedIds;
  final void Function(CommunityWork work) onTapWork;
  final void Function(CommunityWork work) onToggleBookmark;
  final void Function(CommunityWork work)? onTapAuthor;
  final Map<String, int>? rankNumbers;
  final Map<String, String>? repostedByNames;

  /// 一覧の下端に足す余白。フローティングボタン（「投稿する」）がある
  /// 画面では、これが無いと**最終行のカードの下側がFABに永久に隠れる**
  /// （どれだけスクロールしても出てこない）。
  final double bottomPadding;
  final CollectionViewSize viewSize;
  final Map<String, int> periodScores;

  /// The period scores count recommendations, not bookmarks.
  final bool periodReposts;
  final bool detail;

  /// フォロー中タブ: 横幅いっぱいのカードで出し、おすすめで流れてきた
  /// 作品には、カードの裏側から上にはみ出る帯（重なったカード）に
  /// 「○○さんがおすすめしました」を出す。帯の幅はカードとそろえるので、
  /// 上の作品ではなく下のカードを指すことが分かる。
  final bool followingFeed;

  const CommunityWorkGrid({
    super.key,
    required this.works,
    required this.bookmarkedIds,
    required this.onTapWork,
    required this.onToggleBookmark,
    this.onTapAuthor,
    this.rankNumbers,
    this.repostedByNames,
    this.bottomPadding = 12,
    this.viewSize = CollectionViewSize.medium,
    this.periodScores = const {},
    this.periodReposts = false,
    this.detail = false,
    this.followingFeed = false,
  });

  @override
  Widget build(BuildContext context) {
    final service = context.watch<CommunityService>();
    final padding = EdgeInsets.fromLTRB(8, 0, 8, bottomPadding);
    if (detail || followingFeed) {
      // Every row keeps the room of the period count and of the "reposted
      // by" line when any work of the list shows them, so the rows (a hidden
      // work's included) have the same height.
      final periodRoom = works.any((work) => periodScores.containsKey(work.id));
      final repostRoom =
          !followingFeed &&
          works.any((work) => repostedByNames?.containsKey(work.id) ?? false);
      // 詳細・フォロー中の横長カードもPC幅では2カラム（ランキングと同じ）。
      return Padding(
        padding: padding,
        child: communityCardRows([
          for (var index = 0; index < works.length; index++)
            Builder(
              builder: (context) {
                final work = works[index];
                final veil = CommunityCardVeil.of(service, work);
                final recommendedBy = followingFeed
                    ? (repostedByNames?[work.id])
                    : null;
                final card = CommunityRankingWorkCard(
                  key: ValueKey('community-detail-${work.id}'),
                  work: work,
                  rank: rankNumbers?[work.id],
                  layout: CommunityRankingLayout.horizontal,
                  periodBookmarkCount: periodScores[work.id],
                  periodReposts: periodReposts,
                  reservePeriodBookmarks: periodRoom,
                  reserveRepostLine: repostRoom,
                  isBookmarked: bookmarkedIds.contains(work.id),
                  isReposted: service.isRepostedBySelf(work.id),
                  isMuted: veil.muted,
                  isUnavailable: veil.unavailable,
                  isBlocked: veil.blocked,
                  blockedRevealed: veil.blockedRevealed,
                  repostedByAuthorName: followingFeed
                      ? null
                      : (repostedByNames?[work.id]),
                  onTap: communityWorkTapAction(
                    context,
                    service,
                    work,
                    () => onTapWork(work),
                  ),
                  onBookmarkToggle: () => onToggleBookmark(work),
                  onRepostToggle: () =>
                      reportCommunityRecommendToggle(context, service, work.id),
                  onAuthorTap: onTapAuthor == null
                      ? null
                      : () => onTapAuthor!(work),
                  onVisibilityToggle: communityWorkVisibilityAction(
                    context,
                    service,
                    work,
                  ),
                );
                if (recommendedBy == null) return card;
                return _RecommendedWorkCard(
                  key: ValueKey('community-recommended-${work.id}'),
                  recommendedBy: recommendedBy,
                  child: card,
                );
              },
            ),
        ], gap: 8),
      );
    }
    final small = viewSize == CollectionViewSize.small;
    return GridView.builder(
      primary: false,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      gridDelegate: collectionTileGridDelegate(
        context,
        viewSize.tileExtent,
        actionBandHeight:
            collectionActionBandHeight(context) +
            CommunityWorkCard._metadataHeight(context, compact: small),
        nameLines: small ? 1 : kCollectionTileNameLines,
        pictureMinHeight: small ? 56 : kCollectionTilePictureMinHeight,
      ),
      itemCount: works.length,
      itemBuilder: (context, index) {
        final work = works[index];
        final veil = CommunityCardVeil.of(service, work);
        return CommunityWorkCard(
          work: work,
          isBookmarked: bookmarkedIds.contains(work.id),
          isReposted: service.isRepostedBySelf(work.id),
          onTap: communityWorkTapAction(
            context,
            service,
            work,
            () => onTapWork(work),
          ),
          onBookmarkToggle: () => onToggleBookmark(work),
          onRepostToggle: () =>
              reportCommunityRecommendToggle(context, service, work.id),
          onAuthorTap: onTapAuthor == null ? null : () => onTapAuthor!(work),
          compactActions: viewSize == CollectionViewSize.small,
          rankNumber: rankNumbers?[work.id],
          periodBookmarks: periodScores[work.id],
          periodReposts: periodReposts,
          repostedByAuthorName: repostedByNames?[work.id],
          isMuted: veil.muted,
          isUnavailable: veil.unavailable,
          isBlocked: veil.blocked,
          blockedRevealed: veil.blockedRevealed,
          onMuteToggle: communityWorkVisibilityAction(context, service, work),
        );
      },
    );
  }
}

/// おすすめで流れてきた作品のカード。裏のカードが上にはみ出し、その帯に
/// 「○○さんがおすすめしました」が入る（重なったカード）。帯の幅は
/// 作品カードとそろえる。
class _RecommendedWorkCard extends StatelessWidget {
  const _RecommendedWorkCard({
    super.key,
    required this.recommendedBy,
    required this.child,
  });

  final String recommendedBy;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    // 帯の高さは文字の大きさに合わせる（拡大しても切れない）。
    final bandHeight = MediaQuery.textScalerOf(context).scale(30);
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            key: const Key('communityRecommendedBackCard'),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              border: Border.all(color: scheme.primary, width: 1.2),
              borderRadius: BorderRadius.circular(collectionTileRadius),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: bandHeight),
          child: child,
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: bandHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(Icons.repeat, size: 16, color: scheme.onPrimaryContainer),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.communityRepostedByBadge(recommendedBy),
                    key: const Key('communityRecommendedByBand'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onPrimaryContainer,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
