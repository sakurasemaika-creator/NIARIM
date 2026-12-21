import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../../../config/font_fallback.dart';
import '../../../widgets/korean_words_text.dart';
import '../../../widgets/secondary_click_menu.dart';
import '../../../l10n/app_localizations.dart';
import '../../../l10n/community_plaza_labels.dart';
import '../../../l10n/community_ranking_layout_labels.dart';
import '../community_edit_feedback.dart';
import 'community_work_counts.dart';
import '../../../models/community_work.dart';
import '../../../services/community_service.dart';
import '../../../widgets/collection_action_controls.dart';
import '../../../widgets/collection_tile_layout.dart'
    show collectionTileRadius, collectionTileShadow, kLineHeightSample;
import '../../../widgets/pc_density.dart' show isPcDensityContext;
import '../../../widgets/keep_together_text.dart';
import '../../../widgets/layout_room.dart';
import '../../canvas/widgets/canvas_icon_button.dart';
import 'community_thumbnail_placeholder.dart';
import 'community_toggle_colors.dart';
import 'community_work_card.dart'
    show
        CommunityCardVeil,
        CommunityUnavailableSlotText,
        communityWorkTapAction,
        communityWorkVisibilityAction,
        formatDurationLabel;

/// Only the ranking tab uses these two presentation modes.
enum CommunityRankingLayout { horizontal, largeThumbnail }

/// 横長カードの並び。PC幅では2カラムにして行の間延びをなくす
/// （全幅1行では題名・統計・操作が離れて白地が7割を占めた）。
/// 狭い幅では今までどおり1カラム。
Widget communityCardRows(List<Widget> cards, {double gap = 10}) {
  return LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 1000 || cards.length < 2) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) SizedBox(height: gap),
              cards[i],
            ],
          ],
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < cards.length; i += 2) ...[
            if (i > 0) SizedBox(height: gap),
            // IntrinsicHeightは使えない（カード内のLayoutBuilderが
            // intrinsic寸法を持たない）。カードは中身で高さが決まるので
            // 上そろえで並べる。
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: cards[i]),
                SizedBox(width: gap),
                Expanded(
                  child: i + 1 < cards.length
                      ? cards[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
        ],
      );
    },
  );
}

class CommunityRankingWorkList extends StatelessWidget {
  const CommunityRankingWorkList({
    super.key,
    required this.works,
    required this.layout,
    this.periodScores = const {},
    this.periodReposts = false,
    this.showRanks = true,
    this.rankNumbers,
    required this.bookmarkedIds,
    required this.onTapWork,
    required this.onToggleBookmark,
    required this.onTapAuthor,
    this.bottomPadding = 88,
  });

  final List<CommunityWork> works;

  /// Selected JST period scores; cumulative bookmarkCount stays unchanged.
  final Map<String, int> periodScores;

  /// The period scores count recommendations, not bookmarks.
  final bool periodReposts;
  final CommunityRankingLayout layout;
  final bool showRanks;
  final Map<String, int>? rankNumbers;
  final Set<String> bookmarkedIds;
  final void Function(CommunityWork) onTapWork;
  final void Function(CommunityWork) onToggleBookmark;
  final void Function(CommunityWork) onTapAuthor;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final service = context.watch<CommunityService>();
    final veils = [
      for (final work in works) CommunityCardVeil.of(service, work),
    ];
    // Every card keeps the room of the period count when any work of the
    // list shows it (a hidden work's place has none).
    final periodRoom = works.any((work) => periodScores.containsKey(work.id));
    return Padding(
      padding: EdgeInsets.fromLTRB(8, 8, 8, bottomPadding),
      child: KeyedSubtree(
        key: const Key('communityRankingWorkList'),
        child: communityCardRows([
          for (var i = 0; i < works.length; i++)
            CommunityRankingWorkCard(
              key: ValueKey('community-ranking-work-${works[i].id}'),
              work: works[i],
              rank: showRanks
                  ? rankNumbers == null
                        ? i + 1
                        : rankNumbers![works[i].id]
                  : null,
              periodBookmarkCount: periodScores[works[i].id],
              periodReposts: periodReposts,
              reservePeriodBookmarks: periodRoom,
              layout: layout,
              isSample: !service.isBackendConnected,
              isBookmarked: bookmarkedIds.contains(works[i].id),
              isReposted: service.isRepostedBySelf(works[i].id),
              isMuted: veils[i].muted,
              isUnavailable: veils[i].unavailable,
              isBlocked: veils[i].blocked,
              blockedRevealed: veils[i].blockedRevealed,
              onTap: communityWorkTapAction(
                context,
                service,
                works[i],
                () => onTapWork(works[i]),
              ),
              onBookmarkToggle: () => onToggleBookmark(works[i]),
              onRepostToggle: () =>
                  reportCommunityRecommendToggle(context, service, works[i].id),
              onAuthorTap: () => onTapAuthor(works[i]),
              onVisibilityToggle: communityWorkVisibilityAction(
                context,
                service,
                works[i],
              ),
            ),
        ]),
      ),
    );
  }
}

