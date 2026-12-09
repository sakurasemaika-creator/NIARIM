// Captures of the ranking's stand-in for a work by an author the viewer
// blocked (its place kept, the rank badge shown), of its choices dialog, of
// the work opened read only after "show for now" (owner decision 2026-12-04
// 「見るだけ開ける（おすすめ）」) and of the same detail after unblocking from
// its note, and of the redacted slot that reads as any other work that cannot
// be shown (「この作品は表示できません」 and the note naming the possible
// causes), and of a muted work. Every hidden card keeps the size of a work's
// card (owner, 2026-12-04: 「非表示状態だとしてもタイルのサイズは揃えてほしい
// です」). On a phone, a 320px phone and a PC window, in Japanese and French,
// at text scale 1 and 2. Written to build/community-ranking-blocked/.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/load_app_fonts.dart';
import '../helpers/paragraph_lines.dart';

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'ranking-block-capture-account';
  @override
  String get email => 'example.invalid';
  @override
  String get displayName => 'Example';
  @override
  String? get photoUrl => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SignedIn extends GoogleAuthService {
  final _user = _Account();
  @override
  GoogleSignInAccount? get account => _user;
  @override
  bool get isConfigured => true;
}

const _headers = {'content-type': 'application/json; charset=utf-8'};

Map<String, dynamic> _work(
  String id,
  String title,
  int place, {
  bool blocked = false,
}) => {
  'workId': id,
  'authorId': blocked ? 'author_blocked' : 'author_$id',
  'channelName': blocked ? 'Blocked creator' : 'Creator $id',
  'channelAvatarUrl': '',
  'title': title,
  'postedAt': '2027-01-10T12:00:00.000Z',
  'youtubeUrl': 'https://www.youtube.com/watch?v=$id',
  'thumbnailUrl': '',
  'bookmarkCount': 40 - place,
  'periodBookmarkCount': 40 - place,
  'rankingPlace': place,
  'repostCount': 0,
  'isShort': false,
  'durationSeconds': 42,
  'tags': blocked ? ['夕方', 'ループ'] : <String>[],
  'lockedTags': <String>[],
  'isNiarimPublished': true,
  'containsGenerativeAiImageOrVideo': false,
  if (blocked) 'authorBlockedByViewer': true,
};

Map<String, dynamic> _hidden(int position, int place) => {
  'workId': 'ranking-hidden-$position',
  'authorId': '',
  'channelName': '',
  'channelAvatarUrl': '',
  'title': '',
  'postedAt': '1970-01-01T00:00:00.000Z',
  'youtubeUrl': '',
  'thumbnailUrl': '',
  'bookmarkCount': 0,
  'repostCount': 0,
  'isShort': false,
  'tags': <String>[],
  'lockedTags': <String>[],
  'isNiarimPublished': false,
  'isUnavailable': true,
  'containsGenerativeAiImageOrVideo': false,
  'rankingPlace': place,
};

CommunityService _service() {
  var unblocked = false;
  return CommunityService(
    api: CommunityApi(
      NiarimApiClient(
        baseUrl: 'https://example.invalid',
        tokenProvider: () async => 'test-token',
        httpClient: MockClient((request) async {
          final path = request.url.path;
          final blocked =
              !unblocked &&
              request.url.queryParameters['blockedAuthor'] == 'view';
          if (request.method == 'DELETE' && path == '/blocks/author_blocked') {
            unblocked = true;
            return http.Response('{"ok":true}', 200, headers: _headers);
          }
          if (path == '/ranking/visibility') {
            final ids = (request.url.queryParameters['ids'] ?? '').split(',');
            return http.Response(
              jsonEncode({
                'visibility': {for (final id in ids) id: true},
                'authorBlockedByViewer': [
                  if (!unblocked)
                    for (final id in ids)
                      if (id == 'bbbbbbbbbbb') id,
                ],
              }),
              200,
              headers: _headers,
            );
          }
          if (path == '/works/bbbbbbbbbbb/playback-status') {
            return http.Response(
              jsonEncode({
                'status': 'available',
                'viewCount': 128,
                if (blocked) 'authorBlockedByViewer': true,
              }),
              200,
              headers: _headers,
            );
          }
          if (path == '/works/bbbbbbbbbbb/metadata') {
            return http.Response(
              jsonEncode({
                'title': '雨上がりの駅',
                'description': '雨の上がった夕方の駅を、12コマで描きました。',
                if (blocked) 'authorBlockedByViewer': true,
              }),
              200,
              headers: _headers,
            );
          }
          if (path == '/works/bbbbbbbbbbb/youtube-comments') {
            return http.Response(
              jsonEncode({
                'comments': [
                  {'author': 'Viewer', 'avatar': '', 'text': 'すてきな雨の色'},
                ],
                'nextCursor': null,
                'unavailable': false,
                if (blocked) 'authorBlockedByViewer': true,
              }),
              200,
              headers: _headers,
            );
          }
          final body = path.startsWith('/ranking')
              ? {
                  'period': 'daily',
                  'windowId': '20270110',
                  'works': [
                    _work('aaaaaaaaaaa', '夕焼けの坂道', 1),
                    _work('bbbbbbbbbbb', '雨上がりの駅', 2, blocked: true),
                    _hidden(3, 3),
                    _work('ccccccccccc', '風のゆくえ', 4),
                  ],
                  'nextCursor': null,
                }
              : {'works': <Object>[], 'nextCursor': null};
          return http.Response(jsonEncode(body), 200, headers: _headers);
        }),
        maxGetRetries: 0,
        retryBackoff: Duration.zero,
      ),
    ),
  );
}

