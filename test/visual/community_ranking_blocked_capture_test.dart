// Captures of the ranking's stand-in for a work by an author the viewer
// blocked (its place kept, the rank badge shown) and of its choices dialog,
// on a phone and a PC window, in Japanese and French, at text scale 1 and 2.
// Written to build/community-ranking-blocked/.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_screen.dart';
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
  'tags': <String>[],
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

CommunityService _service() => CommunityService(
  api: CommunityApi(
    NiarimApiClient(
      baseUrl: 'https://example.invalid',
      tokenProvider: () async => 'test-token',
      httpClient: MockClient((request) async {
        final body = request.url.path.startsWith('/ranking')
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

/// Whether a label of words separated by spaces breaks a line inside a word.
bool _splitsWord(RenderParagraph paragraph) {
  final text = paragraph.text.toPlainText();
  double? lastTop;
  for (var i = 0; i < text.length; i++) {
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: i, extentOffset: i + 1),
    );
    if (boxes.isEmpty) continue;
    final top = boxes.first.top;
    if (lastTop != null &&
        top > lastTop + 1 &&
        text[i].trim().isNotEmpty &&
        text[i - 1].trim().isNotEmpty) {
      return true;
    }
    lastTop = top;
  }
  return false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ranking stand-in and its choices: captures', (tester) async {
    await loadAppFonts(tester);
    debugDisableShadows = false;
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
            child: MaterialApp(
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
              home: const CommunityScreen(),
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
            find.descendant(of: button, matching: find.byType(Text)),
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
      final exception = tester.takeException();
      if (exception != null) failures.add('$name: $exception');
      await tester.pumpWidget(const SizedBox.shrink());
      service.dispose();
    }
    debugDisableShadows = true;
    expect(failures, isEmpty, reason: failures.join('\n'));
  });
}
