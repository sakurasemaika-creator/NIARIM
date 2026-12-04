// ランキングのミッション（達成した順位・これまでの最高順位・ランキングに
// 出ていない理由・達成条件）と、期間・作品広場のミッションの「達成条件」
// ダイアログが、どの言語でもその言語の文で、数と単位をその言語の単数・
// 複数で出すことを本物の画面で確かめる。
//
// これらの文言は日本語と英語だけで足され（スペイン語・フランス語・韓国語では
// 英語が出ていた）、英語でも「1 published works」「1 days」「1 coins」の
// ように、数と単位の語をコードでつないでいた。日本語の画面は、どの行を
// どの条件で出すかも確かめる。
//
// ランキングのミッションは、日本時間で区切ったデイリー・週間・月間・年間の
// ランキングが閉じたときの順位で判定する（サーバーの確定の記録）。作品を
// 選んでいない行は作品を選ぶ案内、達成した作品の行は達成した期間と順位を出す。
//
// フランス語では「:」「;」「?」「!」「»」の前と「«」の後に空白を入れるが、
// 普通の空白だとそこで行が変わり、行が「: 37」「: 100)」のように句読点で
// 始まった（フランス語の組版では許されない）。ここで足した文は改行しない
// 空白（U+00A0。同梱のくらむぼん・白光明朝が持つ）にする。
//
// 数と「%」「h」「min」の間の空白も同じで、スペイン語・フランス語の順位の
// 計算方法が「…públicas × 37」「%, con mínimo de 1…」「… publiques × 37」
// 「%), au minimum…」と「%」で始まる行になっていた（スペイン語は文字1倍の
// 360dpでも）。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/creator_missions_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'ranking-l10n-account';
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

