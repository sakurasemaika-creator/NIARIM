// 作品広場の操作を2つ続けたときにだけ出る不具合を探す。
//
// 本物のアプリ（起動処理とNiarimApp）で起動画面から作品広場を開き、利用者と
// 同じようにタブ・横画面/縦画面の切り替え・作品のカード・浮かぶプレビュー・
// 作品の詳細・縦画面モード・投稿者のページ・絞り込み・検索・保存した検索を
// 押して、操作A→操作B→確かめの順に動かし、毎回同じ決まりを確かめる：
//   - 例外が出ない。作品広場へ戻れる（作品広場の上に何も残らない）
//   - 横画面/縦画面の切り替えの印が、作品広場の側（サービス）と同じ。
//     出ているカードはどれもその側の作品
//   - カードのブックマーク・ミュートの印がサービスと同じ。ブックマークの
//     タブはブックマークした作品だけ、フォロー中のタブはフォローした作者の
//     作品（とリポスト）だけ、検索のタブは検索した語に合う作品だけ、
//     投稿日で絞っている間は絞った期間の作品だけ（ランキング・ブックマークは
//     絞り込みの対象外）
//   - 浮かぶプレビューが開いているのはサービスが作品を持っている間だけ
//   - Aがしたこと（ブックマーク・フォロー・リポスト・ミュート・側・絞り込み・
//     検索・保存した検索）が、Bで消えたり変わったりしない（Bがそれを変える
//     操作のときを除く。期待する状態として持ち、Bが変えたら書き換える）
//
// 作品はバックエンドの無いときの見本（デバッグ・testだけで作られる）。
// 何も指定しないと見張りの組（[_guardPairs]）だけを流す。全部の組は
// PAIRS_ALL=1。PAIRS_A・PAIRS_B・PAIRS_ONLY（a>b,…）で絞れる。全部は
// PAIRS_AでAを分けて流す（-j 1）。複数操作の連続確認は PAIRS_SEQ=20、
// PAIRS_SEQ_LEN=10、PAIRS_SEED=26004 で再現可能な乱数列を流す。
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_orientation.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/community/community_author_works_screen.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/screens/community/widgets/community_list_controls.dart';
import 'package:niarim/screens/community/widgets/community_ranking_work_list.dart';
import 'package:niarim/screens/community/widgets/community_shorts_viewer.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player.dart';
import 'package:niarim/screens/splash/splash_screen.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/project_storage.dart';

/// The pairs run when nothing is chosen: those that found a bug (they
/// failed before the fix) and a few that show the ordinary flow still works.
/// The whole matrix: PAIRS_ALL=1.
const _guardPairs = {
  // Opening a saved search or a history entry put its words in the field
  // but kept searching for the words searched before (fixed 2026-12-02).
  'search>history',
  'search>savedSearch',
  'searchClear>history',
  // Going back to the launch screen with the system back left the floating
  // preview over the launch actions (the plaza's ← closed it; fixed
  // 2026-12-02).
  'preview>backKey',
  'detailMini>backKey',
  // Searching a tag from a work's detail stacked a second plaza over the
  // detail; it now searches on the plaza below (fixed 2026-12-02).
  'tagSearch>tagSearch',
  'search>tagSearch',
  'tagSearch>backKey',
  // The ordinary flow.
  'side>tabBookmarks',
  'bookmark>tabBookmarks',
  'follow>tabFollowing',
  'filter>tabSearch',
  'preview>detail',
  'detailMini>previewClose',
  'vertical>verticalBookmark',
  'muteAuthor>tabNew',
  'search>tabNew',
  'saveSearch>savedSearch',
  'leave>side',
};

const _query = '約束';
const _otherQuery = '街';

class _CCtx {
  _CCtx(this.tester);

  final WidgetTester tester;

  // The services sit above the app, so they are read there (the plaza
  // leaves the tree when going back to the launch screen).
  BuildContext get _appContext => tester.element(find.byType(NiarimApp));
  CommunityService get service => _appContext.read<CommunityService>();
  CommunityPreviewService get preview =>
      _appContext.read<CommunityPreviewService>();
  AppLocalizations get l10n => AppLocalizations.of(
    tester.element(find.byType(Scaffold, skipOffstage: false).first),
  )!;

  final List<String> problems = [];
  final List<String> log = [];
  final Map<String, Object?> notes = {};

  // What the user did, and so expects to stay (until an operation changes it).
  final Map<String, bool> bookmarks = {};
  final Map<String, bool> follows = {};
  final Map<String, bool> reposts = {};
  final Map<String, bool> mutedWorks = {};
  final Map<String, bool> mutedAuthors = {};

  /// The muted words (null: not set by the operations).
  Set<String>? mutedWords;

  /// The side the viewer set on their own works (work id → portrait).
  final Map<String, bool> ownSides = {};
  CommunityOrientation side = CommunityOrientation.landscape;

  /// The post-date filter set in the dialog (null: not narrowed).
  bool filtered = false;

  /// The query the search tab searches for (null: not known).
  String? query = '';

  /// The saved searches made, in order. A saved search (and a history
  /// entry) keeps the side and the filters it was made with, and opening it
  /// brings them back.
  final List<_Search> saved = [];

  /// The searches run, newest first (the history).
  final List<_Search> history = [];

  _Search searchNow(String query) =>
      (query: query, side: service.plazaOrientation, filtered: filtered);

  void restore(_Search s) {
    query = s.query;
    side = s.side;
    filtered = s.filtered;
  }

  void problem(String what) {
    problems.add(what);
    log.add('PROBLEM: $what');
  }

  bool get onPlaza {
    final f = find.byType(CommunityScreen);
    if (f.evaluate().isEmpty) return false;
    return ModalRoute.of(tester.element(f.first))?.isCurrent ?? false;
  }

  int get tab {
    final bar = find.descendant(
      of: find.byType(CommunityScreen),
      matching: find.byType(TabBar),
    );
    return tester.widget<TabBar>(bar.first).controller!.index;
  }
}

typedef _Check = void Function(_CCtx c);

typedef _Search = ({String query, CommunityOrientation side, bool filtered});

class _Op {
  const _Op(this.name, this.run, {this.check});
  final String name;
  final Future<void> Function(_CCtx c) run;
  final _Check? check;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  setUp(() {
    CommunityYoutubePlayer.debugPlayerBuilder = (context, id, playing) =>
        ColoredBox(key: Key('yt-embedded-$id'), color: Colors.black);
  });
  tearDown(() => CommunityYoutubePlayer.debugPlayerBuilder = null);

