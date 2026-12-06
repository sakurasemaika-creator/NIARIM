// The 作品広場 (plaza) screen of the website's home page, taken in the real
// app (not part of the test suite). The app talks to its backend through
// its own API client; a fake server answers the plaza's requests with nine
// sample works, and the works' thumbnails (pictures that are also on the
// website, CAP_THUMBS/1.png … 9.png) are served to the app's image loader.
//
// Run with, for example:
//   CAP_LANG=fr CAP_THUMBS=thumbs \
//   flutter test tool/site_captures/plaza_capture_test.dart
// The PNG goes to CAP_OUT (default build/site-captures/plaza/<lang>).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/helpers/first_use_tooltips.dart';
import '../../test/helpers/load_app_fonts.dart';
import 'capture_support.dart';

/// The sample works' titles in each language (characters the app's fonts
/// carry), in the order of the thumbnails.
const _titles = <String, List<String>>{
  'ja': [
    '放課後',
    '赤いリボン',
    'カールした髪',
    '夕焼けの丘',
    'リボンの波',
    '前髪の毛先',
    '赤いハート',
    '左巻きリボン',
    '揺れるリボン',
  ],
  'en': [
    'After School',
    'Red Ribbon',
    'A Single Curl',
    'Sunset Hill',
    'Ribbon Waves',
    'Tips of the Bangs',
    'Pixel Heart',
    'Left-Turn Ribbon',
    'Swaying Ribbon',
  ],
  'es': [
    'Después de clase',
    'Cinta roja',
    'Un rizo',
    'La colina del atardecer',
    'Ondas de cinta',
    'Puntas del flequillo',
    'Corazón de píxeles',
    'Cinta hacia la izquierda',
    'Cinta que se mece',
  ],
  'fr': [
    'Après l’école',
    'Ruban rouge',
    'Une boucle',
    'La colline au couchant',
    'Vagues de ruban',
    'Pointes de frange',
    'Cœur en pixels',
    'Ruban vers la gauche',
    'Ruban qui ondule',
  ],
  'ko': [
    '방과 후',
    '빨간 리본',
    '곱슬 한 가닥',
    '노을 풍경',
    '리본 물결',
    '앞머리 끝',
    '픽셀 하트',
    '왼쪽으로 감긴 리본',
    '흔들리는 리본',
  ],
  'zh': [
    '放学后',
    '红色丝带',
    '一束卷发',
    '紫色的天空',
    '丝带波浪',
    '刘海发梢',
    '像素心形',
    '左卷丝带',
    '摇曳的丝带',
  ],
  'zh_Hant': [
    '放學後',
    '紅色絲帶',
    '一束捲髮',
    '紫色的天空',
    '絲帶波浪',
    '瀏海髮梢',
    '像素愛心',
    '左捲絲帶',
    '搖曳的絲帶',
  ],
};

const _authors = [
  'mira_anime',
  'yoake_studio',
  'pen_lab',
  'inkdrop',
  'hana.frames',
  'koma_club',
  'sakura_draws',
  'tetsu_px',
  'kumo_works',
];
const _bookmarks = [1210, 963, 812, 655, 540, 488, 431, 377, 302];
const _reposts = [32, 24, 20, 16, 14, 12, 10, 9, 7];
const _views = [18400, 12900, 10300, 8650, 7120, 6480, 5230, 4410, 3870];
const _likes = [1640, 1180, 905, 742, 610, 534, 468, 391, 327];
const _comments = [86, 61, 47, 38, 29, 26, 21, 17, 12];
const _thumbHost = 'thumbs.example';

List<Map<String, Object?>> _sampleWorks(String lang) {
  final now = DateTime.now().toUtc();
  return [
    for (var i = 0; i < 9; i++)
      {
        'workId': 'web_sample_${i + 1}',
        'authorId': 'web_author_${i + 1}',
        'channelName': _authors[i],
        'channelAvatarUrl': '',
        'title': _titles[lang]![i],
        'postedAt': now.subtract(Duration(hours: 3 + i * 5)).toIso8601String(),
        'youtubeUrl': 'https://www.youtube.com/watch?v=web${i + 1}',
        'thumbnailUrl': 'https://$_thumbHost/${i + 1}.png',
        'viewCount': _views[i],
        'likeCount': _likes[i],
        'commentCount': _comments[i],
        'bookmarkCount': _bookmarks[i],
        'repostCount': _reposts[i],
        'isShort': false,
        'tags': const <String>[],
        'projectFps': 12,
        'projectFrameCount': 96,
        'projectWorkSeconds': 3600,
        'projectCanvasWidth': 1920,
        'projectCanvasHeight': 1080,
      },
  ];
}