http.Response _json(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, Object?> _placement(
  String period,
  String windowId,
  int place,
  int bookmarks,
) => {
  'period': period,
  'windowId': windowId,
  'place': place,
  'periodBookmarks': bookmarks,
};

/// 作品の達成の一覧に入る、ランキングの順位の行（サーバーと同じ形）。
Map<String, Object?> _rankingItem(
  int n, {
  required String workId,
  required String title,
  required bool visible,
  required Map<String, Object?> achievement,
  required Map<String, Object?> best,
}) => {
  'missionId': 'rank_n',
  'workId': workId,
  'workTitle': title,
  'workPostedAt': 1700000000000,
  'kind': 'niarimBookmarkRanking',
  'required': n,
  'bookmarkCount': n,
  'repostCount': 0,
  'coins': n,
  'claimed': false,
  'claimedAt': null,
  'readyForClaim': visible,
  'rankingAchievement': achievement,
  'rankingBest': best,
  'rankingWorkVisible': visible,
  'rewardEnabled': true,
};

/// [n]を数に使った応答を返すサーバーの代わり。
CommunityService _server(int n) => CommunityService(
  api: CommunityApi(
    NiarimApiClient(
      baseUrl: 'https://example.invalid',
      maxGetRetries: 0,
      tokenProvider: () async => 'test-token',
      httpClient: MockClient((request) async {
        final path = request.url.path;
        if (path == '/me/missions/activity/sync') {
          return _json({'hadMore': false, 'nextWorkCursor': null});
        }
        if (request.method == 'POST') return _json({'visitedToday': true});
        Map<String, Object?> mission(
          String id,
          String kind,
          int required, {
          int? each,
          Map<String, Object?> extra = const {},
        }) => {
          'id': id,
          'kind': kind,
          'required': required,
          'eachWorkBookmarks': ?each,
          'progress': n,
          'coins': n,
          'claimed': false,
          'eligible': false,
          'readyForClaim': false,
          // ランキングの行はサーバーが報酬を有効にしたときだけ一覧に出る。
          'rewardEnabled': true,
          'perWork': false,
          ...extra,
        };
        return _json(switch (path) {
          '/me/missions' => {
            'enabled': true,
            'candidateEditSeconds': n * 60,
            'verifiedEditSeconds': n * 60,
            'editTimeVerificationReady': false,
            'publishedWorkCount': n,
            'missions': [
              // ランキングのミッション（作品ごと。作品を選ぶまでは案内だけ）。
              mission(
                'rank_n',
                'niarimBookmarkRanking',
                n,
                extra: {
                  'perWork': true,
                  'eligible': null,
                  'claimed': null,
                  'progress': null,
                  'rankingPeriods': ['daily', 'weekly', 'monthly', 'yearly'],
                  'rankingMinPeriodBookmarks': n,
                  'rankingBest': null,
                  'rankingAchievement': null,
                  'rankingWorkVisible': null,
                },
              ),
              mission('bookmarks_n', 'workBookmarks', n),
              mission('works_n', 'qualifiedWorks', n, each: n),
              mission('followers_n', 'followers', n),
              // 制作時間はオパールを受け取れないので、一覧には出ない。
              mission('time_n', 'verifiedEditSeconds', n * 3600),
            ],
          },
          '/me/missions/grid' => {'missions': [], 'rewardEnabled': true},
          // 閉じた期間のランキングで順位の条件を満たした2つの作品。
          // Alphaはランキングに出ていて受け取れる。Betaは今ランキングに
          // 出ていないので、達成していても受け取れない。
          '/me/missions/work-achievements' => {
            'items': [
              _rankingItem(
                n,
                workId: 'w1',
                title: 'Alpha',
                visible: true,
                achievement: _placement('weekly', '2026W53', n, n),
                best: _placement('daily', '20261231', 1, n),
              ),
              _rankingItem(
                n,
                workId: 'w2',
                title: 'Beta',
                visible: false,
                achievement: _placement('monthly', '202612', n, n),
                best: _placement('yearly', '2026', n, n),
              ),
            ],
            'nextCursor': null,
            'rewardEnabled': true,
          },
          '/me/login-bonus' => {
            'totalDays': n,
            'visitedToday': true,
            'dailyCoins': n,
            'dailyClaimed': true,
            'rewardEnabled': true,
            'milestones': [],
          },
          '/me/missions/recurring' => {
            'enabled': false,
            'missions': [
              for (final period in ['week', 'month'])
                {
                  'id': 'visit_${period}_n',
                  'period': period,
                  'requiredDays': n,
                  'progressDays': n,
                  'coins': n,
                  'claimed': false,
                  'eligible': false,
                },
            ],
          },
          '/me/missions/plaza' => {
            'enabled': false,
            'missions': [
              {
                'id': 'plaza_day_n',
                'period': 'day',
                'requiredSeconds': n * 60,
                'progressSeconds': n * 60,
                'coins': n,
                'claimed': false,
                'eligible': false,
              },
            ],
          },
          _ => <String, Object>{},
        });
      }),
    ),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _pump(
  WidgetTester tester,
  String locale,
  int n, {
  Size size = const Size(1200, 8000),
  ThemeData? theme,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<GoogleAuthService>.value(value: _SignedIn()),
        ChangeNotifierProvider<CommunityService>.value(value: _server(n)),
        ChangeNotifierProvider<ProjectService>.value(value: ProjectService()),
        ChangeNotifierProvider<SettingsService>.value(value: SettingsService()),
      ],
      child: MaterialApp(
        locale: Locale(locale),
        theme: theme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const CreatorMissionsScreen(),
      ),
    ),
  );
  await _settle(tester);
}

/// Textとその派生（数と単位を途中で切らないKeepTogetherText等）。
final _anyText = find.byWidgetPredicate((widget) => widget is Text);

List<String> _texts(WidgetTester tester, [Finder? within]) => [
  for (final text in tester.widgetList<Text>(
    within == null ? _anyText : find.descendant(of: within, matching: _anyText),
  ))
    text.data ?? text.textSpan?.toPlainText() ?? '',
];

/// 達成条件のボタンを押して出た文をすべて集め、閉じる。
Future<String> _details(WidgetTester tester, Key key) async {
  final button = find.byKey(key);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
  final dialog = find.byType(AlertDialog);
  expect(dialog, findsOneWidget, reason: '$key');
  final text = _texts(tester, dialog).join('\n\n');
  await tester.tap(
    find.descendant(of: dialog, matching: find.byType(TextButton)),
  );
  await tester.pumpAndSettle();
  return text;
}

/// 達成条件のダイアログを開くボタン（画面に出るクリエイターミッションの行と、
/// ウィークリー／マンスリー・作品広場の欄）。
const _detailButtons = <Key>[
  ValueKey('missionDetails_rank_n:template'),
  ValueKey('missionDetails_rank_n:w1'),
  ValueKey('missionDetails_rank_n:w2'),
  ValueKey('missionDetails_bookmarks_n:template'),
  ValueKey('missionDetails_works_n:template'),
  ValueKey('missionDetails_followers_n:template'),
  Key('recurringMissionDetails_visit_week_n'),
  Key('recurringMissionDetails_visit_month_n'),
  ValueKey('plazaMissionDetails_plaza_day_n'),
];

/// 制作時間のミッションの行（オパールを受け取れないので出ない）。
const _hiddenTimeRow = ValueKey('mission_time_n:template');

/// 画面の文・押して出るダイアログの文・ボタンの説明（tooltip）をすべて集める。
Future<List<String>> _everything(WidgetTester tester) async {
  expect(find.byKey(_hiddenTimeRow), findsNothing);
  final shown = <String>[
    ..._texts(tester),
    for (final button in tester.widgetList<IconButton>(find.byType(IconButton)))
      ?button.tooltip,
  ];
  for (final key in _detailButtons) {
    shown.addAll((await _details(tester, key)).split('\n\n'));
  }
  return shown;
}

/// 日本語の仮名と漢字（英語・スペイン語・フランス語・韓国語に出てはいけない）。
final _japanese = RegExp('[぀-ヿ一-鿿]');

/// 日本語と英語だけで足された文の英語（ほかの言語では訳が出るはず）。
const _englishOnly = [
  'Select a work',
  'Achieved:',
  'Best so far',
  'Achieved at #',
  'daily ranking for',
  'weekly ranking for',
  'monthly ranking for',
  'yearly ranking for',
  'not shown in the rankings',
  'Not in rankings',
  'ranked separately',
  'Server-clock-validated',
  'Local editing activity',
  'WORK BOOKMARKS',
  'MULTIPLE WORKS',
  'FOLLOWERS:',
  'EDITING TIME',
  'CLAIMING:',
  'View mission details',
  'Mission details',
  'CONDITIONS:',
  'CLAIM:',
  'Sign in on',
  'Time is measured',
  'Periods use Japan time',
  'Current open time',
  'Current progress',
  'Goal not yet completed',
  'Goal completed',
  'Already claimed for this period',
  'Opal payouts are currently unavailable',
  'NIARIM bookmark ranking #1',
];

/// 1つの数に複数形の単位の語を付けた誤り（「1 published works」「1 days」等。
/// 間に形容詞などの語が1つ入る形も見る）。フランス語は0も単数だが、
/// ここでは1と2だけを出す。
final _pluralAfterOne = RegExp(
  r'(^|[^0-9.,])1 (?:[\p{L}-]+ )?'
  r'(hours|days|coins|opals|Opals|followers|bookmarks|minutes|works|places|'
  r'horas|días|monedas|ópalos|seguidores|marcadores|minutos|obras|puestos|'
  r'heures|jours|pièces|opales|abonnés|favoris|œuvres|minutes)(?![\p{L}])',
  unicode: true,
);

/// フランス語で句読点の前（「«」は後）に普通の空白がある所。
final _breakingSpaceAroundPunctuation = RegExp(r' [:;?!»%]|« ');

/// 数（または数の置き換え「{percent}」）と単位記号の間の普通の空白。
final _breakingSpaceBeforeUnitSymbol = RegExp(
  r'(?:\d|\}) (?:%|h|min)(?![\p{L}])',
  unicode: true,
);

/// ミッション・報酬・オパールのARBの文（このテストの画面と、報酬・特典交換の
/// 画面に出る文）と、作品広場・投稿の手書きの表からARBへ移した文。
bool _missionOrRewardKey(String key) =>
    RegExp(
      r'^(creatorMission|plazaMission|recurringMission|loginBonus|'
      r'missionCompleted|rewardUnlock|rewardNavigation|coinAmount|coinHistory)',
    ).hasMatch(key) ||
    const {
      'communityPlazaUnmuteQuestion',
      'communityPlazaPartialHint',
      'communityPlazaDeleteHistory',
      'communityPostVisibilityUnlistedDisclosure',
      'communityWorkMetadataCopyConfirmTitle',
      'communityWorkMetadataCopyConfirmMessage',
      'communityWorkMetadataCopyTooLong',
    }.contains(key);

/// [paragraph]の中で、行が「:」「;」「?」「!」「»」「%」で始まる所と「«」で
/// 終わる所。
List<String> _punctuationAtLineEdge(RenderParagraph paragraph) {
  final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
  double? top(int i) {
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: i, extentOffset: i + 1),
    );
    return boxes.isEmpty ? null : boxes.first.top;
  }

  final found = <String>[];
  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    final opens = char == '«';
    if (!':;?!»%'.contains(char) && !opens) continue;
    // 「«」は次の字、それ以外は前の字と同じ行にあるべき。
    var j = opens ? i + 1 : i - 1;
    while (j >= 0 && j < text.length && RegExp(r'\s').hasMatch(text[j])) {
      j += opens ? 1 : -1;
    }
    if (j < 0 || j >= text.length || text[j] == '\n') continue;
    final here = top(i);
    final there = top(j);
    if (here == null || there == null) continue;
    if ((here - there).abs() > 1) {
      final from = (i - 16).clamp(0, text.length);
      final to = (i + 8).clamp(0, text.length);
      found.add('…${text.substring(from, to)}…');
    }
  }
  return found;
}