  /// Pumps frames. The services were made in the real event loop (by the
  /// start-up in runAsync), and what they await there (their saved settings)
  /// resumes only in that loop, so each round lets it run once.
  Future<void> settle(_CCtx c, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await c.tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1)),
      );
      await c.tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// The floating preview floats over the plaza: a user closes it to reach
  /// what is under it. Closes it when [at] is under it (logged).
  Future<void> uncover(_CCtx c, Offset at) async {
    final surface = find.byKey(const Key('communityPreviewSurface'));
    if (surface.evaluate().isEmpty) return;
    if (!c.tester.getRect(surface.first).inflate(4).contains(at)) return;
    c.log.add('(under the preview: close it first)');
    await c.tester.tap(find.byKey(const Key('communityPreviewClose')).first);
    for (var i = 0; i < 4; i++) {
      await c.tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tapF(_CCtx c, Finder f, {int rounds = 6}) async {
    await c.tester.ensureVisible(f.first);
    await c.tester.pump();
    final inPreview = find
        .descendant(
          of: find.byKey(const Key('communityPreviewSurface')),
          matching: f.first,
        )
        .evaluate()
        .isNotEmpty;
    if (!inPreview) await uncover(c, c.tester.getCenter(f.first));
    // A notice (SnackBar) over the button: wait for it to go, as a user
    // would (it goes within 5 seconds).
    for (
      var i = 0;
      i < 12 &&
          f.first.hitTestable().evaluate().isEmpty &&
          find.byType(SnackBar).evaluate().isNotEmpty;
      i++
    ) {
      if (i == 0) c.log.add('(a notice covers the button: wait)');
      await c.tester.pump(const Duration(milliseconds: 500));
    }
    await c.tester.tap(f.first);
    await settle(c, rounds);
  }

  /// Taps a card where it opens (its picture), from under the preview too.
  Future<void> tapCard(_CCtx c, Finder card) async {
    await c.tester.ensureVisible(card);
    await c.tester.pump();
    final at = c.tester.getTopLeft(card) + const Offset(24, 24);
    await uncover(c, at);
    await c.tester.tapAt(at);
  }

  /// A tap without scrolling first: in the vertical mode, scrolling the
  /// pages to show a button moves to another page.
  Future<void> tapHere(_CCtx c, Finder f, {int rounds = 6}) async {
    // The vertical viewer is a PageView. Neighbour pages can remain in the
    // element tree while Offstage; tapping the last matching keyed widget
    // often selected a button on a page the user cannot currently see.
    // A notice (SnackBar, e.g. the mute undo) sits over the bottom row of
    // controls: wait for it to go, as a user would (as in tapF).
    for (
      var i = 0;
      i < 12 &&
          f.hitTestable().evaluate().isEmpty &&
          find.byType(SnackBar).evaluate().isNotEmpty;
      i++
    ) {
      if (i == 0) c.log.add('(a notice covers the control: wait)');
      await c.tester.pump(const Duration(milliseconds: 500));
    }
    final visible = f.hitTestable();
    if (visible.evaluate().isEmpty) {
      c.problem(
        'the requested vertical-mode control is not visible or tappable',
      );
      return;
    }
    await c.tester.tap(visible.first);
    await settle(c, rounds);
  }

  // ─── What the plaza shows ──────────────────────────────────────────────

  final screenWidth =
      double.tryParse(Platform.environment['PAIRS_WIDTH'] ?? '') ?? 412.0;
  final screenHeight =
      double.tryParse(Platform.environment['PAIRS_HEIGHT'] ?? '') ?? 915.0;

  /// The cards of the current tab: (work, bookmarked, muted, widget finder).
  List<({CommunityWork work, bool bookmarked, bool muted, Finder at})> cards(
    _CCtx c,
  ) {
    final result =
        <({CommunityWork work, bool bookmarked, bool muted, Finder at})>[];
    final plaza = find.byType(CommunityScreen);
    if (plaza.evaluate().isEmpty) return result;
    bool onPage(Finder f) {
      final r = c.tester.getRect(f);
      return r.center.dx > 0 && r.center.dx < screenWidth;
    }

    for (final e
        in find
            .descendant(of: plaza, matching: find.byType(CommunityWorkCard))
            .evaluate()) {
      final w = e.widget as CommunityWorkCard;
      // By the work, not the widget: the card is rebuilt (a new widget)
      // between finding it and tapping it.
      final id = w.work.id;
      final f = find
          .descendant(
            of: plaza,
            matching: find.byWidgetPredicate(
              (x) => x is CommunityWorkCard && x.work.id == id,
            ),
          )
          .first;
      if (!onPage(f)) continue;
      result.add((
        work: w.work,
        bookmarked: w.isBookmarked,
        muted: w.isMuted,
        at: f,
      ));
    }
    for (final e
        in find
            .descendant(
              of: plaza,
              matching: find.byType(CommunityRankingWorkCard),
            )
            .evaluate()) {
      final w = e.widget as CommunityRankingWorkCard;
      final id = w.work.id;
      final f = find
          .descendant(
            of: plaza,
            matching: find.byWidgetPredicate(
              (x) => x is CommunityRankingWorkCard && x.work.id == id,
            ),
          )
          .first;
      if (!onPage(f)) continue;
      result.add((
        work: w.work,
        bookmarked: w.isBookmarked,
        muted: w.isMuted,
        at: f,
      ));
    }
    result.sort((a, b) {
      final ra = c.tester.getRect(a.at);
      final rb = c.tester.getRect(b.at);
      final dy = ra.top.compareTo(rb.top);
      return dy != 0 ? dy : ra.left.compareTo(rb.left);
    });
    return result;
  }

  /// The first card that opens (not muted). [others]: not the viewer's own
  /// work (the sample's own works are by author_01).
  ({CommunityWork work, bool bookmarked, bool muted, Finder at})? firstCard(
    _CCtx c, {
    bool others = false,
  }) {
    for (final card in cards(c)) {
      if (card.muted || card.work.isUnavailable) continue;
      if (others && c.service.isOwnWork(card.work)) continue;
      return card;
    }
    return null;
  }

  bool previewShown() =>
      find.byKey(const Key('communityPreviewClose')).evaluate().isNotEmpty;

  // ─── Checks used everywhere ───────────────────────────────────────────

  bool matchesQuery(CommunityWork w, String q) {
    final term = q.trim().toLowerCase();
    if (term.isEmpty) return true;
    return w.title.toLowerCase().contains(term) ||
        w.authorName.toLowerCase().contains(term) ||
        w.tags.any((t) => t.toLowerCase().contains(term));
  }

  void expectConsistent(_CCtx c, String when) {
    final e = c.tester.takeException();
    if (e != null) c.problem('exception $when: $e');
    if (!c.onPlaza) {
      c.problem('$when: the plaza is not the current screen');
      return;
    }
    final s = c.service;
    // The side.
    if (s.plazaOrientation != c.side) {
      c.problem(
        '$when: the plaza shows the ${s.plazaOrientation.name} side, '
        'expected ${c.side.name}',
      );
    }
    final switchFinder = find.byKey(const Key('communityOrientationSwitch'));
    if (switchFinder.evaluate().isNotEmpty) {
      final selected = c.tester
          .widget<SegmentedButton<CommunityOrientation>>(switchFinder.first)
          .selected;
      if (!selected.contains(s.plazaOrientation)) {
        c.problem(
          '$when: the switch marks $selected, the plaza shows '
          '${s.plazaOrientation.name}',
        );
      }
    }
    // What the user did stays.
    c.bookmarks.forEach((id, on) {
      if (s.isBookmarked(id) != on) {
        c.problem('$when: $id is ${on ? 'not ' : ''}bookmarked');
      }
    });
    c.follows.forEach((id, on) {
      if (s.isFavoriteAuthor(id) != on) {
        c.problem('$when: $id is ${on ? 'not ' : ''}followed');
      }
    });
    c.reposts.forEach((id, on) {
      if (s.isRepostedBySelf(id) != on) {
        c.problem('$when: $id is ${on ? 'not ' : ''}reposted');
      }
    });
    c.mutedWorks.forEach((id, on) {
      if (s.isWorkExplicitlyMuted(id) != on) {
        c.problem('$when: the work $id is ${on ? 'not ' : ''}muted');
      }
    });
    c.mutedAuthors.forEach((id, on) {
      if (s.isAuthorMuted(id) != on) {
        c.problem('$when: the author $id is ${on ? 'not ' : ''}muted');
      }
    });
    c.ownSides.forEach((id, portrait) {
      if (s.byId(id)?.isShort != portrait) {
        c.problem(
          '$when: the own work $id is portrait=${s.byId(id)?.isShort}, '
          'set to $portrait',
        );
      }
    });
    final words = c.mutedWords;
    if (words != null && !_setEq(s.mutedWords, words)) {
      c.problem('$when: the muted words are ${s.mutedWords}, expected $words');
    }
    // The filter badge.
    final badge = find.byKey(const Key('communityContentFilterActive'));
    if (badge.evaluate().isNotEmpty) {
      final on = c.tester.widget<Badge>(badge.first).isLabelVisible;
      if (on != c.filtered) {
        c.problem('$when: the filter mark says $on, expected ${c.filtered}');
      }
    }
    // The cards.
    final tab = c.tab;
    final startOfYear = DateTime(DateTime.now().year);
    final shown = cards(c);
    for (final card in shown) {
      final w = card.work;
      if (w.isUnavailable) continue;
      if (w.isShort != s.plazaOrientation.isPortrait) {
        c.problem(
          '$when: tab $tab shows "${w.title}" (${w.isShort ? 'portrait' : 'landscape'}) '
          'on the ${s.plazaOrientation.name} side',
        );
      }
      if (card.bookmarked != s.isBookmarked(w.id)) {
        c.problem(
          '$when: the card "${w.title}" marks bookmarked=${card.bookmarked}, '
          'the work is ${s.isBookmarked(w.id)}',
        );
      }
      if (card.muted != s.isWorkMuted(w)) {
        c.problem(
          '$when: the card "${w.title}" marks muted=${card.muted}, '
          'the work is ${s.isWorkMuted(w)}',
        );
      }
      if (tab == 4 && !s.isBookmarked(w.id)) {
        c.problem(
          '$when: the bookmarks tab shows "${w.title}", not bookmarked',
        );
      }
      // The following feed also carries the viewer's own posts and reposts,
      // so own works may show on the following tab without being followed.
      if (tab == 2 &&
          !s.isFavoriteAuthor(w.authorId) &&
          !s.isOwnAuthor(w.authorId) &&
          !s.favoriteAuthorFeed.any((f) => f.work.id == w.id && f.isRepost)) {
        c.problem(
          '$when: the following tab shows "${w.title}" by ${w.authorId}, '
          'not followed',
        );
      }
      if (tab == 3 && c.query != null && !matchesQuery(w, c.query!)) {
        c.problem(
          '$when: the search tab shows "${w.title}", searching "${c.query}"',
        );
      }
      if (c.filtered &&
          (tab == 0 || tab == 2 || tab == 3) &&
          w.postedAt.isBefore(startOfYear)) {
        c.problem(
          '$when: tab $tab shows "${w.title}" posted ${w.postedAt}, '
          'filtered to this year',
        );
      }
    }
    // The search field shows what is searched for.
    if (tab == 3 && c.query != null) {
      final input = find.byKey(const Key('communitySearchInput'));
      if (input.evaluate().isNotEmpty) {
        final text = c.tester.widget<TextField>(input).controller?.text ?? '';
        if (text.trim() != c.query) {
          c.problem(
            '$when: the search field says "$text", searching "${c.query}"',
          );
        }
      }
    }
    // The floating preview is shown while the service holds a work.
    final open = c.preview.work != null;
    if (open != previewShown()) {
      c.problem(
        '$when: preview work=${c.preview.work?.id}, window shown=${previewShown()}',
      );
    }
  }

  // ─── Driving helpers ──────────────────────────────────────────────────

  Future<void> showTab(_CCtx c, int i) async {
    await c.tester.tap(find.byKey(Key('communityTab$i')));
    await settle(c, 6);
  }

  /// Back to the plaza: closes dialogs, menus and pushed screens.
  Future<void> backToPlaza(_CCtx c) async {
    for (var i = 0; i < 5 && !c.onPlaza; i++) {
      if (find.byType(SplashScreen).evaluate().isNotEmpty &&
          find.byType(CommunityScreen).evaluate().isEmpty) {
        await tapF(c, find.byKey(const Key('splashCommunityActionButton')));
        continue;
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 6);
    }
  }

  Future<void> setSide(_CCtx c, CommunityOrientation side) async {
    if (c.service.plazaOrientation == side) return;
    await tapF(c, find.byKey(Key('communityOrientation-${side.name}')));
    c.side = side;
  }

  /// Opens the shorts viewer at the first card (switches to the portrait
  /// side first). Returns the work it opened at.
  Future<CommunityWork?> openVertical(_CCtx c, {bool others = false}) async {
    if (c.service.plazaOrientation != CommunityOrientation.portrait) {
      c.log.add('(switch to the portrait side for the vertical mode)');
      await setSide(c, CommunityOrientation.portrait);
    }
    final card = firstCard(c, others: others);
    if (card == null) {
      c.log.add('(no portrait card to open)');
      return null;
    }
    await tapCard(c, card.at);
    await settle(c, 8);
    if (find.byType(CommunityShortsScreen).evaluate().isEmpty) {
      c.problem('tapping "${card.work.title}" did not open the vertical mode');
      return null;
    }
    final title = find.byKey(const Key('communityShortsTitle'));
    if (title.evaluate().isNotEmpty) {
      final shown = find.descendant(
        of: title,
        matching: find.text(card.work.title, findRichText: true),
      );
      if (shown.evaluate().isEmpty &&
          find
              .descendant(of: title, matching: find.bySubtype<Text>())
              .evaluate()
              .every(
                (e) =>
                    !((e.widget as Text).data ?? '').contains(card.work.title),
              )) {
        c.problem('the vertical mode did not open at "${card.work.title}"');
      }
    }
    return card.work;
  }

  Future<void> closeVertical(_CCtx c) async {
    final shorts = find.byType(CommunityShortsScreen);
    if (shorts.evaluate().isEmpty) return;
    final close = find.byKey(const Key('communityShortsClose'));
    if (close.evaluate().isEmpty) {
      // The close button lives on each work's page, so muting the author
      // of the only work left (e.g. the one portrait result of a search)
      // empties the viewer: no page, and no close to tap. A user leaves
      // that empty viewer with the system back (Esc on desktop does the
      // same in the product). Log what was on screen so an empty viewer
      // is told apart from a page that lost its close, which stays a
      // problem.
      final pages = find.descendant(
        of: shorts,
        matching: find.byType(PageView),
      );
      final pageCount = pages.evaluate().isEmpty
          ? null
          : c.tester
                .widget<PageView>(pages.first)
                .childrenDelegate
                .estimatedChildCount;
      // The plaza under the viewer is offstage, so its tab cannot be read
      // through c.tab here.
      final bar = find.descendant(
        of: find.byType(CommunityScreen, skipOffstage: false),
        matching: find.byType(TabBar, skipOffstage: false),
      );
      final tab = bar.evaluate().isEmpty
          ? null
          : c.tester.widget<TabBar>(bar.first).controller?.index;
      final detail =
          'pages=$pageCount, '
          'titles=${find.byKey(const Key('communityShortsTitle')).evaluate().length}, '
          'positions=${find.byKey(const Key('communityShortsPosition')).evaluate().length}, '
          'closeOffstage=${find.byKey(const Key('communityShortsClose'), skipOffstage: false).evaluate().length}, '
          'tab=$tab, side=${c.service.plazaOrientation.name}, '
          'query="${c.query}", mutedAuthors=${c.mutedAuthors}';
      if (pageCount == 0) {
        c.log.add(
          '(no close in the vertical mode: the viewer is empty, '
          '$detail; leave by the system back)',
        );
        await c.tester.binding.handlePopRoute();
        await settle(c, 8);
        if (find.byType(CommunityShortsScreen).evaluate().isNotEmpty ||
            !c.onPlaza) {
          c.problem('the system back did not leave the empty vertical mode');
          await backToPlaza(c);
        }
        return;
      }
      c.problem('no close in the vertical mode ($detail)');
      await backToPlaza(c);
      return;
    }
    await tapHere(c, close, rounds: 8);
    if (find.byType(CommunityShortsScreen).evaluate().isNotEmpty) {
      c.problem('close did not leave the vertical mode');
    }
  }

  /// Opens the detail of the first card (through the preview on the
  /// landscape side, the vertical mode's menu on the portrait side).
  /// Returns the work.
  Future<CommunityWork?> openDetail(_CCtx c, {bool others = false}) async {
    final card = firstCard(c, others: others);
    if (card == null) {
      c.log.add('(no card to open)');
      return null;
    }
    if (c.service.plazaOrientation == CommunityOrientation.landscape) {
      await tapCard(c, card.at);
      await settle(c, 6);
      if (c.preview.work?.id != card.work.id) {
        c.problem('tapping "${card.work.title}" did not open its preview');
        return null;
      }
      await tapF(
        c,
        find.byKey(const Key('communityPreviewDetails')),
        rounds: 8,
      );
    } else {
      final work = await openVertical(c, others: others);
      if (work == null) return null;
      await tapHere(c, find.byKey(const Key('communityShortsMore')));
      await tapF(
        c,
        find.text(c.l10n.communityFloatingPreviewDetailButton).last,
      );
      c.notes['detailOverVertical'] = true;
    }
    if (find.byType(CommunityWorkDetailScreen).evaluate().isEmpty) {
      c.problem('the detail of "${card.work.title}" did not open');
      return null;
    }
    return card.work;
  }

  /// Leaves the detail (and the vertical mode under it).
  Future<void> closeDetail(_CCtx c) async {
    if (find.byType(CommunityWorkDetailScreen).evaluate().isNotEmpty) {
      await c.tester.binding.handlePopRoute();
      await settle(c, 8);
    }
    if (c.notes.remove('detailOverVertical') == true &&
        find.byType(CommunityShortsScreen).evaluate().isNotEmpty) {
      await closeVertical(c);
    }
    if (!c.onPlaza) {
      c.problem('leaving the detail did not return to the plaza');
      await backToPlaza(c);
    }
  }

  Finder inDetail(Finder f) =>
      find.descendant(of: find.byType(CommunityWorkDetailScreen), matching: f);

  Future<void> chooseDropdown(_CCtx c, Key key, String label) async {
    await tapF(c, find.byKey(key));
    await tapF(c, find.text(label).last);
  }

  String searchFieldText(_CCtx c) {
    final input = find.byKey(const Key('communitySearchInput'));
    if (input.evaluate().isEmpty) return '';
    return c.tester.widget<TextField>(input.first).controller?.text.trim() ??
        '';
  }

  Future<void> runSearch(_CCtx c, String q) async {
    if (c.tab != 3) await showTab(c, 3);
    final input = find.byKey(const Key('communitySearchInput'));
    // 狭幅ではアコーディオン展開後に欄が画面外へ出る。見せてから入れる。
    // enterTextだけでは前の検索語が残ることがある（実時間のintegration）。
    // 利用者と同じく欄を押してフォーカスし、全選択して消してから入れる。
    for (var attempt = 0; attempt < 3 && searchFieldText(c) != q; attempt++) {
      await tapF(c, input, rounds: 2);
      await c.tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await c.tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await c.tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await c.tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await settle(c, 1);
      if (searchFieldText(c).isNotEmpty) continue;
      await c.tester.enterText(input, q);
      await settle(c, 2);
    }
    if (searchFieldText(c) != q) {
      final field = input.evaluate().isEmpty
          ? null
          : c.tester.widget<TextField>(input.first);
      c.problem(
        'runSearch "$q": the field says "${searchFieldText(c)}" '
        '(focused ${field?.focusNode?.hasFocus}, '
        'hitTestable ${input.hitTestable().evaluate().isNotEmpty})',
      );
      // 検索できていないのに履歴・期待状態へ入れると、後の操作まで
      // ずれて原因が見えなくなる。
      return;
    }
    await c.tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(c, 4);
    c.query = q;
    // A repeated query moves to the top (with what it was searched with now).
    c.history
      ..removeWhere((e) => e.query == q)
      ..insert(0, c.searchNow(q));
  }

  Future<void> openAccordion(_CCtx c, Key key) async {
    final tile = find.byKey(key);
    await c.tester.ensureVisible(tile);
    await c.tester.pump();
    // Open when its contents are built: the header is a ListTile, and the
    // contents are entries, an empty note or the save button.
    final header = find
        .descendant(of: tile, matching: find.byType(ListTile))
        .first;
    final contents = find.descendant(
      of: tile,
      matching: find.byWidgetPredicate(
        (w) =>
            (w is ListTile ||
                w.key == const Key('communitySaveCurrentSearchButton') ||
                (w is Text &&
                    (w.data == c.l10n.communitySavedSearchEmpty ||
                        w.data == c.l10n.communitySearchHistoryEmpty))) &&
            w != c.tester.widget(header),
      ),
    );
    for (
      var attempt = 0;
      attempt < 2 && contents.evaluate().isEmpty;
      attempt++
    ) {
      await tapF(c, header, rounds: 5);
      for (var i = 0; i < 20 && contents.evaluate().isEmpty; i++) {
        await settle(c, 1);
      }
    }
    if (contents.evaluate().isEmpty) {
      c.problem('the accordion $key did not open');
    }
  }

  // ─── The operations ───────────────────────────────────────────────────

  final ops = <_Op>[
    for (final (i, name) in [
      'tabNew',
      'tabRanking',
      'tabFollowing',
      'tabSearch',
      'tabBookmarks',
    ].indexed)
      _Op(
        name,
        (c) => showTab(c, i),
        check: (c) {
          if (c.tab != i) c.problem('tab $i is not shown (${c.tab})');
        },
      ),
    _Op('side', (c) async {
      await setSide(c, c.service.plazaOrientation.other);
    }),
    _Op('scroll', (c) async {
      final scrollables = find.descendant(
        of: find.byType(TabBarView),
        matching: find.byType(Scrollable),
      );
      if (scrollables.evaluate().isEmpty) {
        c.log.add('scroll: nothing to scroll');
        return;
      }
      await uncover(c, c.tester.getCenter(find.byType(TabBarView)));
      await c.tester.drag(
        find.byType(TabBarView),
        const Offset(0, -500),
        warnIfMissed: false,
      );
      await settle(c, 8);
    }),
    _Op('toTop', (c) async {
      final up = find.byKey(const Key('communityScrollToTopButton'));
      if (up.evaluate().isEmpty) {
        await uncover(c, c.tester.getCenter(find.byType(TabBarView)));
        await c.tester.drag(
          find.byType(TabBarView),
          const Offset(0, -500),
          warnIfMissed: false,
        );
        await settle(c, 8);
      }
      if (up.evaluate().isEmpty) {
        c.log.add('toTop: no ↑ (the list does not scroll)');
        return;
      }
      await tapF(c, up, rounds: 8);
      if (find
          .byKey(const Key('communityScrollToTopButton'))
          .evaluate()
          .isNotEmpty) {
        c.problem('↑ did not bring the list to the top');
      }
    }),
    _Op('preview', (c) async {
      final card = firstCard(c);
      if (card == null) {
        c.log.add('preview: no card');
        return;
      }
      await tapCard(c, card.at);
      await settle(c, 8);
      if (c.service.plazaOrientation.isPortrait) {
        if (find.byType(CommunityShortsScreen).evaluate().isEmpty) {
          c.problem('a portrait card did not open the vertical mode');
          return;
        }
        await closeVertical(c);
      } else if (c.preview.work?.id != card.work.id) {
        c.problem(
          'tapping "${card.work.title}" previews ${c.preview.work?.title}',
        );
      }
    }),
    _Op('previewClose', (c) async {
      if (c.preview.work == null) {
        c.log.add('previewClose: no preview open');
        return;
      }
      await tapF(c, find.byKey(const Key('communityPreviewClose')));
      if (c.preview.work != null) c.problem('× did not close the preview');
    }),
    _Op('detail', (c) async {
      final work = await openDetail(c);
      if (work == null) return;
      await closeDetail(c);
    }),
    _Op('detailMini', (c) async {
      if (c.service.plazaOrientation.isPortrait) {
        c.log.add('detailMini: a portrait work has no swipe to the mini');
        return;
      }
      final work = await openDetail(c);
      if (work == null) return;
      final area = find.byKey(const Key('communityDetailSwipeToMini'));
      if (area.evaluate().isEmpty) {
        c.problem('no swipe area in the detail of "${work.title}"');
        await closeDetail(c);
        return;
      }
      await c.tester.drag(area, const Offset(0, 160));
      await settle(c, 10);
      if (find.byType(CommunityWorkDetailScreen).evaluate().isNotEmpty) {
        c.problem('swiping down left the detail open');
        await closeDetail(c);
      }
      if (c.preview.work?.id != work.id) {
        c.problem(
          'swiping down previews ${c.preview.work?.id}, not ${work.id}',
        );
      }
    }),
    _Op('vertical', (c) async {
      final work = await openVertical(c);
      if (work == null) return;
      final position = find.byKey(const Key('communityShortsPosition'));
      final before = position.evaluate().isEmpty
          ? null
          : c.tester.widget<Text>(position.last).data;
      await c.tester.drag(
        find.byType(PageView).last,
        const Offset(0, -500),
        warnIfMissed: false,
      );
      await settle(c, 10);
      final after = position.evaluate().isEmpty
          ? null
          : c.tester.widget<Text>(position.last).data;
      c.log.add('vertical: $before → $after');
      await closeVertical(c);
    }),
    _Op('verticalBookmark', (c) async {
      final work = await openVertical(c);
      if (work == null) return;
      final was = c.service.isBookmarked(work.id);
      await tapHere(c, find.byKey(const Key('communityShortsBookmark')));
      c.bookmarks[work.id] = !was;
      if (c.service.isBookmarked(work.id) == was) {
        c.problem('the vertical bookmark did not change ${work.id}');
      }
      await closeVertical(c);
    }),
    _Op('verticalFollow', (c) async {
      final work = await openVertical(c, others: true);
      if (work == null) return;
      final follow = find.byKey(const Key('communityShortsFollow'));
      if (follow.evaluate().isEmpty) {
        c.log.add('verticalFollow: own work');
      } else {
        final was = c.service.isFavoriteAuthor(work.authorId);
        await tapHere(c, follow);
        c.follows[work.authorId] = !was;
      }
      await closeVertical(c);
    }),
    _Op('verticalPanels', (c) async {
      final work = await openVertical(c);
      if (work == null) return;
      await tapHere(c, find.byKey(const Key('communityShortsAbout')));
      if (find
          .byKey(const Key('communityShortsPanel-about'))
          .evaluate()
          .isEmpty) {
        c.problem('the description panel did not open');
      }
      await tapHere(c, find.byKey(const Key('communityShortsComments')));
      if (find
          .byKey(const Key('communityShortsPanel-comments'))
          .evaluate()
          .isEmpty) {
        c.problem('the comments panel did not open');
      }
      await tapHere(c, find.byKey(const Key('communityShortsComments')));
      await closeVertical(c);
    }),
    _Op('verticalMute', (c) async {
      final work = await openVertical(c, others: true);
      if (work == null) return;
      await tapHere(c, find.byKey(const Key('communityShortsMore')));
      final mute = find.text(c.l10n.communityMuteConfirmAction);
      if (mute.evaluate().isEmpty) {
        c.log.add('verticalMute: own work');
        await c.tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(c, 4);
      } else {
        await tapF(c, mute.last);
        await tapF(
          c,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(FilledButton),
          ),
        );
        c.mutedAuthors[work.authorId] = true;
      }
      // Muting here can empty the viewer the same way as in muteAuthor:
      // closeVertical logs that and leaves by the system back.
      await closeVertical(c);
    }),
    _Op('bookmark', (c) async {
      final card = firstCard(c);
      if (card == null) {
        c.log.add('bookmark: no card');
        return;
      }
      final id = card.work.id;
      final was = c.service.isBookmarked(id);
      final button = find.descendant(
        of: card.at,
        matching: find.byKey(ValueKey('community-bookmark-$id')),
      );
      if (button.evaluate().isEmpty) {
        c.log.add('bookmark: no bookmark button on the card');
        return;
      }
      await tapF(c, button);
      c.bookmarks[id] = !was;
    }),
    _Op('follow', (c) async {
      final work = await openDetail(c, others: true);
      if (work == null) return;
      final was = c.service.isFavoriteAuthor(work.authorId);
      final button = inDetail(
        find.byTooltip(
          was
              ? c.l10n.communityFavoriteAuthorFollowing
              : c.l10n.communityFavoriteAuthorFollow,
        ),
      );
      if (button.evaluate().isEmpty) {
        c.log.add('follow: own work');
      } else {
        await tapF(c, button);
        c.follows[work.authorId] = !was;
      }
      await closeDetail(c);
    }),
    _Op('repost', (c) async {
      final work = await openDetail(c);
      if (work == null) return;
      final was = c.service.isRepostedBySelf(work.id);
      final button = inDetail(
        find.text(
          was ? c.l10n.communityRepostedButton : c.l10n.communityRepostButton,
        ),
      );
      if (button.evaluate().isEmpty) {
        c.problem('no repost button in the detail');
      } else {
        await tapF(c, button);
        c.reposts[work.id] = !was;
      }
      await closeDetail(c);
    }),
    _Op('muteWork', (c) async {
      final card = firstCard(c);
      if (card == null) {
        c.log.add('muteWork: no card');
        return;
      }
      final menu = find.byKey(ValueKey('communityMuteMenu-${card.work.id}'));
      final rankingMenu = find.byKey(
        ValueKey('communityRankingMenu-${card.work.id}'),
      );
      final f = menu.evaluate().isNotEmpty ? menu : rankingMenu;
      if (f.evaluate().isEmpty) {
        c.log.add('muteWork: no menu on the card');
        return;
      }
      await tapF(c, f);
      final items = find.byType(PopupMenuItem<String>);
      if (items.evaluate().isEmpty) {
        c.problem('the card menu did not open');
        return;
      }
      await tapF(c, items.first);
      c.mutedWorks[card.work.id] = true;
    }),
    _Op('muteAuthor', (c) async {
      final work = await openDetail(c, others: true);
      if (work == null) return;
      final button = inDetail(find.text(c.l10n.communityMuteConfirmAction));
      if (button.evaluate().isEmpty) {
        c.log.add('muteAuthor: own work');
      } else {
        await tapF(c, button);
        await tapF(
          c,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(FilledButton),
          ),
        );
        c.mutedAuthors[work.authorId] = true;
        c.log.add('muteAuthor: muted ${work.authorId} from ${work.id}');
      }
      await closeDetail(c);
    }),
    _Op('filter', (c) async {
      // The button may be scrolled under the bar: tapF brings it back.
      final button = find.byKey(const Key('communityContentFilterButton'));
      if (button.evaluate().isEmpty) {
        c.log.add('filter: no filter button on tab ${c.tab}; to the new tab');
        await showTab(c, 0);
      }
      await tapF(c, button);
      final to = !c.filtered;
      await chooseDropdown(
        c,
        const Key('communityPostDateFilter'),
        to ? c.l10n.communityPostPeriodYear : c.l10n.communityPostPeriodAll,
      );
      await tapF(c, find.byKey(const Key('communityContentFilterSaveButton')));
      c.filtered = to;
    }),
    _Op('search', (c) async {
      await runSearch(c, _query);
    }),
    _Op('searchClear', (c) async {
      if (c.tab != 3) await showTab(c, 3);
      await tapF(c, find.byTooltip(c.l10n.communitySearchClearTooltip));
      c.query = '';
    }),
    _Op('history', (c) async {
      if (c.history.isEmpty) {
        await runSearch(c, _otherQuery);
        await runSearch(c, _query);
      }
      if (c.tab != 3) await showTab(c, 3);
      await openAccordion(c, const Key('communitySavedSearchAccordion'));
      await openAccordion(c, const Key('communitySearchHistoryAccordion'));
      // The second entry when there are two (the first is what is shown).
      final index = c.history.length > 1 ? 1 : 0;
      final entry = find.byKey(ValueKey('communitySearchHistory-$index'));
      for (var i = 0; i < 20 && entry.evaluate().isEmpty; i++) {
        await settle(c, 1);
      }
      if (entry.evaluate().isEmpty) {
        c.problem(
          'no history entry $index (history ${c.history}, '
          'field "${searchFieldText(c)}")',
        );
        return;
      }
      await tapF(c, entry);
      if (searchFieldText(c) != c.history[index].query) {
        c.log.add(
          '(history tap did not restore: field "${searchFieldText(c)}", '
          'rect ${c.tester.getRect(entry)}, '
          'hitTestable ${entry.hitTestable().evaluate().isNotEmpty})',
        );
        await tapF(c, entry, rounds: 8);
      }
      c.restore(c.history[index]);
    }),
    _Op('saveSearch', (c) async {
      if (c.tab != 3) await showTab(c, 3);
      if ((c.query ?? '').isEmpty) {
        await runSearch(c, _otherQuery);
      }
      await openAccordion(c, const Key('communitySavedSearchAccordion'));
      await tapF(c, find.byKey(const Key('communitySaveCurrentSearchButton')));
      final name = find.byKey(const Key('communitySavedSearchName'));
      if (name.evaluate().isEmpty) {
        c.problem('the save-search dialog did not open');
        return;
      }
      await c.tester.enterText(name, 'S${c.saved.length}');
      await c.tester.pump();
      await tapF(
        c,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await c.tester.pump(const Duration(milliseconds: 400));
      await settle(c, 3);
      c.saved.add(
        c.searchNow(
          find
              .byKey(const Key('communitySearchInput'))
              .evaluate()
              .map((e) => (e.widget as TextField).controller!.text.trim())
              .first,
        ),
      );
    }),
    _Op('savedSearch', (c) async {
      if (c.saved.isEmpty) {
        // Save one to open later: the other query, on this side.
        await runSearch(c, _otherQuery);
        await openAccordion(c, const Key('communitySavedSearchAccordion'));
        await tapF(
          c,
          find.byKey(const Key('communitySaveCurrentSearchButton')),
        );
        await c.tester.enterText(
          find.byKey(const Key('communitySavedSearchName')),
          'S0',
        );
        await tapF(
          c,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(FilledButton),
          ),
        );
        await c.tester.pump(const Duration(milliseconds: 400));
        c.saved.add(c.searchNow(_otherQuery));
        // Something else on the screen, so opening it changes the search.
        await runSearch(c, _query);
      }
      if (c.tab != 3) await showTab(c, 3);
      await openAccordion(c, const Key('communitySavedSearchAccordion'));
      final entry = find.byKey(const ValueKey('communitySavedSearch-0'));
      for (var i = 0; i < 20 && entry.evaluate().isEmpty; i++) {
        await settle(c, 1);
      }
      if (entry.evaluate().isEmpty) {
        c.problem('no saved search shown (${c.saved.length} saved)');
        return;
      }
      await tapF(c, entry, rounds: 8);
      if (searchFieldText(c) != c.saved.first.query) {
        c.log.add(
          '(saved search tap did not restore: field "${searchFieldText(c)}", '
          'rect ${c.tester.getRect(entry)}, '
          'hitTestable ${entry.hitTestable().evaluate().isNotEmpty})',
        );
        await tapF(c, entry, rounds: 8);
      }
      c.restore(c.saved.first);
    }),
    _Op('authorFollow', (c) async {
      final card = firstCard(c, others: true);
      if (card == null) {
        c.log.add('authorFollow: no card');
        return;
      }
      final name = find.descendant(
        of: card.at,
        matching: find.text(card.work.authorName),
      );
      if (name.evaluate().isEmpty) {
        c.log.add('authorFollow: no author name on the card');
        return;
      }
      await tapF(c, name, rounds: 8);
      if (find.byType(CommunityAuthorWorksScreen).evaluate().isEmpty) {
        c.problem('the author name did not open the author page');
        await backToPlaza(c);
        return;
      }
      final toggle = find.byKey(const Key('communityAuthorFollowToggle'));
      if (toggle.evaluate().isNotEmpty) {
        final was = c.service.isFavoriteAuthor(card.work.authorId);
        await tapF(c, toggle);
        c.follows[card.work.authorId] = !was;
      } else {
        c.log.add('authorFollow: no follow toggle');
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 8);
    }),
    _Op('sort', (c) async {
      final button = find.byKey(const Key('communitySortButton'));
      if (button.evaluate().isEmpty) {
        c.log.add('sort: no sort button on tab ${c.tab}');
        return;
      }
      await tapF(c, button);
      await tapF(c, find.text(c.l10n.communityRankingSortBookmarks).last);
    }),
    _Op('viewSize', (c) async {
      final button = find.byKey(const Key('communityTileSizeButton'));
      if (button.evaluate().isEmpty) {
        c.log.add('viewSize: no view button on tab ${c.tab}');
        return;
      }
      await tapF(c, button);
      final items = find.byType(PopupMenuItem<CommunityWorkView>);
      if (items.evaluate().isEmpty) {
        c.log.add('viewSize: no menu');
        return;
      }
      await tapF(c, items.first);
    }),
    _Op('myWorks', (c) async {
      await tapF(
        c,
        find.byKey(const Key('communityPlazaMenuButton')),
        rounds: 8,
      );
      await tapF(
        c,
        find.byKey(const Key('communityPlazaMenuMyWorks')),
        rounds: 8,
      );
      await backToPlaza(c);
    }),
    _Op('notifications', (c) async {
      await tapF(
        c,
        find.byTooltip(c.l10n.communityFollowNotificationsTooltip),
        rounds: 8,
      );
      await backToPlaza(c);
    }),
    _Op('sideFooter', (c) async {
      final other = find.byKey(const Key('communityShowOtherOrientation'));
      final list = find
          .descendant(
            of: find.byType(TabBarView),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .hitTestable();
      if (list.evaluate().isEmpty) {
        c.log.add('sideFooter: no list');
        return;
      }
      try {
        await c.tester.scrollUntilVisible(
          other,
          500,
          scrollable: list.first,
          maxScrolls: 30,
        );
      } on StateError {
        c.log.add('sideFooter: no button to the other side here');
        return;
      }
      await settle(c, 2);
      final to = c.service.plazaOrientation.other;
      await tapF(c, other, rounds: 8);
      c.side = to;
    }),
    _Op('muteWords', (c) async {
      await tapF(c, find.byKey(const Key('communityMuteSettingsButton')));
      final accordion = find.byKey(const Key('communityMutedWordsAccordion'));
      if (accordion.evaluate().isEmpty) {
        c.problem('the mute settings did not open');
        return;
      }
      final words = {...c.service.mutedWords};
      await tapF(c, accordion);
      final word = words.contains('冒険') ? null : '冒険';
      if (word != null) {
        await tapF(c, find.byKey(const Key('communityMutedWordsAddButton')));
        final entry = find.byKey(
          Key('communityMutedWordsEntry_${words.length}'),
        );
        if (entry.evaluate().isEmpty) {
          c.problem('adding a muted word gave no field');
          return;
        }
        await c.tester.enterText(entry, word);
        await c.tester.testTextInput.receiveAction(TextInputAction.done);
        await settle(c, 3);
        words.add(word);
      }
      await tapF(
        c,
        find.byKey(const Key('communityContentFilterSaveButton')),
        rounds: 8,
      );
      c.mutedWords = words;
    }),
    _Op('tagSearch', (c) async {
      final work = await openDetail(c);
      if (work == null) return;
      if (work.tags.isEmpty) {
        c.log.add('tagSearch: no tag');
        await closeDetail(c);
        return;
      }
      final tag = work.tags.first;
      await tapF(c, inDetail(find.byKey(ValueKey('communityDetailTag-$tag'))));
      final search = find.byKey(const Key('communityTagSearch'));
      if (search.evaluate().isEmpty) {
        c.problem('the tag menu has no search');
        await c.tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(c, 4);
        await closeDetail(c);
        return;
      }
      await tapF(c, search, rounds: 8);
      await settle(c, 6);
      // The plaza the detail was opened from searches the tag: the detail
      // (and a vertical view it was opened over) closes, and no second plaza
      // is stacked over it.
      final plazas = find.byType(CommunityScreen, skipOffstage: false);
      if (plazas.evaluate().length != 1) {
        c.problem(
          'searching the tag left ${plazas.evaluate().length} plazas open',
        );
      }
      c.notes.remove('detailOverVertical');
      if (find
              .byType(CommunityWorkDetailScreen, skipOffstage: false)
              .evaluate()
              .isNotEmpty ||
          find
              .byType(CommunityShortsScreen, skipOffstage: false)
              .evaluate()
              .isNotEmpty) {
        c.problem('searching the tag left the detail open');
      }
      if (!c.onPlaza) {
        c.problem('searching the tag did not return to the plaza');
        await backToPlaza(c);
        return;
      }
      if (c.tab != 3) {
        c.problem('searching the tag did not show the search tab');
      }
      c.query = tag;
      for (final card in cards(c)) {
        if (card.work.isUnavailable || card.muted) continue;
        if (!card.work.tags.contains(tag)) {
          c.problem(
            'the tag search for "$tag" shows "${card.work.title}" '
            '(${card.work.tags})',
          );
        }
      }
    }),
    _Op('authorMute', (c) async {
      final card = firstCard(c, others: true);
      if (card == null) {
        c.log.add('authorMute: no card');
        return;
      }
      final name = find.descendant(
        of: card.at,
        matching: find.text(card.work.authorName),
      );
      if (name.evaluate().isEmpty) {
        c.log.add('authorMute: no author name on the card');
        return;
      }
      await tapF(c, name, rounds: 8);
      final toggle = find.byKey(const Key('communityAuthorMuteToggle'));
      if (toggle.evaluate().isEmpty) {
        c.problem('no mute on the author page');
      } else {
        final was = c.service.isAuthorMuted(card.work.authorId);
        await tapF(c, toggle);
        await tapF(
          c,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(FilledButton),
          ),
        );
        c.mutedAuthors[card.work.authorId] = !was;
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 8);
    }),
    _Op('ownSide', (c) async {
      await tapF(
        c,
        find.byKey(const Key('communityPlazaMenuButton')),
        rounds: 8,
      );
      await tapF(
        c,
        find.byKey(const Key('communityPlazaMenuMyWorks')),
        rounds: 8,
      );
      final settings = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith(
              'communityMyWorksSettings-',
            ),
      );
      if (settings.evaluate().isEmpty) {
        c.log.add('ownSide: no own work listed');
        await backToPlaza(c);
        return;
      }
      final id = (c.tester.widget(settings.first).key! as ValueKey<String>)
          .value
          .substring('communityMyWorksSettings-'.length);
      await tapF(c, settings.first, rounds: 8);
      final was = c.service.byId(id)?.isShort ?? false;
      final to = was ? 'landscape' : 'portrait';
      final side = find.byKey(Key('communityWorkOrientation-$to'));
      if (side.evaluate().isEmpty) {
        c.problem('no side switch in the settings of $id');
      } else {
        await tapF(c, side, rounds: 8);
        c.ownSides[id] = !was;
        if (c.service.byId(id)?.isShort != !was) {
          c.problem('choosing the $to side did not move $id');
        }
      }
      await backToPlaza(c);
    }),
    _Op('backKey', (c) async {
      // The system back on the plaza (it was opened from the launch screen).
      await c.tester.binding.handlePopRoute();
      await settle(c, 8);
      if (find.byType(SplashScreen).evaluate().isEmpty ||
          find.byType(CommunityScreen).evaluate().isNotEmpty) {
        c.problem('back on the plaza did not return to the launch screen');
        return;
      }
      if (c.preview.work != null || previewShown()) {
        c.problem('the preview stayed over the launch screen after back');
      }
      await tapF(
        c,
        find.byKey(const Key('splashCommunityActionButton')),
        rounds: 8,
      );
      c.query = '';
    }),
    _Op('leave', (c) async {
      await tapF(
        c,
        find.byKey(const Key('communityBackToSplashButton')),
        rounds: 8,
      );
      if (find.byType(SplashScreen).evaluate().isEmpty) {
        c.problem('← did not go back to the launch screen');
      }
      if (c.preview.work != null) {
        c.problem('the preview stayed over the launch screen');
      }
      await tapF(
        c,
        find.byKey(const Key('splashCommunityActionButton')),
        rounds: 8,
      );
      // The search is not kept when the plaza is opened again.
      c.query = '';
    }),
  ];

  /// Runs [op]; an operation that cannot be driven in the state the one
  /// before left is logged, not a problem, and the plaza is shown again.
  Future<void> drive(_CCtx c, _Op op) async {
    try {
      await op.run(c);
    } catch (e, stack) {
      if (e is! StateError && e is! FlutterError) rethrow;
      final at = '$stack'
          .split('\n')
          .where((l) => l.contains('community_operation_pairs_test'))
          .take(2)
          .map((l) => l.replaceAll(RegExp(r'^#\d+\s+'), '').trim())
          .join(' < ');
      c.log.add(
        '(could not drive ${op.name} here: ${'$e'.split('\n').first} at $at)',
      );
      for (var i = 0; i < 3; i++) {
        if (find.byType(Dialog).evaluate().isEmpty &&
            find.byType(PopupMenuItem<String>).evaluate().isEmpty) {
          break;
        }
        await c.tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(c, 3);
      }
    }
    if (!c.onPlaza) {
      c.log.add('(after ${op.name} the plaza is not current: back to it)');
      await backToPlaza(c);
    }
  }

  // ─── The probe ────────────────────────────────────────────────────────

  Future<void> probe(_CCtx c, String when) async {
    if (!c.onPlaza) return;
    // A bookmark round trip on the first card (not on the bookmarks tab,
    // where taking it off takes the card away).
    if (c.tab != 4) {
      final card = firstCard(c);
      final button = card == null
          ? null
          : find.descendant(
              of: card.at,
              matching: find.byKey(
                ValueKey('community-bookmark-${card.work.id}'),
              ),
            );
      if (card != null && button!.evaluate().isNotEmpty) {
        final id = card.work.id;
        final was = c.service.isBookmarked(id);
        await tapF(c, button);
        if (c.service.isBookmarked(id) == was) {
          c.problem('$when: the bookmark on "${card.work.title}" did nothing');
        }
        final again = cards(c).where((e) => e.work.id == id).firstOrNull;
        if (again != null && again.bookmarked == was) {
          c.problem('$when: the card "${card.work.title}" kept its old mark');
        }
        if (again != null) {
          await tapF(
            c,
            find.descendant(
              of: again.at,
              matching: find.byKey(ValueKey('community-bookmark-$id')),
            ),
          );
        }
        if (c.service.isBookmarked(id) != was) {
          c.problem('$when: the second tap did not take the bookmark back');
        }
        expectConsistent(c, '$when, after a bookmark round trip');
      }
    }
    // Open the first card and come back.
    final card = firstCard(c);
    if (card != null) {
      await tapCard(c, card.at);
      await settle(c, 8);
      if (c.service.plazaOrientation.isPortrait) {
        if (find.byType(CommunityShortsScreen).evaluate().isEmpty) {
          c.problem('$when: the portrait card did not open the vertical mode');
        } else {
          await closeVertical(c);
        }
      } else {
        if (c.preview.work?.id != card.work.id) {
          c.problem(
            '$when: tapping "${card.work.title}" previews '
            '${c.preview.work?.title}',
          );
        }
        if (previewShown()) {
          await tapF(c, find.byKey(const Key('communityPreviewClose')));
        }
      }
      expectConsistent(c, '$when, after opening a card');
    }
  }

  // ─── The pairs ────────────────────────────────────────────────────────

  List<String>? listFrom(String name) {
    final v = Platform.environment[name];
    if (v == null || v.trim().isEmpty) return null;
    return v
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  final sequenceOnly = Platform.environment['PAIRS_SEQ'] != null;
  final onlyA = sequenceOnly ? const <String>[] : listFrom('PAIRS_A');
  final onlyB = listFrom('PAIRS_B');
  final only = listFrom('PAIRS_ONLY');
  final runAll = Platform.environment['PAIRS_ALL'] != null;
  final guard =
      !runAll &&
      !sequenceOnly &&
      onlyA == null &&
      onlyB == null &&
      only == null;
  final names = {for (final op in ops) op.name};
  for (final pair in _guardPairs) {
    if (!pair.split('>').every(names.contains)) {
      throw StateError('a guard pair names an unknown operation: $pair');
    }
  }

  Future<_CCtx> open(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': Platform.environment['PAIRS_LANG'] ?? 'ja',
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    tester.view.physicalSize = Size(screenWidth, screenHeight);
    tester.view.devicePixelRatio = 1;
    final textScale = double.tryParse(
      Platform.environment['PAIRS_SCALE'] ?? '',
    );
    if (textScale != null) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/');
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    final c = _CCtx(tester);
    // The services were made in the real event loop (runAsync): let what
    // they started there (the saved filters, mutes and side) finish there,
    // or awaiting it later under the fake clock never ends.
    final service = tester
        .element(find.byType(NiarimApp))
        .read<CommunityService>();
    await tester.runAsync(() async {
      await service.contentFiltersReady;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await settle(c, 6);
    await tapF(c, find.byKey(const Key('splashCommunityActionButton')));
    await settle(c, 4);
    expect(find.byType(CommunityScreen), findsOneWidget);
    return c;
  }

  final sequenceCount =
      int.tryParse(Platform.environment['PAIRS_SEQ'] ?? '') ?? 0;
  if (sequenceCount > 0) {
    final sequenceLength =
        int.tryParse(Platform.environment['PAIRS_SEQ_LEN'] ?? '') ?? 10;
    final random = math.Random(
      int.tryParse(Platform.environment['PAIRS_SEED'] ?? '') ?? 1,
    );
    for (var index = 0; index < sequenceCount; index++) {
      final sequenceNumber = index + 1;
      final sequence = [
        for (var step = 0; step < sequenceLength; step++)
          ops[random.nextInt(ops.length)],
      ];
      final sequenceName = sequence.map((op) => op.name).join(' > ');
      testWidgets('random sequence $sequenceNumber: $sequenceName', (
        tester,
      ) async {
        final c = await open(tester);
        expectConsistent(c, 'at the start of random sequence $sequenceNumber');
        for (var step = 0; step < sequence.length; step++) {
          final op = sequence[step];
          c.log.add('step ${step + 1}: ${op.name}');
          await drive(c, op);
          await settle(c, 2);
          op.check?.call(c);
          expectConsistent(
            c,
            'after step ${step + 1} ${op.name} in sequence $sequenceNumber',
          );
        }
        c.log.add('probe');
        await probe(c, 'after random sequence $sequenceNumber');
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        debugPrint(
          'NOTES random sequence $sequenceNumber: ${c.log.join(' | ')}',
        );
        if (c.problems.isNotEmpty) {
          fail('random sequence $sequenceNumber:\n${c.log.join('\n')}');
        }
      });
    }
  }

  for (final a in ops) {
    if (onlyA != null && !onlyA.contains(a.name)) continue;
    for (final b in ops) {
      if (onlyB != null && !onlyB.contains(b.name)) continue;
      if (only != null && !only.contains('${a.name}>${b.name}')) continue;
      if (guard && !_guardPairs.contains('${a.name}>${b.name}')) continue;
      testWidgets('${a.name} > ${b.name}', (tester) async {
        final c = await open(tester);
        expectConsistent(c, 'at the start');
        c.log.add('A: ${a.name}');
        await drive(c, a);
        await settle(c, 2);
        a.check?.call(c);
        expectConsistent(c, 'after ${a.name}');

        c.log.add('B: ${b.name}');
        await drive(c, b);
        await settle(c, 2);
        b.check?.call(c);
        expectConsistent(c, 'after ${a.name} > ${b.name}');

        c.log.add('probe');
        await probe(c, 'after ${a.name} > ${b.name}');
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        debugPrint('NOTES ${a.name} > ${b.name}: ${c.log.join(' | ')}');
        if (c.problems.isNotEmpty) {
          fail('${a.name} > ${b.name}:\n${c.log.join('\n')}');
        }
      });
    }
  }
}

bool _setEq(Set<Object?> a, Set<Object?> b) =>
    a.length == b.length && a.containsAll(b);
