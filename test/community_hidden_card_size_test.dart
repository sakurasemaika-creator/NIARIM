// A hidden work's card keeps the size of the other cards of its list (owner,
// 2026-12-04: 「非表示状態だとしてもタイルのサイズは揃えてほしいです」). Every
// hidden state (muted, a blocked author's stand-in, a work that cannot be
// shown: deleted, private or the ranking's redacted slot, and a blocked
// author's work shown for now) takes the size of a work's card in the same
// list and layout: the grid at the three tile sizes, the detail list, and the
// ranking's horizontal and large-thumbnail layouts. Its cover, rank badge and
// menu stay where they are on the other cards, and its words are shown whole,
// centred, inside the card, without scrolling and without splitting a word.
// At text scale 1, 1.3 and 2, at 320 and 390px and on a PC window, in
// Japanese and French. Also the creator's own list ("my posts"): a work that
// cannot be shown keeps the line of the counts.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_my_works_screen.dart';
import 'package:niarim/screens/community/widgets/community_ranking_work_list.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/collection_tile_layout.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';
import 'helpers/paragraph_lines.dart';

const _headers = {'content-type': 'application/json; charset=utf-8'};
const _blockedAuthor = 'author_blocked';

CommunityWork _work(
  String id, {
  String title = 'Le long chemin du soir sous la pluie',
  String authorId = 'author_plain',
  int? views = 12345,
  bool unavailable = false,
  bool published = true,
}) => CommunityWork(
  id: id,
  title: title,
  authorId: authorId,
  authorName: 'Creator of $id',
  viewCount: views,
  likeCount: views == null ? null : 678,
  commentCount: views == null ? null : 9,
  bookmarkCount: 40,
  repostCount: 3,
  postedAt: DateTime.utc(2027, 1, 10),
  durationSeconds: 42,
  thumbnailColorIndex: 0,
  isUnavailable: unavailable,
  isNiarimPublished: published,
);

/// The works of every list: two works shown as they are (a two-line title
/// with counts, a short title still loading its counts) and every hidden
/// state.
final _works = [
  _work('normal'),
  _work('short', title: 'Soir', views: null),
  _work('muted'),
  _work('blocked', authorId: _blockedAuthor),
  _work('revealed', authorId: _blockedAuthor),
  _work('ranking-hidden-6', title: '', unavailable: true, published: false),
  _work('private', published: false),
];

const _shown = ['normal', 'short'];

CommunityService _service() => CommunityService(
  api: CommunityApi(
    NiarimApiClient(
      baseUrl: 'https://example.invalid',
      tokenProvider: () async => 'test-token',
      httpClient: MockClient((request) async {
        if (request.url.path == '/me/blocks') {
          return http.Response(
            jsonEncode({
              'blockedUserIds': [_blockedAuthor],
            }),
            200,
            headers: _headers,
          );
        }
        return http.Response(
          jsonEncode({'works': <Object>[], 'nextCursor': null}),
          200,
          headers: _headers,
        );
      }),
      maxGetRetries: 0,
      retryBackoff: Duration.zero,
    ),
  ),
);

/// Whether a label breaks a line inside a word that would fit the line whole
/// (with [strict], inside any word: the card always has a face in which
/// every word fits a line).
bool _splitsWord(RenderParagraph paragraph, {bool strict = false}) {
  final word = RegExp("[A-Za-z0-9À-ÖØ-öø-ɏ'’]");
  final lines = ParagraphLines(paragraph);
  final v = lines.visible;
  for (var i = 1; i < v.length; i++) {
    final a = lines.lineOf(i - 1);
    final b = lines.lineOf(i);
    if (a == null || b == null || a == b) continue;
    if (!word.hasMatch(v[i - 1]) || !word.hasMatch(v[i])) continue;
    var start = i - 1;
    while (start > 0 && word.hasMatch(v[start - 1])) {
      start--;
    }
    var end = i + 1;
    while (end < v.length && word.hasMatch(v[end])) {
      end++;
    }
    var width = 0.0;
    for (final box in paragraph.getBoxesForSelection(
      lines.sourceSelection(start, end),
    )) {
      width += box.right - box.left;
    }
    if (strict || width <= paragraph.size.width + 0.5) return true;
  }
  return false;
}