void main() {
  // 同梱フォントはファイルで1回だけ読む（テストごとに読むと、テストの数だけ
  // フォントが積み上がってメモリが足りなくなり、テストの途中で落ちた）。
  var fontsLoaded = false;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({'language': 'ja'}));

  for (final locale in ['en', 'es', 'fr', 'ko']) {
    for (final n in [1, 2]) {
      testWidgets('ランキング・期間・作品広場のミッションの文（$locale, $n）', (tester) async {
        await _pump(tester, locale, n);
        final shown = await _everything(tester);
        final problems = <String>[
          for (final text in shown)
            if (_japanese.hasMatch(text)) '日本語が出ている: $text',
          if (locale != 'en')
            for (final text in shown)
              for (final english in _englishOnly)
                if (text.contains(english)) '英語のまま（$english）: $text',
          for (final text in shown)
            if (_pluralAfterOne.hasMatch(text)) '1つなのに複数形: $text',
        ];
        expect(problems, isEmpty, reason: problems.join('\n'));
        if (locale == 'en') {
          String c(String one, String other) => '$n ${n == 1 ? one : other}';
          final expected = [
            n == 1
                ? 'NIARIM bookmark ranking #1'
                : 'Top $n on NIARIM bookmark ranking',
            n == 1
                ? 'Alpha reaches #1 on the NIARIM bookmark ranking'
                : 'Alpha reaches the top $n on the NIARIM bookmark ranking',
            'Achieved at #$n (Weekly)',
            'Achieved at #$n (Monthly)',
            'Not in rankings',
            'Achieved: #$n in the weekly ranking for Dec 28, 2026 – '
                'Jan 3, 2027 (${c('bookmark', 'bookmarks')} in that period)',
            'Best so far: #1 in the daily ranking for Dec 31, 2026 '
                '(${c('bookmark', 'bookmarks')} in that period)',
            'Achieved: #$n in the monthly ranking for December 2026 '
                '(${c('bookmark', 'bookmarks')} in that period)',
            'Best so far: #$n in the yearly ranking for 2026 '
                '(${c('bookmark', 'bookmarks')} in that period)',
            'This work is not shown in the rankings right now. The rankings '
                'show works that are visible in the Work Plaza and public on '
                'YouTube. While it is not shown, it is not ranked and its '
                'rewards cannot be claimed.',
            'Sign in on ${c('day', 'days')} this week',
            'Sign in on ${c('day', 'days')} this month',
            'Current progress: $n / ${c('day', 'days')}',
          ];
          for (final text in expected) {
            expect(shown, contains(text), reason: shown.join('\n'));
          }
        }
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  // 日本語のランキングの達成条件が、行の種類ごとに決まった順序で出る。
  for (final n in [1, 2]) {
    testWidgets('日本語のランキングの順位と達成条件（$n）', (tester) async {
      await _pump(tester, 'ja', n);
      void inOrder(String text, List<String> lines) {
        var from = 0;
        for (final line in lines) {
          final at = text.indexOf(line, from);
          expect(at, greaterThanOrEqualTo(0), reason: '「$line」が無い: $text');
          from = at + line.length;
        }
      }

      final rule =
          '【達成条件】日本時間で区切ったデイリー・週間・月間・年間のブックマーク'
          'ランキングのどれかで、期間が終わった時点の順位が'
          '${n == 1 ? '1位になり' : '$n位以内に入り'}、その期間に付いた'
          'ブックマークが$n件以上あれば達成です。';
      const claimRule =
          '【受取方法】作品がランキングに表示されている間に「受け取る」を'
          '押すと、サーバーが達成を確認し、すぐに報酬を付与します。';
      final placed = '期間中のブックマーク$n件';

      // 作品を選んでいない行は、作品を選ぶ案内と決まりだけ。
      final template = await _details(
        tester,
        const ValueKey('missionDetails_rank_n:template'),
      );
      inOrder(template, [
        n == 1 ? 'ブックマークランキング1位' : 'ブックマークランキング$n位以内',
        '未達成',
        '作品を選択すると現在の達成状況を確認できます',
        rule,
        claimRule,
      ]);
      // 作品を選ぶ前は、どの作品の話でもない（「この作品」と書かない）。
      expect(template, isNot(contains('この作品')));
      expect(template, isNot(contains('達成した順位')));
      expect(template, isNot(contains('これまでの最高順位')));
      // ほかのミッションの受け取り方の文は出ない（順位の受け取り方だけ）。
      expect(template, isNot(contains('報酬は同じミッションにつき')));

      // ランキングに出ている作品：達成した期間と順位、これまでの最高順位。
      final alpha = await _details(
        tester,
        const ValueKey('missionDetails_rank_n:w1'),
      );
      inOrder(alpha, [
        n == 1 ? 'Alphaがブックマークランキング1位になる' : 'Alphaがブックマークランキング$n位以内に入る',
        '条件達成',
        '達成した順位：2026年12月28日〜2027年1月3日の週間ランキングで$n位'
            '（$placed）',
        'これまでの最高順位：2026年12月31日のデイリーランキングで1位（$placed）',
        rule,
        claimRule,
      ]);
      expect(alpha, isNot(contains('ランキングに表示されていません')));
      expect(alpha, isNot(contains('まだ条件を満たしていません')));

      // ランキングに出ていない作品：達成していても受け取れない理由。
      final beta = await _details(
        tester,
        const ValueKey('missionDetails_rank_n:w2'),
      );
      inOrder(beta, [
        '達成した順位：2026年12月の月間ランキングで$n位（$placed）',
        'これまでの最高順位：2026年の年間ランキングで$n位（$placed）',
        'この作品は今ランキングに表示されていません。',
        rule,
      ]);

      // 行の下の短い1行と、ランキングに出ていない作品のボタン。
      final rows = _texts(tester);
      expect(rows, contains('週間ランキング$n位で達成'));
      expect(rows, contains('月間ランキング$n位で達成'));
      expect(rows, contains('ランキングに出ていません'));
      expect(
        find.byKey(const ValueKey('claim_rank_n_w1')),
        findsOneWidget,
        reason: 'ランキングに出ている作品は受け取れる',
      );
      expect(find.byKey(const ValueKey('claim_rank_n_w2')), findsNothing);

      // 制作時間はオパールを受け取れないので、行も達成条件も出ない
      // （制作時間は画面の上の行に目安として出る）。
      expect(find.byKey(_hiddenTimeRow), findsNothing);
      expect(
        find.byKey(const ValueKey('missionDetails_time_n:template')),
        findsNothing,
      );
      final followers = await _details(
        tester,
        const ValueKey('missionDetails_followers_n:template'),
      );
      expect(followers, contains('【フォロワーの条件】'));
      expect(followers, contains('【受取方法】'));

      final texts = _texts(tester);
      expect(texts, contains('サーバー時刻で検証した制作時間: $n分'));
      expect(texts, contains('制作時間は端末で計った記録のため、オパールの報酬の対象ではありません。計った時間は目安です。'));
      expect(texts, contains('週に$n日ログイン'));
      expect(texts, contains('月に$n日ログイン'));
      // サーバーがオパールの受け取りを止めているときは、どちらの欄にも
      // 一時的に止めていることの知らせが出る。
      const paused = 'オパールの受け取りを一時的に停止しています。';
      final recurringTexts = _texts(
        tester,
        find.byKey(const Key('recurringMissionsPanel')),
      );
      expect(recurringTexts, contains(paused));
      final plazaTexts = _texts(
        tester,
        find.byKey(const Key('plazaMissionsPanel')),
      );
      expect(plazaTexts, contains(paused));
      final week = await _details(
        tester,
        const Key('recurringMissionDetails_visit_week_n'),
      );
      expect(week, contains('同じ週（月曜日から日曜日）内に、異なる日付で$n日以上ログイン'));
      expect(week, contains('現在の達成日数：$n / $n'));
      expect(week, contains('【受取】条件を満たすと$nオパールを受け取れます。'));
      expect(week, contains('オパールの受け取りを一時的に停止しています。'));
      final plaza = await _details(
        tester,
        const ValueKey('plazaMissionDetails_plaza_day_n'),
      );
      expect(plaza, contains('【達成条件】デイリーの期間中、NIARIMの作品広場を開いている時間の合計が$n分以上'));
      expect(plaza, contains('現在の閲覧時間：$n分 / $n分'));
      expect(plaza, contains('まだ達成条件を満たしていません。'));
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  test('フランス語のミッション・報酬の文は句読点の前で改行しない空白を使う', () {
    final arb =
        jsonDecode(File('lib/l10n/app_fr.arb').readAsStringSync())
            as Map<String, dynamic>;
    final checked = <String>[];
    final problems = <String>[];
    for (final MapEntry(:key, :value) in arb.entries) {
      if (key.startsWith('@') || value is! String) continue;
      if (!_missionOrRewardKey(key)) continue;
      checked.add(key);
      for (final match in _breakingSpaceAroundPunctuation.allMatches(value)) {
        final from = (match.start - 20).clamp(0, value.length);
        final to = (match.end + 10).clamp(0, value.length);
        problems.add('$key: …${value.substring(from, to)}…');
      }
    }
    expect(checked.length, greaterThan(100), reason: '確かめた文が少なすぎる');
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  test('フランス語・スペイン語のミッション・報酬の文は数と「%」「h」「min」の'
      '間に改行しない空白を使う', () {
    final problems = <String>[];
    for (final locale in ['fr', 'es']) {
      final arb =
          jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
              as Map<String, dynamic>;
      var checked = 0;
      for (final MapEntry(:key, :value) in arb.entries) {
        if (key.startsWith('@') || value is! String) continue;
        if (!_missionOrRewardKey(key)) continue;
        checked++;
        for (final match in _breakingSpaceBeforeUnitSymbol.allMatches(value)) {
          final from = (match.start - 20).clamp(0, value.length);
          final to = (match.end + 10).clamp(0, value.length);
          problems.add('$locale $key: …${value.substring(from, to)}…');
        }
      }
      expect(checked, greaterThan(100), reason: '$locale: 確かめた文が少なすぎる');
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  for (final (locale, scale, n) in [
    for (final locale in ['fr', 'es'])
      for (final scale in [1.0, 1.75, 2.0])
        for (final n in [1, 37]) (locale, scale, n),
  ]) {
    testWidgets('$locale・文字$scale倍で、ミッションの行と達成条件の行が句読点・'
        '「%」で始まらない（$n、360dp）', (tester) async {
      if (!fontsLoaded) {
        await loadAppFonts(tester);
        fontsLoaded = true;
      }
      final themes = ThemeService();
      await themes.init();
      addTearDown(themes.dispose);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(
        tester,
        locale,
        n,
        size: const Size(360, 30000),
        theme: themes.themeData,
      );
      final problems = <String>[];
      void scan(String where, Finder within) {
        for (final element
            in find
                .descendant(of: within, matching: find.byType(RichText))
                .evaluate()) {
          final paragraph = element.renderObject;
          if (paragraph is! RenderParagraph || !paragraph.attached) continue;
          for (final edge in _punctuationAtLineEdge(paragraph)) {
            problems.add('$where: $edge');
          }
        }
      }

      scan('画面', find.byType(Scaffold));
      expect(find.byKey(_hiddenTimeRow), findsNothing);
      for (final key in _detailButtons) {
        final button = find.byKey(key);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        final dialog = find.byType(AlertDialog);
        expect(dialog, findsOneWidget, reason: '$key');
        scan('$key', dialog);
        await tester.tap(
          find.descendant(of: dialog, matching: find.byType(TextButton)),
        );
        await tester.pumpAndSettle();
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