/// First, second and third place use three independent theme container roles.
/// Unlike fixed gold/silver/bronze paint, these stay legible in custom themes.
class CommunityRankBadge extends StatelessWidget {
  const CommunityRankBadge({super.key, required this.rank, this.small = false});

  final int rank;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final words = CommunityRankingLayoutLabels.of(context);
    final top = rank <= 3;
    final (fill, ink) = switch (rank) {
      // The first place has the distinct tertiary role; second and third
      // deliberately share the same secondary role in every app theme.
      1 => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      2 => (scheme.secondaryContainer, scheme.onSecondaryContainer),
      3 => (scheme.secondaryContainer, scheme.onSecondaryContainer),
      _ => (scheme.surface, scheme.onSurface),
    };
    final size = small ? 32.0 : 38.0;
    final digits = _RankDigits(
      diameter: size,
      fontSize: MediaQuery.textScalerOf(context).scale(small ? 16 : 19),
      child: Text(
        '$rank',
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          color: ink,
          shadows: top ? null : CanvasIconButton.outlineShadows(fill),
          fontSize: small ? 16 : 19,
          fontWeight: top ? FontWeight.w900 : FontWeight.bold,
        ),
      ),
    );
    return Semantics(
      label: words.rankedPlace(rank),
      // 中の数字は絵の一部。「3位」のあとに「3」を続けて読まない。
      excludeSemantics: true,
      child: top
          ? Container(
              key: ValueKey('communityRankMedal-$rank'),
              height: size,
              width: size,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: Border.all(color: scheme.outline, width: 1.6),
              ),
              child: digits,
            )
          : SizedBox(
              key: ValueKey('communityRankNumber-$rank'),
              width: size,
              height: size,
              child: digits,
            ),
    );
  }
}

/// The number of a place, drawn inside the circle of its badge whatever the
/// text scale: the badge keeps its size in the card, so the number grows
/// with the text scale only while its ink stays inside the circle (at most
/// half of the circle's height, and clear of the circle's line), and
/// shrinks otherwise. The ink of the digits (from the baseline up to the
/// top of the digits, not the line's ascent and descent) is put at the
/// centre of the circle.
class _RankDigits extends SingleChildRenderObjectWidget {
  const _RankDigits({
    required this.diameter,
    required this.fontSize,
    required Widget super.child,
  });

  /// The circle's diameter (the size of this box).
  final double diameter;

  /// The size the child's text is drawn at (with the text scale).
  final double fontSize;

  @override
  _RenderRankDigits createRenderObject(BuildContext context) =>
      _RenderRankDigits(diameter, fontSize);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRankDigits renderObject,
  ) {
    renderObject
      ..diameter = diameter
      ..fontSize = fontSize;
  }
}

class _RenderRankDigits extends RenderProxyBox {
  _RenderRankDigits(this._diameter, this._fontSize);

  /// How far above the baseline the digits reach, in ems (0.73–0.75 in the
  /// app's text faces; their digits sit on the baseline).
  static const double digitTop = 0.745;

  /// The room kept between the ink and the circle's outer edge: the line of
  /// the circle (1.6) and a little space (the outline of a bare number is
  /// 1 wide).
  static const double inset = 3.1;

  double get diameter => _diameter;
  double _diameter;
  set diameter(double value) {
    if (value == _diameter) return;
    _diameter = value;
    markNeedsLayout();
  }

  double get fontSize => _fontSize;
  double _fontSize;
  set fontSize(double value) {
    if (value == _fontSize) return;
    _fontSize = value;
    markNeedsLayout();
  }

  double _scale = 1;
  double _baseline = 0;
  Offset _origin = Offset.zero;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(Size.square(diameter));

  @override
  double computeMinIntrinsicWidth(double height) => diameter;