/// Whether a label breaks a line inside a word that would fit the line whole.
/// A word wider than the line may break between its letters (the rule the
/// whole app follows).
bool _splitsWord(RenderParagraph paragraph) {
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
    if (width <= paragraph.size.width + 0.5) return true;
  }
  return false;
}

/// The paragraphs drawn under [finder].
List<RenderParagraph> _paragraphsUnder(WidgetTester tester, Finder finder) {
  final out = <RenderParagraph>[];
  void visit(RenderObject object) {
    if (object is RenderParagraph) out.add(object);
    object.visitChildren(visit);
  }

  for (final element in finder.evaluate()) {
    final object = element.renderObject;
    if (object != null) visit(object);
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ranking stand-in and its choices: captures', (tester) async {
    await loadAppFonts(tester);
    debugDisableShadows = false;
    CommunityYoutubePlayer.debugPlayerBuilder = (context, id, playing) =>
        const ColoredBox(
          color: Colors.black,
          child: Center(child: Icon(Icons.play_arrow, color: Colors.white)),
        );
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final output = Directory('build/community-ranking-blocked')
      ..createSync(recursive: true);
    final failures = <String>[];

    final cases = [
      for (final layout in const ['horizontal', 'largeThumbnail'])
        for (final device in const [
          (name: 'phone', size: Size(390, 844)),
          (name: 'phone320', size: Size(320, 720)),
          (name: 'pc', size: Size(1280, 800)),
        ])
          for (final locale in const [Locale('ja'), Locale('fr')])
            for (final scale in const [1.0, 2.0])
              (layout: layout, device: device, locale: locale, scale: scale),
    ];
    for (final c in cases) {
      final (:layout, :device, :locale, :scale) = c;
      final name =
          '$layout-${device.name}-${locale.languageCode}-x${scale.toInt()}';
      SharedPreferences.setMockInitialValues({
        'flutter.community.rankingLayout.v1': layout,
      });
      tester.view.physicalSize = device.size;
      final service = _service();
      final root = GlobalKey();
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const CommunityScreen()),
          GoRoute(
            path: '/community/work/:id',
            builder: (_, state) =>
                CommunityWorkDetailScreen(workId: state.pathParameters['id']!),
          ),
        ],
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: root,
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider<CommunityService>.value(value: service),
              ChangeNotifierProvider(create: (_) => SettingsService()),
              ChangeNotifierProvider(create: (_) => PremiumService()),
              ChangeNotifierProvider<GoogleAuthService>(
                create: (_) => _SignedIn(),
              ),
              ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
            ],
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: ThemeService().themeDataFor(locale),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              routerConfig: router,
            ),
          ),
        ),
      );
      Future<void> settle() async {
        for (var i = 0; i < 3; i++) {
          await tester.runAsync(() => Future<void>.delayed(Duration.zero));
          await tester.pump();
        }
        await tester.pumpAndSettle();
      }

      Future<void> capture(String suffix) => tester.runAsync(() async {
        final render =
            root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: 1);
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '${output.path}/$name-$suffix.png',
          ).writeAsBytesSync(data!.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });

      await settle();
      await tester.tap(find.byKey(const Key('communityTab1')));
      await settle();
      final l10n = lookupAppLocalizations(locale);
      final stand = find.byKey(
        ValueKey(
          layout == 'horizontal'
              ? 'community-ranking-card-bbbbbbbbbbb'
              : 'community-thumbnail-bbbbbbbbbbb',
        ),
      );
      final card = layout == 'horizontal'
          ? stand
          : find.ancestor(of: stand, matching: find.byType(Card)).first;
      await tester.ensureVisible(stand);
      await tester.pumpAndSettle();
      final placeholder = find.descendant(
        of: card,
        matching: find.text(l10n.communityPlazaBlockedPlaceholder),
      );
      if (placeholder.evaluate().length != 1) {
        failures.add('$name: placeholder text');
      } else {
        // The stand-in's words are a message: never cut, inside the card.
        final text = tester.widget<Text>(placeholder);
        final box = tester.getRect(placeholder);
        final within = tester.getRect(card);
        if (text.maxLines != null ||
            box.bottom > within.bottom + 0.5 ||
            box.right > within.right + 0.5) {
          failures.add('$name: placeholder text cut $box in $within');
        }
      }
      if (find
          .descendant(
            of: card,
            matching: find.byWidgetPredicate(
              (w) =>
                  w.key == const ValueKey('communityRankMedal-2') ||
                  (w is Text && w.data == '2'),
            ),
          )
          .evaluate()
          .isEmpty) {
        failures.add('$name: rank badge 2');
      }
      if (find.text('雨上がりの駅').evaluate().isNotEmpty) {
        failures.add('$name: title leaked');
      }
      await capture('placeholder');

      // The redacted slot reads as any work that cannot be shown: the line
      // and the note naming the possible causes, whole and not split
      // inside a word.
      final hiddenKey = ValueKey(
        layout == 'horizontal'
            ? 'community-ranking-card-ranking-hidden-3'
            : 'community-thumbnail-ranking-hidden-3',
      );
      final hidden = find.byKey(hiddenKey);
      await tester.ensureVisible(hidden);
      await tester.pumpAndSettle();
      final hiddenCard = layout == 'horizontal'
          ? hidden
          : find.ancestor(of: hidden, matching: find.byType(Card)).first;
      final unavailableLine = find.descendant(
        of: hiddenCard,
        matching: find.text(l10n.communityPlazaUnavailablePlaceholder),
      );
      final unavailableNote = find.descendant(
        of: hiddenCard,
        matching: find.byKey(const Key('communityUnavailableNote')),
      );
      if (unavailableLine.evaluate().length != 1 ||
          unavailableNote.evaluate().length != 1) {
        failures.add('$name: unavailable slot text');
      } else {
        final within = tester.getRect(hiddenCard);
        // The words fit the card (it keeps the size of the other cards): a
        // smaller face rather than a scroll.
        if (find
            .descendant(of: hiddenCard, matching: find.byType(Scrollable))
            .evaluate()
            .isNotEmpty) {
          failures.add('$name: unavailable slot scrolls');
        }
        final bottom = within.bottom;
        for (final part in [unavailableLine, unavailableNote]) {
          final box = tester.getRect(part);
          if (box.bottom > bottom + 0.5 || box.right > within.right + 0.5) {
            failures.add('$name: unavailable slot text cut $box in $within');
          }
          if (locale.languageCode == 'fr' &&
              _paragraphsUnder(tester, part).any(_splitsWord)) {
            failures.add('$name: unavailable slot split mid-word');
          }
        }
      }
      await capture('unavailable');

      // A muted work keeps its place and its card's size too.
      await tester.runAsync(() => service.setWorkMuted('ccccccccccc'));
      await tester.pumpAndSettle();
      final mutedKey = ValueKey(
        layout == 'horizontal'
            ? 'community-ranking-card-ccccccccccc'
            : 'community-thumbnail-ccccccccccc',
      );
      await tester.ensureVisible(find.byKey(mutedKey));
      await tester.pumpAndSettle();
      if (find.text(l10n.communityPlazaMutedPlaceholder).evaluate().length !=
          1) {
        failures.add('$name: muted placeholder');
      }
      Finder cardOf(String id) => layout == 'horizontal'
          ? find.byKey(ValueKey('community-ranking-card-$id'))
          : find
                .ancestor(
                  of: find.byKey(ValueKey('community-thumbnail-$id')),
                  matching: find.byType(Card),
                )
                .first;
      final workSize = tester.getSize(cardOf('aaaaaaaaaaa'));
      for (final id in const [
        'bbbbbbbbbbb',
        'ranking-hidden-3',
        'ccccccccccc',
      ]) {
        final size = tester.getSize(cardOf(id));
        if ((size.width - workSize.width).abs() > 0.5 ||
            (size.height - workSize.height).abs() > 0.5) {
          failures.add('$name: $id card $size, a work\'s $workSize');
        }
      }
      await capture('muted');
      await tester.ensureVisible(stand);
      await tester.pumpAndSettle();

      await tester.tap(stand);
      await tester.pumpAndSettle();
      final dialog = find.byKey(const Key('communityBlockedWorkChoices'));
      if (dialog.evaluate().length != 1) {
        failures.add('$name: dialog');
      } else {
        final screen = Offset.zero & device.size;
        for (final key in const [
          'communityBlockedWorkCancel',
          'communityBlockedWorkUnblock',
          'communityBlockedWorkReveal',
        ]) {
          final button = find.byKey(Key(key));
          final rect = tester.getRect(button);
          if (!screen.contains(rect.topLeft) ||
              !screen.contains(rect.bottomRight - const Offset(1, 1))) {
            failures.add('$name: $key off screen $rect');
          }
          for (final text in tester.widgetList<Text>(
            find.descendant(of: button, matching: find.bySubtype<Text>()),
          )) {
            final paragraph = tester.renderObject<RenderParagraph>(
              find.byWidget(text),
            );
            if (paragraph.didExceedMaxLines) {
              failures.add('$name: $key label cut');
            }
            if (locale.languageCode == 'fr' && _splitsWord(paragraph)) {
              failures.add('$name: $key label split mid-word');
            }
          }
        }
      }
      await capture('dialog');
      await tester.tap(find.byKey(const Key('communityBlockedWorkReveal')));
      await tester.pumpAndSettle();
      await capture('revealed');

      // Tapping the work shown for now opens it read only.
      await tester.tap(find.text('雨上がりの駅').first);
      await settle();
      final note = find.byKey(const Key('communityDetailBlockedReadOnlyNote'));
      final unblock = find.byKey(
        const Key('communityDetailBlockedReadOnlyUnblock'),
      );
      if (find.byType(CommunityWorkDetailScreen).evaluate().isEmpty ||
          note.evaluate().length != 1 ||
          unblock.evaluate().length != 1) {
        failures.add('$name: read-only detail');
      } else {
        final screen = Offset.zero & device.size;
        final rect = tester.getRect(unblock);
        if (!screen.contains(rect.topLeft) ||
            !screen.contains(rect.bottomRight - const Offset(1, 1))) {
          failures.add('$name: unblock off screen $rect');
        }
        if (locale.languageCode == 'fr' &&
            _paragraphsUnder(tester, note).any(_splitsWord)) {
          failures.add('$name: read-only note split mid-word');
        }
        // Button labels shorten with width; tooltips keep the full name.
        if (find.byTooltip(l10n.communityRepostButton).evaluate().isNotEmpty ||
            find
                .byTooltip(l10n.communityWorkDetailBookmarkAdd)
                .evaluate()
                .isNotEmpty ||
            find.text(l10n.communityBlockAuthor).evaluate().isNotEmpty ||
            find.text(l10n.communityAddTagButton).evaluate().isNotEmpty) {
          failures.add('$name: read-only detail offers a blocked action');
        }
        if (find.byType(SnackBar).evaluate().isNotEmpty) {
          failures.add('$name: read-only detail showed a notice');
        }
      }
      await capture('readonly-detail');
      final scroller = find.descendant(
        of: find.byType(CommunityWorkDetailScreen),
        matching: find.byType(Scrollable),
      );
      if (scroller.evaluate().isNotEmpty) {
        await tester.drag(scroller.first, const Offset(0, -3000));
        await tester.pumpAndSettle();
        await capture('readonly-detail-end');
        await tester.drag(scroller.first, const Offset(0, 3000));
        await tester.pumpAndSettle();
      }

      // Unblocking from the note, with the usual confirmation.
      if (unblock.evaluate().length == 1) {
        await tester.ensureVisible(unblock);
        await tester.pumpAndSettle();
        await tester.tap(unblock);
        await tester.pumpAndSettle();
        await capture('unblock-confirm');
        await tester.tap(
          find.widgetWithText(FilledButton, l10n.communityUnblockAuthor),
        );
        await settle();
        if (note.evaluate().isNotEmpty ||
            find.text(l10n.communityBlockAuthor).evaluate().isEmpty) {
          failures.add('$name: detail not whole after unblocking');
        }
        await capture('unblocked-detail');
      }
      final exception = tester.takeException();
      if (exception != null) failures.add('$name: $exception');
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
      service.dispose();
    }
    debugDisableShadows = true;
    CommunityYoutubePlayer.debugPlayerBuilder = null;
    expect(failures, isEmpty, reason: failures.join('\n'));
  });
}