enum _Surface {
  gridSmall,
  gridMedium,
  gridLarge,
  detailList,
  rankingHorizontal,
  rankingLarge,
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a hidden work keeps the size of a work\'s card', (tester) async {
    await loadAppFonts(tester);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeService();
    await theme.init();
    addTearDown(theme.dispose);
    final service = _service();
    addTearDown(service.dispose);
    await service.contentFiltersReady;
    await service.loadBlockedAuthors();
    await service.setWorkMuted('muted');
    service.revealBlockedWorkTemporarily('revealed');
    expect(service.isAuthorBlocked(_blockedAuthor), isTrue);
    final failures = <String>[];
    var checked = 0;

    for (final surface in _Surface.values) {
      for (final device in const [
        (name: '320', size: Size(320, 2400)),
        (name: '390', size: Size(390, 2400)),
        (name: 'pc', size: Size(1280, 2400)),
      ]) {
        for (final locale in const [Locale('ja'), Locale('fr')]) {
          for (final scale in const [1.0, 1.3, 2.0]) {
            final name =
                '${surface.name} ${device.name} ${locale.languageCode} '
                'x$scale';
            tester.view.physicalSize = device.size;
            final ranks = {
              for (var i = 0; i < _works.length; i++) _works[i].id: i + 1,
            };
            final periodScores = {for (final id in _shown) id: 12, 'muted': 8};
            final Widget list = switch (surface) {
              _Surface.rankingHorizontal ||
              _Surface.rankingLarge => CommunityRankingWorkList(
                works: _works,
                layout: surface == _Surface.rankingHorizontal
                    ? CommunityRankingLayout.horizontal
                    : CommunityRankingLayout.largeThumbnail,
                rankNumbers: ranks,
                periodScores: periodScores,
                bookmarkedIds: const {'normal'},
                onTapWork: (_) {},
                onToggleBookmark: (_) {},
                onTapAuthor: (_) {},
                bottomPadding: 12,
              ),
              _ => CommunityWorkGrid(
                works: _works,
                bookmarkedIds: const {'normal'},
                rankNumbers: ranks,
                periodScores: periodScores,
                repostedByNames: const {'short': 'A reposter'},
                viewSize: switch (surface) {
                  _Surface.gridSmall => CollectionViewSize.small,
                  _Surface.gridLarge => CollectionViewSize.large,
                  _ => CollectionViewSize.medium,
                },
                detail: surface == _Surface.detailList,
                onTapWork: (_) {},
                onToggleBookmark: (_) {},
                onTapAuthor: (_) {},
              ),
            };
            await tester.pumpWidget(
              ChangeNotifierProvider<CommunityService>.value(
                value: service,
                child: MaterialApp(
                  theme: theme.themeDataFor(locale),
                  locale: locale,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: Scaffold(body: SingleChildScrollView(child: list)),
                ),
              ),
            );
            await tester.pump();
            final error = tester.takeException();
            if (error != null) {
              failures.add('$name: $error');
              continue;
            }
            final grid =
                surface == _Surface.gridSmall ||
                surface == _Surface.gridMedium ||
                surface == _Surface.gridLarge;
            Finder cardOf(String id) => grid
                ? find
                      .ancestor(
                        of: find.byKey(ValueKey('community-thumbnail-$id')),
                        matching: find.byType(Card),
                      )
                      .first
                : find.byKey(ValueKey('community-ranking-card-$id'));
            Rect? within(Finder card, Finder part) {
              final found = find.descendant(of: card, matching: part);
              if (found.evaluate().isEmpty) return null;
              return tester
                  .getRect(found.first)
                  .shift(-tester.getTopLeft(card));
            }

            Rect? thumbnailOf(String id, Finder card) => within(
              card,
              grid
                  ? find.byKey(ValueKey('community-thumbnail-$id'))
                  : surface == _Surface.rankingLarge
                  ? find.byType(AspectRatio)
                  : find.byKey(
                      const Key('communityRankingHorizontalThumbnail'),
                    ),
            );
            Rect? menuOf(String id, Finder card) => within(
              card,
              find.byKey(
                ValueKey(
                  grid ? 'communityMuteMenu-$id' : 'communityRankingMenu-$id',
                ),
              ),
            );
            Rect? badgeOf(Finder card) =>
                within(card, find.byType(CommunityRankBadge));

            final reference = cardOf('normal');
            final size = tester.getSize(reference);
            final cover = thumbnailOf('normal', reference);
            final menu = menuOf('normal', reference);
            final badge = badgeOf(reference);
            bool same(Rect? a, Rect? b) =>
                a != null &&
                b != null &&
                (a.left - b.left).abs() < 0.5 &&
                (a.top - b.top).abs() < 0.5 &&
                (a.width - b.width).abs() < 0.5 &&
                (a.height - b.height).abs() < 0.5;

            for (final work in _works) {
              final id = work.id;
              final card = cardOf(id);
              checked++;
              final cardSize = tester.getSize(card);
              if ((cardSize.width - size.width).abs() > 0.5 ||
                  (cardSize.height - size.height).abs() > 0.5) {
                failures.add('$name: $id card $cardSize, a work\'s $size');
              }
              if (!same(thumbnailOf(id, card), cover)) {
                failures.add(
                  '$name: $id cover ${thumbnailOf(id, card)}, a work\'s '
                  '$cover',
                );
              }
              if (!same(badgeOf(card), badge)) {
                failures.add('$name: $id badge ${badgeOf(card)} vs $badge');
              }
              final ownMenu = menuOf(id, card);
              final hasMenu =
                  !id.startsWith('ranking-hidden') && id != 'private';
              if (hasMenu && !same(ownMenu, menu)) {
                failures.add('$name: $id menu $ownMenu, a work\'s $menu');
              }
              if (find
                  .descendant(of: card, matching: find.byType(Scrollable))
                  .evaluate()
                  .isNotEmpty) {
                failures.add('$name: $id scrolls inside the card');
              }
              final words = find.descendant(
                of: card,
                matching: find.byKey(ValueKey('community-veil-words-$id')),
              );
              final hidden = !_shown.contains(id) && id != 'revealed';
              if (!hidden) continue;
              if (words.evaluate().length != 1) {
                failures.add('$name: $id words');
                continue;
              }
              final box = tester.getRect(words);
              final cardRect = tester.getRect(card);
              final paragraphs = <RenderParagraph>[];
              void visit(RenderObject object) {
                if (object is RenderParagraph) paragraphs.add(object);
                object.visitChildren(visit);
              }

              // Only the words chosen to fit are drawn.
              for (final element
                  in find
                      .descendant(of: words, matching: find.byType(RichText))
                      .evaluate()) {
                visit(element.renderObject!);
              }
              if (paragraphs.isEmpty) failures.add('$name: $id no words');
              for (final paragraph in paragraphs) {
                final rect =
                    paragraph.localToGlobal(Offset.zero) & paragraph.size;
                if (rect.top < box.top - 0.5 ||
                    rect.bottom > box.bottom + 0.5 ||
                    rect.bottom > cardRect.bottom + 0.5 ||
                    rect.right > cardRect.right + 0.5) {
                  failures.add('$name: $id words cut $rect in $box');
                }
                if (paragraph.didExceedMaxLines) {
                  failures.add('$name: $id words cut (lines)');
                }
                if (locale.languageCode == 'fr' &&
                    _splitsWord(paragraph, strict: true)) {
                  failures.add(
                    '$name: $id words split mid-word: '
                    '${ParagraphLines(paragraph).lines.join(' / ')}',
                  );
                }
              }
            }
          }
        }
      }
    }
    expect(checked, greaterThan(0));
    expect(failures, isEmpty, reason: failures.take(40).join('\n'));
  });

  testWidgets('my posts: a work that cannot be shown keeps its card size', (
    tester,
  ) async {
    await loadAppFonts(tester);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final failures = <String>[];
    for (final width in const [320.0, 390.0, 1280.0]) {
      for (final scale in const [1.0, 1.3, 2.0]) {
        tester.view.physicalSize = Size(width, 2400);
        SharedPreferences.setMockInitialValues({});
        final service = CommunityService();
        final auth = GoogleAuthService();
        await auth.init();
        service.replaceWorksForTest([
          for (final (id, unavailable) in const [
            ('own_shown', false),
            ('own_gone', true),
          ])
            CommunityWork(
              id: id,
              title: 'Mon œuvre du soir',
              authorId: kDummySelfAuthorId,
              authorName: 'Me',
              viewCount: 120,
              likeCount: 4,
              commentCount: 1,
              bookmarkCount: 2,
              postedAt: DateTime.utc(2027, 1, 10),
              durationSeconds: 42,
              thumbnailColorIndex: 0,
              isUnavailable: unavailable,
            ),
        ]);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: service),
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
              ChangeNotifierProvider(create: (_) => SettingsService()),
              ChangeNotifierProvider(create: (_) => PremiumService()),
            ],
            child: MaterialApp(
              locale: const Locale('fr'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const CommunityMyWorksScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final name = '$width x$scale';
        final error = tester.takeException();
        if (error != null) failures.add('$name: $error');
        final shown = find.byKey(
          const ValueKey('communityMyWorksRow-own_shown'),
        );
        final gone = find.byKey(const ValueKey('communityMyWorksRow-own_gone'));
        if (shown.evaluate().isEmpty || gone.evaluate().isEmpty) {
          failures.add('$name: rows');
        } else if ((tester.getSize(shown).height - tester.getSize(gone).height)
                .abs() >
            0.5) {
          failures.add(
            '$name: ${tester.getSize(gone)} vs ${tester.getSize(shown)}',
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
        service.dispose();
        auth.dispose();
      }
    }
    expect(failures, isEmpty, reason: failures.join('\n'));
  });
}