  @override
  double computeMaxIntrinsicWidth(double height) => diameter;

  @override
  double computeMinIntrinsicHeight(double width) => diameter;

  @override
  double computeMaxIntrinsicHeight(double width) => diameter;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      child == null ? null : _origin.dy + _baseline * _scale;

  @override
  void performLayout() {
    // Inside the line of a circle, the box is smaller than the circle; its
    // centre is the circle's.
    size = constraints.constrain(Size.square(diameter));
    final child = this.child;
    if (child == null) return;
    child.layout(const BoxConstraints(), parentUsesSize: true);
    _baseline =
        child.getDistanceToBaseline(TextBaseline.alphabetic) ??
        child.size.height;
    final inkWidth = child.size.width;
    final inkHeight = digitTop * fontSize;
    final radius = math.max(1.0, diameter / 2 - inset);
    final halfDiagonal = math.sqrt(
      inkWidth * inkWidth / 4 + inkHeight * inkHeight / 4,
    );
    _scale = [
      1.0,
      if (inkHeight > 0) diameter / 2 / inkHeight,
      if (halfDiagonal > 0) radius / halfDiagonal,
    ].reduce(math.min);
    final inkCentre = Offset(inkWidth / 2, _baseline - inkHeight / 2);
    _origin = size.center(Offset.zero) - inkCentre * _scale;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      (context, offset) => context.paintChild(child, offset),
    );
  }

  Matrix4 get _transform => Matrix4.identity()
    ..translateByDouble(_origin.dx, _origin.dy, 0, 1)
    ..scaleByDouble(_scale, _scale, 1, 1);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.multiply(_transform);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      false;
}

class CommunityRankingWorkCard extends StatelessWidget {
  const CommunityRankingWorkCard({
    super.key,
    required this.work,
    required this.rank,
    required this.layout,
    this.periodBookmarkCount,
    this.periodReposts = false,
    this.repostedByAuthorName,
    this.isSample = false,
    required this.isBookmarked,
    required this.isReposted,
    required this.onTap,
    required this.onBookmarkToggle,
    required this.onRepostToggle,
    required this.onAuthorTap,
    this.isMuted = false,
    this.isUnavailable = false,
    this.isBlocked = false,
    this.blockedRevealed = false,
    this.onVisibilityToggle,
    this.reservePeriodBookmarks = false,
    this.reserveRepostLine = false,
  });

  final CommunityWork work;
  final int? rank;
  final CommunityRankingLayout layout;
  final int? periodBookmarkCount;

  /// The period score counts recommendations, not bookmarks.
  final bool periodReposts;

  /// Whether the card keeps the room of a period count and of a "reposted by"
  /// line even when its own work shows none, because other works of the list
  /// do: every card of a list has the same size, a hidden work's included.
  final bool reservePeriodBookmarks;
  final bool reserveRepostLine;
  final String? repostedByAuthorName;
  final bool isBookmarked;
  final bool isReposted;
  final VoidCallback onTap;
  final VoidCallback onBookmarkToggle;
  final VoidCallback onRepostToggle;
  final VoidCallback? onAuthorTap;
  final VoidCallback? onVisibilityToggle;
  final bool isMuted;
  final bool isUnavailable;

  /// A stand-in for a work by an author the viewer blocked: the place and
  /// the rank stay, the work is not shown. Tapping it offers the choices.
  final bool isBlocked;

  /// A work by a blocked author the viewer chose to see for now: shown as
  /// it is, but its author page and bookmark stay closed (the block holds).
  final bool blockedRevealed;
  final bool isSample;

  bool get _obscured => isMuted || isUnavailable || isBlocked;