/// Serves the thumbnails to `Image.network`, which reads through dart:io.
class _ThumbOverrides extends HttpOverrides {
  _ThumbOverrides(this.files);
  final Map<String, List<int>> files;

  @override
  HttpClient createHttpClient(SecurityContext? context) => _ThumbClient(files);
}

class _ThumbClient implements HttpClient {
  _ThumbClient(this.files);
  final Map<String, List<int>> files;

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async =>
      _ThumbRequest(url.host == _thumbHost ? files[url.path] : null);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ThumbRequest implements HttpClientRequest {
  _ThumbRequest(this.bytes);
  final List<int>? bytes;

  @override
  Future<HttpClientResponse> close() async => _ThumbResponse(bytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ThumbResponse extends Stream<List<int>> implements HttpClientResponse {
  _ThumbResponse(this.bytes);
  final List<int>? bytes;

  @override
  int get statusCode => bytes == null ? 404 : 200;

  @override
  int get contentLength => bytes?.length ?? 0;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.fromIterable([?bytes]).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final env = Platform.environment;
  final lang = captureLanguage();
  final out = captureOutput('plaza', lang);

  testWidgets('plaza ($lang)', (tester) async {
    final thumbs = env['CAP_THUMBS']!;
    final files = {
      for (var i = 1; i <= 9; i++)
        '/$i.png': File('$thumbs/$i.png').readAsBytesSync(),
    };
    final previousOverrides = HttpOverrides.current;
    HttpOverrides.global = _ThumbOverrides(files);
    addTearDown(() => HttpOverrides.global = previousOverrides);

    final works = _sampleWorks(lang);
    final unanswered = <String>{};
    final server = MockClient((request) async {
      final path = request.url.path;
      Object? body;
      if (path == '/works/latest') {
        body = {'works': works, 'nextCursor': null};
      } else if (path.startsWith('/ranking/visibility')) {
        body = {'hidden': const <String>[]};
      } else if (path.startsWith('/ranking/')) {
        body = {
          'period': path.split('/').last,
          'works': [
            for (var i = 0; i < works.length; i++)
              {...works[i], 'rankingPlace': i + 1},
          ],
          'nextCursor': null,
        };
      } else {
        unanswered.add('${request.method} $path');
      }
      return http.Response(
        jsonEncode(body ?? {'error': 'not found', 'code': 'NOT_FOUND'}),
        body == null ? 404 : 200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    CommunityApi plazaApi() => CommunityApi(
      NiarimApiClient(
        baseUrl: 'https://plaza.example',
        httpClient: server,
        maxGetRetries: 0,
      ),
    );

    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': lang,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    FilePicker.platform = NoFilePicker();
    usePrivateFolders();
    const ratio = 2.0;
    useWindow(tester, 360, 760, ratio: ratio);
    final shadows = debugDisableShadows;
    debugDisableShadows = false;
    await loadAppFonts(tester);
    appRouter.go('/');
    final providers = (await tester.runAsync(
      // ignore: invalid_use_of_visible_for_testing_member
      () => buildAppProviders(debugCommunityApi: plazaApi),
    ))!;
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MultiProvider(providers: providers, child: const NiarimApp()),
      ),
    );
    await settleReal(tester);
    appRouter.go('/community');
    await settleReal(tester, rounds: 24);
    // Network images decode with real time.
    for (final element in find.byType(Image).evaluate().toList()) {
      final image = (element.widget as Image).image;
      if (image is NetworkImage ||
          (image is ResizeImage && image.imageProvider is NetworkImage)) {
        await tester.runAsync(() => precacheImage(image, element));
      }
    }
    await settleReal(tester, rounds: 6);
    expectNoException(tester, 'plaza');
    expect(find.text(_authors.first), findsWidgets);
    debugPrint('unanswered requests: ${unanswered.toList()..sort()}');
    final png = await boundaryPng(tester, boundary, ratio: ratio);
    await writeCapture(tester, File('${out.path}/plaza.png'), png);
    debugPrint('captured $lang plaza');
    debugDisableShadows = shadows;
  }, timeout: const Timeout(Duration(minutes: 5)));
}
