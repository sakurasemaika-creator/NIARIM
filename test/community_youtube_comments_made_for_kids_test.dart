// キッズ向け動画のコメント欄は、YouTube側でコメントが無効になるため、
// 「取得できませんでした」ではなくキッズ向けの説明を出す。再読み込みの
// ボタンは出さない（コメントはこの先も無効のままのため）。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/widgets/community_youtube_comments_section.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// YouTubeのコメントが無効な動画（キッズ向け）の答え。
  CommunityService makeService() {
    SharedPreferences.setMockInitialValues({});
    return CommunityService(
      api: CommunityApi(
        NiarimApiClient(
          baseUrl: 'https://example.invalid',
          httpClient: MockClient((request) async {
            return http.Response(
              jsonEncode({'comments': [], 'unavailable': true}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
          maxGetRetries: 0,
        ),
      ),
    );
  }

  Future<void> pumpSection(
    WidgetTester tester,
    CommunityService service, {
    required Locale locale,
    bool isMadeForKids = false,
  }) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<CommunityService>.value(
        value: service,
        child: MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: SingleChildScrollView(
              child: CommunityYoutubeCommentsSection(
                workId: 'abcdefghijk',
                isMadeForKids: isMadeForKids,
                onOpenYouTube: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('communityYoutubeCommentsExpansion')),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('キッズ向けの動画ではコメント無効の説明が出る', (tester) async {
    final service = makeService();
    addTearDown(service.dispose);
    await pumpSection(
      tester,
      service,
      locale: const Locale('ja'),
      isMadeForKids: true,
    );
    final l = lookupAppLocalizations(const Locale('ja'));
    expect(
      find.text(l.communityYoutubeCommentMadeForKids),
      findsOneWidget,
    );
    // 一般の「取得できませんでした」と再読み込みは出ない。
    expect(find.text(l.communityYoutubeCommentUnavailable), findsNothing);
    expect(find.text(l.communityYoutubeCommentRetry), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('キッズ向けでない動画では従来の取得失敗の表示が出る', (tester) async {
    final service = makeService();
    addTearDown(service.dispose);
    await pumpSection(
      tester,
      service,
      locale: const Locale('ja'),
      isMadeForKids: false,
    );
    final l = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(l.communityYoutubeCommentUnavailable), findsOneWidget);
    expect(find.text(l.communityYoutubeCommentRetry), findsOneWidget);
    expect(find.text(l.communityYoutubeCommentMadeForKids), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('キッズ向けの説明は7言語すべてで出る', (tester) async {
    final service = makeService();
    addTearDown(service.dispose);
    final problems = <String>[];
    for (final locale in AppLocalizations.supportedLocales) {
      await pumpSection(
        tester,
        service,
        locale: locale,
        isMadeForKids: true,
      );
      final l = lookupAppLocalizations(locale);
      if (find.text(l.communityYoutubeCommentMadeForKids).evaluate().isEmpty) {
        problems.add('${locale.toLanguageTag()}：キッズ向けの説明が出ていない');
      }
      await tester.pumpWidget(const SizedBox());
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