  Widget _thumbnail(BuildContext context, {bool withMenu = false}) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_obscured)
          ColoredBox(
            color: scheme.surfaceContainerHighest,
            child: Icon(
              isBlocked ? Icons.block : Icons.visibility_off_outlined,
              size: 36,
              color: scheme.onSurfaceVariant,
            ),
          )
        else
          CommunityThumbnailPlaceholder(
            child: work.thumbnailUrl.startsWith('https://')
                ? Image.network(
                    work.thumbnailUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  )
                : null,
          ),
        if (!_obscured)
          Positioned(
            bottom: 6,
            right: 6,
            child: Container(
              key: ValueKey('ranking-duration-${work.id}'),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: theme.cardTheme.color ?? scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                formatDurationLabel(work.durationSeconds),
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        // 絵の角から4px：︙の押せる所（丸の外へ4px）が絵の中に収まる。
        if (withMenu && onVisibilityToggle != null && !isUnavailable)
          Positioned(right: 4, top: 4, child: _menu(context)),
      ],
    );
  }

  Widget _menu(BuildContext context) {
    final t = CommunityPlazaLabels.of(context);
    final message = isMuted || isBlocked ? t.unmuteWork : t.muteWork;
    // 三点リーダは未ブックマークの丸の色にそろえる。
    final colors = communityToggleColors(context, done: false);
    return CollectionActionFrame(
      fillColor: colors.background,
      borderColor: colors.border,
      child: PopupMenuButton<String>(
        key: ValueKey('communityRankingMenu-${work.id}'),
        tooltip: message,
        icon: Icon(Icons.more_vert, color: colors.foreground),
        iconSize: CollectionActionFrame.glyphSize,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 180),
        onSelected: (_) => onVisibilityToggle?.call(),
        itemBuilder: (_) => [
          PopupMenuItem(value: 'visibility', child: Text(message)),
        ],
      ),
    );
  }

  Widget _bookmark(BuildContext context, {bool large = false}) {
    final l10n = AppLocalizations.of(context)!;
    final colors = communityToggleColors(context, done: isBookmarked);
    return CollectionActionFrame(
      fillColor: colors.background,
      borderColor: colors.border,
      child: IconButton(
        key: ValueKey('community-bookmark-${work.id}'),
        tooltip: isBookmarked
            ? l10n.communityWorkDetailBookmarkRemove
            : l10n.communityWorkDetailBookmarkAdd,
        icon: Icon(
          isBookmarked ? Icons.bookmark : Icons.bookmark_border,
          color: colors.foreground,
        ),
        iconSize: CollectionActionFrame.glyphSize,
        constraints: const BoxConstraints.tightFor(
          width: CollectionActionFrame.extent,
          height: CollectionActionFrame.extent,
        ),
        padding: EdgeInsets.zero,
        onPressed: onBookmarkToggle,
      ),
    );
  }

  // ブックマークが出るときは、リポストも必ず横並びで出す
  // （所有者の指示、2026-12-10）。
  Widget _repost(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = communityToggleColors(context, done: isReposted);
    return CollectionActionFrame(
      fillColor: colors.background,
      borderColor: colors.border,
      child: Semantics(
        button: true,
        label: isReposted
            ? l10n.communityRepostedButton
            : l10n.communityRepostButton,
        toggled: isReposted,
        child: IconButton(
          key: ValueKey('community-repost-${work.id}'),
          tooltip: isReposted
              ? l10n.communityRepostedButton
              : l10n.communityRepostButton,
          icon: Icon(Icons.repeat, color: colors.foreground),
          iconSize: CollectionActionFrame.glyphSize,
          constraints: const BoxConstraints.tightFor(
            width: CollectionActionFrame.extent,
            height: CollectionActionFrame.extent,
          ),
          padding: EdgeInsets.zero,
          onPressed: onRepostToggle,
        ),
      ),
    );
  }

  TextStyle _titleStyle(BuildContext context, {bool large = false}) =>
      localizedHeadingStyle(
        context,
        TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: large ? 19 : 17,
          fontWeight: FontWeight.bold,
        ),
      );

  /// 題。[maxWidth]は題の行の幅（横長のカードは中身の高さを測る
  /// IntrinsicHeight の中にあるので、幅を測る部品を使わずにカードの幅から
  /// 求めて渡す。少なめに見積もっても語を余計に途中で折らないだけ）。
  Widget _title(
    BuildContext context, {
    bool large = false,
    required double maxWidth,
  }) {
    final style = localizedUserNameStyle(
      context,
      work.title,
      _titleStyle(context, large: large),
    );
    // 韓国語の語を途中で折らず、長音・小書きの仮名を行の頭にしない
    // （作品広場のカードと同じ）。読み上げは元の題。
    return Text(
      userNameLineText(context, work.title, style: style, maxWidth: maxWidth),
      semanticsLabel: work.title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }

  /// 題の代わりの知らせ（削除・非公開、ブロックした作者、非表示）。画面の文
  /// なので切らずに全部出し、語の途中で折らない。カードはほかのカードと同じ
  /// 大きさのまま（[_room]）で、入らなければ小さい字にする。
  Widget _veilWords(BuildContext context, {bool large = false, Widget? badge}) {
    final t = CommunityPlazaLabels.of(context);
    final scheme = Theme.of(context).colorScheme;
    final style = _titleStyle(context, large: large);
    return CommunityUnavailableSlotText(
      key: ValueKey('community-veil-words-${work.id}'),
      message: isUnavailable
          ? t.unavailablePlaceholder
          : isBlocked
          ? t.blockedPlaceholder
          : t.mutedPlaceholder,
      note: isUnavailable ? t.unavailableNote : null,
      styles: [
        style,
        style.copyWith(fontSize: large ? 15 : 14),
        style.copyWith(fontSize: 12),
      ],
      noteColor: scheme.onSurfaceVariant,
      leading: badge,
      leadingGap: large ? 9 : 4,
    );
  }

  /// The room of a work's information on a card of this list (two lines of
  /// title, the creator, the counts, the actions), whatever this card shows:
  /// a hidden work's card keeps the size of the other cards.
  Widget _room(BuildContext context, {required bool large, double? badge}) {
    final scheme = Theme.of(context).colorScheme;
    const sample = kLineHeightSample;
    final counts = CommunityWorkCounts(
      work: work,
      room: true,
      periodBookmarks: reservePeriodBookmarks || periodBookmarkCount != null
          ? 0
          : null,
      periodReposts: periodReposts,
    );
    final author = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: isPcDensityContext(context) ? 30 : 44,
      ),
      child: Text(
        sample,
        maxLines: 1,
        softWrap: false,
        style: localizedHeadingStyle(
          context,
          TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
        ),
      ),
    );
    final title = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (badge != null) ...[
          SizedBox.square(dimension: badge),
          SizedBox(width: large ? 9 : 4),
        ],
        Expanded(
          child: Text(
            '$sample\n$sample',
            maxLines: 2,
            softWrap: false,
            style: _titleStyle(context, large: large),
          ),
        ),
      ],
    );
    return LayoutRoom(
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title,
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          author,
                          Text(
                            sample,
                            maxLines: 1,
                            softWrap: false,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    Flexible(flex: 3, child: counts),
                    const CollectionActionRow(
                      children: [CollectionActionGap()],
                    ),
                  ],
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title,
                if (isSample)
                  messageText(
                    AppLocalizations.of(context)!.communitySampleBadge,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                author,
                Text(
                  sample,
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(fontSize: 11),
                ),
                counts,
                if (reserveRepostLine)
                  Text(
                    sample,
                    maxLines: 1,
                    softWrap: false,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                SizedBox(height: collectionActionBandHeight(context)),
              ],
            ),
    );
  }

  Widget _author(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final opens = !_obscured && !blockedRevealed && onAuthorTap != null;
    return Semantics(
      button: opens,
      child: InkWell(
        key: ValueKey('community-author-${work.id}'),
        onTap: opens ? onAuthorTap : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: isPcDensityContext(context) ? 30 : 44,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _obscured
                  ? ''
                  : (work.authorName.isEmpty
                        ? l10n.communityCreatorLabel
                        : work.authorName),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: localizedUserNameStyle(
                context,
                work.authorName,
                localizedHeadingStyle(
                  context,
                  TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _counts(BuildContext context) => _obscured
      ? const SizedBox.shrink()
      : CommunityWorkCounts(
          work: work,
          periodBookmarks: periodBookmarkCount,
          periodReposts: periodReposts,
        );

  Widget _horizontal(BuildContext context, double width) {
    final thumbnailWidth = (width * .35).clamp(106.0, 230.0).toDouble();
    final smallBadge = width < 400;
    final badge = switch (rank) {
      final place? => CommunityRankBadge(rank: place, small: smallBadge),
      null => null,
    };
    final Widget content;
    if (_obscured) {
      // The words take the room of the title, the creator and the counts
      // (and of the actions on a card without them), beside the place.
      content = Positioned.fill(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _veilWords(context, badge: badge)),
            if (isUnavailable)
              const SizedBox.shrink()
            else if (onVisibilityToggle != null)
              CollectionTileActions(
                // The bookmark's place stays, so the menu is where it is on
                // the other cards.
                children: [
                  const CollectionActionGap(),
                  const CollectionActionGap(),
                  _menu(context),
                ],
              )
            else
              CollectionTileActions.selectionSpace,
          ],
        ),
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (badge != null) ...[badge, const SizedBox(width: 4)],
              Expanded(
                child: _title(
                  context,
                  // カードの幅 − 絵 − 隙間 − 右の余白 − 順位の印。
                  maxWidth:
                      width - thumbnailWidth - 14 - (rank == null ? 0 : 44),
                ),
              ),
            ],
          ),
          if (isSample)
            messageText(
              AppLocalizations.of(context)!.communitySampleBadge,
              key: ValueKey('ranking-sample-${work.id}'),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          _author(context),
          if (!_obscured) CommunityWorkPostedAt(work: work),
          _counts(context),
          if (repostedByAuthorName case final author?)
            Text(
              AppLocalizations.of(context)!.communityRepostedByBadge(author),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          // A short title or fewer count lines leave the room above the
          // actions, which stay at the bottom as on the other cards.
          const Spacer(),
          // 縦横の印は出さない（ランキングも一方の側だけを出す）。
          if (!blockedRevealed || onVisibilityToggle != null)
            CollectionTileActions(
              children: [
                if (!blockedRevealed) ...[
                  _bookmark(context),
                  _repost(context),
                ] else ...[
                  const CollectionActionGap(),
                  const CollectionActionGap(),
                ],
                if (onVisibilityToggle != null) _menu(context),
              ],
            )
          else
            CollectionTileActions.selectionSpace,
        ],
      );
    }
    // Every card of the list takes the room of a work's information (the
    // larger of that and its own), and the thumbnail is stretched to it.
    return IntrinsicHeight(
      child: Row(
        key: const Key('communityRankingHorizontalCard'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            key: const Key('communityRankingHorizontalThumbnail'),
            width: thumbnailWidth,
            child: _thumbnail(context),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 4, 8),
              child: Stack(
                children: [
                  _room(
                    context,
                    large: false,
                    badge: rank == null ? null : (smallBadge ? 32 : 38),
                  ),
                  content,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _largeThumbnail(BuildContext context, double width) {
    final badge = switch (rank) {
      final place? => CommunityRankBadge(rank: place),
      null => null,
    };
    final Widget content;
    if (_obscured) {
      content = Positioned.fill(
        child: _veilWords(context, large: true, badge: badge),
      );
    } else {
      content = Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (badge != null) ...[badge, const SizedBox(width: 9)],
              Expanded(
                child: _title(
                  context,
                  large: true,
                  // カードの幅 − 左右の余白 − 順位の印。
                  maxWidth: width - 20 - (rank == null ? 0 : 52),
                ),
              ),
            ],
          ),
          const Spacer(),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _author(context),
                    CommunityWorkPostedAt(work: work),
                  ],
                ),
              ),
              Flexible(
                flex: 3,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _counts(context),
                ),
              ),
              CollectionActionRow(
                children: [
                  if (blockedRevealed) ...[
                    const CollectionActionGap(),
                    const CollectionActionGap(),
                  ] else ...[
                    _bookmark(context, large: true),
                    _repost(context),
                  ],
                ],
              ),
            ],
          ),
        ],
      );
    }
    return Column(
      key: const Key('communityRankingLargeThumbnailCard'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: _thumbnail(context, withMenu: true),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 8, 8),
          // The card takes the room of a work's information whatever it
          // shows (the larger of that and its own).
          child: IntrinsicHeight(
            child: Stack(
              children: [
                _room(context, large: true, badge: rank == null ? null : 38),
                content,
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) => SecondaryClickMenu(
        // 影と角丸はタイルのカードと共通（薄い影・半径14）。
        child: collectionTileShadow(
          context,
          Card(
            key: ValueKey('community-ranking-card-${work.id}'),
            margin: EdgeInsets.zero,
            elevation: 0,
            color:
                Theme.of(context).cardTheme.color ?? scheme.surfaceContainerLow,
            surfaceTintColor: Colors.transparent,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(collectionTileRadius),
            ),
            // 丸い操作の押せる所は、丸の外の帯（並びの箱の外）も押せる。
            // A blocked stand-in answers a tap with its choices (the caller
            // passes them as [onTap]); a muted or missing work does nothing.
            child: InkWell(
              onTap: isMuted || isUnavailable ? null : onTap,
              child: layout == CommunityRankingLayout.horizontal
                  ? _horizontal(context, box.maxWidth)
                  : _largeThumbnail(context, box.maxWidth),
            ).withCollectionActionReach(),
          ),
        ),
      ),
    );
  }
}
